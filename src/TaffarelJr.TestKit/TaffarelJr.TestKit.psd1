@{
    RootModule        = 'TaffarelJr.TestKit.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = '5c0d6e2a-3b7f-4a18-9d41-7e2f8b6a0c35'
    Author            = 'RJ Hollberg'
    CompanyName       = 'RJ Hollberg'
    Copyright         = '(c) 2026 RJ Hollberg.'
    Description       = 'A small test kit for PowerShell test files written as plain scripts rather than Pester blocks: assertions that are counted and printed, a pass and fail count that becomes the file''s exit code, a way to skip a file on purpose, and a fake for the programs and PowerShell commands the code under test runs.'
    PowerShellVersion = '7.6'

    CompatiblePSEditions = @('Core')

    FunctionsToExport = @(
        'Assert-Equal'
        'Assert-That'
        'Assert-Throws'
        'Complete-TestRun'
        'Get-HostOutput'
        'Get-WarningOutput'
        'Get-WhatIfOutput'
        'Skip-TestRun'
        'Use-FakeCommandLine'
        'Use-FakePowerShellCommand'
        'Use-SplitLocation'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @(
                'Assert', 'Assertion', 'ExitCode', 'Fake', 'Mock', 'PSEdition_Core',
                'Stub', 'Test', 'Testing', 'TestKit'
            )
            ProjectUri   = 'https://github.com/TaffarelJr/powershell-modules'
            LicenseUri   = 'https://github.com/TaffarelJr/powershell-modules/blob/main/LICENSE'
            ReleaseNotes = 'https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/CHANGELOG.md'
            IconUri      = 'https://raw.githubusercontent.com/TaffarelJr/powershell-modules/main/assets/icon_128.png'
        }
    }
}
