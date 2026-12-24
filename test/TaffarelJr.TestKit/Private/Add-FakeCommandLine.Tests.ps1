#Requires -Version 7.6

using namespace System.Collections.Concurrent
using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.TestKit
$add = { param($fake) Add-FakeCommandLine -Fake $fake }
$slot = Get-FakeSlotName
$standIns = [List[object]]::new()

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $add @(@{ Command = 'zz-tool' }) } `
        -MessageLike '*No TaffarelJr.ProcessInvocation is loaded*0.2.0 or later*' `
        -Message 'With no ProcessInvocation loaded nothing could ask the fake, so it is refused'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and nothing is put in the slot'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $standIns.Add((New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot))

    # Act
    $faked = & $module $add @(@{ Command = 'zz-tool'; Output = 'a' })
    $held = Get-FakeInSlot
    $answer = Get-FakeAnswer -Command 'zz-tool'
    & $faked.Remove
    $after = Get-FakeInSlot

    # Assert
    Assert-That -Condition ($null -ne $held) -Message 'A fake that is added is in the slot'
    Assert-Equal -Expected 'a' -Actual $answer['Output'] -Message 'and answers from the entries given'
    Assert-That -Condition ($faked.Calls -is [ConcurrentQueue[object]]) -Message 'Its calls are in a queue'
    Assert-Equal -Expected 1 -Actual $faked.Calls.Count -Message 'with the call that was answered'
    Assert-Equal -Expected $null -Actual $after -Message 'and Remove empties the slot again'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $entries = @(
        @{ Command = 'zz-tool' }
        @{ Command = 'zz-other'; Output = 'x'; ErrorOutput = 'e'; ExitCode = 2; Started = $true; TimedOut = $false }
    )

    # Act
    $faked = & $module $add $entries
    $answer = Get-FakeAnswer -Command 'zz-other'
    & $faked.Remove

    # Assert
    Assert-Equal -Expected @{ Output = 'x'; ErrorOutput = 'e'; ExitCode = 2; Started = $true; TimedOut = $false } `
        -Actual $answer -Message 'Entries with every key it allows are accepted'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $faked = & $module $add @()
    $answer = Get-FakeAnswer -Command 'zz-tool'
    & $faked.Remove

    # Assert
    Assert-Equal -Expected $false -Actual $answer['Started'] -Message 'No entries are accepted, and then no call starts'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $first = & $module $add @(@{ Command = 'zz-tool'; Output = 'first' })

    # Act
    try {
        Assert-Throws -ScriptBlock { & $module $add @(@{ Command = 'zz-tool'; Output = 'second' }) } `
            -MessageLike '*already in effect*cannot be nested*' `
            -Message 'A second fake while one is in effect is refused'
        $answer = Get-FakeAnswer -Command 'zz-tool'
    }
    finally {
        & $first.Remove
    }

    # Assert
    Assert-Equal -Expected 'first' -Actual $answer['Output'] -Message 'and the first fake goes on answering'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'until its Remove empties the slot'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $first = & $module $add @(@{ Command = 'zz-tool'; Output = 'first' })
    & $first.Remove
    $second = & $module $add @(@{ Command = 'zz-tool'; Output = 'second' })

    # Act
    & $first.Remove
    $answer = Get-FakeAnswer -Command 'zz-tool'
    & $second.Remove

    # Assert
    Assert-Equal -Expected 'second' -Actual $answer['Output'] `
        -Message 'Removing a fake a second time does not take out the fake that took the slot since'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $rows = @(
        @{
            Case  = 'a blank Command'
            Entry = @{ Command = '  ' }
            Like  = '*needs a Command*'
        }
        @{
            Case  = 'a Command that is not text'
            Entry = @{ Command = 7 }
            Like  = '*needs a Command*'
        }
        @{
            Case  = 'a key it does not know'
            Entry = @{ Command = 'zz-tool'; Outputs = 'x' }
            Like  = "*'Outputs'*not one of*"
        }
        @{
            Case  = 'a Started that is text'
            Entry = @{ Command = 'zz-tool'; Started = 'yes' }
            Like  = '*Started must be*'
        }
        @{
            Case  = 'a TimedOut that is a number'
            Entry = @{ Command = 'zz-tool'; TimedOut = 1 }
            Like  = '*TimedOut must be*'
        }
        @{
            Case  = 'an ExitCode that is text'
            Entry = @{ Command = 'zz-tool'; ExitCode = '3' }
            Like  = '*ExitCode must be an integer*'
        }
        @{
            Case  = 'no Command'
            Entry = @{ Output = 'x' }
            Like  = '*needs a Command*'
        }
    )

    # Act / Assert
    foreach ($row in $rows) {
        Assert-Throws -ScriptBlock { & $module $add @(@{ Command = 'zz-first' }, $row.Entry) } `
            -MessageLike $row.Like -Message "A fake with $($row.Case) is refused, after a good one too"
        Assert-Equal -Expected $null -Actual (Get-FakeInSlot) `
            -Message "and the slot stays empty after $($row.Case)"
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $old = New-StandInProcessInvocation -Version 0.1.0 -Isolate
    $standIns.Add($old)

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $add @(@{ Command = 'zz-tool' }) } `
        -MessageLike '*0.1.0*does not read the slot of the fake*' `
        -Message 'With a loaded copy that does not read the slot the fake is refused'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and nothing is put in the slot'
}
finally {
    foreach ($standIn in $standIns) {
        Remove-StandInProcessInvocation -Fixture $standIn
    }

    [AppDomain]::CurrentDomain.SetData($slot, $null)
}

exit (Complete-TestRun)
