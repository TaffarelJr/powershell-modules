function Get-MaskPattern {
    <#
    .SYNOPSIS
        Returns the regular expression that finds every value to hide, or
        nothing when there is none.
    .DESCRIPTION
        Not exported. A value of fewer than four characters is left out:
        hiding it would garble the text and protect nothing real. The others
        are matched exactly, as the text they are and not as a pattern, and
        the longest first, so a value that holds another is hidden whole.
    .PARAMETER Mask
        The values, as strings, from ConvertTo-MaskList.
    .OUTPUTS
        A [regex], or nothing when no value is long enough to hide.
    #>
    [CmdletBinding()]
    [OutputType([regex])]
    param(
        [AllowNull()]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Mask
    )

    $values = @($Mask | Where-Object { $_.Length -ge 4 })
    if ($values.Count -eq 0) {
        return
    }

    $longestFirst = @($values | Sort-Object -Property Length -Descending)
    $escaped = @($longestFirst | ForEach-Object { [regex]::Escape($_) })
    return [regex]::new($escaped -join '|')
}
