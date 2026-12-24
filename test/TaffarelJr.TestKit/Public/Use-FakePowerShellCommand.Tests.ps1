#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')

function global:Get-ZzGlobal {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [ValidateSet('a', 'b')]
        [string]$Kind = 'a'
    )

    "real:${Name}:${Kind}"
}

function global:Get-ZzPipe {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(ValueFromPipeline)][string]$Name)

    process { "real:${Name}" }
}

$fixture = New-FakeModuleFixture
try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'fake' } -ScriptBlock { Get-ZzGlobal -Name x -Kind b }

    # Assert
    Assert-Equal -Expected @('fake') -Actual $run.Output `
        -Message 'A global fake answers the call with what the body wrote'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and records one call'
    Assert-Equal -Expected @('Kind', 'Name') -Actual @($run.Calls[0].Keys | Sort-Object) `
        -Message 'recording the parameters the caller bound'
    Assert-Equal -Expected 'x' -Actual $run.Calls[0]['Name'] -Message 'with their values'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $null = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'fake' } -ScriptBlock { Get-ZzGlobal -Name x }
    $after = Get-ZzGlobal -Name y

    # Assert
    Assert-Equal -Expected 'real:y:a' -Actual $after -Message 'The real function runs again when the block ends'
    Assert-Equal -Expected 'Function' -Actual (Get-Command Get-ZzGlobal).CommandType.ToString() `
        -Message 'and is what the name resolves to'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and no generated function or alias is left'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { } -ScriptBlock { (Get-Command Get-ZzGlobal).Definition }
    $kept = [AppDomain]::CurrentDomain.GetData('TaffarelJr.TestKit.' + $run.Output[0])

    # Assert
    Assert-That -Condition ($null -eq $kept) `
        -Message 'The state the fake kept in the process is cleared when the block ends'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal `
        -Body { param($Name, $Kind) "body:${Name}:${Kind}" } `
        -ScriptBlock { Get-ZzGlobal -Name x -Kind b }

    # Assert
    Assert-Equal -Expected @('body:x:b') -Actual $run.Output -Message 'The body is given the bound parameters'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { } -ScriptBlock { Get-ZzGlobal -Name x }

    # Assert
    Assert-Equal -Expected 0 -Actual $run.Output.Count -Message 'Without a body the fake writes nothing'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and still records the call'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -ScriptBlock { Get-ZzGlobal -Name x }

    # Assert
    Assert-Equal -Expected 0 -Actual $run.Output.Count -Message 'A name alone fakes the command with no body'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'and still records the call'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'fake' } -ScriptBlock {
        1..3 | ForEach-Object { Get-ZzGlobal -Name "n$_" }
    }

    # Assert
    Assert-Equal -Expected @('n1', 'n2', 'n3') -Actual @($run.Calls | ForEach-Object { $_['Name'] }) `
        -Message 'Each call is recorded, in order'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzPipe -Body { 'fake' } -ScriptBlock { 'a', 'b' | Get-ZzPipe }

    # Assert
    Assert-Equal -Expected @('a', 'b') -Actual @($run.Calls | ForEach-Object { $_['Name'] }) `
        -Message 'A command that takes pipeline input is called for each record'
    Assert-Equal -Expected @('fake', 'fake') -Actual $run.Output -Message 'and answers each'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-Date -Body { [datetime]'2026-01-02' } -ScriptBlock { Get-Date }
    $kind = (Get-Command Get-Date).CommandType.ToString()

    # Assert
    Assert-Equal -Expected ([datetime]'2026-01-02') -Actual $run.Output[0] -Message 'A cmdlet can be faked'
    Assert-Equal -Expected 'Cmdlet' -Actual $kind -Message 'and the cmdlet is what the name resolves to afterwards'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $script:seen = $null

    # Act
    $null = Use-FakePowerShellCommand -Name Get-ZzGlobal `
        -Body { $script:seen = 'the test''s own variable' } `
        -ScriptBlock { Get-ZzGlobal -Name x }

    # Assert
    Assert-Equal -Expected 'the test''s own variable' -Actual $script:seen `
        -Message 'A body runs in the test''s scope, so it can record into the test''s own variables'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'fake' } -ScriptBlock { Get-ZzGlobal -Nme x }
    }
    catch {
        $thrown = $_
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown -and $thrown.Exception.Message -like '*Nme*') `
        -Message 'A misspelled parameter fails as it does on the real command'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and the fake is removed'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'fake' } -ScriptBlock { Get-ZzGlobal -Name x -Kind c }
    }
    catch {
        $thrown = $_
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown -and $thrown.Exception.Message -like "*'Kind'*") `
        -Message 'A value outside a ValidateSet fails as it does on the real command'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    try {
        Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { throw 'body broke' } -ScriptBlock { Get-ZzGlobal -Name x }
    }
    catch {
        $thrown = $_
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown -and $thrown.Exception.Message -like '*body broke*') `
        -Message 'What the body throws ends the command with that error'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and the fake is removed'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { Write-Error 'body failed' } -CaptureError -ScriptBlock {
        Get-ZzGlobal -Name x
    }

    # Assert
    Assert-That -Condition ($null -ne $run.Error -and $run.Error.Exception.Message -like '*body failed*') `
        -Message 'Write-Error in the body fails the call, and -CaptureError returns it'
    Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'with the call that failed'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $before = & $fixture.Main { Get-Command Get-ZzThing }

    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzThing -Module $fixture.Main `
        -Body { param($Name) "fake:${Name}" } `
        -ScriptBlock { Get-ZzViaMain -Name x }
    $after = & $fixture.Main { Get-Command Get-ZzThing }

    # Assert
    Assert-Equal -Expected @('fake:x') -Actual $run.Output `
        -Message 'A command a module imported from another is faked in that module'
    Assert-That -Condition ([object]::ReferenceEquals($before, $after)) `
        -Message 'and the imported function itself is never touched'
    Assert-Equal -Expected 'real:x:a:helper' -Actual (Get-ZzViaMain -Name x) `
        -Message 'so the real one runs again afterwards'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover -Module $fixture.Main).Count `
        -Message 'with no generated function or alias left in the module'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $outside = $null
    $run = Use-FakePowerShellCommand -Name Get-ZzThing -Module $fixture.Main -Body { 'fake' } -ScriptBlock {
        $script:outside = Get-ZzThing -Name q
        Get-ZzViaMain -Name x
    }

    # Assert
    Assert-Equal -Expected 'real:q:a:helper' -Actual $outside `
        -Message 'A module-scope fake is not seen by a caller outside the module'
    Assert-Equal -Expected @('fake') -Actual $run.Output -Message 'while the module is'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzPrivate -Module $fixture.Main -Body { 'private-fake' } -ScriptBlock {
        Get-ZzPrivateViaMain
    }

    # Assert
    Assert-Equal -Expected @('private-fake') -Actual $run.Output `
        -Message 'A private function of the module can be faked'
    Assert-Equal -Expected @('private-real') -Actual @(Get-ZzPrivateViaMain) `
        -Message 'and is the real one again afterwards'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzThing -Module ZzMain -Body { 'fake' } `
        -ScriptBlock { Get-ZzViaMain -Name x }

    # Assert
    Assert-Equal -Expected @('fake') -Actual $run.Output -Message 'The module can be given by name'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzThing -Body { 'global-fake' } -ScriptBlock { Get-ZzViaMain -Name x }

    # Assert
    Assert-Equal -Expected @('global-fake') -Actual $run.Output `
        -Message 'A global fake is found before the function a module imported'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and is removed afterwards'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $run = Use-FakePowerShellCommand -Name Get-ZzThing -Module $fixture.Main `
        -ScriptBlock { 'a', 'b' | Get-ZzEachViaMain }

    # Assert
    Assert-Equal -Expected @('a', 'b') -Actual @($run.Calls | ForEach-Object { $_['Name'] }) `
        -Message 'A call through a module''s pipeline function is recorded for each record'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $outer = Use-FakePowerShellCommand -Name Get-ZzGlobal -Body { 'outer' } -ScriptBlock {
        $inner = Use-FakePowerShellCommand -Name Get-ZzPipe -Body { 'inner' } `
            -ScriptBlock { Get-ZzGlobal -Name x; Get-ZzPipe }
        $inner.Output
    }

    # Assert
    Assert-Equal -Expected @('outer', 'inner') -Actual $outer.Output `
        -Message 'Two commands can be faked at once, one inside the other'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and both are removed'
}
finally {
    Remove-FakeModuleFixture -Fixture $fixture
    Remove-Item -LiteralPath function:global:Get-ZzGlobal, function:global:Get-ZzPipe -Force
}

exit (Complete-TestRun)
