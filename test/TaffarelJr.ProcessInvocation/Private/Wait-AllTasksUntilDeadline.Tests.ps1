#Requires -Version 7.6

using namespace System.Threading.Tasks

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$wait = {
    param($Task, $Deadline)
    Wait-AllTasksUntilDeadline -Task $Task -Deadline $Deadline
}
$never = [TaskCompletionSource]::new().Task
$canceled = [Task]::FromCanceled([Threading.CancellationToken]::new($true))
$failed = [Task]::FromException([InvalidOperationException]::new('zz'))

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'a completed task'; Task = @([Task]::CompletedTask) }
    @{ Name = 'a task that failed'; Task = @($failed) }
    @{ Name = 'a canceled task'; Task = @($canceled) }
    @{ Name = 'several completed tasks'; Task = @([Task]::CompletedTask, $failed, $canceled) }
)
foreach ($row in $rows) {
    # Act / Assert
    Assert-Equal -Expected $true -Actual (& $module $wait $row.Task 0) `
        -Message "Waiting for $($row.Name) is over at once, whatever the deadline"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$completed = & $module $wait @([Task]::CompletedTask, [Task]::Delay(150)) ([long]::MaxValue)

# Assert
Assert-Equal -Expected $true -Actual $completed -Message 'A task that completes later is waited for'

#───────────────────────────────────────────────────────────────────────────────
# Act
$completed = & $module $wait @([Task]::CompletedTask, $never) ([Environment]::TickCount64 + 200)

# Assert
Assert-Equal -Expected $false -Actual $completed -Message 'One task that never completes is given up on at the deadline'

exit (Complete-TestRun)
