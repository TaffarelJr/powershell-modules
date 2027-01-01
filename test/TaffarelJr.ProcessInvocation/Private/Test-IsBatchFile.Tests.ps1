#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$test = {
    param($Path)
    Test-IsBatchFile -Path $Path
}

#───────────────────────────────────────────────────────────────────────────────
$names = @('/usr/bin/gh', 'gh', 'gh.exe', 'python3.12')
foreach ($name in $names) {
    # Act / Assert
    Assert-Equal -Expected $false -Actual (& $module $test $name) -Message "'$name' is not a batch file's name"
}

exit (Complete-TestRun)
