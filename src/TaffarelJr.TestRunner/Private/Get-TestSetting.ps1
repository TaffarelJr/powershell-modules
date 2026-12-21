using namespace System.Collections.Generic

function Get-TestSetting {
    <#
    .SYNOPSIS
        Reads the TestSettings.psd1 of each folder that test files were found
        in, and refuses the run when one is wrong.
    .PARAMETER File
        Files from Find-TestFile.
    .OUTPUTS
        What Read-TestSettingFile returns, for each folder that has settings.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [object[]]$File
    )

    $seen = [HashSet[string]]::new((Get-PathComparer))
    $settings = [List[object]]::new()
    foreach ($entry in $File) {
        if ($null -eq $entry.Folder -or -not $seen.Add($entry.Folder)) {
            continue
        }

        $setting = Read-TestSettingFile -Folder $entry.Folder
        if ($null -ne $setting) {
            $settings.Add($setting)
        }
    }

    Write-Output $settings
}
