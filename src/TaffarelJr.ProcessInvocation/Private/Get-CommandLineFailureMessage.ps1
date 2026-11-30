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
        "ACTIVITY failed: could not run COMMAND (REASON)" instead.

        Every piece is hidden before it is joined: first the -Mask values, as
        Hide-MaskedValue hides them, then the credential a URL carries, as
        Hide-UrlCredential hides it. The activity, the command, each word of
        the command line and each line the command printed are hidden on their
        own, so an @ in one cannot hide another.
    .PARAMETER Activity
        What was being attempted, as a phrase that reads before "failed".
    .PARAMETER Command
        The command that was run.
    .PARAMETER Arguments
        The arguments it was given.
    .PARAMETER Result
        What Invoke-CommandLineCapture returned.
    .PARAMETER TimeoutSeconds
        The limit the call was given, for the message of a call that timed out.
    .PARAMETER Mask
        Values to hide, as Hide-MaskedValue takes them.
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
        [hashtable]$Result,

        [int]$TimeoutSeconds,

        [string[]]$Mask
    )

    $maskedActivity = Hide-MaskedValue -Text $Activity -Mask $Mask
    $shownActivity = Hide-UrlCredential -Text $maskedActivity

    if (-not $Result.Started) {
        $maskedCommand = Hide-MaskedValue -Text $Command -Mask $Mask
        $shownCommand = Hide-UrlCredential -Text $maskedCommand
        $shownWhy = Hide-MaskedValue -Text $Result.Output[0] -Mask $Mask
        return "$shownActivity failed: could not run $shownCommand ($shownWhy)"
    }

    $call = Format-CommandLine -Command $Command -Arguments $Arguments -Mask $Mask
    $reason = "exit $($Result.ExitCode)"
    if ($Result.TimedOut) {
        $reason = "timed out after $TimeoutSeconds seconds"
    }

    $message = "$shownActivity failed: $call ($reason)"

    $lines = @(@($Result.Output) + @($Result.ErrorOutput))
    $printed = @($lines | Hide-MaskedValue -Mask $Mask | Hide-UrlCredential)
    $detail = ($printed -join "`n").Trim()
    if ($detail) {
        $message += "`n$detail"
    }

    return $message
}
