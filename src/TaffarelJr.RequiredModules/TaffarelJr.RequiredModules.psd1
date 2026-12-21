@{
    RootModule        = 'TaffarelJr.RequiredModules.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = '5f3ea66a-4834-4962-a9f7-5e0c3c17350c'
    Author            = 'RJ Hollberg'
    CompanyName       = 'RJ Hollberg'
    Copyright         = '(c) 2026 RJ Hollberg.'
    Description       = 'Declares the PowerShell Gallery modules a script needs in a small manifest of its own, and checks whether each one is installed at the minimum version the script needs.'
    PowerShellVersion = '7.6'

    CompatiblePSEditions = @('Core')

    FunctionsToExport = @(
        'Get-RequiredModule'
        'Test-RequiredModule'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @('Dependencies', 'Gallery', 'Manifest', 'Modules', 'PSEdition_Core')
            ProjectUri   = 'https://github.com/TaffarelJr/powershell-modules'
            LicenseUri   = 'https://github.com/TaffarelJr/powershell-modules/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.RequiredModules/CHANGELOG.md'
            IconUri      = 'https://raw.githubusercontent.com/TaffarelJr/powershell-modules/main/assets/icon_128.png'
        }
    }
}
