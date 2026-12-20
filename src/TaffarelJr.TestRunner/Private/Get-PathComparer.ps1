using namespace System

function Get-PathComparer {
    <#
    .SYNOPSIS
        Returns the comparer that says whether two paths name the same file
        here: ignoring case on Windows and macOS, exact on Linux.
    #>
    [CmdletBinding()]
    [OutputType([StringComparer])]
    param()

    $ignoreCase = $IsWindows -or $IsMacOS
    return $ignoreCase ? [StringComparer]::OrdinalIgnoreCase : [StringComparer]::Ordinal
}
