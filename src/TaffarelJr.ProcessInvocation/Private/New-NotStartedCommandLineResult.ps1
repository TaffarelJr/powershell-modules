using namespace System.Diagnostics.CodeAnalysis

function New-NotStartedCommandLineResult {
    <#
    .SYNOPSIS
        Returns the result of a command that could not be started.
    .DESCRIPTION
        Not exported. Started is false, ExitCode is 127, the shell's own
        "command not found", and the reason is in ErrorOutput, where a shell
        would write it.
    .PARAMETER Reason
        Why the command could not be started, one string for each line. Empty
        and blank lines are dropped; when none is left the reason is "no
        reason was given".
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult, as
        New-CommandLineResult makes it.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Builds an object in memory; nothing outside the process changes.')]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Reason
    )

    $lines = @($Reason | Where-Object { $_ -match '\S' })
    if ($lines.Count -eq 0) {
        $lines = @('no reason was given')
    }

    return New-CommandLineResult -Started $false -ExitCode 127 -ErrorOutput $lines
}
