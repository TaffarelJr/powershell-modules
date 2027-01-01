using namespace System.Diagnostics.CodeAnalysis

function New-CommandLineResult {
    <#
    .SYNOPSIS
        Returns the result of a command line: what
        Invoke-TolerantCommandLine gives its caller.
    .DESCRIPTION
        Not exported. Every result is made here, a real call's and a fake's, so
        they have the same properties. Ok is worked out from the others: the
        command started, finished in time, and exited 0.

        The type is a name on an object, not a class: each runspace that
        imports the module would have a class of its own, and one's objects
        would not be the other's type.
    .PARAMETER Started
        Whether the command could be run at all.
    .PARAMETER ExitCode
        The command's exit code, 127 for one that did not start, or 124 for one
        that timed out.
    .PARAMETER Output
        The lines the command wrote to stdout.
    .PARAMETER ErrorOutput
        The lines the command wrote to stderr, or the reason it did not start.
    .PARAMETER TimedOut
        Whether the command was killed because its time was up.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Builds an object in memory; nothing outside the process changes.')]
    param(
        [Parameter(Mandatory)]
        [bool]$Started,

        [Parameter(Mandatory)]
        [int]$ExitCode,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Output = @(),

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$ErrorOutput = @(),

        [bool]$TimedOut = $false
    )

    return [PSCustomObject]@{
        PSTypeName  = 'TaffarelJr.ProcessInvocation.CommandLineResult'
        Ok          = $Started -and -not $TimedOut -and $ExitCode -eq 0
        Started     = $Started
        ExitCode    = $ExitCode
        Output      = $Output
        ErrorOutput = $ErrorOutput
        TimedOut    = $TimedOut
    }
}
