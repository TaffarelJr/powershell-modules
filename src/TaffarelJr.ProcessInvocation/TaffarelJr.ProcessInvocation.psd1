@{
    RootModule        = 'TaffarelJr.ProcessInvocation.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'daef996b-e984-4603-a047-8c06bd8a7d72'
    Author            = 'RJ Hollberg'
    CompanyName       = 'RJ Hollberg'
    Copyright         = '(c) 2026 RJ Hollberg.'
    Description       = 'Hides what a message could leak, so a message, a command line or a line a command printed can be shown safely: the credential a URL carries, and any secret value you name.'
    PowerShellVersion = '7.6'

    CompatiblePSEditions = @('Core')

    FunctionsToExport = @(
        'Hide-MaskedValue'
        'Hide-UrlCredential'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @('Credential', 'Mask', 'PSEdition_Core', 'Secret', 'Url')
            ProjectUri   = 'https://github.com/TaffarelJr/powershell-modules'
            LicenseUri   = 'https://github.com/TaffarelJr/powershell-modules/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/CHANGELOG.md'
            IconUri      = 'https://raw.githubusercontent.com/TaffarelJr/powershell-modules/main/assets/icon_128.png'
        }
    }
}
