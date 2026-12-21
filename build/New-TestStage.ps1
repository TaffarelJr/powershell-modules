#Requires -Version 7.6

<#
.SYNOPSIS
    Builds one module and lays it out beside its tests, so the tests run
    against the single file the package ships.

.DESCRIPTION
    The stage repeats the repository's own layout:

      <OutputPath>/src/TaffarelJr.<Name>/    the module, built by Build-Module
      <OutputPath>/test/TaffarelJr.<Name>/   a copy of the module's tests
      <OutputPath>/test/*.ps1                a copy of the shared test helpers

    A test file imports the module by a path relative to itself, from
    test/<Module> up two folders and down into src/<Module>. In the repository
    that path reaches the source; in the stage the same file reaches the built
    module, so a test needs no change for either, and failure lines name only
    the file and the line, so they read the same in both.

    Only this module is built. What it requires and the test kit are installed
    modules, already one file each.

    The repository is never written to. Only this module's own folders in the
    stage are replaced; anything else in OutputPath is left alone.

.PARAMETER Module
    The module's name, such as Tally. The folder under src/ is TaffarelJr.Tally,
    and either spelling is accepted.

.PARAMETER OutputPath
    The stage folder, created if it does not exist. It cannot be the
    repository itself.

.PARAMETER RepositoryPath
    The repository to stage from. Defaults to the one holding this script.

.OUTPUTS
    A PSCustomObject with Module, Path (the stage), SourcePath (the built
    module) and TestPath (the copied tests).

.EXAMPLE
    ./build/New-TestStage.ps1 -Module Tally -OutputPath $stage

    Builds Tally and copies its tests into $stage.
#>
using namespace System.IO

[CmdletBinding()]
[OutputType([PSCustomObject])]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Module,

    [Parameter(Mandatory)]
    [string]$OutputPath,

    [string]$RepositoryPath = (Join-Path -Path $PSScriptRoot -ChildPath '..')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path -Path $PSScriptRoot -ChildPath 'ReleaseName.ps1')

$paths = $ExecutionContext.SessionState.Path
$repositoryRoot = $paths.GetUnresolvedProviderPathFromPSPath($RepositoryPath)
$stage = $paths.GetUnresolvedProviderPathFromPSPath($OutputPath)
$sourceRoot = Join-Path -Path $repositoryRoot -ChildPath 'src'
$testRoot = Join-Path -Path $repositoryRoot -ChildPath 'test'
$name = Resolve-ModuleName -Name $Module -SourceRoot $sourceRoot

$testFolder = Join-Path -Path $testRoot -ChildPath $name
if (-not (Test-Path -LiteralPath $testFolder -PathType Container)) {
    throw "There is no test folder for '$name' at '$testFolder'."
}

$ignoreCase = $IsWindows -or $IsMacOS
$comparison = $ignoreCase ? 'OrdinalIgnoreCase' : 'Ordinal'
$stageRoot = [Path]::TrimEndingDirectorySeparator($stage)
$repoRoot = [Path]::TrimEndingDirectorySeparator($repositoryRoot)
if ($stageRoot.Equals($repoRoot, [StringComparison]$comparison)) {
    throw 'The stage cannot be the repository: building into it would ' +
    'replace the module''s own source.'
}

$buildArguments = @{
    Name       = $name
    SourceRoot = $sourceRoot
    OutputPath = Join-Path -Path $stage -ChildPath 'src'
    PassThru   = $true
}
$buildScript = Join-Path -Path $PSScriptRoot -ChildPath 'Build-Module.ps1'
$built = & $buildScript @buildArguments

$stagedTestRoot = Join-Path -Path $stage -ChildPath 'test'
$stagedTests = Join-Path -Path $stagedTestRoot -ChildPath $name
if (Test-Path -LiteralPath $stagedTests) {
    Remove-Item -LiteralPath $stagedTests -Recurse -Force
}

$null = New-Item -ItemType Directory -Path $stagedTestRoot -Force
Copy-Item -LiteralPath $testFolder -Destination $stagedTests -Recurse

$helpers = Get-ChildItem -LiteralPath $testRoot -Filter '*.ps1' -File
foreach ($helper in $helpers) {
    Copy-Item -LiteralPath $helper.FullName -Destination $stagedTestRoot -Force
}

return [PSCustomObject]@{
    Module     = $name
    Path       = $stage
    SourcePath = $built.Path
    TestPath   = $stagedTests
}
