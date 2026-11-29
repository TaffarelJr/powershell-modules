using namespace System.Collections.Generic
using namespace System.Management.Automation

function ConvertTo-CommandLineResult {
    <#
    .SYNOPSIS
        Returns what a command printed and its exit code as one result.
    .DESCRIPTION
        Not exported. Output is always an array of lines, never a bare string
        or $null: one line stays an array, and a command that printed nothing
        gives an empty one. Anything on the error stream was written to stderr,
        and an error record is read by its message, so a blank line does not
        read as its exception's type name. Without -SeparateStderr, stderr
        stays in Output, in the order it arrived.
    .PARAMETER Item
        What the command wrote: strings, and error records for stderr.
    .PARAMETER ExitCode
        The exit code the command ended with.
    .PARAMETER SeparateStderr
        Puts stderr in ErrorOutput instead of Output.
    .OUTPUTS
        A hashtable with Started (true), ExitCode, Output, ErrorOutput and
        TimedOut (false).
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [AllowNull()]
        [AllowEmptyCollection()]
        [object[]]$Item,

        [Parameter(Mandatory)]
        [int]$ExitCode,

        [switch]$SeparateStderr
    )

    $stdout = [List[string]]::new()
    $stderr = [List[string]]::new()
    foreach ($entry in $Item) {
        $isError = $entry -is [ErrorRecord]
        $text = if ($isError) { $entry.Exception.Message } else { "$entry" }
        if ($SeparateStderr -and $isError) {
            $stderr.Add($text)
        }
        else {
            $stdout.Add($text)
        }
    }

    return @{
        Started     = $true
        ExitCode    = $ExitCode
        Output      = $stdout.ToArray()
        ErrorOutput = $stderr.ToArray()
        TimedOut    = $false
    }
}
