function Get-ModuleInstallParameter {
    <#
    .SYNOPSIS
        Returns the splat for installing one required module.
    .DESCRIPTION
        Every switch in it is set, so Get-ModuleInstallCommand renders each one
        as a bare switch. A module with no minimum version has no Version in
        it, so the newest stable version is installed; with one, the newest
        stable version at or above it.

        The repository is the PowerShell Gallery alone, so a private feed
        registered on the machine is never asked, and it is trusted for this
        install, so its untrusted-repository prompt never appears.
    .PARAMETER Module
        One result from Get-RequiredModule.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module
    )

    $parameters = [ordered]@{ Name = $Module.Name }
    if ($null -ne $Module.MinimumVersion) {
        $parameters.Version = "[$($Module.MinimumVersion), ]"
    }

    $parameters.Repository = 'PSGallery'
    $parameters.TrustRepository = $true
    $parameters.Scope = 'CurrentUser'
    Write-Output $parameters
}
