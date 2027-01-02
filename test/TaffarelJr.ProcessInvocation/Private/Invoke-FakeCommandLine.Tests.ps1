#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$invoke = {
    param($Fake, $Request)
    Invoke-FakeCommandLine -Fake $Fake -Request $Request
}
$request = & $module { New-CommandLineRequest -Command 'zz-tool' -Arguments 'one' }

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$asked = [System.Collections.Generic.List[object]]::new()
$fake = [PSCustomObject]@{}
$fake | Add-Member -MemberType ScriptMethod -Name Respond -Value {
    param($Request)
    $asked.Add($Request)
    @{ Output = 'o'; ExitCode = 2 }
}.GetNewClosure()

# Act
$result = & $module $invoke $fake $request

# Assert
Assert-Equal -Expected 1 -Actual $asked.Count -Message 'The fake is asked once'
Assert-Equal -Expected $request -Actual $asked[0] -Message 'and is given the whole request'
Assert-Equal -Expected 2 -Actual $result.ExitCode -Message 'and its answer is the result''s exit code'
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'and output'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = [PSCustomObject]@{}
$fake | Add-Member -MemberType ScriptMethod -Name Respond -Value { throw 'zz-own-words' }

# Act / Assert
Assert-Throws -ScriptBlock { & $module $invoke $fake $request } -MessageLike '*zz-own-words*' `
    -Message 'What the fake throws reaches the caller'

exit (Complete-TestRun)
