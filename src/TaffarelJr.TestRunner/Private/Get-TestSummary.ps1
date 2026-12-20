function Get-TestSummary {
    <#
    .SYNOPSIS
        Finds the closing line of counts that TestKit prints, and says what it
        counted and what came before it.
    .DESCRIPTION
        The last line of the form "N passed, M failed" is the one. A skip and
        an empty file are marked by a line of their own just before it.
    .PARAMETER Output
        What the file printed, a line at a time.
    .OUTPUTS
        Nothing when no line is a summary. Otherwise Passed, Failed, Skipped (the
        reason, or $null), and AllowedEmpty.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Output
    )

    for ($index = $Output.Count - 1; $index -ge 0; $index--) {
        if ($Output[$index] -cnotmatch '^(?<passed>\d+) passed, (?<failed>\d+) failed$') {
            continue
        }

        $passed = [long]$Matches['passed']
        $failed = [long]$Matches['failed']
        $skipped = $null
        $allowedEmpty = $false
        for ($before = $index - 1; $before -ge 0 -and $passed + $failed -eq 0; $before--) {
            if ($Output[$before] -cmatch '^skipped - (?<reason>.*)$') {
                $skipped = $Matches['reason']
                break
            }

            if ($Output[$before] -ceq 'allowed empty - checks run by other means') {
                $allowedEmpty = $true
                break
            }
        }

        return [PSCustomObject]@{
            Passed       = $passed
            Failed       = $failed
            Skipped      = $skipped
            AllowedEmpty = $allowedEmpty
        }
    }
}
