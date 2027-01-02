using namespace System.IO

function Test-IsBatchFile {
    <#
    .SYNOPSIS
        Says whether a name or path is a Windows batch file's.
    .DESCRIPTION
        Not exported. It judges by the name alone: on Windows, one that ends in
        .cmd or .bat. Windows drops a trailing space or dot from a file's name,
        so 'tool.cmd ' is a batch file too.
    .PARAMETER Path
        The name or path of the program.
    .OUTPUTS
        True or false.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $extension = [Path]::GetExtension($Path.TrimEnd(' ', '.'))
    return $IsWindows -and $extension -in '.bat', '.cmd'
}
