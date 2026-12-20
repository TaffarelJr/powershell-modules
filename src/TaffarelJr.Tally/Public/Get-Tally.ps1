using namespace System.Collections.Generic
using namespace System.Threading

function Get-Tally {
    <#
    .SYNOPSIS
        Returns the count of each tag as a name and a value.
    .DESCRIPTION
        With no tag, every counter: the default counter, (untagged), first,
        then the others sorted by ordinal comparison, without regard to case.
        The default counter is always there, at zero until something untagged
        is added.

        With tags, only those counters, in the order given, a repeated tag
        once. Names are not case-sensitive, and a tag comes back spelled as you
        gave it. A tag with no counter, because nothing was added under it or
        it was cleared since, is left out rather than listed at zero; the
        default counter is the exception: asked for as (untagged), it is always
        listed. Counting what comes back, @(Get-Tally -Tag A).Count, tells
        whether A has a counter. A counter exists from the first add under it,
        even an add of zero, until it is cleared.

        Each result is an object with a Name and a Value, a [long]. They are
        data, so the caller decides what to do with them: sort or filter them,
        add up the ones that belong together, pipe them to Show-FieldList in
        TaffarelJr.ConsoleOutput, or to ConvertTo-Json to hand them to another
        process; ConvertTo-Json writes a single result as an object rather than
        an array, and Add-Tally reads either back. No grand total is kept: add
        up the results. Add up counts as [long] values: Measure-Object -Sum
        returns a [double], which can lose digits above 2^53, about 9e15.
    .PARAMETER Tag
        The tags to read: one line each, with no space at either end. A null,
        empty or blank tag is refused rather than taken to mean every counter.
        Omit it for all of them.
    .INPUTS
        None.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. One for each counter, with
        a Name and a Value.
    .EXAMPLE
        Clear-Tally -Tag '(untagged)', red, blue
        Add-Tally 2 -Tag red, blue
        Add-Tally 4 -Tag red
        Get-Tally

        Returns every counter: (untagged) with 0, blue with 2, and red with 6,
        besides any others the process holds.
    .EXAMPLE
        Clear-Tally -Tag passed, skipped, failed
        Add-Tally 6 -Tag passed
        Add-Tally 0 -Tag skipped
        Get-Tally -Tag skipped, passed, failed

        Returns skipped with 0 and passed with 6, in that order; failed has no
        counter, so it is left out.
    .EXAMPLE
        Clear-Tally -Tag A
        Add-Tally 4 -Tag A
        Get-Tally -Tag A | ConvertTo-Json -Compress

        Returns {"Name":"A","Value":4}, an object rather than an array, which
        ConvertFrom-Json | Add-Tally reads back.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.Tally/README.md
    .LINK
        Add-Tally
    .LINK
        Clear-Tally
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Position = 0)]
        [Alias('Tags')]
        [ValidateNotNullOrEmpty()]
        [ValidatePattern(
            '^\S([^\r\n\u0085\p{Zl}\p{Zp}\u000B\u000C]*\S)?\z',
            ErrorMessage = 'A tag is one line with no space at either end.')]
        [string[]]$Tag
    )

    $ErrorActionPreference = 'Stop'

    $untagged = $script:UntaggedName
    $pairs = [List[object]]::new()
    $state = Get-TallyState
    [Monitor]::Enter($state)
    try {
        $value = [long]0
        if ($PSBoundParameters.ContainsKey('Tag')) {
            $asked = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            foreach ($name in $Tag) {
                $found = $state.TryGetValue($name, [ref]$value)
                if ($asked.Add($name) -and ($found -or $name -ieq $untagged)) {
                    $pairs.Add([PSCustomObject]@{ Name = $name; Value = $value })
                }
            }
        }
        else {
            $null = $state.TryGetValue($untagged, [ref]$value)
            $pairs.Add([PSCustomObject]@{ Name = $untagged; Value = $value })

            $comparer = [StringComparer]::OrdinalIgnoreCase
            $names = [SortedSet[string]]::new($comparer)
            foreach ($key in $state.PSBase.Keys) {
                if ($key -ine $untagged) {
                    $null = $names.Add($key)
                }
            }

            foreach ($name in $names) {
                $count = $state[$name]
                $pairs.Add([PSCustomObject]@{ Name = $name; Value = $count })
            }
        }
    }
    finally {
        [Monitor]::Exit($state)
    }

    Write-Output $pairs
}
