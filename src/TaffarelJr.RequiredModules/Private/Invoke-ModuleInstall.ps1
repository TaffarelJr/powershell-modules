function Invoke-ModuleInstall {
    <#
    .SYNOPSIS
        Installs one required module from the PowerShell Gallery,
        for the current user.
    .DESCRIPTION
        Runs Install-PSResource with the parameters Get-ModuleInstallParameter
        builds, and throws when it fails. The caller has already decided the
        module is to be installed and has asked, if it was going to.
    .PARAMETER Module
        One result from Get-RequiredModule.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module
    )

    $parameters = Get-ModuleInstallParameter -Module $Module
    $command = Format-ModuleCommand -Command 'Install-PSResource' `
        -Parameter $parameters
    Write-Verbose "Running $command"

    # -ErrorAction Stop: a failed install ends the call, whatever the caller's
    # preference. -WhatIf:$false -Confirm:$false: the caller has already asked
    # or previewed, and this call would do it again.
    Install-PSResource @parameters -ErrorAction Stop -WhatIf:$false -Confirm:$false
}
