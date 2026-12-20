using namespace System
using namespace System.IO

function Resolve-TestSettingFile {
    <#
    .SYNOPSIS
        Returns the full path of a test file that TestSettings.psd1 names, or
        throws what is wrong with the name.
    .DESCRIPTION
        A name is a path under the settings file's folder, with / or \ between
        its parts, that ends in .Tests.ps1 and names a file that exists, so a
        rename or a typo is refused instead of dropping the file from its group.
    .PARAMETER Folder
        Full path of the folder that holds the settings file.
    .PARAMETER Name
        The name as written in the settings file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Folder,

        [AllowNull()]
        [object]$Name
    )

    if ($Name -isnot [string] -or [string]::IsNullOrWhiteSpace($Name)) {
        throw 'a file is named by a string'
    }

    $full = [Path]::GetFullPath($Name, $Folder)
    $relative = [Path]::GetRelativePath($Folder, $full)
    $parent = '..' + [Path]::DirectorySeparatorChar
    $above = $relative -ceq '..' -or $relative.StartsWith($parent, [StringComparison]::Ordinal)
    if ($above -or [Path]::IsPathRooted($relative)) {
        throw "'$Name' is not under the folder"
    }

    if (-not $full.EndsWith('.Tests.ps1', [StringComparison]::OrdinalIgnoreCase)) {
        throw "'$Name' does not end in .Tests.ps1"
    }

    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
        throw "'$Name' is not a file"
    }

    return $full
}
