#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$assert = {
    param($Kind, $Arguments)
    Assert-StopParsingArgument -Kind $Kind -Arguments $Arguments
}

#───────────────────────────────────────────────────────────────────────────────
$kinds = @('BatchFile', 'Program')
foreach ($kind in $kinds) {
    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $assert $kind @('a', '--%') } `
        -MessageLike "Argument 2 is '--%', which PowerShell drops*" `
        -Message "An argument that is exactly --% is refused for the kind $kind, and its position named"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'Other' @('--%')

# Assert
Assert-Equal -Expected $null -Actual $result -Message 'A PowerShell command gets --% either way, so it is left alone'

#───────────────────────────────────────────────────────────────────────────────
$arguments = @('--%x', 'x--%', ' --%', '--% ', '--', '-%', '')
foreach ($argument in $arguments) {
    # Act
    $result = & $module $assert 'Program' @($argument)

    # Assert
    Assert-Equal -Expected $null -Actual $result -Message "The argument '$argument' is not --%, so it is left alone"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'Program' @()

# Assert
Assert-Equal -Expected $null -Actual $result -Message 'A program given no arguments is left alone'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $assert 'Script' @() } -MessageLike '*Script*' `
    -Message 'A kind that is not BatchFile, Other or Program is refused'

exit (Complete-TestRun)
