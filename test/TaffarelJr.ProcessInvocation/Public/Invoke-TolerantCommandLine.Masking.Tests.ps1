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
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = "line with $secret" } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'list' -Mask $secret
}

# Assert
Assert-Equal -Expected @("line with $secret") -Actual $run.Output[0].Output `
    -Message 'What the command printed comes back as printed, for the caller to hide before showing it'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = Invoke-TolerantCommandLine -Command $url

# Assert
Assert-Equal -Expected $false -Actual $result.Output[0].Contains('SENTINEL_PASSWORD_456') `
    -Message 'A credential in a URL is hidden from the reason a command did not start'
Assert-Equal -Expected $true -Actual $result.Output[0].Contains('h.example/o/r') `
    -Message 'and the rest of the URL stays'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ ExitCode = 0 } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'clone', $url, "--key=$secret" `
        -Mask $secret -StdIn 'SENTINEL_STDIN' -Environment @{ ZZ_VALUE = 'SENTINEL_ENV' } -Verbose 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [VerboseRecord] } | ForEach-Object { $_.Message })

# Assert
Assert-Equal -Expected 1 -Actual $verbose.Count -Message '-Verbose writes one line for the call'
Assert-Equal -Expected $true -Actual $verbose[0].StartsWith('Running: zz-tool clone') `
    -Message 'which is the command line'
Assert-Equal -Expected $false -Actual $verbose[0].Contains('SENTINEL') `
    -Message 'and shows no credential, no -Mask value, no -StdIn and no -Environment value'

exit (Complete-TestRun)
