function Write-CommandLineVerboseLine {
    <#
    .SYNOPSIS
        Writes the command line of a call to the verbose stream, with
        credentials and masked values hidden.
    .DESCRIPTION
        Not exported. Reads $VerbosePreference as its caller left it, and does
        nothing, not even build the line, when verbose output is off. The
        folder the command runs in is shown after the line, as (in FOLDER).
        What goes to standard input is never shown.
    .PARAMETER Command
        The command that will be run.
    .PARAMETER Arguments
        The arguments it will be given.
    .PARAMETER WorkingDirectory
        The folder it runs in, as the caller gave it; none when left out.
    .PARAMETER Mask
        Values to hide, as Hide-SecretValue takes them.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$WorkingDirectory,

        [string[]]$Mask
    )

    if ($VerbosePreference -eq 'SilentlyContinue') {
        return
    }

    $line = Format-CommandLineWithSecretsHidden -Command $Command -Arguments $Arguments -Mask $Mask
    if ($WorkingDirectory) {
        $folder = Hide-CommandLineSecret -Text $WorkingDirectory -Mask $Mask
        $line += " (in $folder)"
    }

    Write-Verbose "Running: $line"
}
