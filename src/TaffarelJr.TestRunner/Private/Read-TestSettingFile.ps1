using namespace System
using namespace System.Collections.Generic
using namespace System.IO

function Read-TestSettingFile {
    <#
    .SYNOPSIS
        Reads a folder's TestSettings.psd1, and refuses it, whole, when anything
        in it is wrong.
    .DESCRIPTION
        The file is a data file, so nothing in it runs. Every problem found is
        named in the one error, so that a run is refused once, with the list,
        before any file starts. A folder with no settings file returns nothing.
    .PARAMETER Folder
        Full path of a folder that tests are searched in.
    .OUTPUTS
        Folder; TimeoutSeconds, or $null when the file sets none; Timeouts, the
        seconds for each full path; Collections, objects with a Name and the
        full paths in File, in the order listed; and Exclusive, the full paths
        that run alone.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [string]$Folder
    )

    $path = Join-Path -Path $Folder -ChildPath 'TestSettings.psd1'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        return
    }

    try {
        $data = Import-PowerShellDataFile -LiteralPath $path
    }
    catch {
        throw "TestSettings.psd1 in '$Folder' could not be read: $($_.Exception.Message)"
    }

    $comparer = Get-PathComparer
    $problems = [List[string]]::new()
    $isTimeout = { param($Value) $Value -is [int] -and $Value -ge 1 -and $Value -le 86400 }
    $isTable = { param($Value) $Value -is [hashtable] }
    $sortKey = { [string]$_ }
    $known = 'Collections', 'Exclusive', 'TimeoutSeconds', 'Timeouts'
    $unknown = $data.PSBase.Keys | Where-Object { $known -notcontains $_ } | Sort-Object $sortKey
    foreach ($key in $unknown) {
        $problems.Add("'$key' is not a setting; the settings are $($known -join ', ')")
    }

    $timeout = $null
    if ($data.ContainsKey('TimeoutSeconds')) {
        $timeout = $data['TimeoutSeconds']
        if (-not (& $isTimeout $timeout)) {
            $problems.Add('TimeoutSeconds is not a whole number of seconds from 1 to 86400')
        }
    }

    $timeouts = [Dictionary[string, int]]::new($comparer)
    if ($data.ContainsKey('Timeouts')) {
        $table = $data['Timeouts']
        if (-not (& $isTable $table)) {
            $problems.Add('Timeouts is not a table of file names and seconds')
            $table = @{}
        }

        foreach ($name in $table.PSBase.Keys | Sort-Object $sortKey) {
            try {
                $full = Resolve-TestSettingFile -Folder $Folder -Name $name
            }
            catch {
                $problems.Add("Timeouts: $($_.Exception.Message)")
                continue
            }

            if (& $isTimeout $table[$name]) {
                $timeouts[$full] = $table[$name]
            }
            else {
                $problems.Add("Timeouts: '$name' is not a whole number of seconds from 1 to 86400")
            }
        }
    }

    $collections = [List[object]]::new()
    $listedIn = [Dictionary[string, List[string]]]::new($comparer)
    if ($data.ContainsKey('Collections')) {
        $table = $data['Collections']
        if (-not (& $isTable $table)) {
            $problems.Add('Collections is not a table of collection names and file lists')
            $table = @{}
        }

        foreach ($name in $table.PSBase.Keys | Sort-Object $sortKey) {
            if ($name -isnot [string] -or [string]::IsNullOrWhiteSpace($name)) {
                $problems.Add("Collections: a collection is named by a string, not '$name'")
                continue
            }

            $listed = @($table[$name])
            if ($listed.Count -eq 0) {
                $problems.Add("Collections: '$name' lists no file")
                continue
            }

            $members = [List[string]]::new()
            foreach ($entry in $listed) {
                try {
                    $full = Resolve-TestSettingFile -Folder $Folder -Name $entry
                }
                catch {
                    $problems.Add("Collections: in '$name', $($_.Exception.Message)")
                    continue
                }

                if (-not $listedIn.ContainsKey($full)) {
                    $listedIn[$full] = [List[string]]::new()
                }

                $listedIn[$full].Add($name)
                $members.Add($full)
            }

            $collections.Add([PSCustomObject]@{ Name = $name; File = $members.ToArray() })
        }

        foreach ($full in $listedIn.Keys) {
            if ($listedIn[$full].Count -gt 1) {
                $where = $listedIn[$full] -join ', '
                $relative = [Path]::GetRelativePath($Folder, $full)
                $problems.Add("Collections: '$relative' is listed more than once, in $where")
            }
        }
    }

    $exclusive = [HashSet[string]]::new($comparer)
    if ($data.ContainsKey('Exclusive')) {
        foreach ($entry in @($data['Exclusive'])) {
            try {
                $null = $exclusive.Add((Resolve-TestSettingFile -Folder $Folder -Name $entry))
            }
            catch {
                $problems.Add("Exclusive: $($_.Exception.Message)")
            }
        }
    }

    if ($problems.Count -gt 0) {
        $list = $problems | ForEach-Object { "  - $_" }
        $text = $list -join [Environment]::NewLine
        throw "TestSettings.psd1 in '$Folder' is not valid:$([Environment]::NewLine)$text"
    }

    return [PSCustomObject]@{
        Folder         = $Folder
        TimeoutSeconds = $timeout
        Timeouts       = $timeouts
        Collections    = $collections.ToArray()
        Exclusive      = $exclusive
    }
}
