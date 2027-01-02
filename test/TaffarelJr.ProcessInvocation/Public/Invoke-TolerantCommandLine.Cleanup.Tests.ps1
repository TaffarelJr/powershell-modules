#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$scripts = New-ChildScriptFolder
$pinRecord = 'TaffarelJr.ProcessInvocation.ConsoleEncodingGate.v1'

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $tooLong = 'x' * 2000000
    $before = (Get-Location).Path

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $tooLong -WorkingDirectory $scripts.Folder

    # Assert
    Assert-Equal -Expected $false -Actual $result.Started `
        -Message 'A program the system will not start, here for a command line that is too long, did not start'
    Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
    Assert-Equal -Expected 1 -Actual $result.ErrorOutput.Count -Message 'and the system''s own reason in ErrorOutput'
    Assert-Equal -Expected 0 -Actual ([AppDomain]::CurrentDomain.GetData($pinRecord).Depth) `
        -Message 'and lets go of the console''s encoding'
    Assert-Equal -Expected $before -Actual (Get-Location).Path -Message 'and of the working directory'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $before = (Get-Location).Path

    # Act
    $result = Invoke-TolerantCommandLine -Command 'zz-no-such-tool' -WorkingDirectory $scripts.Folder

    # Assert
    Assert-Equal -Expected $false -Actual $result.Started -Message 'A program that is not found did not start'
    Assert-Equal -Expected $before -Actual (Get-Location).Path -Message 'and PowerShell is back where it was'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $wait = Join-Path $scripts.Folder 'wait.ps1'
    $idFile = Join-Path $scripts.Folder 'wait.id'
    Set-Content -LiteralPath $wait -Value 'Set-Content -LiteralPath $args[0] -Value $PID', 'Start-Sleep -Seconds 120'
    $argument = Get-ChildArgument -Script $wait -Argument $idFile
    $shell = [powershell]::Create()
    $null = $shell.AddScript({
            param($ModulePath, $Argument)
            Import-Module $ModulePath
            Invoke-TolerantCommandLine -Command 'pwsh' -Argument $Argument
        }).AddArgument($modulePath).AddArgument($argument)
    $null = $shell.BeginInvoke()
    $child = Get-ProcessNamedInFile -Path $idFile

    try {
        # Act
        $shell.Stop()

        # Assert
        Assert-That -Condition $child.WaitForExit(30000) -Message 'Stopping the pipeline kills the command it waits for'
        Assert-Equal -Expected 0 -Actual ([AppDomain]::CurrentDomain.GetData($pinRecord).Depth) `
            -Message 'and lets go of the console''s encoding'
    }
    finally {
        $child.Kill()
        $child.Dispose()
        $shell.Dispose()
    }
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
