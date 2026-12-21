using namespace System.Collections.Concurrent
using namespace System.Threading

function Get-FakeCommandTable {
    <#
    .SYNOPSIS
        Returns the process-wide table of the commands a test has faked.
    .DESCRIPTION
        Not exported. Process-wide for the reason the console gate is: every
        runspace that imports this module gets its own module state, and a test
        fakes a command for all of them, so the table lives in the AppDomain,
        where they all see the same one. It is created under a lock so two
        runspaces arriving together cannot each create their own.

        The module creates the table when it is imported, and a test kit only
        fills and empties it, so the table existing is also how a test kit
        knows the loaded module can fake a command at all. The slot's name ends
        in the version of the table's shape, because two versions of this
        module in one process share the slot.

        Each entry is keyed by the command's file name without its extension
        and is a hashtable: Answers (one dictionary for each call, in order,
        the last one repeating), Calls (a queue that takes one record for each
        call) and Next (the position of the next answer).
    .OUTPUTS
        A ConcurrentDictionary of entries, keyed by command name without regard
        to case.
    #>
    [CmdletBinding()]
    [OutputType([ConcurrentDictionary[string, object]])]
    param()

    $slot = 'TaffarelJr.ProcessInvocation.Fakes.v1'
    $domain = [AppDomain]::CurrentDomain
    $table = $domain.GetData($slot)
    if ($null -ne $table) {
        return $table
    }

    [Monitor]::Enter($domain)
    try {
        $table = $domain.GetData($slot)
        if ($null -eq $table) {
            $comparer = [StringComparer]::OrdinalIgnoreCase
            $table = [ConcurrentDictionary[string, object]]::new($comparer)
            $domain.SetData($slot, $table)
        }
    }
    finally {
        [Monitor]::Exit($domain)
    }

    return $table
}
