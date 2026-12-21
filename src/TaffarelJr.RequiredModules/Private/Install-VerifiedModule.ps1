using namespace System.Diagnostics.CodeAnalysis

function Install-VerifiedModule {
    <#
    .SYNOPSIS
        Installs one required module that is missing or too old, reports it on
        the host, and throws unless it is found afterwards.
    .DESCRIPTION
        Writes "Installing ... " and then "done" or "failed" on one line. A
        failed install, and an install that leaves the module not found or
        still too old, each throw with the reason, the command to run by hand
        and the documentation link.
    .PARAMETER Module
        One result from Get-RequiredModule.
    .PARAMETER InstalledVersion
        The highest version found before the install, or $null when there was
        none.
    #>
    [CmdletBinding()]
    [SuppressMessageAttribute(
        'PSAvoidUsingWriteHost',
        '',
        Justification = 'Shows text to the person at the console; it is not data.')]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module,

        [Parameter(Mandatory)]
        [AllowNull()]
        [Version]$InstalledVersion
    )

    $need = Get-ModuleRequirementText -Module $Module
    Write-Host "Installing $need ... " -NoNewline
    try {
        Invoke-ModuleInstall -Module $Module
    }
    catch {
        Write-Host 'failed'
        $advice = Get-MissingModuleMessage -Module $Module `
            -InstalledVersion $InstalledVersion
        throw "Could not install ${need}: $($_.Exception.Message)`n$advice"
    }

    $found = Get-InstalledModuleVersion -Name $Module.Name `
        -MinimumVersion $Module.MinimumVersion
    $satisfied = Test-MinimumVersion -InstalledVersion $found `
        -MinimumVersion $Module.MinimumVersion
    if (-not $satisfied) {
        Write-Host 'failed'
        $result = 'is still not found'
        if ($found) {
            $result = "only $found is found"
        }

        throw "$need was installed but $result - " +
            'is the install location on PSModulePath?'
    }

    Write-Host 'done'
}
