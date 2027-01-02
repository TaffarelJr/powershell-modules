#Requires -Version 7.6
using namespace System.Diagnostics

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
if (-not $IsWindows) {
    exit (Skip-TestRun -Reason 'Only Windows has console code pages.')
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
# In a process of its own with a console of its own: this console is shared
# with whatever else runs in it.
$script = Join-Path ([System.IO.Path]::GetTempPath()) "pi-console-$([guid]::NewGuid().ToString('N')).ps1"
Set-Content -LiteralPath $script -Value @"
`$module = Import-Module '$modulePath' -PassThru
& `$module {
    `$latin = [System.Text.Encoding]::GetEncoding(850)
    `$legacy = [System.Text.Encoding]::GetEncoding(437)
    `$utf8 = [System.Text.UTF8Encoding]::new(`$false)
    Set-ConsoleEncoding -OutputEncoding `$legacy -InputEncoding `$latin
    [Console]::OutputEncoding.CodePage
    (chcp) -replace '\D'
    Set-ConsoleEncoding -OutputEncoding `$latin -InputEncoding `$legacy
    [Console]::OutputEncoding.CodePage
    (chcp) -replace '\D'
    Set-ConsoleEncoding -OutputEncoding `$utf8 -InputEncoding `$utf8
    [Console]::OutputEncoding.CodePage
    (chcp) -replace '\D'
}
"@
$info = [ProcessStartInfo]::new('pwsh', [string[]]('-NoProfile', '-NonInteractive', '-File', $script))
$info.CreateNoWindow = $true
$info.RedirectStandardOutput = $true

try {
    # Act
    $process = [Process]::Start($info)
    $lines = $process.StandardOutput.ReadToEnd() -split '\r?\n'
    $process.WaitForExit()

    # Assert
    Assert-Equal -Expected @('437', '850') -Actual $lines[0..1] `
        -Message 'The console takes the code pages it is given, for output and for input'
    Assert-Equal -Expected @('850', '437') -Actual $lines[2..3] -Message 'and the same two the other way round'
    Assert-Equal -Expected @('65001', '65001') -Actual $lines[4..5] -Message 'and UTF-8 after that'
}
finally {
    Remove-Item -LiteralPath $script
}

exit (Complete-TestRun)
