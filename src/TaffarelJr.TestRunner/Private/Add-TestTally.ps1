function Add-TestTally {
    <#
    .SYNOPSIS
        Adds one file's result to the run's counts: one for its verdict, and the
        cases that passed and failed.
    .PARAMETER Result
        A result from Read-TestResult.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Result
    )

    Add-Tally -Tag "TestRunner.$($Result.Verdict)"
    if ($Result.Passed -gt 0) {
        Add-Tally -Amount $Result.Passed -Tag 'TestRunner.CasesPassed'
    }

    if ($Result.Failed -gt 0) {
        Add-Tally -Amount $Result.Failed -Tag 'TestRunner.CasesFailed'
    }
}
