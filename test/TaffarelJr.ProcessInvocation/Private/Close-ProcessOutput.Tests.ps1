#Requires -Version 7.6
using namespace System.IO
using namespace System.IO.Pipes
using namespace System.Threading

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$reader = [AnonymousPipeServerStream]::new([PipeDirection]::In)
$writer = [AnonymousPipeClientStream]::new([PipeDirection]::Out, $reader.ClientSafePipeHandle)
$read = [MemoryStream]::new()
$cancellation = [CancellationTokenSource]::new()
$copy = $reader.CopyToAsync($read, $cancellation.Token)
$writer.WriteByte(65)
$null = [SpinWait]::SpinUntil({ $read.Length -eq 1 }, 10000)
$close = @{
    Output       = $reader
    OutputCopy   = $copy
    Cancellation = $cancellation
}

try {
    # Act
    & $module { param($Parameters) Close-ProcessOutput @Parameters } $close

    # Assert
    Assert-Equal -Expected $true -Actual $copy.IsCompleted `
        -Message 'Reading an output that another process still holds open has ended'
    Assert-Equal -Expected @(65) -Actual @($read.ToArray() | ForEach-Object { [int]$_ }) `
        -Message 'with what was read until then'
    Assert-Throws -ScriptBlock { $writer.WriteByte(66) } -ExceptionType ([IOException]) `
        -Message 'and a later write fails instead of waiting for a reader'
}
finally {
    $writer.Dispose()
    $reader.Dispose()
}

exit (Complete-TestRun)
