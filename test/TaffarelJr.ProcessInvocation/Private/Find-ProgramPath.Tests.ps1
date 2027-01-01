#Requires -Version 7.6

using namespace System.IO

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$find = {
    param($Command)
    Find-ProgramPath -Command $Command
}
$pwshPath = (Get-Command -Name pwsh -CommandType Application | Select-Object -First 1).Source

#───────────────────────────────────────────────────────────────────────────────
# Act
$path = & $module $find 'pwsh'

# Assert
Assert-Equal -Expected $pwshPath -Actual $path -Message 'A program''s name gives its full path'

#───────────────────────────────────────────────────────────────────────────────
# Act
$path = & $module $find $pwshPath

# Assert
Assert-Equal -Expected $pwshPath -Actual $path -Message 'A program''s path gives the same path'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$relative = Join-Path '.' ([Path]::GetFileName($pwshPath))

# Act
$path = Use-SplitLocation -Location ([Path]::GetDirectoryName($pwshPath)) -ProcessDirectory $PSScriptRoot `
    -ScriptBlock { & $module $find $relative }

# Assert
Assert-Equal -Expected $pwshPath -Actual $path `
    -Message 'A relative path is looked up from PowerShell''s location, not the process''s'

#───────────────────────────────────────────────────────────────────────────────
# Act
$path = & $module $find 'zz-no-such-program'

# Assert
Assert-Equal -Expected $null -Actual $path -Message 'A name that is no program''s gives nothing'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$folder = Join-Path ([Path]::GetTempPath()) "pi-test-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $folder
$script = Join-Path $folder 'zz-script.ps1'
Set-Content -LiteralPath $script -Value '1'
function global:Get-ZzThing { 1 }
Set-Alias -Name zz-alias -Value Get-ZzThing -Scope Global
try {
    $rows = @(
        @{ Case = 'a cmdlet'; Command = 'Get-Item' }
        @{ Case = 'a function'; Command = 'Get-ZzThing' }
        @{ Case = 'a script file'; Command = $script }
        @{ Case = 'an alias'; Command = 'zz-alias' }
    )
    foreach ($row in $rows) {
        # Act / Assert
        Assert-Equal -Expected $null -Actual (& $module $find $row.Command) `
            -Message "$($row.Case) is not a program, so its name gives nothing"
    }
}
finally {
    Remove-Item -LiteralPath Alias:\zz-alias, Function:\Get-ZzThing
    Remove-Item -LiteralPath $folder -Recurse -Force
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
function global:pwsh { 1 }
try {
    # Act
    $path = & $module $find 'pwsh'
}
finally {
    Remove-Item -LiteralPath Function:\pwsh
}

# Assert
Assert-Equal -Expected $pwshPath -Actual $path -Message 'A function with a program''s name does not hide the program'

#───────────────────────────────────────────────────────────────────────────────
# Act
$path = & $module $find 'pws[h]'

# Assert
Assert-Equal -Expected $null -Actual $path `
    -Message 'A wildcard character is part of the name, so a pattern that would match a program finds none'

exit (Complete-TestRun)
