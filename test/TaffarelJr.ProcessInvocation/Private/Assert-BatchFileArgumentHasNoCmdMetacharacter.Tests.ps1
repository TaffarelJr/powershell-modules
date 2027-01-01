#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
if (-not $IsWindows) {
    exit (Skip-TestRun -Reason 'Batch files exist only on Windows.')
}

$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$assert = {
    param($Program, $Arguments)
    Assert-BatchFileArgumentHasNoCmdMetacharacter -Program $Program -Arguments $Arguments
}

#───────────────────────────────────────────────────────────────────────────────
$characters = @('"', '%', '&', '<', '>', '^', '|')
foreach ($character in $characters) {
    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $assert 'tool.cmd' @('ok', "a${character}b") } `
        -MessageLike "Argument 2 for the batch file 'tool.cmd' holds one of*" `
        -Message "A batch file's argument holding $character is refused, and its position named"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'tool.exe' @('a&b', '%PATH%', '"')

# Assert
Assert-Equal -Expected $null -Actual $result `
    -Message 'Arguments holding cmd.exe''s characters are left alone for a program that is not a batch file'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'tool.cmd' @('plain', 'two words', '--flag=value', '')

# Assert
Assert-Equal -Expected $null -Actual $result `
    -Message 'A batch file''s arguments without cmd.exe''s characters are left alone, an empty one too'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'tool.cmd' @()

# Assert
Assert-Equal -Expected $null -Actual $result -Message 'A batch file given no arguments is left alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$name = 'https://user:SENTINEL_SECRET_123@h.example/tool.cmd'
$hidden = [WildcardPattern]::Escape('https://***@h.example/tool.cmd')

# Act / Assert
Assert-Throws -ScriptBlock { & $module $assert $name @('a&b') } `
    -MessageLike "Argument 1 for the batch file '$hidden' holds one of*" `
    -Message 'The credential a URL in the batch file''s name carries is hidden in the message'


exit (Complete-TestRun)
