#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$slot = Get-InterceptorSlotName
$fixture = New-InterceptorRegistry
$registry = $fixture.Registry
$script:ran = $false
$script:late = $null
$early = $null
$other = $null

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    [AppDomain]::CurrentDomain.SetData($slot, $null)

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $script:ran = $true } } `
            -MessageLike '*TaffarelJr.ProcessInvocation*0.2.0*' `
            -Message 'Without a list of fakes the command is refused, and says which version is needed'
    }
    finally {
        [AppDomain]::CurrentDomain.SetData($slot, $registry)
    }

    Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run, so the real program cannot'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    [AppDomain]::CurrentDomain.SetData($slot, @{})

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { } } `
            -MessageLike '*0.2.0*' -Message 'A slot that holds something else is refused the same way'
    }
    finally {
        [AppDomain]::CurrentDomain.SetData($slot, $registry)
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act / Assert
    try {
        $path = [WildcardPattern]::Escape($early.Module.Path)
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $script:ran = $true } } `
            -MessageLike @(
                '*TaffarelJr.ProcessInvocation 0.1.0 at ''*'
                "*$path*"
                '*does not read the list of fakes*'
                '*0.2.0*'
            ) `
            -Message 'A loaded copy that does not read the list is refused, naming its version and where it is'
        Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run'
        Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and nothing is put in the list'
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate

    # Act
    try {
        $run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { 'ran' }
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected @('ran') -Actual $run.Output -Message 'A loaded copy that reads the list is not refused'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $early = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot -Isolate
    $other = New-StandInProcessInvocation -Version 0.1.0 -Isolate

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $script:ran = $true } } `
            -MessageLike '*TaffarelJr.ProcessInvocation 0.1.0 at*' `
            -Message 'One copy that does not read the list is enough to refuse, whatever else is loaded'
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
        $run = Use-FakeCommand -Name 'Get-Date' -Body { 'faked' } -ScriptBlock { Get-Date }
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $early
    }

    # Assert
    Assert-Equal -Expected @('faked') -Actual $run.Output `
        -Message 'A PowerShell command is faked all the same while a copy that cannot fake a program is loaded'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown) `
        -Message 'A copy the block loaded that does not read the list is refused afterwards'
    Assert-That -Condition ("$($thrown.Exception.Message)" -like '*TaffarelJr.ProcessInvocation 0.1.0 at*') `
        -Message 'naming its version'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
            throw 'boom'
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $thrown.Exception.Message `
        -Message 'When the block threw, that error is what the caller gets, not the one about the copy'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        $null = Use-FakeCommand -Name 'zz-tool' -CaptureError -ScriptBlock {
            $script:late = New-StandInProcessInvocation -Version 0.1.0 -Isolate
            throw 'boom'
        }
    }
    catch {
        $thrown = $_
    }
    finally {
        Remove-StandInProcessInvocation -Fixture $script:late
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown) `
        -Message 'With -CaptureError a copy the block loaded is refused too, not hidden behind the captured error'
    Assert-That -Condition ("$($thrown.Exception.Message)" -like '*TaffarelJr.ProcessInvocation 0.1.0 at*') `
        -Message 'naming its version'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    $misspelled = @{ Outpt = 'x' }
    Assert-Throws -ScriptBlock {
        Use-FakeCommand -Name 'zz-tool' -Answer $misspelled -ScriptBlock { $script:ran = $true }
    } -MessageLike @("*'Outpt'*", '*ErrorOutput, ExitCode, Output, Started, TimedOut*') `
        -Message 'An answer with a key that is not one of the five is refused, naming the key and the five'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and nothing is put in the list'
    Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run'

    #───────────────────────────────────────────────────────────────────────────
    $refusals = @(
        @{ Case = 'a bad flag'; Answer = @{ TimedOut = 'yes' }; Pattern = '*TimedOut must be*' }
        @{ Case = 'an ExitCode that is text'; Answer = @{ ExitCode = '1' }; Pattern = '*ExitCode must be an integer*' }
        @{ Case = 'a Started that is a number'; Answer = @{ Started = 0 }; Pattern = '*Started must be*' }
    )
    foreach ($refusal in $refusals) {
        # Act / Assert
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -Answer $refusal.Answer -ScriptBlock { } } `
            -MessageLike $refusal.Pattern -Message "$($refusal.Case) is refused"
    }

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name ' ' -ScriptBlock { } } `
        -MessageLike '*cannot be blank*' -Message 'A blank program name is refused'
}
finally {
    Remove-InterceptorRegistry -Fixture $fixture
}

exit (Complete-TestRun)
