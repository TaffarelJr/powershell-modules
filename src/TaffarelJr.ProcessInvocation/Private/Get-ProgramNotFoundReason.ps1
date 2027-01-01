function Get-ProgramNotFoundReason {
    <#
    .SYNOPSIS
        Returns the reason given for a command that is not a program, with the
        credential a URL in it carries hidden.
    .DESCRIPTION
        Not exported.
    .PARAMETER Command
        The command, as the caller gave it.
    .OUTPUTS
        The reason, as one line.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    return Hide-UrlCredential -Text "'$Command' is not a program on PATH, and not the path to one."
}
