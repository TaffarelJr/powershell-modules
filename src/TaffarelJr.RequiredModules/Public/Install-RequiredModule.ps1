function Install-RequiredModule {
    <#
    .SYNOPSIS
        Installs the required modules that are not already satisfied,
        for the current user.
    .DESCRIPTION
        A module Test-RequiredModule already counts as satisfied is skipped, so
        running this again does not download everything again. Every other one
        is installed without asking, unless given -Confirm, with
        Install-PSResource: from the PowerShell Gallery only, whichever other
        repositories are registered, for the current user, and with the Gallery
        trusted for this install, so the prompt for an untrusted repository
        never appears. The newest stable version at or above the minimum is
        installed; a module with no minimum gets the newest stable version
        there is.

        It installs and returns: it does not look the module up afterwards.
        Assert-RequiredModule reads the manifests, installs, and then throws if
        a requirement is still not met.

        -WhatIf and -Confirm name each module that would be installed, with its
        minimum version; a satisfied one is not named. With -WhatIf nothing is
        changed and nothing is returned.

        Every module is checked for a valid name and minimum before the first
        is installed. An install that fails is a terminating error for the
        call, and in a pipeline it stops the pipeline: the modules before it
        stay installed and the ones after it are not tried.

        With -Verbose, shows the Install-PSResource command before it runs.
    .PARAMETER Module
        One result from Get-RequiredModule, or several, as an array or from the
        pipeline. An empty array installs nothing. A hand-made object works
        too, with a Name that is a plain module name and, optionally, a
        MinimumVersion; without one the newest version is installed. Anything
        else is refused before anything is installed.
    .PARAMETER WhatIf
        Shows what would happen if the command runs. The command is not run.
    .PARAMETER Confirm
        Prompts for confirmation before the command runs.
    .INPUTS
        System.Management.Automation.PSCustomObject. A result of
        Get-RequiredModule, with a Name and a MinimumVersion.
    .OUTPUTS
        None. The modules are installed.
    .EXAMPLE
        Get-RequiredModule -Path ./RequiredModules.psd1 | Install-RequiredModule

        Installs whatever the manifest names that is missing or too old.
    .EXAMPLE
        Get-RequiredModule -Path ./RequiredModules.psd1 |
            Install-RequiredModule -WhatIf

        Names each module that would be installed, and installs nothing.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.RequiredModules/README.md
    .LINK
        Assert-RequiredModule
    .LINK
        Test-RequiredModule
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [AllowEmptyCollection()]
        [PSCustomObject[]]$Module
    )

    process {
        $ErrorActionPreference = 'Stop'

        if (-not $PSBoundParameters.ContainsKey('WhatIf')) {
            $WhatIfPreference = $PSCmdlet.GetVariableValue('WhatIfPreference')
        }

        if (-not $PSBoundParameters.ContainsKey('Confirm')) {
            $ConfirmPreference = $PSCmdlet.GetVariableValue('ConfirmPreference')
        }

        if (-not $PSBoundParameters.ContainsKey('Verbose')) {
            $VerbosePreference = $PSCmdlet.GetVariableValue('VerbosePreference')
        }

        $items = @(
            foreach ($candidate in $Module) {
                Resolve-RequiredModule -Module $candidate
            }
        )

        foreach ($item in $items) {
            if (Test-RequiredModule -Module $item) {
                continue
            }

            $target = Get-ModuleRequirementText -Module $item
            if ($PSCmdlet.ShouldProcess($target, 'Install module')) {
                Invoke-ModuleInstall -Module $item
            }
        }
    }
}
