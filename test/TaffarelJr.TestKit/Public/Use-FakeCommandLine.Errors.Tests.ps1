#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$slot = Get-FakeSlotName
$script:ran = $false
$script:late = $null
$early = $null
$other = $null

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $script:ran = $false

    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommandLine -ScriptBlock { $script:ran = $true } } `
        -MessageLike '*No TaffarelJr.ProcessInvocation is loaded*0.2.0*' `
        -Message 'With no ProcessInvocation loaded the command is refused, and says which version is needed'
    Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run, so the real program cannot'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and nothing is put in the slot'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $script:ran = $false
    $early = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act / Assert
    try {
        $path = [WildcardPattern]::Escape($early.Module.Path)
        Assert-Throws -ScriptBlock { Use-FakeCommandLine -ScriptBlock { $script:ran = $true } } `
            -MessageLike @(
                '*TaffarelJr.ProcessInvocation 0.1.0 at ''*'
                "*$path*"
                '*does not read the slot of the fake*'
                '*0.2.0*'
            ) `
            -Message 'A loaded copy that does not read the slot is refused, naming its version and where it is'
        Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run'
        Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and nothing is put in the slot'
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate

    # Act
    try {
        $run = Use-FakeCommandLine -ScriptBlock { 'ran' }
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected @('ran') -Actual $run.Output -Message 'A loaded copy that reads the slot is not refused'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate
    $other = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { Use-FakeCommandLine -ScriptBlock { $script:ran = $true } } `
            -MessageLike '*TaffarelJr.ProcessInvocation 0.1.0 at*' `
            -Message 'One copy that does not read the slot is enough to refuse, whatever else is loaded'
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $other
        Remove-StandInProcessInvocation -Fixture $early
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act
    try {
        $run = Use-FakePowerShellCommand -Name 'Get-Date' -Body { 'faked' } -ScriptBlock { Get-Date }
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected @('faked') -Actual $run.Output `
        -Message 'A PowerShell command is faked all the same while a copy that cannot fake a command line is loaded'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate

    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommandLine -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown) `
        -Message 'A copy the block loaded that does not read the slot is refused afterwards'
    Assert-That -Condition ("$($thrown.Exception.Message)" -like '*TaffarelJr.ProcessInvocation 0.1.0 at*') `
        -Message 'naming its version'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate

    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommandLine -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
            throw 'boom'
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $thrown.Exception.Message `
        -Message 'When the block threw, that error is what the caller gets, not the one about the copy'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate

    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommandLine -CaptureError -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
            throw 'boom'
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown) `
        -Message 'With -CaptureError a copy the block loaded is refused too, not hidden behind the captured error'
    Assert-That -Condition ("$($thrown.Exception.Message)" -like '*TaffarelJr.ProcessInvocation 0.1.0 at*') `
        -Message 'naming its version'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $script:ran = $false
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate
    $active = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool'; Output = 'active' })
    $null = $active.Claim($slot)

    # Act
    try {
        Assert-Throws -ScriptBlock {
            Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock { $script:ran = $true }
        } -MessageLike '*already in effect*cannot be nested*' `
            -Message 'A fake already in the slot refuses a block'
        $held = Get-FakeInSlot
    }
    finally {
        $active.Release()
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run'
    Assert-That -Condition ([object]::ReferenceEquals($held, $active)) `
        -Message 'and the refused command leaves the fake that holds the slot in place'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate
    $refusals = @(
        @{
            Case    = 'a bad flag'
            Fake    = @{ Command = 'zz-tool'; TimedOut = 'yes' }
            Pattern = '*TimedOut must be*'
        }
        @{
            Case    = 'a blank Command'
            Fake    = @{ Command = ' ' }
            Pattern = '*needs a Command*'
        }
        @{
            Case    = 'a key that is not one of the allowed ones'
            Fake    = @{ Command = 'zz-tool'; Outpt = 'x' }
            Pattern = @("*'Outpt'*", '*ErrorOutput, ExitCode, Output, Started, TimedOut*')
        }
        @{
            Case    = 'a Started that is a number'
            Fake    = @{ Command = 'zz-tool'; Started = 0 }
            Pattern = '*Started must be*'
        }
        @{
            Case    = 'an ExitCode that is text'
            Fake    = @{ Command = 'zz-tool'; ExitCode = '1' }
            Pattern = '*ExitCode must be an integer*'
        }
        @{
            Case    = 'no Command'
            Fake    = @{ Output = 'x' }
            Pattern = '*needs a Command*'
        }
    )

    # Act / Assert
    try {
        foreach ($refusal in $refusals) {
            $script:ran = $false
            Assert-Throws -ScriptBlock {
                Use-FakeCommandLine -Fake @($refusal.Fake) -ScriptBlock { $script:ran = $true }
            } -MessageLike $refusal.Pattern -Message "A fake with $($refusal.Case) is refused"
            Assert-Equal -Expected $false -Actual $script:ran -Message "and the block does not run for $($refusal.Case)"
            Assert-Equal -Expected $null -Actual (Get-FakeInSlot) `
                -Message "and the slot stays empty for $($refusal.Case)"
        }
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }
}
finally {
    [AppDomain]::CurrentDomain.SetData($slot, $null)
}

exit (Complete-TestRun)
