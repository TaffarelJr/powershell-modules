#Requires -Version 7.6

using namespace System.IO

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
if (-not $IsWindows) {
    exit (Skip-TestRun -Reason 'A file''s extension decides whether it is a program only on Windows.')
}

$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$find = {
    param($Command)
    Find-ProgramPath -Command $Command
}
$folder = Join-Path ([Path]::GetTempPath()) "pi-test-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $folder
foreach ($name in 'zz-note.txt', 'zz-tool.cmd', 'zz-tool[1].cmd', 'zz-tool1.cmd', 'zz-tool2.cmd') {
    Set-Content -LiteralPath (Join-Path $folder $name) -Value '@echo off'
}

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $batch = Join-Path $folder 'zz-tool.cmd'

    # Act / Assert
    Assert-Equal -Expected $batch -Actual (& $module $find $batch) -Message 'A batch file is a program'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Equal -Expected $null -Actual (& $module $find (Join-Path $folder 'zz-note.txt')) `
        -Message 'A file whose extension is not in PATHEXT is not a program'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $bracketed = Join-Path $folder 'zz-tool[1].cmd'

    # Act / Assert
    Assert-Equal -Expected $bracketed -Actual (& $module $find $bracketed) `
        -Message 'A path with a wildcard character finds the file of exactly that name, not one it matches'

    #───────────────────────────────────────────────────────────────────────────
    foreach ($pattern in 'zz-to*', 'zz-tool[2].cmd') {
        # Act / Assert
        Assert-Equal -Expected $null -Actual (& $module $find (Join-Path $folder $pattern)) `
            -Message "$pattern never finds a file it would only match as a pattern"
    }

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $first = Join-Path $folder 'first'
    $second = Join-Path $folder 'second'
    $null = New-Item -ItemType Directory -Path $first, $second
    Set-Content -LiteralPath (Join-Path $first 'zz-twice') -Value 'x'
    Set-Content -LiteralPath (Join-Path $second 'zz-twice.cmd') -Value '@echo off'
    $before = $env:PATH
    $env:PATH = $first, $second, $before -join [Path]::PathSeparator
    try {
        # Act
        $path = & $module $find 'zz-twice'
    }
    finally {
        $env:PATH = $before
    }

    # Assert
    Assert-Equal -Expected (Join-Path $second 'zz-twice.cmd') -Actual $path `
        -Message 'A file that is not a program does not hide a program of its name later on PATH'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $extensions = $env:PATHEXT
    $env:PATHEXT = '.EXE'
    try {
        # Act
        $path = & $module $find (Join-Path $folder 'zz-tool.cmd')
    }
    finally {
        $env:PATHEXT = $extensions
    }

    # Assert
    Assert-Equal -Expected $null -Actual $path -Message 'PATHEXT is what says which extensions are programs'
}
finally {
    Remove-Item -LiteralPath $folder -Recurse -Force
}

exit (Complete-TestRun)
