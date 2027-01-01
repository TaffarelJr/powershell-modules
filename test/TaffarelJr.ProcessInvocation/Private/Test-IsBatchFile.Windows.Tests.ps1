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
$test = {
    param($Path)
    Test-IsBatchFile -Path $Path
}

#───────────────────────────────────────────────────────────────────────────────
$names = @(
    './tool.cmd'
    'C:\tools\tool.cmd'
    'TOOL.CMD'
    'tool.Bat'
    'tool.bat'
    'tool.cmd'
    'tool.cmd '
    'tool.cmd.'
    'tool.cmd. .'
)
foreach ($name in $names) {
    # Act / Assert
    Assert-Equal -Expected $true -Actual (& $module $test $name) -Message "'$name' is a batch file's name"
}

#───────────────────────────────────────────────────────────────────────────────
$names = @('tool', 'tool.cm', 'tool.cmd.exe', 'tool.cmd\run', 'tool.cmdx', 'tool.exe')
foreach ($name in $names) {
    # Act / Assert
    Assert-Equal -Expected $false -Actual (& $module $test $name) -Message "'$name' is not a batch file's name"
}

exit (Complete-TestRun)
