using namespace System.Management.Automation

function Assert-StopParsingArgument {
    <#
    .SYNOPSIS
        Throws when a program would be given an argument that is exactly --%,
        which PowerShell drops.
    .DESCRIPTION
        Not exported. Through the call operator PowerShell takes --% as its
        stop-parsing token and leaves it out of a program's arguments, even
        quoted, so the program would run without the argument it was given.
        The call is refused instead. A PowerShell command gets the argument
        either way, so it is left alone.
    .PARAMETER Command
        The command that will really run, as Find-CommandLineTarget resolved it.
        $null when nothing was found.
    .PARAMETER Arguments
        The arguments it is about to get.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [CommandInfo]$Command,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @()
    )

    $position = [Array]::IndexOf($Arguments, '--%')
    if ($position -ge 0 -and $Command -is [ApplicationInfo]) {
        throw "Argument $($position + 1) is '--%', which PowerShell drops" +
        " from a program's arguments through the call operator, even quoted." +
        ' Give -TimeoutSeconds or -Environment, which run the program' +
        ' directly and pass it as it is.'
    }
}
