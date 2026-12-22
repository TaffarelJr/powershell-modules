#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$fixture = New-InterceptorRegistry
$registry = $fixture.Registry

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -Answer @{ ExitCode = 2; Output = 'o' } -ScriptBlock {
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool' -Argument 'pr', 'list'
    }

    # Assert
    Assert-Equal -Expected @{ ExitCode = 2; Output = 'o' } -Actual $run.Output[0] `
        -Message 'A call to the faked program is answered with the answer given'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and recorded'
    Assert-Equal -Expected @('pr', 'list') -Actual $run.Calls[0].Arguments -Message 'with the arguments it sent'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'one' }, @{ Output = 'two' } -ScriptBlock {
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected @('one', 'two', 'two') -Actual @($run.Output | ForEach-Object { $_['Output'] }) `
        -Message 'Several answers are given in the order given, and the last one repeats'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { Get-InterceptorAnswer -Registry $registry -Command 'zz-tool' }

    # Assert
    Assert-Equal -Expected @{} -Actual $run.Output[0] -Message 'Without an answer a call is answered, and succeeds'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -Answer ([ordered]@{ Output = 'x' }) -ScriptBlock {
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] -Message 'An ordered dictionary is an answer too'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $answer = @{ Output = 'x' }

    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -Answer $answer -ScriptBlock {
        $answer['Output'] = 'y'
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] `
        -Message 'The answer is copied, so changing it afterwards changes nothing'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { }
    $after = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'

    # Assert
    Assert-Equal -Expected $null -Actual $after -Message 'The fake is gone when the block ends'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and nothing is left in the list'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        Use-FakeCommand -Name 'zz-tool' -ScriptBlock { throw 'boom' }
    }
    catch {
        $thrown = $_
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $thrown.Exception.Message `
        -Message 'What the block throws ends the command with that error'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -CaptureError -ScriptBlock {
        $null = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool' -Argument 'before'
        throw 'boom'
    }

    # Assert
    Assert-Equal -Expected 'boom' -Actual $run.Error.Exception.Message `
        -Message 'With -CaptureError the error is returned'
    Assert-Equal -Expected @('before') -Actual $run.Calls[0].Arguments -Message 'with the calls made before it'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and the fake is gone'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -CaptureError -ScriptBlock { Write-Error 'bad' }

    # Assert
    Assert-Equal -Expected 'bad' -Actual $run.Error.Exception.Message `
        -Message 'A non-terminating error in the block counts as a throw'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock {
        $null = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool' -Argument 'first'
        $null = Get-InterceptorAnswer -Registry $registry -Command 'zz-tool' -Argument 'second'
    }

    # Assert
    Assert-Equal -Expected @('first', 'second') -Actual @($run.Calls | ForEach-Object { $_.Arguments[0] }) `
        -Message 'The calls are returned in the order they arrived'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { 'a'; 'b' }

    # Assert
    Assert-Equal -Expected @('a', 'b') -Actual $run.Output `
        -Message 'What the block writes is returned, one item at a time'
    Assert-Equal -Expected @() -Actual $run.Calls -Message 'and no calls is an empty array'
    Assert-Equal -Expected $null -Actual $run.Error -Message 'and no error is $null'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $ErrorActionPreference }

    # Assert
    Assert-Equal -Expected 'Stop' -Actual "$($run.Output[0])" `
        -Message 'The block runs with $ErrorActionPreference set to Stop'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $ErrorActionPreference = 'Continue'

    # Act
    $null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { }
    $preference = $ErrorActionPreference
    $ErrorActionPreference = 'Stop'

    # Assert
    Assert-Equal -Expected 'Continue' -Actual "$preference" -Message 'The caller''s $ErrorActionPreference is put back'

    #───────────────────────────────────────────────────────────────────────────
    $program = Join-Path ([System.IO.Path]::GetTempPath()) 'bin' 'zz-tool.exe'
    $cases = @(
        @{ Case = 'the same name'; Fake = 'zz-tool'; Called = 'zz-tool'; Answered = $true }
        @{ Case = 'a name in other case'; Fake = 'zz-tool'; Called = 'ZZ-Tool'; Answered = $true }
        @{ Case = 'a fake named with .exe'; Fake = 'zz-tool.exe'; Called = 'zz-tool'; Answered = $true }
        @{ Case = 'a call named with .exe'; Fake = 'zz-tool'; Called = 'zz-tool.EXE'; Answered = $true }
        @{ Case = 'a call named with .cmd'; Fake = 'zz-tool'; Called = 'zz-tool.cmd'; Answered = $true }
        @{ Case = 'a call named with .bat'; Fake = 'zz-tool'; Called = 'zz-tool.bat'; Answered = $true }
        @{ Case = 'a call named with .com'; Fake = 'zz-tool'; Called = 'zz-tool.com'; Answered = $true }
        @{ Case = 'a fake named by its full path'; Fake = $program; Called = 'zz-tool'; Answered = $true }
        @{ Case = 'a call named by its full path'; Fake = 'zz-tool'; Called = $program; Answered = $true }
        @{ Case = 'a dotted version, the same'; Fake = 'zz-py3.12'; Called = 'zz-py3.12'; Answered = $true }
        @{ Case = 'a dotted version, another'; Fake = 'zz-py3.12'; Called = 'zz-py3.11'; Answered = $false }
        @{ Case = 'a dotted version, no minor'; Fake = 'zz-py3.12'; Called = 'zz-py3'; Answered = $false }
        @{ Case = 'a script extension'; Fake = 'zz-tool'; Called = 'zz-tool.ps1'; Answered = $false }
        @{ Case = 'a longer name'; Fake = 'zz-tool'; Called = 'zz-tool2'; Answered = $false }
        @{ Case = 'a name that starts with a dot, the same'; Fake = '.zz-tool'; Called = '.zz-tool'; Answered = $true }
        @{ Case = 'a name that starts with a dot, another'; Fake = '.zz-tool'; Called = 'zz-tool'; Answered = $false }
    )
    foreach ($row in $cases) {
        # Act
        $run = Use-FakeCommand -Name $row.Fake -ScriptBlock {
            $null -ne (Get-InterceptorAnswer -Registry $registry -Command $row.Called)
        }

        # Assert
        Assert-Equal -Expected $row.Answered -Actual $run.Output[0] -Message "Matching: $($row.Case)"
    }

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-one' -ScriptBlock {
        $inner = Use-FakeCommand -Name 'zz-two' -ScriptBlock {
            $one = Get-InterceptorAnswer -Registry $registry -Command 'zz-one'
            $two = Get-InterceptorAnswer -Registry $registry -Command 'zz-two'
            $null -ne $one -and $null -ne $two
        }
        $inner.Output[0]
    }

    # Assert
    Assert-Equal -Expected $true -Actual $run.Output[0] `
        -Message 'Two programs can be faked at once, one call inside the other'
    Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and both are gone afterwards'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'outer' } -ScriptBlock {
        $inner = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'inner' } -ScriptBlock {
            Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
        }
        $inner.Output[0]
        Get-InterceptorAnswer -Registry $registry -Command 'zz-tool'
    }

    # Assert
    Assert-Equal -Expected @('inner', 'outer') -Actual @($run.Output | ForEach-Object { $_['Output'] }) `
        -Message 'The newest fake of a program answers, and the one before it answers again when it ends'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakeCommand -Name 'Get-Date' -Answer @{ Output = 'x' } -ScriptBlock {
        Get-InterceptorAnswer -Registry $registry -Command 'Get-Date'
    }

    # Assert
    Assert-Equal -Expected 'x' -Actual $run.Output[0]['Output'] `
        -Message 'With -Answer a name that is also a PowerShell command is faked as a program'
}
finally {
    Remove-InterceptorRegistry -Fixture $fixture
}

exit (Complete-TestRun)
