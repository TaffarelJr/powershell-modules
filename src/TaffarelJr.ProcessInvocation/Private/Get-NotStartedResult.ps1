function Get-NotStartedResult {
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
        The result as a hashtable with the same keys as
        Invoke-CommandLineProcess returns, and Started false.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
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

    return @{
        Started     = $false
        ExitCode    = 127
        Output      = [string[]]@()
        ErrorOutput = [string[]]$lines
        TimedOut    = $false
    }
}
