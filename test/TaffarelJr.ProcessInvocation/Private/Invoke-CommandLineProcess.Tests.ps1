#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$scripts = New-ChildScriptFolder

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $command = Join-Path $scripts.Folder 'command.ps1'
    $between = Join-Path $scripts.Folder 'between.ps1'
    $idFile = Join-Path $scripts.Folder 'left-running.id'
    Set-Content -LiteralPath $command -Value @'
$words = [string[]]('-NoProfile', '-NonInteractive', '-File', $args[0], $args[1])
[Diagnostics.Process]::Start('pwsh', $words).WaitForExit()
[Console]::Out.WriteLine('started')
'@
    Set-Content -LiteralPath $between -Value @'
$words = [string[]]('-NoProfile', '-NonInteractive', '-Command', 'Start-Sleep -Seconds 120')
Set-Content -LiteralPath $args[0] -Value ([Diagnostics.Process]::Start('pwsh', $words).Id)
'@
    $arguments = Get-ChildArgument -Script $command -Argument $between, $idFile

    # Act
    $seen = & $module {
        # Gives up once the command has ended, while a process it left running
        # still holds its output open.
        function Wait-ProcessOrKillAtDeadline {
            param($Process, $OutputCopy)
            $given.Streams = $Process.StandardOutput.BaseStream, $Process.StandardError.BaseStream
            $given.OutputCopy = $OutputCopy
            $given.CommandEnded = $Process.WaitForExit(60000)
            return $false
        }

        $given = @{}
        $request = New-CommandLineRequest -Command 'pwsh' -Arguments $args
        $given.Result = Invoke-CommandLineProcess -Program (Find-ProgramPath -Command 'pwsh') -Request $request
        $given
    } @arguments
    $leftRunning = Get-ProcessNamedInFile -Path $idFile

    try {
        # Assert
        Assert-Equal -Expected $true -Actual $seen.CommandEnded -Message 'The command has ended'
        Assert-Equal -Expected $false -Actual $leftRunning.HasExited `
            -Message 'and a process it left running holds its output open'
        Assert-Equal -Expected @('started') -Actual $seen.Result.Output `
            -Message 'Giving up on that output returns what was read of it'
        Assert-Equal -Expected @($true, $true) -Actual @($seen.OutputCopy.ForEach({ $_.IsCompleted })) `
            -Message 'and neither stream is still being read'
        Assert-Equal -Expected @($false, $false) -Actual @($seen.Streams.ForEach({ $_.CanRead })) `
            -Message 'or still open'
    }
    finally {
        $leftRunning.Kill()
        $leftRunning.Dispose()
    }
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
