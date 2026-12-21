using namespace System.Globalization

function Show-TestFileResult {
    <#
    .SYNOPSIS
        Shows one file's result: a line for it, and under a file that did not
        pass everything it printed except its passing cases.
    .DESCRIPTION
        A failing case is shown as a failure and any other line as a detail, so
        what a file printed about its own failure is never hidden. The closing
        counts are left out, since the line above them says as much. What a file
        wrote to its error stream is shown with it even when it passed.
    .PARAMETER Result
        A result from Read-TestResult.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Result
    )

    $seconds = $Result.Seconds.ToString('0.0', [CultureInfo]::InvariantCulture)
    $name = $Result.Name
    $unpassed = $Result.Verdict -notin 'Passed', 'Skipped'
    switch ($Result.Verdict) {
        'Passed' {
            $text = "$name - $($Result.Passed) passed in $seconds s"
            if ($Result.Reason) {
                $text = "$name - $($Result.Reason), in $seconds s"
            }

            Show-Success $text
        }
        'Skipped' {
            Show-Skip "$name - skipped: $($Result.Reason)"
        }
        default {
            Show-Failure "$name - $($Result.Verdict): $($Result.Reason) ($seconds s)"
        }
    }

    if (-not $unpassed -and $Result.ErrorOutput.Count -eq 0) {
        return
    }

    Push-Indent
    try {
        $lines = $unpassed ? $Result.Output : @()
        foreach ($line in $lines) {
            if ($line -match '^\s*FAIL - (?<text>.*)$') {
                Show-Failure $Matches['text']
            }
            elseif ($line -notmatch '^\s*ok - |^\d+ passed, \d+ failed$' -and $line.Trim()) {
                Show-Detail $line
            }
        }

        foreach ($line in $Result.ErrorOutput) {
            Show-Detail "stderr: $line"
        }
    }
    finally {
        Pop-Indent
    }
}
