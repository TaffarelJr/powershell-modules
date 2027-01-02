function Get-ConsoleEncoding {
    <#
    .SYNOPSIS
        Returns the console's output and input encodings.
    .DESCRIPTION
        Not exported.
    .OUTPUTS
        An object with Output and Input.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    return [PSCustomObject]@{
        Output = [Console]::OutputEncoding
        Input  = [Console]::InputEncoding
    }
}
