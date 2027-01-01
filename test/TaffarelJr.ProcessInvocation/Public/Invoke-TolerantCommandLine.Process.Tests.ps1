#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$scripts = New-ChildScriptFolder

try {
    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'one|two', ''

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected 'TaffarelJr.ProcessInvocation.CommandLineResult' -Actual $result.PSObject.TypeNames[0] `
        -Message 'The result is an object with a type name of its own'
    Assert-Equal -Expected $result.PSObject.TypeNames[0] `
        -Actual (Get-Command -Name Invoke-TolerantCommandLine).OutputType.Name `
        -Message 'and that is the type the command says it returns'
    Assert-Equal -Expected $true -Actual $result.Ok -Message 'A command that exits 0 is Ok'
    Assert-Equal -Expected $true -Actual $result.Started -Message 'and started'
    Assert-Equal -Expected 0 -Actual $result.ExitCode -Message 'with exit code 0'
    Assert-Equal -Expected @('one', 'two') -Actual $result.Output -Message 'and its output lines'
    Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and no stderr'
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
    Assert-Equal -Expected @('out line') -Actual $result.Output -Message 'and its stdout in Output'
    Assert-Equal -Expected @('err line') -Actual $result.ErrorOutput -Message 'and its stderr in ErrorOutput'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '0', 'out line', 'err line'

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected @('out line') -Actual $result.Output -Message 'Of a success too, Output is stdout alone'
    Assert-Equal -Expected @('err line') -Actual $result.ErrorOutput -Message 'and ErrorOutput is stderr'

    #───────────────────────────────────────────────────────────────────────────
    # Act
    $result = Invoke-TolerantCommandLine -Command 'zz-no-such-tool-contract'

    # Assert
    Assert-Equal -Expected $false -Actual $result.Started -Message 'A command that is not found did not start'
    Assert-Equal -Expected $false -Actual $result.Ok -Message 'and is not Ok'
    Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with the shell''s own "command not found" exit code'
    Assert-Equal -Expected @('''zz-no-such-tool-contract'' is not a program on PATH, and not the path to one.') `
        -Actual $result.ErrorOutput -Message 'and the reason in ErrorOutput'
    Assert-Equal -Expected @() -Actual $result.Output -Message 'and no output'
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
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument

    # Assert
    Assert-Equal -Expected @($text) -Actual $result.Output -Message 'Output is decoded as UTF-8'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $environment = @{ 'A=B' = 'x' }

    # Act / Assert
    Assert-Throws -ScriptBlock { Invoke-TolerantCommandLine -Command 'pwsh' -Environment $environment } `
        -MessageLike '*-Environment name ''A=B'' is not a valid variable name*' `
        -Message 'A mistake in the call itself still throws'
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
