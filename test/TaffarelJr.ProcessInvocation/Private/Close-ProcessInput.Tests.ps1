#Requires -Version 7.6

using namespace System.Diagnostics

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$newProcess = {
    param($Code)
    $info = [ProcessStartInfo]::new('pwsh')
    foreach ($word in '-NoProfile', '-NonInteractive', '-Command', $Code) { $info.ArgumentList.Add($word) }
    $info.RedirectStandardInput = $true
    [Process]::Start($info)
}
$close = {
    param($Process)
    Close-ProcessInput -Process $Process
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$process = & $newProcess 'exit 0'
$process.WaitForExit()
$write = $process.StandardInput.WriteAsync('x' * 100000)
$null = [Threading.Tasks.Task]::WaitAny($write)

try {
    # Act
    & $module $close $process

    # Assert
    Assert-Equal -Expected $true -Actual $write.IsFaulted `
        -Message 'Input for a process that has ended cannot be written'
    Assert-Equal -Expected $false -Actual $process.StandardInput.BaseStream.CanWrite `
        -Message 'and closing it is no failure'
}
finally {
    $process.Dispose()
}

exit (Complete-TestRun)
