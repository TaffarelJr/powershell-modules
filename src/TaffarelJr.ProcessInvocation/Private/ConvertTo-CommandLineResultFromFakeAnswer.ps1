using namespace System.Collections

function ConvertTo-CommandLineResultFromFakeAnswer {
    <#
    .SYNOPSIS
        Turns the answer a fake gave into the result of a command line.
    .DESCRIPTION
        Not exported. The result is the one a real call returns, and the
        text is split into lines as a real process's text is: a line ends at
        CRLF, CR or LF, a trailing line break adds no empty line, and an
        array's elements are lines.

        The answer's keys are all optional, and match without regard to case
        in any kind of dictionary. Output and ErrorOutput are text, ExitCode
        is 0, Started is true and TimedOut is false. A command that did not
        start has its ErrorOutput as the reason, or the usual one, with the
        credential a URL in it carries hidden, and exit code 127. A timeout is
        exit code 124 whatever ExitCode says.

        An answer no real call could have is refused: a timeout for a call that
        gave no -TimeoutSeconds, and Output from a command that did not start.
        So is one that is not a dictionary, and $null is not one.
    .PARAMETER Request
        The request the fake answered, as New-CommandLineRequest makes it.
    .PARAMETER Answer
        What the fake returned: Output, ErrorOutput, ExitCode, Started and
        TimedOut.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult, as
        New-CommandLineResult makes it.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Request,

        [Parameter(Mandatory)]
        [AllowNull()]
        [object]$Answer
    )

    if ($Answer -isnot [IDictionary]) {
        $type = $null -eq $Answer ? 'nothing' : $Answer.GetType().FullName
        throw "A fake must answer with a dictionary, not with $type."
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
        if ($output.Count -gt 0) {
            throw 'A fake answered Output for a command that did not start, which a real call cannot do. ' +
                'Give the reason as ErrorOutput.'
        }

        $reason = @($errors | Where-Object { $_ -match '\S' })
        if ($reason.Count -eq 0) {
            $reason = "'$($Request.Command)' is not a program on PATH, and not the path to one."
        }

        return New-NotStartedCommandLineResult -Reason @($reason | Hide-UrlCredential)
    }

    $timedOut = $fields.Contains('TimedOut') -and [bool]$fields['TimedOut']
    if ($timedOut -and $null -eq $Request.TimeoutSeconds) {
        throw 'A fake answered TimedOut for a call that gave no -TimeoutSeconds, which a real call cannot do.'
    }

    $exitCode = 0
    if ($timedOut) {
        $exitCode = 124
    }
    elseif ($fields.Contains('ExitCode')) {
        $exitCode = [int]$fields['ExitCode']
    }


    $result = @{
        Started     = $true
        ExitCode    = $exitCode
        Output      = $output
        ErrorOutput = $errors
        TimedOut    = $timedOut
    }

    return New-CommandLineResult @result
}
