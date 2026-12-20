function Resolve-CommandLineWorkingDirectory {
    <#
    .SYNOPSIS
        Says whether a working directory exists, and returns its path on disk.
    .DESCRIPTION
        Not exported. A program can only start in a folder on disk; on another
        provider it would quietly start in the last file-system folder
        PowerShell was in, so a folder on another provider is refused. A
        folder that does not exist is not refused: the caller reports a
        command that could not start. The path is read against PowerShell's
        location, not the process's.
    .PARAMETER Path
        The folder, as the caller gave it.
    .PARAMETER Mask
        Values to hide in the message of the refusal, as Hide-MaskedValue takes
        them. The credential a URL carries is hidden there too.
    .OUTPUTS
        An object with Found, and Path, the full path on disk, when it was
        found.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [string[]]$Mask
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        return [PSCustomObject]@{ Found = $false; Path = $null }
    }

    $resolved = Resolve-Path -LiteralPath $Path | Select-Object -First 1
    if ($resolved.Provider.Name -ne 'FileSystem') {
        $masked = Hide-MaskedValue -Text $Path -Mask $Mask
        $shown = Hide-UrlCredential -Text $masked
        $provider = $resolved.Provider.Name
        throw "-WorkingDirectory '$shown' is on the $provider provider: give a folder on disk."
    }

    return [PSCustomObject]@{ Found = $true; Path = $resolved.ProviderPath }
}
