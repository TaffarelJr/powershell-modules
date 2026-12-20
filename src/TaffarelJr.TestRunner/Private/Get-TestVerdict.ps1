function Get-TestVerdict {
    <#
    .SYNOPSIS
        Returns the names a test file's result can have, A to Z.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    Write-Output 'Errored', 'Failed', 'NotStarted', 'Passed', 'Skipped', 'TimedOut'
}
