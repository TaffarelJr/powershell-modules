using namespace System.Collections.Generic

function Find-UrlCredentialSpan {
    <#
    .SYNOPSIS
        Finds the credentials a URL carries in text, as the start of each and
        the index of the @ that ends it.
    .DESCRIPTION
        Not exported. A credential starts at the earliest position where one
        of three rules matches, and the next search starts after its @. As
        one regular expression the rules are

            (?s)[^/:]*:(?!//)(?:(?!://).)*@
            | (?<=://)[^/:]+@
            | (?<![^\s,;])[^\s/:]+@(?=(?:\[[^\]\s]*\]|[^\s/:@\[]+)(?::\d+)?/)

        that is, USER:PASSWORD@, a user name or token alone after "://", and,
        in text with no scheme, a token alone at the start of a word whose @ a
        host and a slash follow. Each ends at the last @ it can reach, so a
        password may hold an @. The tables of Get-UrlCredentialLookupTable
        answer each rule in constant time.
    .PARAMETER Text
        The text to search.
    .OUTPUTS
        One object for each credential, in order, with Start (where it starts)
        and End (the index of its @). Nothing when there is none.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Text
    )

    $lastAt = $Text.LastIndexOf([char]'@')
    if ($lastAt -lt 0) {
        return
    }

    $table = Get-UrlCredentialLookupTable -Text $Text
    $chars = $table.Chars
    $count = $table.Count
    $isScheme = $table.IsScheme
    $nextScheme = $table.NextScheme
    $nextSeparator = $table.NextSeparator
    $nextTokenEnd = $table.NextTokenEnd
    $previousAt = $table.PreviousAt
    $previousHostAt = $table.PreviousHostAt

    $spans = [List[object]]::new()
    $start = 0
    while ($start -lt $lastAt) {
        $end = -1
        $colon = $nextSeparator[$start]
        if ($colon -lt $count -and $chars[$colon] -ceq ':' -and -not $isScheme[$colon]) {
            $at = $previousAt[$nextScheme[$colon + 1]]
            if ($at -gt $colon) {
                $end = $at
            }
        }

        if ($end -lt 0 -and $start -ge 3 -and $isScheme[$start - 3]) {
            $at = $previousAt[$colon]
            if ($at -gt $start) {
                $end = $at
            }
        }

        if ($end -lt 0 -and ($start -eq 0 -or [char]::IsWhiteSpace($chars[$start - 1]) -or
                $chars[$start - 1] -cin ',', ';')) {
            $at = $previousHostAt[$nextTokenEnd[$start]]
            if ($at -gt $start) {
                $end = $at
            }
        }

        if ($end -lt 0) {
            $start++
            continue
        }

        $spans.Add([PSCustomObject]@{ Start = $start; End = $end })
        $start = $end + 1
    }

    Write-Output $spans
}
