#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$invoke = { Invoke-FakeOrRealCommandLine -Request (New-CommandLineRequest -Command 'zz-no-such-tool') }

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Output = 'from the fake' } } -ScriptBlock { & $module $invoke }

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'A fake in the slot is asked'
Assert-Equal -Expected @('from the fake') -Actual $run.Output[0].Output `
    -Message 'and answers, though there is no such program'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $invoke

# Assert
Assert-Equal -Expected $false -Actual $result.Started `
    -Message 'With no fake the real program is looked for, and is not found'

exit (Complete-TestRun)
