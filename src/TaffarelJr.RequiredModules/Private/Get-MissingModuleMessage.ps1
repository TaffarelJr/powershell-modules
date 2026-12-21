function Get-MissingModuleMessage {
    <#
    .SYNOPSIS
        Builds the text explaining a missing module and how to fix it.
    .PARAMETER Module
        One result from Get-RequiredModule.
    .PARAMETER InstalledVersion
        The highest version found, from Get-InstalledModuleVersion, when an
        older one is installed, so the message does not call a module that is
        there "not installed". Omit it when there is none.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Module,

        [AllowNull()]
        [Version]$InstalledVersion
    )

    $need = "$(Get-ModuleRequirementText -Module $Module) is required"
    $problem = "$need but not installed."
    if ($InstalledVersion) {
        $problem = "$need, but only $InstalledVersion is installed."
    }

    $lines = @(
        $problem
        "Install it with: $(Get-ModuleInstallCommand -Module $Module)"
    )
    if ($Module.DocumentationUrl) {
        $lines += "Docs: $($Module.DocumentationUrl)"
    }

    return $lines -join "`n"
}
