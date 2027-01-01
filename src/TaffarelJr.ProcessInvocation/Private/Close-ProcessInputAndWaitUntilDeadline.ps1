using namespace System.Diagnostics
using namespace System.Threading.Tasks

function Close-ProcessInputAndWaitUntilDeadline {
    <#
    .SYNOPSIS
        Closes a process's input once it is written, then waits for the process
        to end and its output to be read, or for the deadline.
    .DESCRIPTION
        Not exported. Many programs read their input to its end, so they wait
        until it is closed. Input still being written at the deadline is left
        open, and a later call can close it: one for an input already closed
        only waits.
    .PARAMETER Process
        The process, with its standard input redirected.
    .PARAMETER InputWrite
        The task that writes its input. A completed one when there is none.
    .PARAMETER OutputCopy
        The tasks that read its output to the end.
    .PARAMETER Deadline
        When to stop waiting, as a value of [Environment]::TickCount64.
    .OUTPUTS
        True when everything finished; false when the deadline passed first.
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

        [Parameter(Mandatory)]
        [long]$Deadline
    )

    if (-not (Wait-AllTasksUntilDeadline -Task $InputWrite -Deadline $Deadline)) {
        return $false
    }

    Close-ProcessInput -Process $Process

    $rest = @($Process.WaitForExitAsync()) + $OutputCopy
    return Wait-AllTasksUntilDeadline -Task $rest -Deadline $Deadline
}
