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
[Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(437)
[Console]::InputEncoding = [System.Text.Encoding]::GetEncoding(850)
`$encoding = & `$module { Get-ConsoleEncoding }
`$encoding.Output.CodePage
`$encoding.Input.CodePage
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
        -Message 'The encoding for output and the one for input are each the console''s own'
}
finally {
    Remove-Item -LiteralPath $script
}

exit (Complete-TestRun)
