@{
    RootModule        = 'TaffarelJr.ProcessInvocation.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'daef996b-e984-4603-a047-8c06bd8a7d72'
    Author            = 'RJ Hollberg'
    CompanyName       = 'RJ Hollberg'
    Copyright         = '(c) 2026 RJ Hollberg.'
    Description       = 'Runs external commands such as git with their output captured, returning the outcome instead of throwing when one fails, and hides URL credentials and secret values in what a message could leak.'
    PowerShellVersion = '7.6'

    CompatiblePSEditions = @('Core')

    FunctionsToExport = @(
        'Hide-MaskedValue'
        'Hide-UrlCredential'
        'Invoke-TolerantCommandLine'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @(
                'Credential', 'ExitCode', 'Invoke', 'Mask', 'NativeCommand', 'Process', 'PSEdition_Core', 'Secret',
                'Stderr', 'Url'
            )
            ProjectUri   = 'https://github.com/TaffarelJr/powershell-modules'
            LicenseUri   = 'https://github.com/TaffarelJr/powershell-modules/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/CHANGELOG.md'
            IconUri      = 'https://raw.githubusercontent.com/TaffarelJr/powershell-modules/main/assets/icon_128.png'
        }
    }
}
