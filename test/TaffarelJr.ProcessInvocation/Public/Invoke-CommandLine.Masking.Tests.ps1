#Requires -Version 7.6

using namespace System.Management.Automation

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$secret = 'SENTINEL_SECRET_123'
$url = 'https://user:SENTINEL_PASSWORD_456@h.example/o/r'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ ExitCode = 3; Output = "line with $secret in it" }

# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer $answer -ScriptBlock {
    try {
        Invoke-CommandLine -Activity "Signing in with $secret" -Command 'zz-tool' `
            -Argument 'login', "--password=$secret" -Mask $secret
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected "Signing in with *** failed: zz-tool login '--password=***' (exit 3)`nline with *** in it" `
    -Actual $run.Output[0] -Message '-Mask hides a value in the activity, each word, and the lines the command printed'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ ExitCode = 3; Output = "cloned $url" }

# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer $answer -ScriptBlock {
    try {
        Invoke-CommandLine -Activity 'Cloning' -Command 'zz-tool' -Argument 'clone', $url
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Contains('SENTINEL_PASSWORD_456') `
    -Message 'A credential in a URL is hidden from the failure message without -Mask'
Assert-Equal -Expected $true -Actual $run.Output[0].Contains('h.example/o/r') `
    -Message 'and the rest of the URL stays'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ ExitCode = 0 } -ScriptBlock {
    Invoke-CommandLine -Activity 'Cloning' -Command 'zz-tool' -Argument 'clone', $url, "--key=$secret" `
        -Mask $secret -StdIn 'SENTINEL_STDIN' -Environment @{ ZZ_VALUE = 'SENTINEL_ENV' } -Verbose 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [VerboseRecord] } | ForEach-Object { $_.Message })

# Assert
Assert-Equal -Expected 1 -Actual $verbose.Count -Message '-Verbose writes one line for the call'
Assert-Equal -Expected $true -Actual $verbose[0].StartsWith('Running: zz-tool clone') `
    -Message 'which is the command line'
Assert-Equal -Expected $false -Actual $verbose[0].Contains('SENTINEL') `
    -Message 'and shows no credential, no -Mask value, no -StdIn and no -Environment value'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ ExitCode = 0 } -ScriptBlock {
    Invoke-CommandLine -Activity 'Listing' -Command 'zz-tool' -Argument 'list' 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [VerboseRecord] })

# Assert
Assert-Equal -Expected 0 -Actual $verbose.Count -Message 'Without -Verbose nothing is written to the verbose stream'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$folder = [System.IO.Path]::GetTempPath()

# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ ExitCode = 0 } -ScriptBlock {
    Invoke-CommandLine -Activity 'Listing' -Command 'zz-tool' -Argument 'list' `
        -WorkingDirectory $folder -Mask $folder -Verbose 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [VerboseRecord] } | ForEach-Object { $_.Message })

# Assert
Assert-Equal -Expected 'Running: zz-tool list (in ***)' -Actual $verbose[0] `
    -Message 'The verbose line names the working directory, hidden by -Mask'

exit (Complete-TestRun)
