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
    $argument = Get-ChildArgument -Script $scripts.StdIn

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -StdIn ''

    # Assert
    Assert-Equal -Expected ([Environment]::NewLine | ConvertTo-Json -Compress) -Actual $result.Output[0] `
        -Message 'An empty -StdIn is still followed by a line break, unlike none at all'

    #───────────────────────────────────────────────────────────────────────────
    # Arrange
    $argument = Get-ChildArgument -Script $scripts.Emit -Argument '3', 'out line', ''

    # Act
    $result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $argument -StdIn ('x' * 4000000)

    # Assert
    Assert-Equal -Expected 3 -Actual $result.ExitCode `
        -Message 'A command that never reads its input keeps its exit code'
    Assert-Equal -Expected @('out line') -Actual $result.Output -Message 'and its output'
}
finally {
    Remove-Item -LiteralPath $scripts.Folder -Recurse -Force
}

exit (Complete-TestRun)
