#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$scripts = New-ChildScriptFolder
$keys = 'ErrorOutput', 'ExitCode', 'Ok', 'Output', 'Started', 'TimedOut'

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'one|two', ''

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected $keys -Actual @($result.PSBase.Keys | Sort-Object) `
        -Message 'The result has exactly Ok, Started, ExitCode, Output, ErrorOutput and TimedOut'
    Assert-Equal -Expected $true -Actual $result.Ok -Message 'A command that exits 0 is Ok'
    Assert-Equal -Expected $true -Actual $result.Started -Message 'and started'
    Assert-Equal -Expected 0 -Actual $result.ExitCode -Message 'with exit code 0'
    Assert-Equal -Expected @('one', 'two') -Actual $result.Output -Message 'and its output lines'
    Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and no separate stderr'
    Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and did not time out'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', 'err line'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected $false -Actual $result.Ok -Message 'A non-zero exit is not Ok'
    Assert-Equal -Expected $true -Actual $result.Started -Message 'but the command started'
    Assert-Equal -Expected 3 -Actual $result.ExitCode -Message 'and the result carries the exit code'
    Assert-Equal -Expected @('err line', 'out line') -Actual @($result.Output | Sort-Object) `
        -Message 'and both streams, merged into Output'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', 'err line'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -TimeoutSeconds 120

    # Assert
    Assert-Equal -Expected 3 -Actual $result.ExitCode -Message 'A command run directly carries its exit code'
    Assert-Equal -Expected @('err line', 'out line') -Actual @($result.Output | Sort-Object) `
        -Message 'and both streams, merged into Output'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'out line', 'err line'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -SeparateStderr

    # Assert
    Assert-Equal -Expected @('out line') -Actual $result.Output -Message 'With -SeparateStderr, Output is stdout alone'
    Assert-Equal -Expected @('err line') -Actual $result.ErrorOutput -Message 'and ErrorOutput is stderr'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'out line', 'err line'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -SeparateStderr -TimeoutSeconds 120

    # Assert
    Assert-Equal -Expected @('out line') -Actual $result.Output -Message 'A command run directly keeps stdout apart too'
    Assert-Equal -Expected @('err line') -Actual $result.ErrorOutput -Message 'and ErrorOutput is stderr'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $result = Invoke-TolerantCommandLine -Command 'zz-no-such-tool-contract'

    # Assert
    Assert-Equal -Expected $false -Actual $result.Started -Message 'A command that is not found did not start'
    Assert-Equal -Expected $false -Actual $result.Ok -Message 'and is not Ok'
    Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with the shell''s own "command not found" exit code'
    Assert-Equal -Expected @('''zz-no-such-tool-contract'' is not a command on PATH, and not the path to one.') `
        -Actual $result.Output -Message 'and the reason as its only output'
    Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and did not time out'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $missing = Join-Path $scripts.Folder 'no-such-folder'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -WorkingDirectory $missing

    # Assert
    Assert-Equal -Expected $false -Actual $result.Started `
        -Message 'A working directory that does not exist means the command did not start'
    Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $global:LASTEXITCODE = 42
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', ''

    # Act
    $null = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected 0 -Actual $LASTEXITCODE `
        -Message 'A call leaves $LASTEXITCODE at 0, not at the exit code it reports'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $text = "caf`u{00E9}"
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', $text, ''

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -TimeoutSeconds 120

    # Assert
    Assert-Equal -Expected @($text) -Actual $result.Output -Message 'Output is decoded as UTF-8'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Echo -Argument '--%'

    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument } `
        -MessageLike '*Argument * is ''--%''*' `
        -Message 'A mistake in the call itself, an argument PowerShell would drop, still throws'
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
