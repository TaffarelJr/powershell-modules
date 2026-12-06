using namespace System.Collections.Generic

function Get-ExceptionChain {
    <#
    .SYNOPSIS
        Returns an exception and every inner exception under it.
    .DESCRIPTION
        Not exported. Breadth first, so the exception itself comes first. An
        AggregateException contributes each of its inner exceptions, not only the
        first, and an exception reached twice is listed once.
    .PARAMETER Exception
        The exception to start from.
    .OUTPUTS
        The exceptions, one at a time.
    #>
    [CmdletBinding()]
    [OutputType([Exception])]
    param(
        [Parameter(Mandatory)]
        [Exception]$Exception
    )

    $chain = [List[Exception]]::new()
    $pending = [Queue[Exception]]::new()
    $pending.Enqueue($Exception)
    while ($pending.Count -gt 0) {
        $link = $pending.Dequeue()
        if ($null -eq $link -or $chain.Contains($link)) {
            continue
        }

        $chain.Add($link)
        if ($link -is [AggregateException]) {
            foreach ($inner in $link.InnerExceptions) {
                $pending.Enqueue($inner)
            }
        }
        else {
            $pending.Enqueue($link.InnerException)
        }
    }

    return $chain.ToArray()
}
