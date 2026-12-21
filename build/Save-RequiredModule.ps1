#Requires -Version 7.6

<#
.SYNOPSIS
    Saves the modules a manifest requires from a repository into a folder, at
    the version each asks for or later.

.DESCRIPTION
    A release is checked against the modules people install, not against the
    source of this repository, whose manifests all say 0.1.0. So each entry of
    the manifest's RequiredModules is downloaded with Save-PSResource, the
    newest stable version at or above its ModuleVersion, together with what
    that module requires in turn. Nothing is installed or imported.

    A module that is not in the repository at its minimum is an error that
    names it: a dependency is released before what needs it.

    An entry is a module name, or a hashtable with ModuleName, ModuleVersion
    and Guid. Any other key, such as RequiredVersion, is refused, because this
    script would not resolve it.

.PARAMETER Manifest
    The module manifest (.psd1) whose RequiredModules are saved.

.PARAMETER Path
    The folder to save into, created when it is missing. It is laid out as a
    folder on PSModulePath is: a folder for each module, and in it one for each
    version.

.PARAMETER Repository
    The repository to save from. Defaults to PSGallery.

.OUTPUTS
    The full path of the folder, to put on PSModulePath.

.EXAMPLE
    ./build/Save-RequiredModule.ps1 ./out/TaffarelJr.TestRunner/TaffarelJr.TestRunner.psd1 -Path ./out/dependencies

    Saves what TestRunner requires into ./out/dependencies.
#>
using namespace System.IO

[CmdletBinding()]
[OutputType([string])]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Manifest,

    [Parameter(Mandatory)]
    [string]$Path,

    [string]$Repository = 'PSGallery'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function ConvertTo-RequiredEntry {
    <#
    .SYNOPSIS
        Returns the name and the minimum version of one RequiredModules entry.
    #>
    param(
        [Parameter(Mandatory)]
        [object]$Entry
    )

    if ($Entry -is [string]) {
        return [PSCustomObject]@{
            Name    = $Entry
            Minimum = $null
        }
    }

    $unsupported = @($Entry.Keys | Where-Object { $_ -notin 'Guid', 'ModuleName', 'ModuleVersion' })
    if ($unsupported.Count -gt 0) {
        throw "A RequiredModules entry has the key $($unsupported -join ', '), which cannot be resolved here."
    }

    if (-not $Entry.ContainsKey('ModuleName')) {
        throw 'A RequiredModules entry has no ModuleName.'
    }

    $minimum = $null
    if ($Entry.ContainsKey('ModuleVersion')) {
        $minimum = [version]$Entry.ModuleVersion
    }

    return [PSCustomObject]@{
        Name    = [string]$Entry.ModuleName
        Minimum = $minimum
    }
}

$manifestPath = [Path]::GetFullPath($Manifest)
$data = Import-PowerShellDataFile -LiteralPath $manifestPath
$entries = @()
if ($data.ContainsKey('RequiredModules')) {
    $entries = @($data.RequiredModules | ForEach-Object { ConvertTo-RequiredEntry -Entry $_ })
}

$folder = [Path]::GetFullPath($Path)
$null = New-Item -ItemType Directory -Path $folder -Force
Import-Module Microsoft.PowerShell.PSResourceGet
foreach ($entry in $entries) {
    $arguments = @{
        Name            = $entry.Name
        Repository      = $Repository
        TrustRepository = $true
        Path            = $folder
        ErrorAction     = 'Stop'
    }
    $asked = $entry.Name
    if ($entry.Minimum) {
        $arguments.Version = "[$($entry.Minimum), ]"
        $asked = "$($entry.Name) $($entry.Minimum) or later"
    }

    try {
        Save-PSResource @arguments
    }
    catch {
        throw "Could not save $asked from ${Repository}: $($_.Exception.Message) " +
        'A module is released before the modules that require it.'
    }
}

return $folder
