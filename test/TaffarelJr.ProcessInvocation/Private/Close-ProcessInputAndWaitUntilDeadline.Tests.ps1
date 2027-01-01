#Requires -Version 7.6

using namespace System.Diagnostics
using namespace System.Threading.Tasks

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$wait = {
    param($Parameters)
    Close-ProcessInputAndWaitUntilDeadline @Parameters
}
$info = [ProcessStartInfo]::new('pwsh')
foreach ($word in '-NoProfile', '-NonInteractive', '-Command', '$null = [Console]::In.ReadToEnd()') {
    $info.ArgumentList.Add($word)
}
$info.RedirectStandardInput = $true
$process = [Process]::Start($info)
$call = @{
    Process    = $process
    InputWrite = [TaskCompletionSource]::new().Task
    OutputCopy = [Task]::CompletedTask
    Deadline   = [Environment]::TickCount64 + 200
}

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $finished = & $module $wait $call

    # Assert
    Assert-Equal -Expected $false -Actual $finished `
        -Message 'Input still being written at the deadline is not waited for'
    Assert-Equal -Expected $true -Actual $process.StandardInput.BaseStream.CanWrite `
        -Message 'and is left open'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $call.InputWrite = [Task]::CompletedTask
    $call.Deadline = [Environment]::TickCount64 + 60000

    # Act
    $finished = & $module $wait $call

    # Assert
    Assert-Equal -Expected $true -Actual $finished -Message 'Input that is written is closed, so its reader ends'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $again = & $module $wait $call

    # Assert
    Assert-Equal -Expected $true -Actual $again -Message 'A call for an input already closed only waits'
}
finally {
    $process.Kill()
    $process.Dispose()
}

exit (Complete-TestRun)
