#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
if (-not $IsWindows) {
    exit (Skip-TestRun -Reason 'Batch files exist only on Windows.')
}

$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$scripts = New-ChildScriptFolder
$batch = Join-Path $scripts.Folder 'zz-echo.cmd'
Set-Content -LiteralPath $batch -Value "@echo off`r`necho %1"

try {
    #───────────────────────────────────────────────────────────────────────────
    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command $batch -Argument 'plain')

    # Assert
    Assert-Equal -Expected @('plain') -Actual $lines `
        -Message 'A batch file runs with an argument cmd.exe would not act on'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    foreach ($character in '"', '%', '&', '<', '>', '^', '|') {
        Assert-Throws -ScriptBlock {
            Invoke-CommandLine -Activity 'Probing' -Command $batch -Argument "a${character}b"
        } -MessageLike '*Argument 1 for the batch file*' `
            -Message "An argument holding $character is refused for a batch file"
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $spaced = Join-Path $scripts.Folder 'a folder' 'zz echo.cmd'
    $null = New-Item -ItemType Directory -Path (Split-Path $spaced -Parent)
    Set-Content -LiteralPath $spaced -Value "@echo off`r`necho %~1"

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command $spaced -Argument 'two words')

    # Assert
    Assert-Equal -Expected @('two words') -Actual $lines `
        -Message 'A batch file whose path holds spaces runs, and an argument with a space stays one argument'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $note = Join-Path $scripts.Folder 'zz-note.txt'
    Set-Content -LiteralPath $note -Value 'x'

    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command $note } `
        -MessageLike 'Probing failed: could not run *is not a program on PATH*' `
        -Message 'A file that is not a program is reported as one that could not start, never opened'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $result = Invoke-TolerantCommandLine -Command $batch -Argument 'plain'

    # Assert
    Assert-Equal -Expected @('plain') -Actual $result.Output -Message 'Invoke-TolerantCommandLine runs a batch file too'
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
