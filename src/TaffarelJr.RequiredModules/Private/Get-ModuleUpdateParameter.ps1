function Get-ModuleUpdateParameter {
    <#
    .SYNOPSIS
        Returns the splat for updating one required module to its newest
        version.
    .DESCRIPTION
        The same as the splat for installing it, from the same repository and
        for the same scope, without the version: whatever the minimum, the
        newest stable version is wanted.
    .PARAMETER Module
        One result from Get-RequiredModule.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module
    )

    $parameters = Get-ModuleInstallParameter -Module $Module
    $parameters.Remove('Version')
    Write-Output $parameters
}
