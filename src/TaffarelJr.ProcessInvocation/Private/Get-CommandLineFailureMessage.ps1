function Get-CommandLineFailureMessage {
    <#
    .SYNOPSIS
        Returns the message of a command that failed: what was being
        attempted, the command line, why it failed, and what it printed.
    .DESCRIPTION
        Not exported. The message reads "ACTIVITY failed: COMMAND LINE (exit
        N)", followed on the lines below by everything the command printed,
        stdout and stderr. The command line is quoted so it can be pasted back
        into PowerShell. A command that could not be started at all reads
        "ACTIVITY failed: could not run COMMAND (REASON)" instead, REASON being
        every line of the reason joined by a space.

        Every piece is hidden before it is joined, as Hide-CommandLineSecret
        hides it. The activity, the command, each word of the command line,
        each line of a reason and each line the command printed are hidden on
        their own, so an @ in one cannot hide another. A -Mask value that holds
        a line break is hidden in the lines a line of it at a time.
    .PARAMETER Activity
        What was being attempted, as a phrase that reads before "failed".
    .PARAMETER Command
        The command that was run.
    .PARAMETER Arguments
        The arguments it was given.
    .PARAMETER Result
        What Invoke-CommandLineAfterCheck returned.
    .PARAMETER TimeoutSeconds
        The limit the call was given, for the message of a call that timed out.
    .PARAMETER Mask
        Values to hide, as Hide-SecretValue takes them.
    .OUTPUTS
        The message, as a string.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Activity,

        [Parameter(Mandatory)]
        [string]$Command,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [Parameter(Mandatory)]
        [PSTypeName('TaffarelJr.ProcessInvocation.CommandLineResult')]
        [object]$Result,

        [int]$TimeoutSeconds,

        [string[]]$Mask
    )

    $shownActivity = Hide-CommandLineSecret -Text $Activity -Mask $Mask
    $linePieces = @($Mask) + @(@($Mask) -split '\r\n|\r|\n')

    if (-not $Result.Started) {
        $shownCommand = Hide-CommandLineSecret -Text $Command -Mask $Mask
        $hidden = @($Result.ErrorOutput | ForEach-Object { Hide-CommandLineSecret -Text $_ -Mask $linePieces })
        $shownWhy = @($hidden | Where-Object { $_ }) -join ' '
        return "$shownActivity failed: could not run $shownCommand ($shownWhy)"
    }

    $call = Format-CommandLineWithSecretsHidden -Command $Command -Arguments $Arguments -Mask $Mask
    $reason = "exit $($Result.ExitCode)"
    if ($Result.TimedOut) {
        $reason = "timed out after $TimeoutSeconds seconds"
    }

    $message = "$shownActivity failed: $call ($reason)"

    $lines = @(@($Result.Output) + @($Result.ErrorOutput))
    $printed = @($lines | Hide-SecretValue -Mask $linePieces | Hide-UrlCredential)
    $detail = ($printed -join "`n").Trim()
    if ($detail) {
        $message += "`n$detail"
    }

    return $message
}
