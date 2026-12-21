#Requires -Version 7.6

<#
.SYNOPSIS
    Builds, stamps, checks and packs one module's release, from the commit
    checked out, without changing the repository.

.DESCRIPTION
    This is everything the draft release does to a module except talk to
    GitHub. In order:

      1. Get-NextVersion works out the version, or checks the one asked for.
         Nothing to release is an error that says how to release anyway.
      2. Build-Module builds the single-file module into the output folder.
      3. Save-RequiredModule saves the modules it requires from the
         PowerShell Gallery, each at its minimum version or later.
      4. New-ReleaseText writes the release notes and the CHANGELOG.md, and
         the CHANGELOG.md goes into the built folder.
      5. Set-ManifestRelease writes the version and the release page link
         into the built manifest.
      6. Test-BuiltModule checks the folder, with the saved modules on
         PSModulePath.
      7. Compress-PSResource packs the folder into the .nupkg, the same way.

    The repository is never written to: the version and the changelog exist
    only in the output folder and in the package.

.PARAMETER Module
    The module's name, such as Tally. The folder under src/ is TaffarelJr.Tally,
    and either spelling is accepted.

.PARAMETER Repository
    The GitHub repository as owner/name, used for the release page link
    written into the manifest.

.PARAMETER OutputPath
    The folder to work in and write the package and the release text to.

.PARAMETER Version
    The version to release, MAJOR.MINOR.PATCH. Without it the version is
    worked out from the commits.

.PARAMETER RepositoryPath
    The repository to build from. Defaults to the one holding this script.

.PARAMETER DependencyRoot
    A folder holding the modules this one requires, used instead of saving
    them from the Gallery.

.PARAMETER Cliff
    The git-cliff executable. Defaults to the one on the path.

.OUTPUTS
    A PSCustomObject with Module, Version, Tag, Commit (the commit built),
    Package (the .nupkg path), NotesPath and Folder (the built module).

.EXAMPLE
    ./build/New-ModulePackage.ps1 -Module Tally -Repository owner/repo -OutputPath ./out/release

    Packs the next release of the Tally module.
#>
using namespace System.IO

[CmdletBinding()]
[OutputType([PSCustomObject])]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Module,

    [Parameter(Mandatory)]
    [string]$Repository,

    [Parameter(Mandatory)]
    [string]$OutputPath,

    [string]$Version,

    [string]$RepositoryPath = (Join-Path -Path $PSScriptRoot -ChildPath '..'),

    [string]$DependencyRoot,

    [string]$Cliff = 'git-cliff'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path -Path $PSScriptRoot -ChildPath 'ReleaseName.ps1')

if ($Repository -notmatch '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$') {
    throw "The repository '$Repository' is not owner/name."
}

$repositoryRoot = [Path]::GetFullPath($RepositoryPath)
$sourceRoot = Join-Path -Path $repositoryRoot -ChildPath 'src'
$Module = Resolve-ModuleName -Name $Module -SourceRoot $sourceRoot
$name = Get-ShortModuleName -Module $Module
$here = $PSScriptRoot
$nextArguments = @{
    Module         = $Module
    RepositoryPath = $repositoryRoot
    Cliff          = $Cliff
}
if ($Version) {
    $nextArguments.Version = $Version
}

$plan = & (Join-Path $here 'Get-NextVersion.ps1') @nextArguments
if (-not $plan.Next) {
    throw "There is nothing to release for ${name}: no commit since $($plan.Last) " +
    'touches its folder. Pass -Version to release it anyway.'
}

$work = [Path]::GetFullPath($OutputPath)
$built = & (Join-Path $here 'Build-Module.ps1') -Name $Module -SourceRoot $sourceRoot `
    -OutputPath (Join-Path $work 'built') -PassThru
$manifest = Join-Path $built.Path "$Module.psd1"
if (-not $DependencyRoot) {
    $DependencyRoot = & (Join-Path $here 'Save-RequiredModule.ps1') -Manifest $manifest `
        -Path (Join-Path $work 'dependencies')
}

$text = & (Join-Path $here 'New-ReleaseText.ps1') -Module $Module -Version $plan.Next `
    -OutputPath (Join-Path $work 'text') -RepositoryPath $repositoryRoot -Cliff $Cliff
Copy-Item -LiteralPath $text.ChangelogPath -Destination (Join-Path $built.Path 'CHANGELOG.md')

$page = "https://github.com/$Repository/releases/tag/$($plan.Tag)"
& (Join-Path $here 'Set-ManifestRelease.ps1') -Path $manifest -Version $plan.Next `
    -ReleaseNotesUrl $page
$null = & (Join-Path $here 'Test-BuiltModule.ps1') -Path $built.Path -SourceRoot $DependencyRoot

Import-Module Microsoft.PowerShell.PSResourceGet
$packages = Join-Path $work 'package'
$null = New-Item -ItemType Directory -Path $packages -Force
$pathBefore = $env:PSModulePath
try {
    # Compress-PSResource runs Test-ModuleManifest, which needs RequiredModules to resolve
    $env:PSModulePath = $DependencyRoot + [Path]::PathSeparator + $pathBefore
    $package = Compress-PSResource -Path $built.Path -DestinationPath $packages -PassThru
}
finally {
    $env:PSModulePath = $pathBefore
}

$commit = (& git -C $repositoryRoot rev-parse HEAD).Trim()

return [PSCustomObject]@{
    Module    = $Module
    Version   = $plan.Next
    Tag       = $plan.Tag
    Commit    = $commit
    Package   = $package.FullName
    NotesPath = $text.NotesPath
    Folder    = $built.Path
}
