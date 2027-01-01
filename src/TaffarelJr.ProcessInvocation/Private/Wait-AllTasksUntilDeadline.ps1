using namespace System.Threading.Tasks

function Wait-AllTasksUntilDeadline {
    <#
    .SYNOPSIS
        Waits until every task has completed or the deadline has passed.
    .DESCRIPTION
        Not exported. A task that failed or was canceled has completed too; its
        error is not thrown.

        The wait is in short slices, so stopping the pipeline, with Ctrl+C say,
        lands within a moment. Each slice waits on one task, never on several:
        a wait on several misses completions and sleeps out its whole slice.
    .PARAMETER Task
        The tasks to wait for.
    .PARAMETER Deadline
        When to stop waiting, as a value of [Environment]::TickCount64.
    .OUTPUTS
        True when every task has completed; false when the deadline passed
        first.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [Task[]]$Task,

        [Parameter(Mandatory)]
        [long]$Deadline
    )

    while ($true) {
        $pending = $Task.Where({ -not $_.IsCompleted }, 'First')
        if ($pending.Count -eq 0) {
            return $true
        }

        if ([Environment]::TickCount64 -ge $Deadline) {
            return $false
        }

        $null = [Task]::WaitAny([Task[]]@($pending[0]), 100)
    }
}
