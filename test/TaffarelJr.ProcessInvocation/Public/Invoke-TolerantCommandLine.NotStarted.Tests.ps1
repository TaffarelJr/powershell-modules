#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ Started = $false; Output = "first reason`n`nsecond reason" }

# Act
$run =Use-FakeEntry -Name 'zz-tool' -Answer $answer -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $false -Actual $result.Started -Message 'A command that did not start is reported as not started'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
Assert-Equal -Expected @('first reason', 'second reason') -Actual $result.Output `
    -Message 'and a reason with an empty line in it keeps its text lines, instead of throwing'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Started = $false; Output = ' ' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected @('no reason was given') -Actual $result.Output `
    -Message 'A reason that is only blank gives a generic one'

exit (Complete-TestRun)
