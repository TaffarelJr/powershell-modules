function Get-NotStartedResult {
    <#
    .SYNOPSIS
        Returns the result of a command that could not be started.
    .DESCRIPTION
        Not exported. Started is false, ExitCode is 127, the shell's own
        "command not found", and the reason is the only output.
    .PARAMETER Reason
        Why the command could not be started, one string for each line.
    .OUTPUTS
        The result as a hashtable with the same keys as
        ConvertTo-CommandLineResult returns, and Started false.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string[]]$Reason
    )

    return @{
        Started     = $false
        ExitCode    = 127
        Output      = [string[]]$Reason
        ErrorOutput = [string[]]@()
        TimedOut    = $false
    }
}
