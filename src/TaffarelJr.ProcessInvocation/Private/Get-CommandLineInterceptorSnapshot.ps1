using namespace System.Threading

function Get-CommandLineInterceptorSnapshot {
    <#
    .SYNOPSIS
        Returns the interceptors registered now, newest first, as a copy.
    .DESCRIPTION
        Not exported. The copy is taken under the lock the list's other users
        hold, so a test adding or removing an interceptor while a worker calls
        never makes the worker's pass over it fail, and the interceptors are
        called outside the lock.
    .OUTPUTS
        The interceptors, one at a time.
    #>
    [CmdletBinding()]
    [OutputType([object])]
    param()

    $registry = $script:CommandLineInterceptors
    [Monitor]::Enter($registry)
    try {
        $snapshot = [object[]]::new($registry.Count)
        $registry.CopyTo($snapshot, 0)
    }
    finally {
        [Monitor]::Exit($registry)
    }

    return $snapshot
}
