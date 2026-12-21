function Invoke-ModuleUpdate {
    <#
    .SYNOPSIS
        Updates one installed required module to the newest stable version on
        the PowerShell Gallery, for the current user.
    .DESCRIPTION
        Runs Update-PSResource with the parameters Get-ModuleUpdateParameter
        builds, and throws when it fails. The caller has already decided the
        module is to be updated and has asked, if it was going to.
    .PARAMETER Module
        One result from Get-RequiredModule.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module
    )

    $parameters = Get-ModuleUpdateParameter -Module $Module
    $command = Format-ModuleCommand -Command 'Update-PSResource' `
        -Parameter $parameters
    Write-Verbose "Running $command"

    # -ErrorAction Stop: a failed update ends the call, whatever the caller's
    # preference. -WhatIf:$false -Confirm:$false: the caller has already asked
    # or previewed, and this call would do it again.
    Update-PSResource @parameters -ErrorAction Stop -WhatIf:$false -Confirm:$false
}
