using namespace System.Collections

function ConvertTo-CommandLineResultFromInterceptorAnswer {
    <#
    .SYNOPSIS
        Turns the answer an interceptor gave into the result of a command line.
    .DESCRIPTION
        Not exported. The result has the keys a real call returns, and the
        text is split into lines as a real process's text is: a line ends at
        CRLF, CR or LF, a trailing line break adds no empty line, and an
        array's elements are lines.

        The answer's keys are all optional, and match without regard to case
        in any kind of dictionary. Output and ErrorOutput are text, ExitCode
        is 0, Started is true and TimedOut is false. A command that
        did not start has its Output as the reason, or the usual one, with the
        credential a URL in it carries hidden, and exit code 127. A timeout is
        exit code 124 whatever ExitCode says, and only a call that gave
        -TimeoutSeconds can have one: for any other the answer is refused, as
        it is when it is not a dictionary.

        Without -SeparateStderr, ErrorOutput is appended to Output, since a
        real call merges the two. The order they arrived in is not known here,
        so all of stdout comes first.
    .PARAMETER Request
        The request the interceptor answered, as New-CommandLineRequest makes
        it.
    .PARAMETER Answer
        What the interceptor returned: Output, ErrorOutput, ExitCode, Started
        and TimedOut.
    .OUTPUTS
        A hashtable with Started, ExitCode, Output (string[]), ErrorOutput
        (string[]) and TimedOut.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Request,

        [Parameter(Mandatory)]
        [AllowNull()]
        [object]$Answer
    )

    if ($Answer -isnot [IDictionary]) {
        $type = $null -eq $Answer ? 'nothing' : $Answer.GetType().FullName
        throw "An interceptor must answer with a dictionary, or with `$null to decline, not with $type."
    }

    $fields = @{}
    foreach ($pair in $Answer.GetEnumerator()) {
        $fields[[string]$pair.Key] = $pair.Value
    }

    $outputText = $fields.Contains('Output') ? (@($fields['Output']) -join "`n") : ''
    $errorText = $fields.Contains('ErrorOutput') ? (@($fields['ErrorOutput']) -join "`n") : ''
    $output = @(Split-CommandLineOutputLine -Text $outputText)
    $errors = @(Split-CommandLineOutputLine -Text $errorText)

    if ($fields.Contains('Started') -and -not $fields['Started']) {
        $reason = @($output | Where-Object { $_ -match '\S' })
        if ($reason.Count -eq 0) {
            $reason = "'$($Request.Command)' is not a command on PATH, and not the path to one."
        }

        return Get-NotStartedResult -Reason @($reason | Hide-UrlCredential)
    }

    $timedOut = $fields.Contains('TimedOut') -and [bool]$fields['TimedOut']
    if ($timedOut -and $null -eq $Request.TimeoutSeconds) {
        throw 'An interceptor answered TimedOut for a call that gave no -TimeoutSeconds, which a real call cannot do.'
    }

    $exitCode = 0
    if ($timedOut) {
        $exitCode = 124
    }
    elseif ($fields.Contains('ExitCode')) {
        $exitCode = [int]$fields['ExitCode']
    }

    if (-not $Request.SeparateStderr) {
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
