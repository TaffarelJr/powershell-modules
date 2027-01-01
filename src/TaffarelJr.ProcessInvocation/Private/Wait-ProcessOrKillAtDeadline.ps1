using namespace System.Diagnostics
using namespace System.Threading.Tasks

function Wait-ProcessOrKillAtDeadline {
    <#
    .SYNOPSIS
        Waits until a process's input is written, it has ended, and its output
        is read, and kills it when its time is up first.
    .DESCRIPTION
        Not exported. The time covers all of it: writing the input, the process
        itself, and reading its output to the end, which a process it started
        can hold open after it exits.

        At the deadline the process is killed along with the processes still
        traceable to it. One that outlived its own parent may not be, and is
        then left running. Killing closes the pipes, so the wait goes on for a
        short grace, to collect what was still in them, and then gives up on
        the output a process left running holds open.
    .PARAMETER Process
        The process, with its standard input redirected.
    .PARAMETER InputWrite
        The task that writes its input. A completed one when there is none.
    .PARAMETER OutputCopy
        The tasks that read its output to the end.
    .PARAMETER TimeoutSeconds
        How long all of it may take. Zero waits for ever.
    .PARAMETER KillGraceMilliseconds
        How long a killed process is given to close its output.
    .OUTPUTS
        True when everything finished in time; false when the time was up first.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [Process]$Process,

        [Parameter(Mandatory)]
        [Task]$InputWrite,

        [Parameter(Mandatory)]
        [Task[]]$OutputCopy,

        [int]$TimeoutSeconds,

        [int]$KillGraceMilliseconds = 2000
    )

    $wait = @{
        Process    = $Process
        InputWrite = $InputWrite
        OutputCopy = $OutputCopy
    }

    $deadline = [long]::MaxValue
    if ($TimeoutSeconds -gt 0) {
        $deadline = [Environment]::TickCount64 + $TimeoutSeconds * 1000L
    }

    $inTime = Close-ProcessInputAndWaitUntilDeadline @wait -Deadline $deadline
    if (-not $inTime) {
        $Process.Kill($true)

        $graceEnd = [Environment]::TickCount64 + $KillGraceMilliseconds
        $null = Close-ProcessInputAndWaitUntilDeadline @wait -Deadline $graceEnd
    }

    return $inTime
}
