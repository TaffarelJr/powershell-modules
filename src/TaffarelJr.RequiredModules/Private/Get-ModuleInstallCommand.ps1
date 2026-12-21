function Get-ModuleInstallCommand {
    <#
    .SYNOPSIS
        Renders the Install-PSResource command line for one required module,
        for display in a message.
    .DESCRIPTION
        Rendered from the same parameters Install-RequiredModule passes, so the
        command shown is the one that runs.
    .PARAMETER Module
        One result from Get-RequiredModule.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module
    )

    $parameters = Get-ModuleInstallParameter -Module $Module
    return Format-ModuleCommand -Command 'Install-PSResource' `
        -Parameter $parameters
}
