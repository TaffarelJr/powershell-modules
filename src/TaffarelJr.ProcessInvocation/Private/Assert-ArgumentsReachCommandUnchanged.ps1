function Assert-ArgumentsReachCommandUnchanged {
    <#
    .SYNOPSIS
        Throws when the arguments of a command line cannot reach the command as
        the caller wrote them.
    .DESCRIPTION
        Not exported. The checks that depend on what the command is: a batch
        file's arguments (Assert-BatchFileArgument), and a --% given to a
        program through the call operator (Assert-StopParsingArgument), which a
        call run directly does not go through.
    .PARAMETER Kind
        What the command is, as Get-CommandLineKind says.
    .PARAMETER Name
        The command, for a message.
    .PARAMETER Arguments
        The arguments it is about to get.
    .PARAMETER IsDirect
        The call runs the program directly, not through the call operator.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('BatchFile', 'Other', 'Program')]
        [string]$Kind,

        [string]$Name,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [switch]$IsDirect
    )

    Assert-BatchFileArgument -Kind $Kind -Name $Name -Arguments $Arguments
    if (-not $IsDirect) {
        Assert-StopParsingArgument -Kind $Kind -Arguments $Arguments
    }
}
