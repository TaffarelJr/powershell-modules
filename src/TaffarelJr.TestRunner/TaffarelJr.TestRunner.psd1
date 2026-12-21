@{
    RootModule           = 'TaffarelJr.TestRunner.psm1'
    ModuleVersion        = '0.1.0'
    GUID                 = 'd97c9313-8bc8-4ff9-96b1-2a849850c007'
    Author               = 'RJ Hollberg'
    CompanyName          = 'RJ Hollberg'
    Copyright            = '(c) 2026 RJ Hollberg.'
    Description          = 'Runs a folder of PowerShell test files that report through TaffarelJr.TestKit, each in a process of its own and several at once, stops a file that runs too long, and shows every file''s result as it ends followed by the totals.'
    PowerShellVersion    = '7.6'
    CompatiblePSEditions = @('Core')

    RequiredModules      = @(
        @{ ModuleName = 'TaffarelJr.ConsoleOutput'; ModuleVersion = '0.1.0' }
        @{ ModuleName = 'TaffarelJr.ProcessInvocation'; ModuleVersion = '0.1.0' }
        @{ ModuleName = 'TaffarelJr.Tally'; ModuleVersion = '0.1.0' }
    )

    FunctionsToExport    = @(
        'Invoke-TestRun'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()

    PrivateData          = @{
        PSData = @{
            Tags         = @('Parallel', 'PSEdition_Core', 'Runner', 'Test', 'Testing', 'TestKit')
            ProjectUri   = 'https://github.com/TaffarelJr/powershell-modules'
            LicenseUri   = 'https://github.com/TaffarelJr/powershell-modules/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestRunner/CHANGELOG.md'
            IconUri      = 'https://raw.githubusercontent.com/TaffarelJr/powershell-modules/main/assets/icon_128.png'
        }
    }
}
