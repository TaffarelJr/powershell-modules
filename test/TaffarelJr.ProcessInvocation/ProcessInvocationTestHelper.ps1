using namespace System.Collections.Concurrent

function Use-FakeEntry {
    <#
    .SYNOPSIS
        Fakes one command while a block runs, then returns what the block wrote
        and the calls it made.
    .DESCRIPTION
        Fills the table the module reads as its contract says, empties the entry
        in a finally, and returns Output (what the block wrote, an array) and
        Calls (the records, in the order they arrived).
    .PARAMETER Name
        The command's name, without a path or an extension.
    .PARAMETER Answer
        One dictionary for each call, in order; the last one repeats.
    .PARAMETER ScriptBlock
        The code that calls the command.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [object[]]$Answer = @(),

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock
    )

    $module = Get-Module -Name TaffarelJr.ProcessInvocation
    $table = & $module { Get-FakeCommandTable }
    $entry = @{
        Answers = $Answer
        Calls   = [ConcurrentQueue[object]]::new()
        Next    = 0
    }
    $table[$Name] = $entry
    try {
        $output = @(& $ScriptBlock)
    }
    finally {
        $removed = $null
        $null = $table.TryRemove($Name, [ref]$removed)
    }

    return [PSCustomObject]@{
        Calls  = $entry.Calls.ToArray()
        Output = $output
    }
}
