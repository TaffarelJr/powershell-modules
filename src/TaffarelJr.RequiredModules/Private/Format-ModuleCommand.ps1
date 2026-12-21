using namespace System.Collections
using namespace System.Collections.Generic

function Format-ModuleCommand {
    <#
    .SYNOPSIS
        Renders a command line from a command name and the splat it runs with,
        for display in a message.
    .DESCRIPTION
        A switch set to $true is shown bare, and every other value is shown in
        single quotes, so the text can be pasted and run.
    .PARAMETER Command
        The name of the command.
    .PARAMETER Parameter
        The splat, in the order the parameters are to be shown.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [Parameter(Mandatory)]
        [IDictionary]$Parameter
    )

    $words = [List[string]]::new()
    $words.Add($Command)
    foreach ($name in $Parameter.PSBase.Keys) {
        $value = $Parameter[$name]
        if ($value -is [bool]) {
            $words.Add("-$name")
        }
        else {
            $words.Add("-$name '$value'")
        }
    }

    return $words -join ' '
}
