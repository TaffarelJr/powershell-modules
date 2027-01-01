#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$scripts = New-ChildScriptFolder
$awkward = @('a b', 'say "hi"', 'C:\dir with space\', '', 'x\"y', '*.txt')
$awkwardJson = '["a b","say \"hi\"","C:\\dir with space\\","","x\\\"y","*.txt"]'
$failureLike = @(
    '*err line*'
    '*out line*'
    'Probing failed: pwsh *emit.ps1 3 ''out line'' ''err line'' (exit 3)*'
)

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'one|two', ''

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)

    # Assert
    Assert-Equal -Expected @('one', 'two') -Actual $lines -Message 'A command that exits 0 returns its output lines'
    Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'one|two', ''

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument -TimeoutSeconds 120)

    # Assert
    Assert-Equal -Expected @('one', 'two') -Actual $lines -Message 'A time limit it does not reach changes nothing'
    Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', 'err line'

    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument } `
        -MessageLike $failureLike `
        -Message 'A non-zero exit throws the activity, the command line, the exit code and both streams'
    Assert-Equal -Expected 3 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at the exit code'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'out line', 'err line'

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument -SeparateStderr)

    # Assert
    Assert-Equal -Expected @('out line') -Actual $lines -Message 'With -SeparateStderr a success returns stdout alone'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', 'err line'

    # Act / Assert
    Assert-Throws -ScriptBlock {
        Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument -SeparateStderr
    } -MessageLike '*err line*', '*out line*' -Message 'With -SeparateStderr a failure still shows stderr'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.StdIn

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument -StdIn 'SENTINEL_TEXT')

    # Assert
    Assert-Equal -Expected ('"SENTINEL_TEXT' + [Environment]::NewLine.Replace("`r", '\r').Replace("`n", '\n') + '"') `
        -Actual $lines[0] -Message '-StdIn reaches the command as text followed by one line break'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.StdIn

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)

    # Assert
    Assert-Equal -Expected '""' -Actual $lines[0] `
        -Message 'Without -StdIn the command reads an input that is already at its end'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    Set-Content -LiteralPath (Join-Path $scripts.Folder 'marker.txt') -Value 'x'
    $argument = '-NoProfile', '-NonInteractive', '-Command', 'Test-Path -LiteralPath marker.txt'

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument `
            -WorkingDirectory $scripts.Folder)

    # Assert
    Assert-Equal -Expected @('True') -Actual $lines -Message '-WorkingDirectory is where the command runs'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = '-NoProfile', '-NonInteractive', '-Command',
        'Write-Output $env:ZZ_PI_SET; Write-Output "[$env:ZZ_PI_REMOVE]"'
    $env:ZZ_PI_REMOVE = 'present'
    try {
        # Act
        $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument `
                -Environment @{ ZZ_PI_SET = 'given'; ZZ_PI_REMOVE = $null })
    }
    finally {
        $env:ZZ_PI_REMOVE = $null
    }

    # Assert
    Assert-Equal -Expected @('given', '[]') -Actual $lines `
        -Message '-Environment sets a variable for the command and a $null value removes one'
    Assert-Equal -Expected $false -Actual (Test-Path -LiteralPath Env:\ZZ_PI_SET) `
        -Message 'and the caller''s own environment is not changed'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Echo -Argument $awkward

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)

    # Assert
    Assert-Equal -Expected $awkwardJson -Actual $lines[0] `
        -Message 'Spaces, quotes, a trailing backslash, an empty word and a glob reach the command as given'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $raw = Join-Path $scripts.Folder 'raw.ps1'
    $body = '[Environment]::GetCommandLineArgs()[-3..-1] | ConvertTo-Json -Compress'
    Set-Content -LiteralPath $raw -Value $body
    $argument = Get-ChildArgument -Script $raw -Argument 'a', '--%', 'b'

    # Act
    $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)

    # Assert
    Assert-Equal -Expected '["a","--%","b"]' -Actual $lines[0] `
        -Message 'PowerShell''s stop-parsing token is an argument like any other'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'the program', ''
    function global:pwsh { 'the function' }
    try {
        # Act
        $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)
    }
    finally {
        Remove-Item -LiteralPath Function:\pwsh
    }

    # Assert
    Assert-Equal -Expected @('the program') -Actual $lines `
        -Message 'A function with the program''s name is not what runs'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    Set-Alias -Name pwsh -Value Get-Date -Scope Global
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'the program', ''
    try {
        # Act
        $lines = @(Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $argument)
    }
    finally {
        Remove-Item -LiteralPath Alias:\pwsh
    }

    # Assert
    Assert-Equal -Expected @('the program') -Actual $lines -Message 'and neither is an alias'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'Get-Date' } `
        -MessageLike 'Probing failed: could not run Get-Date (*not a program on PATH*)' `
        -Message 'A PowerShell command is not a program, so it could not start'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'zz-no-such-tool-contract' } `
        -MessageLike 'Probing failed: could not run zz-no-such-tool-contract (*not a program on PATH*)' `
        -Message 'A command that is not found throws the reason, not an exit code'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $missing = Join-Path $scripts.Folder 'no-such-folder'

    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -WorkingDirectory $missing } `
        -MessageLike 'Probing failed: could not run pwsh (Working directory not found: *no-such-folder)' `
        -Message 'A working directory that does not exist throws as a command that could not start'

    #───────────────────────────────────────────────────────────────────────────
    # Act / Assert
    Assert-Throws -ScriptBlock {
        Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Environment @{ 'A=B' = 'x' }
    } -MessageLike '*-Environment name ''A=B'' is not a valid variable name*' `
        -Message 'An environment variable name holding = is refused'
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
