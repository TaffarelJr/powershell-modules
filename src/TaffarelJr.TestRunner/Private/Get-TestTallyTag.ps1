function Get-TestTallyTag {
    <#
    .SYNOPSIS
        Returns the tags a run counts under, A to Z: one for each verdict, and
        one each for the cases that passed and the cases that failed.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    $tags = @(Get-TestVerdict | ForEach-Object { "TestRunner.$_" })
    $tags += 'TestRunner.CasesFailed', 'TestRunner.CasesPassed'
    return $tags | Sort-Object
}
