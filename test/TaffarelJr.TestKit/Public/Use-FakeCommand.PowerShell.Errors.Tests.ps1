#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')

function global:Get-ZzGlobal {
    [CmdletBinding()]
    [OutputType([string])]
    param([string]$Name)

    "real:${Name}"
}

$fixture = New-FakeModuleFixture
$module = $fixture.Main
try {
    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzNothing -Body { } -ScriptBlock { 1 } } `
        -MessageLike "*no PowerShell command named 'Get-ZzNothing'*" `
        -Message 'A command that does not exist is refused, naming it'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzPrivate -Body { } -ScriptBlock { 1 } } `
        -MessageLike "*no PowerShell command named 'Get-ZzPrivate'*-Module*" `
        -Message 'A command that only a module sees is refused without -Module, naming the fix'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzNothing -Module $module -Body { } -ScriptBlock { 1 } } `
        -MessageLike "*named 'Get-ZzNothing' in module 'ZzMain'*" `
        -Message 'A command the module does not see is refused, naming the module'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzGlobal -Module ZzNotLoaded -Body { } -ScriptBlock { 1 } } `
        -MessageLike "*No module named 'ZzNotLoaded' is loaded*" `
        -Message 'A module that is not loaded is refused, naming it'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'ZzMain\Get-ZzViaMain' -Body { } -ScriptBlock { 1 } } `
        -MessageLike '*without its module*' -Message 'A name with a module in it is refused'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'Get-Zz*' -Body { } -ScriptBlock { 1 } } `
        -MessageLike '*wildcard*' -Message 'A name with a wildcard is refused'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    Set-Alias -Name Get-ZzAlias -Value Get-ZzGlobal -Scope Global

    # Act / Assert
    try {
        Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzAlias -Body { } -ScriptBlock { 1 } } `
            -MessageLike "*alias*'Get-ZzGlobal'*" -Message 'An alias is refused, naming the command it points to'
    }
    finally {
        Remove-Alias -Name Get-ZzAlias -Scope Global -Force
    }

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name pwsh -Body { } -ScriptBlock { 1 } } `
        -MessageLike '*not a PowerShell command*-Answer*' `
        -Message 'A program is refused as a PowerShell command, naming -Answer'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $thrown = $null
    $outer = Use-FakeCommand -Name Get-ZzGlobal -Body { 'outer' } -ScriptBlock {
        try {
            Use-FakeCommand -Name Get-ZzGlobal -Body { 'inner' } -ScriptBlock { 1 }
        }
        catch {
            $script:thrown = $_
        }

        Get-ZzGlobal -Name x
    }

    # Assert
    Assert-That -Condition ($null -ne $thrown -and $thrown.Exception.Message -like '*already faked*') `
        -Message 'The same command faked twice at once is refused'
    Assert-Equal -Expected @('outer') -Actual $outer.Output -Message 'and the outer fake carries on'
    Assert-Equal -Expected 0 -Actual @(Get-FakeLeftover).Count -Message 'and nothing is left behind'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzGlobal -ScriptBlock { 1 } } `
        -MessageLike "*'Get-ZzGlobal' is a PowerShell command*-Body*-Answer*" `
        -Message 'A PowerShell command faked with neither -Body nor -Answer is refused, naming both'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzGlobal -Answer @{} -Body { } -ScriptBlock { 1 } } `
        -MessageLike '*Parameter set cannot be resolved*' -Message '-Answer with -Body is refused'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name Get-ZzGlobal -Answer @{} -Module $module -ScriptBlock { 1 } } `
        -MessageLike '*Parameter set cannot be resolved*' -Message '-Answer with -Module is refused'
}
finally {
    Remove-FakeModuleFixture -Fixture $fixture
    Remove-Item -LiteralPath function:global:Get-ZzGlobal -Force
}

exit (Complete-TestRun)
