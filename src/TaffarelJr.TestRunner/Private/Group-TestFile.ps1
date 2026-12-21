using namespace System.Collections.Generic

function Group-TestFile {
    <#
    .SYNOPSIS
        Groups test files into the units that are scheduled, and orders them.
    .DESCRIPTION
        A unit is one file, or the files of one collection, which run one after
        another in the order the settings list them. A unit that holds a file
        listed as exclusive is exclusive. Units come largest first, by the size
        of their files, so a long file does not start last.

        Each file gets the time limit it runs under: the seconds the settings
        give that file, else -TimeoutSeconds when the caller gave it, else the
        folder's default in the settings, else -TimeoutSeconds.
    .PARAMETER File
        Files from Find-TestFile.
    .PARAMETER Setting
        Settings from Get-TestSetting.
    .PARAMETER TimeoutSeconds
        The time limit a caller gave, or the default one.
    .PARAMETER TimeoutGiven
        Whether the caller gave -TimeoutSeconds.
    .OUTPUTS
        Exclusive (bool), Size (bytes) and File: objects with Name, Path, Size
        and TimeoutSeconds.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [object[]]$File,

        [AllowEmptyCollection()]
        [object[]]$Setting = @(),

        [Parameter(Mandatory)]
        [int]$TimeoutSeconds,

        [switch]$TimeoutGiven
    )

    $comparer = Get-PathComparer
    $byFolder = [Dictionary[string, object]]::new($comparer)
    foreach ($entry in $Setting) {
        $byFolder[$entry.Folder] = $entry
    }

    $prepared = [Dictionary[string, object]]::new($comparer)
    $exclusive = [HashSet[string]]::new($comparer)
    foreach ($entry in $File) {
        $own = $null
        $found = $null -ne $entry.Folder -and $byFolder.TryGetValue($entry.Folder, [ref]$own)
        $seconds = $TimeoutSeconds
        $given = 0
        if ($found -and $own.Timeouts.TryGetValue($entry.Path, [ref]$given)) {
            $seconds = $given
        }
        elseif ($found -and -not $TimeoutGiven -and $null -ne $own.TimeoutSeconds) {
            $seconds = $own.TimeoutSeconds
        }

        if ($found -and $own.Exclusive.Contains($entry.Path)) {
            $null = $exclusive.Add($entry.Path)
        }

        $prepared[$entry.Path] = [PSCustomObject]@{
            Name           = $entry.Name
            Path           = $entry.Path
            Size           = $entry.Size
            TimeoutSeconds = $seconds
        }
    }

    $units = [List[object]]::new()
    $claimed = [HashSet[string]]::new($comparer)
    foreach ($entry in $Setting) {
        foreach ($collection in $entry.Collections) {
            $members = [List[object]]::new()
            foreach ($path in $collection.File) {
                if ($prepared.ContainsKey($path)) {
                    $members.Add($prepared[$path])
                    $null = $claimed.Add($path)
                }
            }

            if ($members.Count -gt 0) {
                $units.Add($members.ToArray())
            }
        }
    }

    foreach ($path in $prepared.Keys) {
        if (-not $claimed.Contains($path)) {
            $units.Add(@($prepared[$path]))
        }
    }

    $items = [List[object]]::new()
    foreach ($unit in $units) {
        $size = [long]0
        $alone = $false
        foreach ($member in $unit) {
            $size += $member.Size
            $alone = $alone -or $exclusive.Contains($member.Path)
        }

        $items.Add([PSCustomObject]@{
                Exclusive = $alone
                Size      = $size
                File      = $unit
            })
    }

    $items.Sort([Comparison[object]] {
            param($a, $b)
            $bySize = $b.Size.CompareTo($a.Size)
            if ($bySize -ne 0) {
                return $bySize
            }

            return [string]::CompareOrdinal($a.File[0].Path, $b.File[0].Path)
        })
    Write-Output $items
}
