using namespace System.IO
using namespace System.Management.Automation

function Get-CommandLineKind {
    <#
    .SYNOPSIS
        Returns what a command line runs: BatchFile, Program or Other.
    .DESCRIPTION
        Not exported. A batch file is a program whose name ends in .cmd or
        .bat, on Windows only; Windows drops a trailing space or dot from a
        file's name, so 'tool.cmd ' is a batch file too. A program is any other
        application. Anything else, a PowerShell function, alias or script, or
        nothing at all, is Other.

        A command that was looked for is judged by what was found. A command
        that was not looked for, because a test double answered the call, is
        judged by its name alone, and is a program unless the name says batch
        file.
    .PARAMETER Resolved
        What Find-CommandLineTarget found, an alias already followed to its
        target. $null when nothing was found.
    .PARAMETER Name
        The command as the caller gave it.
    .OUTPUTS
        BatchFile, Program or Other.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Resolved')]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Resolved')]
        [AllowNull()]
        [CommandInfo]$Resolved,

        [Parameter(Mandatory, ParameterSetName = 'Name')]
        [string]$Name
    )

    $path = $Name
    if ($PSCmdlet.ParameterSetName -eq 'Resolved') {
        if ($Resolved -isnot [ApplicationInfo]) {
            return 'Other'
        }

        $path = $Resolved.Source
    }

    $extension = [Path]::GetExtension($path.TrimEnd(' ', '.'))
    if ($IsWindows -and $extension -in '.cmd', '.bat') {
        return 'BatchFile'
    }

    return 'Program'
}
