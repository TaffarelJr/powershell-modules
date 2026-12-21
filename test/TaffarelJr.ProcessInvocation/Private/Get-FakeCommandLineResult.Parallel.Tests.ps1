#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange - the module is imported above first: several first imports of one
# file-per-function module at once race inside the engine's own loader.
$names = 1..8 | ForEach-Object { "answer$_" }
$answers = @($names | ForEach-Object { @{ Output = $_ } })

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer $answers -ScriptBlock {
    1..8 | ForEach-Object -ThrottleLimit 8 -Parallel {
        Import-Module $using:modulePath
        (Invoke-TolerantCommandLine -Command 'zz-tool' -Argument "worker$_").Output[0]
    }
}

# Assert
Assert-Equal -Expected $names -Actual @($run.Output | Sort-Object) `
    -Message 'Eight runspaces calling at once each get a different answer'
Assert-Equal -Expected 8 -Actual $run.Calls.Count -Message 'and all eight calls are recorded in the one table'

exit (Complete-TestRun)
