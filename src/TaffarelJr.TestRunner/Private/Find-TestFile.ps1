using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Management.Automation

function Find-TestFile {
    <#
    .SYNOPSIS
        Returns the test files that -Path names or holds, each once, in order of
        path.
    .DESCRIPTION
        A file is taken as it is. A folder is searched, hidden files included,
        for *.Tests.ps1: on Linux and macOS every name starting with a dot is
        hidden, and the same tree has to run the same files everywhere.
        -Include and -Exclude choose among the files a folder holds and never
        among the files named outright.

        Two paths are the same file when they spell it the same, ignoring case
        where the file system does.
    .PARAMETER Path
        Full paths of files and folders.
    .PARAMETER Include
        Wildcard patterns over a file's name without .Tests.ps1. With none, every
        file is included.
    .PARAMETER Exclude
        Wildcard patterns over a file's name without .Tests.ps1. A file that
        matches any of them is left out.
    .OUTPUTS
        One object for each file: Path, and Name, the path under the folder it
        was found in without .Tests.ps1 and with forward slashes, or the file's
        own name for a file named outright.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [string[]]$Path,

        [AllowEmptyCollection()]
        [string[]]$Include = @(),

        [AllowEmptyCollection()]
        [string[]]$Exclude = @()
    )

    $options = [WildcardOptions]'IgnoreCase, CultureInvariant'
    $including = @($Include | ForEach-Object { [WildcardPattern]::new($_, $options) })
    $excluding = @($Exclude | ForEach-Object { [WildcardPattern]::new($_, $options) })
    $seen = [HashSet[string]]::new((Get-PathComparer))
    $found = [List[object]]::new()

    foreach ($entry in $Path) {
        $named = Test-Path -LiteralPath $entry -PathType Leaf
        if ($named) {
            $root = [Path]::GetDirectoryName($entry)
            $files = @([FileInfo]::new($entry))
        }
        elseif (Test-Path -LiteralPath $entry -PathType Container) {
            $root = [Path]::TrimEndingDirectorySeparator([Path]::GetFullPath($entry))
            $search = @{
                File        = $true
                Filter      = '*.Tests.ps1'
                Force       = $true
                LiteralPath = $entry
                Recurse     = $true
            }
            $files = @(Get-ChildItem @search)
        }
        else {
            throw "There is no file or folder at '$entry'."
        }

        foreach ($file in $files) {
            $leaf = $file.Name -replace '\.Tests\.ps1\z'
            $listed = Test-WildcardMatch -Pattern $including -Text $leaf
            $wanted = $including.Count -eq 0 -or $listed
            $unwanted = Test-WildcardMatch -Pattern $excluding -Text $leaf
            $chosen = $named -or ($wanted -and -not $unwanted)
            if (-not $chosen -or -not $seen.Add($file.FullName)) {
                continue
            }

            $relative = [Path]::GetRelativePath($root, $file.FullName)
            $name = $relative -replace '\.Tests\.ps1\z' -replace '\.ps1\z'
            $found.Add([PSCustomObject]@{
                    Folder = $named ? $null : $root
                    Name   = $name.Replace('\', '/')
                    Path   = $file.FullName
                    Size   = $file.Length
                })
        }
    }

    $found.Sort([Comparison[object]] { param($a, $b) [string]::CompareOrdinal($a.Path, $b.Path) })
    Write-Output $found
}
