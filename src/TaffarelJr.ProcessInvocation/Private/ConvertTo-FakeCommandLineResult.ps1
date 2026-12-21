using namespace System.Collections

function ConvertTo-FakeCommandLineResult {
    <#
    .SYNOPSIS
        Turns the answer a test arranged into the result of a command line.
    .DESCRIPTION
        Not exported. The result has the keys a real call returns, and the
        text is split into lines as a real process's text is: a line ends at
        CRLF, CR or LF, a trailing line break adds no empty line, and an
        array's elements are lines.

        The answer's keys are all optional. Output and ErrorOutput are text,
        ExitCode is 0, Started is true and TimedOut is false. A command that
        did not start has its Output as the reason, or the usual one, and exit
        code 127. A timeout is exit code 124 whatever ExitCode says.

        Without -SeparateStderr, ErrorOutput is appended to Output, since a
        real call merges the two. The order they arrived in is not known here,
        so all of stdout comes first.
    .PARAMETER Command
        The command as the caller gave it, for the reason a command that did not
        start gives when the answer names none.
    .PARAMETER Answer
        What the test arranged: Output, ErrorOutput, ExitCode, Started and
        TimedOut.
    .PARAMETER SeparateStderr
        Keeps ErrorOutput apart instead of appending it to Output.
    .OUTPUTS
        A hashtable with Started, ExitCode, Output (string[]), ErrorOutput
        (string[]) and TimedOut.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [Parameter(Mandatory)]
        [IDictionary]$Answer,

        [switch]$SeparateStderr
    )

    $output = @(Split-CommandLineOutputLine -Text (@($Answer['Output']) -join "`n"))
    $errors = @(Split-CommandLineOutputLine -Text (@($Answer['ErrorOutput']) -join "`n"))

    if ($Answer.Contains('Started') -and -not $Answer['Started']) {
        $reason = $output
        if ($reason.Count -eq 0) {
            $reason = "'$Command' is not a command on PATH, and not the path to one."
        }

        return Get-NotStartedResult -Reason $reason
    }

    $timedOut = $Answer.Contains('TimedOut') -and [bool]$Answer['TimedOut']
    $exitCode = 0
    if ($timedOut) {
        $exitCode = 124
    }
    elseif ($Answer.Contains('ExitCode')) {
        $exitCode = [int]$Answer['ExitCode']
    }

    if (-not $SeparateStderr) {
        $output = $output + $errors
        $errors = @()
    }

    return @{
        Started     = $true
        ExitCode    = $exitCode
        Output      = [string[]]$output
        ErrorOutput = [string[]]$errors
        TimedOut    = $timedOut
    }
}
