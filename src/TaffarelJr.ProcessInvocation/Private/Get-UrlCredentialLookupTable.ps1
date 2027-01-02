function Get-UrlCredentialLookupTable {
    <#
    .SYNOPSIS
        Indexes text so that each rule for a URL credential can be answered at
        any position in constant time.
    .DESCRIPTION
        Not exported. The rules are regular expressions that a regex engine
        runs in time quadratic in the text, which a long line of output would
        make slow. Each table here answers one question about a position, in
        one lookup:

        - IsScheme: whether "://" starts there.
        - NextScheme: the first position at or after it where "://" starts, or
          the length of the text when none does.
        - NextSeparator: the first / or : at or after it, or the length.
        - NextTokenEnd: the first / or : or white space at or after it, or the
          length.
        - NextBracketEnd: the first ] or white space at or after it, or the
          length.
        - PreviousAt: the index of the last @ before it, or -1.
        - PreviousHostAt: the index of the last @ before it that a host and a
          slash follow, or -1.

        Every table has one more entry than the text has characters, so a
        position one past the end can be asked about.
    .PARAMETER Text
        The text to index.
    .OUTPUTS
        An object with the characters of the text (Chars), their number
        (Count) and every table but NextBracketEnd, which only
        Test-HostAndSlashFollowAt reads.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Text
    )

    $chars = $Text.ToCharArray()
    $count = $chars.Length
    $isScheme = [bool[]]::new($count + 1)
    $scheme = $Text.IndexOf('://', [StringComparison]::Ordinal)
    while ($scheme -ge 0) {
        $isScheme[$scheme] = $true
        $scheme = $Text.IndexOf('://', $scheme + 1, [StringComparison]::Ordinal)
    }

    $nextScheme = [int[]]::new($count + 1)
    $nextSeparator = [int[]]::new($count + 1)
    $nextTokenEnd = [int[]]::new($count + 1)
    $nextBracketEnd = [int[]]::new($count + 1)
    $nextScheme[$count] = $count
    $nextSeparator[$count] = $count
    $nextTokenEnd[$count] = $count
    $nextBracketEnd[$count] = $count
    for ($index = $count - 1; $index -ge 0; $index--) {
        $char = $chars[$index]
        $separator = $char -ceq '/' -or $char -ceq ':'
        $nextScheme[$index] = if ($isScheme[$index]) { $index } else { $nextScheme[$index + 1] }
        $nextSeparator[$index] = if ($separator) { $index } else { $nextSeparator[$index + 1] }
        $isWhiteSpace = [char]::IsWhiteSpace($char)
        $tokenEnd = $separator -or $isWhiteSpace
        $nextTokenEnd[$index] = if ($tokenEnd) { $index } else { $nextTokenEnd[$index + 1] }
        $bracketEnd = $char -ceq ']' -or $isWhiteSpace
        $nextBracketEnd[$index] = if ($bracketEnd) { $index } else { $nextBracketEnd[$index + 1] }
    }

    $previousAt = [int[]]::new($count + 1)
    $previousHostAt = [int[]]::new($count + 1)
    $previousAt[0] = -1
    $previousHostAt[0] = -1
    for ($index = 0; $index -lt $count; $index++) {
        $previousAt[$index + 1] = $previousAt[$index]
        $previousHostAt[$index + 1] = $previousHostAt[$index]
        if ($chars[$index] -cne '@') {
            continue
        }

        $previousAt[$index + 1] = $index
        if (Test-HostAndSlashFollowAt -Char $chars -At $index -NextBracketEnd $nextBracketEnd) {
            $previousHostAt[$index + 1] = $index
        }
    }

    return [PSCustomObject]@{
        Chars          = $chars
        Count          = $count
        IsScheme       = $isScheme
        NextScheme     = $nextScheme
        NextSeparator  = $nextSeparator
        NextTokenEnd   = $nextTokenEnd
        PreviousAt     = $previousAt
        PreviousHostAt = $previousHostAt
    }
}
