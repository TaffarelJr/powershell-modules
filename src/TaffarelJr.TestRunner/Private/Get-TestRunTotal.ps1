function Get-TestRunTotal {
    <#
    .SYNOPSIS
        Reads the run's counts back from Tally.
    .OUTPUTS
        Verdicts (an object with a count of files for each verdict), Unpassed
        (the files that neither passed nor skipped themselves), CasesPassed and
        CasesFailed.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $counts = @{}
    foreach ($pair in Get-Tally -Tag (Get-TestTallyTag)) {
        $counts[$pair.Name] = $pair.Value
    }

    $verdicts = [ordered]@{}
    foreach ($verdict in Get-TestVerdict) {
        $verdicts[$verdict] = [int]$counts["TestRunner.$verdict"]
    }

    $unpassed = 0
    foreach ($verdict in 'Errored', 'Failed', 'NotStarted', 'TimedOut') {
        $unpassed += $verdicts[$verdict]
    }

    return [PSCustomObject]@{
        Verdicts    = [PSCustomObject]$verdicts
        Unpassed    = $unpassed
        CasesPassed = [long]$counts['TestRunner.CasesPassed']
        CasesFailed = [long]$counts['TestRunner.CasesFailed']
    }
}
