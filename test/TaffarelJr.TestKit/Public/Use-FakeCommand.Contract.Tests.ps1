#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
if (-not (Get-Module -ListAvailable -Name TaffarelJr.ProcessInvocation)) {
    exit (Skip-TestRun -Reason 'TaffarelJr.ProcessInvocation is not installed.')
}

Import-Module -Name TaffarelJr.ProcessInvocation
if ($null -eq [AppDomain]::CurrentDomain.GetData('TaffarelJr.ProcessInvocation.Fakes.v1')) {
    exit (Skip-TestRun -Reason 'The installed TaffarelJr.ProcessInvocation cannot fake a command; 0.2.0 or later can.')
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ ExitCode = 2; Output = 'o' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'pr', 'list', '--state=open'
}

# Assert
Assert-Equal -Expected 2 -Actual $run.Output[0].ExitCode `
    -Message 'The real ProcessInvocation answers a faked call with the answer given'
Assert-Equal -Expected @('o') -Actual $run.Output[0].Output -Message 'and its output'
Assert-Equal -Expected @('pr', 'list', '--state=open') -Actual $run.Calls[0].Arguments `
    -Message 'and the call it recorded has the arguments sent'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
    $call = @{
        Argument       = 'api'
        Command        = 'zz-tool'
        Environment    = @{ ZZ_ONE = 'sentinel' }
        StdIn          = 'body'
        TimeoutSeconds = 30
    }
    Invoke-TolerantCommandLine @call
}

# Assert
Assert-Equal -Expected @('o') -Actual $run.Output[0].Output `
    -Message 'A call that would start a process is answered as well'
Assert-Equal -Expected 30 -Actual $run.Calls[0].TimeoutSeconds -Message 'and records its timeout'
Assert-Equal -Expected 'sentinel' -Actual $run.Calls[0].Environment['ZZ_ONE'] -Message 'and its environment'
Assert-Equal -Expected 'body' -Actual $run.Calls[0].StdIn -Message 'and its stdin'

#───────────────────────────────────────────────────────────────────────────────
# Act
$answer = @{ ExitCode = 3; Output = 'HTTP 404: Not Found' }
$run = Use-FakeCommand -Name 'zz-tool' -Answer $answer -CaptureError -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'repo', 'view' -Activity 'Reading the repository'
}

# Assert
Assert-Equal -Expected "Reading the repository failed: zz-tool repo view (exit 3)`nHTTP 404: Not Found" `
    -Actual $run.Error.Exception.Message -Message 'A faked failure reads as a real one does'

#───────────────────────────────────────────────────────────────────────────────
# Act
$after = Invoke-TolerantCommandLine -Command 'zz-tool'

# Assert
Assert-Equal -Expected $false -Actual $after.Started `
    -Message 'Once the block has ended the program is looked for as usual, and is not there'

exit (Complete-TestRun)
