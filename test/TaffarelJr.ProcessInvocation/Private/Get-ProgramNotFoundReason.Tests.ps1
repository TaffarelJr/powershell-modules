#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$getReason = {
    param($Command)
    Get-ProgramNotFoundReason -Command $Command
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$reason = & $module $getReason 'zz-tool'

# Assert
Assert-Equal -Expected '''zz-tool'' is not a program on PATH, and not the path to one.' -Actual $reason `
    -Message 'The reason names the command and says it is no program'

#───────────────────────────────────────────────────────────────────────────────
# Act
$reason = & $module $getReason 'https://user:SENTINEL_SECRET_123@h.example/tool'

# Assert
Assert-That -Condition (-not $reason.Contains('SENTINEL_SECRET_123')) `
    -Message 'The credential a URL carries is hidden'
Assert-That -Condition $reason.Contains('@h.example/tool'' is not a program') `
    -Message 'and the rest of the command is shown'

exit (Complete-TestRun)
