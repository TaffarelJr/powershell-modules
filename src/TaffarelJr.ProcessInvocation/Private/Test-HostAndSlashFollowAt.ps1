function Test-HostAndSlashFollowAt {
    <#
    .SYNOPSIS
        Says whether a host, an optional port and a slash follow the @ at an
        index.
    .DESCRIPTION
        Not exported. The test that tells TOKEN@HOST/OWNER/REPO from an e-mail
        address. The host is a bracketed address (an IPv6 literal) or a run of
        characters that holds no white space, slash, colon, @ or opening
        bracket. A colon after it must be followed by digits. The slash then
        ends it.
    .PARAMETER Char
        The characters of the text.
    .PARAMETER At
        The index of the @.
    .PARAMETER NextBracketEnd
        For each index, the first ] or white space at or after it, or the
        length of the text, as Get-UrlCredentialLookupTable tabulates it.
        Looking the end of a bracketed address up keeps a long run of @[ from
        costing a scan each.
    .OUTPUTS
        [bool]
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [char[]]$Char,

        [Parameter(Mandatory)]
        [int]$At,

        [Parameter(Mandatory)]
        [int[]]$NextBracketEnd
    )

    $count = $Char.Length
    $start = $At + 1
    $hostEnd = $start
    if ($start -lt $count -and $Char[$start] -ceq '[') {
        $hostEnd = $NextBracketEnd[$start + 1]
        if ($hostEnd -ge $count -or $Char[$hostEnd] -cne ']') {
            return $false
        }

        $hostEnd++
    }
    else {
        while ($hostEnd -lt $count -and -not [char]::IsWhiteSpace($Char[$hostEnd]) -and
            $Char[$hostEnd] -cnotin '/', ':', '@', '[') {
            $hostEnd++
        }

        if ($hostEnd -eq $start) {
            return $false
        }
    }

    $slash = $hostEnd
    if ($slash -lt $count -and $Char[$slash] -ceq ':') {
        $slash++
        while ($slash -lt $count -and [char]::IsDigit($Char[$slash])) {
            $slash++
        }

        if ($slash -eq $hostEnd + 1) {
            return $false
        }
    }

    return $slash -lt $count -and $Char[$slash] -ceq '/'
}
