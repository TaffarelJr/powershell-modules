using namespace System.Globalization

function Show-TestSummary {
    <#
    .SYNOPSIS
        Shows how the run ended: the files that did not pass, by name, then the
        files, the cases and the time.
    .DESCRIPTION
        The files that did not pass are listed again at the end, so that a long
        run does not bury them. The time of the run is shown beside the time
        the files took one after another, which is what running them side by
        side saved.
    .PARAMETER Total
        The run's counts, from Get-TestRunTotal.
    .PARAMETER Result
        The results of every file.
    .PARAMETER Duration
        How long the run took.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Total,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Result,

        [Parameter(Mandatory)]
        [timespan]$Duration
    )

    $unpassed = @($Result | Where-Object { $_.Verdict -notin 'Passed', 'Skipped' })
    if ($unpassed.Count -gt 0) {
        Show-Failure "$($unpassed.Count) of $($Result.Count) files did not pass:"
        Push-Indent
        try {
            foreach ($file in $unpassed) {
                Show-Detail "$($file.Name) - $($file.Verdict): $($file.Reason)"
            }
        }
        finally {
            Pop-Indent
        }
    }
    else {
        Show-Success "All $($Result.Count) files passed."
    }

    $files = foreach ($verdict in Get-TestVerdict) {
        $count = $Total.Verdicts.$verdict
        if ($count -gt 0) {
            "$count $($verdict.ToLowerInvariant())"
        }
    }

    $summed = ($Result | Measure-Object -Property Seconds -Sum).Sum
    $culture = [CultureInfo]::InvariantCulture
    $took = $Duration.TotalSeconds.ToString('0.0', $culture)
    $together = ([double]$summed).ToString('0.0', $culture)
    Show-Info "Files: $($files -join ', ')"
    Show-Info "Cases: $($Total.CasesPassed) passed, $($Total.CasesFailed) failed"
    Show-Info "Time: $took s, where the files took $together s one after another"
}
