#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$assert = {
    param($Kind, $Arguments, $Direct)
    Assert-ArgumentsReachCommandUnchanged -Kind $Kind -Name 'tool.cmd' -Arguments $Arguments -IsDirect:$Direct
}

#───────────────────────────────────────────────────────────────────────────────
$directs = @($false, $true)
foreach ($direct in $directs) {
    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $assert 'BatchFile' @('a&b') $direct } `
        -MessageLike "Argument 1 for the batch file 'tool.cmd' holds one of*" `
        -Message "A batch file's argument cmd.exe would act on is refused, with IsDirect $direct"
}

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $assert 'Program' @('--%') $false } -MessageLike "Argument 1 is '--%'*" `
    -Message 'A program given --% through the call operator is refused'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'Program' @('--%') $true

# Assert
Assert-Equal -Expected $null -Actual $result `
    -Message 'A program run directly is given --% as it is, so it is left alone'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'Other' @('--%', 'a&b') $false

# Assert
Assert-Equal -Expected $null -Actual $result -Message 'A PowerShell command is left alone, whatever its arguments'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $assert 'Program' @('a&b', '%PATH%') $false

# Assert
Assert-Equal -Expected $null -Actual $result `
    -Message 'A program that is not a batch file may have cmd.exe''s characters in its arguments'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $assert 'BatchFile' @('--%') $false } -MessageLike '*batch file*' `
    -Message 'A batch file given --% is refused as a batch file first, because --% holds a %'

exit (Complete-TestRun)
