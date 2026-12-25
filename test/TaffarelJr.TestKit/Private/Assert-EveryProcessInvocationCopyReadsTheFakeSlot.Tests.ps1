#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.TestKit
$check = { Assert-EveryProcessInvocationCopyReadsTheFakeSlot }
$standIns = [List[object]]::new()

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $result = & $module $check

    # Assert
    Assert-Equal -Expected $null -Actual $result `
        -Message 'With no copy of ProcessInvocation loaded there is nothing to refuse'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $standIns.Add((New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot))

    # Act
    $result = & $module $check

    # Assert
    Assert-Equal -Expected $null -Actual $result -Message 'A copy whose manifest names the slot is accepted'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $standIns.Add((New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate))

    # Act
    $result = & $module $check

    # Assert
    Assert-Equal -Expected $null -Actual $result `
        -Message 'Two copies that both name the slot are accepted, one imported by another module'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $old = New-StandInProcessInvocation -Version 0.1.0 -Isolate
    $standIns.Add($old)
    $path = [WildcardPattern]::Escape($old.Module.Path)

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $check } `
        -MessageLike @(
            '*TaffarelJr.ProcessInvocation 0.1.0 at ''*'
            "*$path*"
            '*would run the real program*'
            '*0.2.0 or later*'
        ) `
        -Message 'A copy that does not name the slot is refused, even among copies that do, naming its version and file'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    foreach ($standIn in $standIns) {
        Remove-StandInProcessInvocation -Fixture $standIn
    }

    $standIns.Clear()
    $otherCase = 'TaffarelJr.ProcessInvocation.CommandLineFake.V1'
    $standIns.Add((New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -SlotName $otherCase))

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $check } -MessageLike '*0.2.0*does not read the slot of the fake*' `
        -Message 'A slot name that differs only in case is another slot, and is refused'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    foreach ($standIn in $standIns) {
        Remove-StandInProcessInvocation -Fixture $standIn
    }

    $standIns.Clear()
    $earlierSlot = 'TaffarelJr.ProcessInvocation.CommandLineInterceptors.v1'
    $standIns.Add((New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -SlotName $earlierSlot))

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $check } -MessageLike '*does not read the slot of the fake*' `
        -Message 'A copy that names the slot of an earlier design is refused'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    foreach ($standIn in $standIns) {
        Remove-StandInProcessInvocation -Fixture $standIn
    }

    $standIns.Clear()
    $standIns.Add((New-StandInProcessInvocation -Version 0.1.0 -OmitPrivateData))

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $check } -MessageLike '*0.1.0*does not read the slot of the fake*' `
        -Message 'A copy whose manifest has no PrivateData is refused, not an error of another kind'
}
finally {
    foreach ($standIn in $standIns) {
        Remove-StandInProcessInvocation -Fixture $standIn
    }
}

exit (Complete-TestRun)
