#Requires -Version 7.6

using namespace System.IO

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
$byName = {
    param($Name)
    Get-CommandLineKind -Name $Name
}
$byResolved = {
    param($Resolved)
    Get-CommandLineKind -Resolved $Resolved
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'tool.cmd' }
    @{ Name = 'TOOL.CMD' }
    @{ Name = 'tool.bat' }
    @{ Name = 'tool.Bat' }
    @{ Name = 'tool.cmd ' }
    @{ Name = 'tool.cmd.' }
    @{ Name = 'tool.cmd. .' }
    @{ Name = 'C:\tools\tool.cmd' }
    @{ Name = './tool.cmd' }
)
foreach ($row in $rows) {
    # Act
    $kind = & $module $byName $row.Name

    # Assert
    Assert-Equal -Expected 'BatchFile' -Actual $kind -Message "The name '$($row.Name)' is a batch file"
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'tool.exe' }
    @{ Name = 'tool.cmdx' }
    @{ Name = 'tool.cm' }
    @{ Name = 'tool' }
    @{ Name = 'tool.cmd.exe' }
    @{ Name = 'tool.cmd\run' }
)
foreach ($row in $rows) {
    # Act
    $kind = & $module $byName $row.Name

    # Assert
    Assert-Equal -Expected 'Program' -Actual $kind -Message "The name '$($row.Name)' is a program"
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$folder = Join-Path ([Path]::GetTempPath()) "pi-test-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $folder
try {
    $path = Join-Path $folder 'zz-kind.cmd'
    Set-Content -LiteralPath $path -Value '@echo off'
    $resolved = Get-Command -Name $path -CommandType Application

    # Act
    $kind = & $module $byResolved $resolved
}
finally {
    Remove-Item -LiteralPath $folder -Recurse -Force
}

# Assert
Assert-Equal -Expected 'BatchFile' -Actual $kind -Message 'A batch file that was found is a batch file'

exit (Complete-TestRun)
