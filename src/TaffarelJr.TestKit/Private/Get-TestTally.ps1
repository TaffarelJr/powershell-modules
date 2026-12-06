using namespace System.Threading

function Get-TestTally {
    <#
    .SYNOPSIS
        Returns the process-wide pass and fail tally.
    .DESCRIPTION
        Not exported. Kept for the whole process rather than in module state,
        because every runspace that imports this module gets its own copy of
        that, so an assertion made in a ForEach-Object -Parallel runspace would
        be counted into a tally nobody reads. The tally lives in the AppDomain,
        where every runspace sees the same one, and is created under a lock so
        runspaces arriving together cannot each create their own.

        The slot's name carries the version of the tally's shape, so two
        versions of this module loaded into one process, with different shapes,
        never read each other's tally.
    .OUTPUTS
        A hashtable with Passed and Failed.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    $slot = 'TaffarelJr.TestKit.Tally.v1'
    $domain = [AppDomain]::CurrentDomain
    $tally = $domain.GetData($slot)
    if ($null -ne $tally) {
        return $tally
    }

    [Monitor]::Enter($domain)
    try {
        $tally = $domain.GetData($slot)
        if ($null -eq $tally) {
            $tally = @{
                Failed = 0
                Passed = 0
            }

            $domain.SetData($slot, $tally)
        }
    }
    finally {
        [Monitor]::Exit($domain)
    }

    return $tally
}
