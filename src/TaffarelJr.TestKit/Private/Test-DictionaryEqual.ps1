using namespace System.Collections
using namespace System.Collections.Generic

function Test-DictionaryEqual {
    <#
    .SYNOPSIS
        Reports whether two dictionaries have the same keys, compared exactly,
        and equal values.
    .DESCRIPTION
        Not exported. The keys compare with the default comparer, which is
        ordinal for strings and never equates keys of different types, whatever
        the dictionary's own comparer forgives: 'a' is not 'A' and '1' is not 1.
    .PARAMETER Expected
        The dictionary the case requires.
    .PARAMETER Actual
        The dictionary produced by the code under test.
    .PARAMETER Comparing
        The pairs already being compared further up the recursion, handed on to
        Test-ValueEqual.
    .OUTPUTS
        True when they are equal.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [IDictionary]$Expected,

        [Parameter(Mandatory)]
        [IDictionary]$Actual,

        [Parameter(Mandatory)]
        [List[object]]$Comparing
    )

    # PSBase: a key named Count would otherwise be read in place of the count.
    if ($Expected.PSBase.Count -ne $Actual.PSBase.Count) {
        return $false
    }

    $actualEntries = [Dictionary[object, object]]::new()
    foreach ($entry in $Actual.GetEnumerator()) {
        $actualEntries[(Get-BaseValue $entry.Key)] = $entry.Value
    }

    foreach ($entry in $Expected.GetEnumerator()) {
        $key = Get-BaseValue $entry.Key
        if (-not $actualEntries.ContainsKey($key)) {
            return $false
        }

        $equal = Test-ValueEqual -Expected $entry.Value -Actual $actualEntries[$key] -Comparing $Comparing
        if (-not $equal) {
            return $false
        }
    }

    return $true
}
