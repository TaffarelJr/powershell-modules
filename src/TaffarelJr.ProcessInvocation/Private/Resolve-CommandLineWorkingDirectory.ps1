function Resolve-CommandLineWorkingDirectory {
    <#
    .SYNOPSIS
        Returns a working directory's full path on disk, or the reason a
        program cannot start there.
    .DESCRIPTION
        Not exported. A program can only start in a folder on disk; on another
        provider it would quietly start in the last file-system folder
        PowerShell was in, so a folder on another provider is refused. One
        that does not exist, or is not a folder, is not refused: the caller
        reports a command that could not start. The path is read against
        PowerShell's location, not the process's.
    .PARAMETER Path
        The folder, as the caller gave it.
    .PARAMETER Mask
        Values to hide in the message of the refusal, as Hide-SecretValue takes
        them. The credential a URL carries is hidden there too.
    .OUTPUTS
        An object with Path, the full path on disk, and Reason, why there is
        none, with the credential a URL in it carries hidden. One of the two
        is $null.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [string[]]$Mask
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        $shown = Hide-UrlCredential -Text $Path
        $reason = "Working directory not found: $shown"
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            $reason = "Working directory is not a folder: $shown"
        }

        return [PSCustomObject]@{ Path = $null; Reason = $reason }
    }

    $resolved = Resolve-Path -LiteralPath $Path | Select-Object -First 1
    if ($resolved.Provider.Name -ne 'FileSystem') {
        $shown = Hide-CommandLineSecret -Text $Path -Mask $Mask
        $provider = $resolved.Provider.Name
        throw "-WorkingDirectory '$shown' is on the $provider provider: give a folder on disk."
    }

    return [PSCustomObject]@{ Path = $resolved.ProviderPath; Reason = $null }
}
