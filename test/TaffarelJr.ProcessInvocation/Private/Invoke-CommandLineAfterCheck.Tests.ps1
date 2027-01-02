#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$invoke = {
    param($Parameters)
    Invoke-CommandLineAfterCheck @Parameters
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Output = 'o' } } -ScriptBlock { & $module $invoke @{ Command = 'zz-tool' } }

# Assert
Assert-Equal -Expected $null -Actual $run.Requests[0].StdIn -Message 'A call given no StdIn asks for none'
Assert-Equal -Expected $null -Actual $run.Requests[0].WorkingDirectory -Message 'and for no folder'
Assert-Equal -Expected @('o') -Actual $run.Output[0].Output -Message 'and returns the answer''s result'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock { & $module $invoke @{ Command = 'zz-tool'; StdIn = '' } }

# Assert
Assert-Equal -Expected '' -Actual $run.Requests[0].StdIn -Message 'An empty StdIn is passed on as given, not as absent'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$call = @{ Command = 'zz-tool'; WorkingDirectory = (Join-Path $PSScriptRoot 'no-such-folder') }

# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock { & $module $invoke $call }

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'A folder that is not there means it did not start'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and nothing is asked to run'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $invoke @{ Command = 'zz-tool'; Environment = @{ 'A=B' = '1' } } } `
    -MessageLike '*''A=B'' is not a valid variable name*' -Message 'An environment name that cannot be one is refused'

exit (Complete-TestRun)
