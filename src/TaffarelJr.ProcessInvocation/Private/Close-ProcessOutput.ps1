using namespace System.IO
using namespace System.Threading
using namespace System.Threading.Tasks

function Close-ProcessOutput {
    <#
    .SYNOPSIS
        Stops reading a process's output, and closes it.
    .DESCRIPTION
        Not exported. A process left running can hold the output open and go on
        writing to it. The reads are canceled and waited for, so what was read
        no longer changes, and closing the output makes a later write fail: a
        pipe that nobody reads fills up, and the process would wait on it for
        ever.
    .PARAMETER Output
        The streams the process writes to.
    .PARAMETER OutputCopy
        The tasks that read them, started with the token of -Cancellation.
    .PARAMETER Cancellation
        Cancels those tasks.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [Stream[]]$Output,

        [Parameter(Mandatory)]
        [Task[]]$OutputCopy,

        [Parameter(Mandatory)]
        [CancellationTokenSource]$Cancellation
    )

    $Cancellation.Cancel()
    $deadline = [Environment]::TickCount64 + 2000
    $null = Wait-AllTasksUntilDeadline -Task $OutputCopy -Deadline $deadline
    foreach ($stream in $Output) {
        $stream.Dispose()
    }
}
