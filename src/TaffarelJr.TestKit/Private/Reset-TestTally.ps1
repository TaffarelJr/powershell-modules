using namespace System.Diagnostics.CodeAnalysis
using namespace System.Threading

function Reset-TestTally {
    <#
    .SYNOPSIS
        Empties the tally and returns the counts it held.
    .DESCRIPTION
        Not exported. Reading and emptying happen under one lock, so an
        assertion arriving from another runspace in between is neither lost nor
        counted twice. Emptying is what lets the next file run in the same
        session start from nothing.
    .OUTPUTS
        An object with Passed and Failed, as they were.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Empties the in-memory tally of assertions; nothing outside the process changes.')]
    param()

    $tally = Get-TestTally
    [Monitor]::Enter($tally)
    try {
        $counts = [PSCustomObject]@{
            Failed = $tally.Failed
            Passed = $tally.Passed
        }

        $tally.Failed = 0
        $tally.Passed = 0
    }
    finally {
        [Monitor]::Exit($tally)
    }

    return $counts
}
