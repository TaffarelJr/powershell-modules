#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = "one`ntwo" } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'list' -Activity 'Listing'
}

# Assert
Assert-Equal -Expected @('one', 'two') -Actual $run.Output -Message 'A faked success returns the lines arranged'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ ExitCode = 3; Output = 'HTTP 404: Not Found' } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Argument 'repo', 'view' -Activity 'Reading the repository'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected "Reading the repository failed: zz-tool repo view (exit 3)`nHTTP 404: Not Found" `
    -Actual $run.Output[0] -Message 'A faked failure throws the message a real one does, with the tool''s own words'
Assert-Equal -Expected 3 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at the exit code'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Started = $false; Output = 'gone' } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Running it'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 'Running it failed: could not run zz-tool (gone)' -Actual $run.Output[0] `
    -Message 'A faked command that does not start throws the not-started message'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ TimedOut = $true } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Waiting' -TimeoutSeconds 7
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 'Waiting failed: zz-tool (timed out after 7 seconds)' -Actual $run.Output[0] `
    -Message 'A faked timeout throws the timeout message'
Assert-Equal -Expected 124 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 124'

exit (Complete-TestRun)
