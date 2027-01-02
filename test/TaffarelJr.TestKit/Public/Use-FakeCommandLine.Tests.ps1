#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$here = [System.IO.Path]::GetTempPath()
$standIn = New-StandInProcessInvocation -Version 0.2.0 -DeclareSlot

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; ExitCode = 2; Output = 'o' }) -ScriptBlock {
        Get-FakeAnswer -Command 'zz-tool' -Argument 'pr', 'list'
    }

    # Assert
    Assert-Equal -Expected @{ ExitCode = 2; Output = 'o' } -Actual $run.Output[0] `
        -Message 'A call to a faked command is answered with the answer given'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and recorded'
    Assert-Equal -Expected @('pr', 'list') -Actual $run.Calls[0].Arguments -Message 'with the arguments it sent'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(
        @{ Command = 'zz-tool'; Output = 'one' }
        @{ Command = 'zz-tool'; Output = 'two' }
    ) -ScriptBlock {
        Get-FakeAnswer -Command 'zz-tool'
        Get-FakeAnswer -Command 'zz-tool'
        Get-FakeAnswer -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected @('one', 'two', 'two') -Actual @($run.Output | ForEach-Object { $_['Output'] }) `
        -Message 'Several fakes of a command answer in the order given, and the last one repeats'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(
        @{ Command = 'gh'; Output = 'from gh' }
        @{ Command = 'git'; Output = 'from git' }
    ) -ScriptBlock {
        Get-FakeAnswer -Command 'git'
        Get-FakeAnswer -Command 'gh'
    }

    # Assert
    Assert-Equal -Expected @('from git', 'from gh') -Actual @($run.Output | ForEach-Object { $_['Output'] }) `
        -Message 'Each command is answered by its own fake, whatever the order of the listing'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock { Get-FakeAnswer -Command 'zz-tool' }

    # Assert
    Assert-Equal -Expected @{} -Actual $run.Output[0] -Message 'A fake with only a Command is answered, and succeeds'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @([ordered]@{ Command = 'zz-tool'; Output = 'x' }) -ScriptBlock {
        Get-FakeAnswer -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] -Message 'An ordered dictionary is a fake too'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $entry = @{ Command = 'zz-tool'; Output = 'x' }

    # Act
    $run = Use-FakeCommandLine -Fake @($entry) -ScriptBlock {
        $entry['Output'] = 'y'
        Get-FakeAnswer -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] `
        -Message 'The fakes are copied, so changing one afterwards changes nothing'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock { Get-FakeAnswer -Command 'zz-other' }

    # Assert
    Assert-Equal -Expected $false -Actual $run.Output[0]['Started'] `
        -Message 'A call to a command no fake names is answered as not started'
    Assert-Equal -Expected "Use-FakeCommandLine has no fake for 'zz-other'." -Actual $run.Output[0]['ErrorOutput'] `
        -Message 'with a reason that names the command'
    Assert-Equal -Expected 'zz-other' -Actual $run.Calls[0].Command -Message 'and recorded all the same'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -ScriptBlock { Get-FakeAnswer -Command 'zz-tool' }

    # Assert
    Assert-Equal -Expected $false -Actual $run.Output[0]['Started'] `
        -Message 'With no fakes at all every call is not started'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and recorded'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'gh'; Output = 'hit' }) -ScriptBlock {
        Get-FakeAnswer -Command 'GH'
        Get-FakeAnswer -Command 'gh.exe'
    }

    # Assert
    Assert-Equal -Expected 'hit' -Actual $run.Output[0]['Output'] `
        -Message 'A command is matched without regard to case'
    Assert-Equal -Expected $false -Actual $run.Output[1]['Started'] `
        -Message 'but not when it has an extension the fake lacks'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'Get-Date'; Output = 'x' }) -ScriptBlock {
        Get-FakeAnswer -Command 'Get-Date'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] `
        -Message 'A Command that is also the name of a PowerShell command is only a name'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock { $null -ne (Get-FakeInSlot) }
    $after = Get-FakeInSlot

    # Assert
    Assert-Equal -Expected $true -Actual $run.Output[0] -Message 'The fake is in the slot while the block runs'
    Assert-Equal -Expected $null -Actual $after -Message 'and gone when it ends'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock { throw 'boom' }
    }
    catch {
        $thrown = $_
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $thrown.Exception.Message `
        -Message 'What the block throws ends the command with that error'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -CaptureError -ScriptBlock {
        $null = Get-FakeAnswer -Command 'zz-tool' -Argument 'before'
        throw 'boom'
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $run.Error.Exception.Message `
        -Message 'With -CaptureError the error is returned'
    Assert-Equal -Expected @('before') -Actual $run.Calls[0].Arguments -Message 'with the calls made before it'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -CaptureError -ScriptBlock { Write-Error 'bad' }

    # Assert
    Assert-Equal -Expected 'bad' -Actual $run.Error.Exception.Message `
        -Message 'A non-terminating error in the block counts as a throw'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock {
        $null = Get-FakeAnswer -Command 'zz-tool' -Argument 'first'
        $null = Get-FakeAnswer -Command 'zz-other' -Argument 'second'
    }

    # Assert
    Assert-Equal -Expected @('first', 'second') -Actual @($run.Calls | ForEach-Object { $_.Arguments[0] }) `
        -Message 'The calls, to any command, are returned in the order they arrived'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $variables = @{ ZZ_ONE = 'sentinel' }

    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock {
        $null = Get-FakeAnswer -Command 'zz-tool' -Argument 'x' -StdIn 'in' -WorkingDirectory $here `
            -Environment $variables -TimeoutSeconds 5
    }

    # Assert
    Assert-Equal -Expected 'zz-tool' -Actual $run.Calls[0].Command -Message 'A call is recorded with its command'
    Assert-Equal -Expected @('x') -Actual $run.Calls[0].Arguments -Message 'its arguments'
    Assert-Equal -Expected 'in' -Actual $run.Calls[0].StdIn -Message 'its stdin'
    Assert-Equal -Expected $here -Actual $run.Calls[0].WorkingDirectory -Message 'its working directory'
    Assert-Equal -Expected 'sentinel' -Actual $run.Calls[0].Environment['ZZ_ONE'] -Message 'its environment'
    Assert-Equal -Expected 5 -Actual $run.Calls[0].TimeoutSeconds -Message 'and its timeout'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -ScriptBlock { 'a'; 'b' }

    # Assert
    Assert-Equal -Expected @('a', 'b') -Actual $run.Output `
        -Message 'What the block writes is returned, one item at a time'
    Assert-Equal -Expected @() -Actual $run.Calls -Message 'and no calls is an empty array'
    Assert-Equal -Expected $null -Actual $run.Error -Message 'and no error is $null'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -ScriptBlock { $ErrorActionPreference }

    # Assert
    Assert-Equal -Expected 'Stop' -Actual "$($run.Output[0])" `
        -Message 'The block runs with $ErrorActionPreference set to Stop'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $ErrorActionPreference = 'Continue'

    # Act
    $null = Use-FakeCommandLine -ScriptBlock { }
    $preference = $ErrorActionPreference
    $ErrorActionPreference = 'Stop'

    # Assert
    Assert-Equal -Expected 'Continue' -Actual "$preference" -Message 'The caller''s $ErrorActionPreference is put back'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'outer' }) -ScriptBlock {
        $refused = $null
        try {
            Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'inner' }) -ScriptBlock { }
        }
        catch {
            $refused = $_.Exception.Message
        }

        $refused
        Get-FakeAnswer -Command 'zz-tool'
    }

    # Assert
    Assert-That -Condition ($run.Output[0] -like '*already in effect*cannot be nested*') `
        -Message 'A block inside another is refused'
    Assert-Equal -Expected 'outer' -Actual $run.Output[1]['Output'] -Message 'and the outer fake goes on answering'
    Assert-Equal -Expected $null -Actual (Get-FakeInSlot) -Message 'until its block ends and it is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $first = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'first' }) -ScriptBlock {
        Get-FakeAnswer -Command 'zz-tool'
    }
    $second = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'second' }) -ScriptBlock {
        Get-FakeAnswer -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected @('first', 'second') -Actual @($first.Output[0]['Output'], $second.Output[0]['Output']) `
        -Message 'One block after another each get a fake of their own'
}
finally {
    Remove-StandInProcessInvocation -Fixture $standIn
}

exit (Complete-TestRun)
