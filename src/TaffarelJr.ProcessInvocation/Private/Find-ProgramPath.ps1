using namespace System.IO
using namespace System.Management.Automation

function Find-ProgramPath {
    <#
    .SYNOPSIS
        Returns the full path of the program a name or path stands for.
    .DESCRIPTION
        Not exported. Only a program is found: a PowerShell function, alias,
        cmdlet or script with the same name is passed over. On Windows a file
        whose extension is not one of PATHEXT, such as a .txt, is not a
        program.

        Get-Command has no literal form: it reads a name holding a wildcard
        character as a pattern, which could find some other program. So a path
        that holds one is the file at exactly that path, and a name that holds
        one counts only for a program of exactly that name.
    .PARAMETER Command
        The name or path, as the caller gave it. A relative path is looked up
        from PowerShell's current location.
    .OUTPUTS
        The full path; nothing when there is no such program.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    $programs = Get-Command -Name $Command -CommandType Application -ErrorAction Ignore
    $paths = @($programs | ForEach-Object { $_.Source })
    if ([WildcardPattern]::ContainsWildcardCharacters($Command)) {
        $paths = @($paths | Where-Object { [Path]::GetFileName($_) -eq $Command })
        if ($Command -match '[/\\]' -and (Test-Path -LiteralPath $Command -PathType Leaf)) {
            $paths = @($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Command))
        }
    }

    if ($IsWindows) {
        $extensions = ($env:PATHEXT ?? '.COM;.EXE;.BAT;.CMD') -split ';'
        $paths = @($paths | Where-Object { [Path]::GetExtension($_) -in $extensions })
    }

    return $paths | Select-Object -First 1
}
