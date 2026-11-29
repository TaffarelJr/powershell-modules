function Test-HostAfterAt {
    <#
    .SYNOPSIS
        Says whether a host, an optional port and a slash follow the @ at an
        index.
    .DESCRIPTION
        Not exported. The test that tells TOKEN@HOST/OWNER/REPO from an e-mail
        address. The host is a bracketed address (an IPv6 literal) or a run of
        characters that holds no white space, slash, colon, @ or bracket. A
        colon after it must be followed by digits. The slash then ends it.
    .PARAMETER Char
        The characters of the text.
    .PARAMETER At
        The index of the @.
    .OUTPUTS
        [bool]
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [char[]]$Char,

        [Parameter(Mandatory)]
        [int]$At
    )

    $count = $Char.Length
    $start = $At + 1
    $hostEnd = $start
    if ($start -lt $count -and $Char[$start] -ceq '[') {
        $hostEnd = $start + 1
        while ($hostEnd -lt $count -and $Char[$hostEnd] -cne ']' -and
            -not [char]::IsWhiteSpace($Char[$hostEnd])) {
            $hostEnd++
        }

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
