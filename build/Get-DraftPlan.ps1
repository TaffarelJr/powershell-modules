#Requires -Version 7.6

<#
.SYNOPSIS
    Names the modules a push to the default branch should draft a release for.

.DESCRIPTION
    A module is named when the push changed a file in its folder under src/,
    it already has a release, and its commits since that release give a
    version to release (Get-NextVersion.ps1). A module with no release yet is
    left out, so its first release is drafted by hand; so is a folder the
    push removed, and a module whose changes since its last release count for
    nothing, such as a commit whose subject is not a Conventional Commit.

    The range is the one the push reports: the tip before it and the tip
    after. A push that merged several pull requests names every module any of
    them changed. The repository is expected to be checked out at the tip
    after, with its history and tags.

.PARAMETER Before
    The full SHA the branch pointed at before the push.

.PARAMETER After
    The full SHA the branch points at now.

.PARAMETER RepositoryPath
    The repository to read. Defaults to the one holding this script.

.PARAMETER Cliff
    The git-cliff executable. Defaults to the one on the path.

.PARAMETER Config
    The git-cliff configuration. Defaults to .github/cliff.toml in the
    repository.

.OUTPUTS
    The short names of the modules, A to Z, such as Tally.

.EXAMPLE
    ./build/Get-DraftPlan.ps1 -Before $env:BEFORE -After $env:AFTER

    Names the modules to draft a release for after a push.
#>
using namespace System.IO

[CmdletBinding()]
[OutputType([string])]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$Before,

    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$After,

    [string]$RepositoryPath = (Join-Path -Path $PSScriptRoot -ChildPath '..'),

    [string]$Cliff = 'git-cliff',

    [string]$Config
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path -Path $PSScriptRoot -ChildPath 'ReleaseName.ps1')

$repository = [Path]::GetFullPath($RepositoryPath)
$sourceRoot = Join-Path -Path $repository -ChildPath 'src'

foreach ($commit in $Before, $After) {
    & git -C $repository rev-parse --verify --quiet "$commit^{commit}" *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "The commit $commit is not in the repository, so the push cannot be compared. " +
        'Draft the release by hand.'
    }
}

$paths = @(& git -C $repository diff --name-only $Before $After -- src)
if ($LASTEXITCODE -ne 0) {
    throw "git could not compare $Before with $After (exit $LASTEXITCODE)."
}

$folders = @($paths | ForEach-Object { ($_ -split '/')[1] } | Where-Object { $_ } |
        Sort-Object -Unique)
$arguments = @{
    RepositoryPath = $repository
    Cliff          = $Cliff
}
if ($Config) {
    $arguments.Config = $Config
}

$nextVersion = Join-Path -Path $PSScriptRoot -ChildPath 'Get-NextVersion.ps1'
$names = foreach ($folder in $folders) {
    $name = Get-ShortModuleName -Module $folder
    $path = Join-Path -Path $sourceRoot -ChildPath $folder
    if (-not (Test-Path -LiteralPath $path -PathType Container) -or
        -not (Test-ShortModuleName -Name $name)) {
        continue
    }

    $plan = & $nextVersion -Module $name @arguments
    if ($plan.Last -and $plan.Next) {
        $name
    }
}

return @($names | Sort-Object -Unique)
