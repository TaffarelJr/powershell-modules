using namespace System.Collections

function Read-RequiredModuleFile {
    <#
    .SYNOPSIS
        Reads a required-modules manifest file as data.
    .DESCRIPTION
        The file is read with Import-PowerShellDataFile and never run, so a
        manifest cannot execute code. Throws, naming the file, when it is
        missing or is not a PowerShell data file holding one hashtable.
    .PARAMETER Path
        The path to a .psd1 file.
    #>
    [CmdletBinding()]
    [OutputType('System.Collections.IDictionary')]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "RequiredModules manifest not found: $Path"
    }

    $notData = "RequiredModules manifest '$Path' could not be read: " +
        'it is not a PowerShell data file. A data file holds one hashtable ' +
        'of literal values - no variables, commands, casts or operators - ' +
        'and has no syntax errors.'

    try {
        $data = Import-PowerShellDataFile -LiteralPath $Path
    }
    catch {
        # Not $_.Exception.Message: for a file that holds an expression it
        # quotes the whole file, secrets included.
        throw $notData
    }

    if ($data -isnot [IDictionary]) {
        throw $notData
    }

    return $data
}
