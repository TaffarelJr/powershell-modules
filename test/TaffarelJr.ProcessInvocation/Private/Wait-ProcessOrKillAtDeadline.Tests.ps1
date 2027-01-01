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
$newProcess = {
    param($Code)
    $info = [ProcessStartInfo]::new('pwsh')
    foreach ($word in '-NoProfile', '-NonInteractive', '-Command', $Code) { $info.ArgumentList.Add($word) }
    $info.RedirectStandardInput = $true
    [Process]::Start($info)
}
$wait = {
    param($Parameters)
    Wait-ProcessOrKillAtDeadline @Parameters
}
$done = [Task]::CompletedTask
$never = [TaskCompletionSource]::new().Task

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$process = & $newProcess '$null = [Console]::In.ReadToEnd()'

try {
    # Act
    $inTime = & $module $wait @{ Process = $process; InputWrite = $done; OutputCopy = $done; TimeoutSeconds = 60 }

    # Assert
    Assert-Equal -Expected $true -Actual $inTime -Message 'A process that waits for the end of its input is given it'
    Assert-Equal -Expected 0 -Actual $process.ExitCode -Message 'and ends by itself'
}
finally {
    $process.Kill()
    $process.Dispose()
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'that never ends'; InputWrite = $done }
    @{ Name = 'whose input is never read'; InputWrite = $never }
)
foreach ($row in $rows) {
    # Arrange
    $process = & $newProcess 'Start-Sleep -Seconds 120'
    $call = @{
        Process               = $process
        InputWrite            = $row.InputWrite
        OutputCopy            = $done
        TimeoutSeconds        = 1
        KillGraceMilliseconds = 200
    }

    try {
        # Act
        $inTime = & $module $wait $call

        # Assert
        Assert-Equal -Expected $false -Actual $inTime -Message "A process $($row.Name) is out of time"
        Assert-That -Condition $process.WaitForExit(30000) -Message 'and is killed'
    }
    finally {
        $process.Kill()
        $process.Dispose()
    }
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$process = & $newProcess 'exit 0'
$process.WaitForExit()
$call = @{
    Process               = $process
    InputWrite            = $done
    OutputCopy            = $done, $never
    TimeoutSeconds        = 1
    KillGraceMilliseconds = 200
}

try {
    # Act
    $inTime = & $module $wait $call

    # Assert
    Assert-Equal -Expected $false -Actual $inTime `
        -Message 'A process that has ended, but whose output is still held open, is out of time too'
}
finally {
    $process.Dispose()
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$process = & $newProcess 'Start-Sleep -Seconds 120'
$call = @{
    Process               = $process
    InputWrite            = [Task]::Delay(1500)
    OutputCopy            = $done
    TimeoutSeconds        = 1
    KillGraceMilliseconds = 10000
}

try {
    # Act
    $inTime = & $module $wait $call

    # Assert
    Assert-Equal -Expected $false -Actual $inTime -Message 'A process still being given its input is out of time'
    Assert-Equal -Expected $false -Actual $process.StandardInput.BaseStream.CanWrite `
        -Message 'and its input is closed once it is written, so no process left behind waits for the rest'
}
finally {
    $process.Kill()
    $process.Dispose()
}

exit (Complete-TestRun)
