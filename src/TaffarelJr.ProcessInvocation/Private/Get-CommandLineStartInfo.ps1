using namespace System.Collections
using namespace System.Diagnostics
using namespace System.Text

function Get-CommandLineStartInfo {
    <#
    .SYNOPSIS
        Returns the start information for a program that is run as a process of
        its own.
    .DESCRIPTION
        Not exported. The arguments are added one to one, so none is split or
        quoted again. Input, output and error are all redirected, and read and
        written as UTF-8 with no byte order mark.

        A Process starts in the directory of this process, which Set-Location
        does not change, so the directory is always set: to the caller's
        location, where the call operator would run it.

        The environment is a copy of this process's with the caller's changes
        on top: a $null value removes a variable.
    .PARAMETER Program
        The full path of the executable.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER Environment
        Variables set for the process alone.
    .OUTPUTS
        A [ProcessStartInfo].
    #>
    [CmdletBinding()]
    # The analyzer wants a type literal, and a short name from a using line
    # is not found when the function is called.
    [OutputType([System.Diagnostics.ProcessStartInfo])]
    param(
        [Parameter(Mandatory)]
        [string]$Program,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [IDictionary]$Environment
    )

    $utf8 = [UTF8Encoding]::new($false)
    $info = [ProcessStartInfo]::new($Program)
    foreach ($argument in $Arguments) {
        $info.ArgumentList.Add($argument)
    }

    $info.UseShellExecute = $false
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardInputEncoding = $utf8
    $info.StandardOutputEncoding = $utf8
    $info.StandardErrorEncoding = $utf8

    $info.WorkingDirectory = (Get-Location -PSProvider FileSystem).ProviderPath

    if ($Environment) {
        foreach ($name in $Environment.PSBase.Keys) {
            if ($null -eq $Environment[$name]) {
                $null = $info.Environment.Remove("$name")
            }
            else {
                $info.Environment["$name"] = "$($Environment[$name])"
            }
        }
    }

    return $info
}
