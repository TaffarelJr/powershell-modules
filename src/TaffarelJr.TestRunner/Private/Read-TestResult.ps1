function Read-TestResult {
    <#
    .SYNOPSIS
        Turns what a worker saw of one test file into its result: a verdict, the
        reason for it, and the cases counted.
    .DESCRIPTION
        The verdict is the first that holds of these:

        NotStarted  the file could not be run at all.
        TimedOut    it was still running at the time limit and was stopped.
        Errored     it ended without TestKit's closing counts; ran no
                    assertion and did not say why; or exited with a code that
                    is not its number of failed cases, at most 255.
        Skipped     it skipped itself, with a reason.
        Failed      a case failed.
        Passed      anything else.

        A file that exits cleanly without having reached its closing counts
        has not passed, whatever its exit code says.
    .PARAMETER Record
        What the worker emitted for the file: Item, Started, ExitCode,
        TimedOut, Output, ErrorOutput, Seconds and Failure.
    .PARAMETER TimeoutSeconds
        The time limit the file ran under, for the reason given on a timeout.
    .OUTPUTS
        Name, Path, Verdict, Reason (empty for a plain pass), Passed and Failed
        (the cases), ExitCode, Seconds, Output and ErrorOutput.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Record,

        [Parameter(Mandatory)]
        [int]$TimeoutSeconds
    )

    $output = [string[]]@($Record.Output)
    $summary = Get-TestSummary -Output $output
    $passed = if ($summary) { $summary.Passed } else { 0 }
    $failed = if ($summary) { $summary.Failed } else { 0 }
    $exitCode = $Record.ExitCode
    $expected = [Math]::Min($failed, 255)
    $noCases = $passed + $failed -eq 0
    $verdict = 'Passed'
    $reason = ''

    if (-not $Record.Started) {
        $verdict = 'NotStarted'
        $reason = $Record.Failure ?? ($output -join ' ')
    }
    elseif ($Record.TimedOut) {
        $verdict = 'TimedOut'
        $reason = "still running after $TimeoutSeconds s, so it was stopped"
    }
    elseif (-not $summary) {
        $verdict = 'Errored'
        $reason = "it ended with exit code $exitCode before printing its counts"
    }
    elseif ($noCases -and $null -eq $summary.Skipped -and -not $summary.AllowedEmpty) {
        $verdict = 'Errored'
        $reason = 'no assertion ran'
    }
    elseif ($exitCode -ne $expected) {
        $verdict = 'Errored'
        $reason = "it exited with code $exitCode, but its counts say $failed failed, " +
        "which is code $expected"
    }
    elseif ($null -ne $summary.Skipped) {
        $verdict = 'Skipped'
        $reason = $summary.Skipped
    }
    elseif ($failed -gt 0) {
        $verdict = 'Failed'
        $reason = "$failed of $($passed + $failed) cases failed"
    }
    elseif ($summary.AllowedEmpty) {
        $reason = 'checks run by other means'
    }

    return [PSCustomObject]@{
        Name        = $Record.Item.Name
        Path        = $Record.Item.Path
        Verdict     = $verdict
        Reason      = $reason
        Passed      = $passed
        Failed      = $failed
        ExitCode    = $exitCode
        Seconds     = $Record.Seconds
        Output      = $output
        ErrorOutput = [string[]]@($Record.ErrorOutput)
    }
}
