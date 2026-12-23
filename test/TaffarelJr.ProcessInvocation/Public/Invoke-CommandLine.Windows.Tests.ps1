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
    # Act / Assert
    Assert-Throws -ScriptBlock {
        Invoke-CommandLine -Activity 'Probing' -Command $batch -Argument 'a&b' -TimeoutSeconds 60
    } -MessageLike '*Argument 1 for the batch file*' `
        -Message 'and so is one for a batch file run directly'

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
