#Requires -Version 7.6

using namespace System.Collections.Concurrent

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.TestKit
$add = { param($program, $answers) Add-FakeProgram -Name $program -Answer $answers }
$slot = Get-InterceptorSlotName
$fixture = New-InterceptorRegistry
$registry = $fixture.Registry

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $fake = & $module $add 'zz-tool' @(@{ Output = 'a' })
    $answer = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    & $fake.Remove

    # Assert
    Assert-Equal -Expected 'a' -Actual $answer['Output'] -Message 'A program added is answered from the list'
    Assert-That -Condition ($fake.Calls -is [ConcurrentQueue[object]]) -Message 'and its calls are in a queue'
    Assert-Equal -Expected 1 -Actual $fake.Calls.Count -Message 'with the call that was answered'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and Remove takes it out of the list again'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $older = & $module $add 'zz-tool' @(@{ Output = 'older' })
    $newer = & $module $add 'zz-tool' @(@{ Output = 'newer' })

    # Act
    $both = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    & $older.Remove
    $afterOlder = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    $countAfterOlder = $registry.Count
    & $newer.Remove

    # Assert
    Assert-Equal -Expected 'newer' -Actual $both['Output'] -Message 'The newest fake of a program answers'
    Assert-Equal -Expected 'newer' -Actual $afterOlder['Output'] `
        -Message 'Taking the older fake out first leaves the newer one answering'
    Assert-Equal -Expected 1 -Actual $countAfterOlder -Message 'and only the older one is gone'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'The newer one is then removed too'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $older = & $module $add 'zz-tool' @(@{ Output = 'older' })
    $newer = & $module $add 'zz-tool' @(@{ Output = 'newer' })

    # Act
    & $newer.Remove
    $afterNewer = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    & $older.Remove

    # Assert
    Assert-Equal -Expected 'older' -Actual $afterNewer['Output'] `
        -Message 'Taking the newer fake out first lets the older one answer again'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and the list is empty at the end'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $first = & $module $add 'zz-tool' @()
    $second = & $module $add 'zz-tool' @()

    # Act
    & $first.Remove
    & $first.Remove

    # Assert
    Assert-Equal -Expected 1 -Actual $registry.Count `
        -Message 'Removing a fake twice does not take out another fake of the program'
    & $second.Remove

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    [AppDomain]::CurrentDomain.SetData($slot, $null)

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { & $module $add 'zz-tool' @() } -MessageLike '*0.2.0 or later*' `
            -Message 'Without a list of fakes the program is refused, and the version that has one is named'
    }
    finally {
        [AppDomain]::CurrentDomain.SetData($slot, $registry)
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $old = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { & $module $add 'zz-tool' @() } `
            -MessageLike '*0.1.0*does not read the list of fakes*' `
            -Message 'With a loaded copy that does not read the list the program is refused'
        Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and nothing is put in the list'
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $old
    }
}
finally {
    Remove-InterceptorRegistry -Fixture $fixture
}

exit (Complete-TestRun)
