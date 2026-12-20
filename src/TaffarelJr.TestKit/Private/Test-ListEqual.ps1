using namespace System.Collections.Generic

function Test-ListEqual {
    <#
    .SYNOPSIS
        Reports whether two lists have the same length and equal elements in the
        same order.
    .DESCRIPTION
        Not exported. Each pair of elements is compared by Test-ValueEqual.
    .PARAMETER Expected
        The elements the case requires.
    .PARAMETER Actual
        The elements produced by the code under test.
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
        [AllowEmptyCollection()]
        [AllowNull()]
        [object[]]$Expected,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [AllowNull()]
        [object[]]$Actual,

        [Parameter(Mandatory)]
        [List[object]]$Comparing
    )

    if ($Expected.Count -ne $Actual.Count) {
        return $false
    }

    for ($i = 0; $i -lt $Expected.Count; $i++) {
        if (-not (Test-ValueEqual -Expected $Expected[$i] -Actual $Actual[$i] -Comparing $Comparing)) {
            return $false
        }
    }

    return $true
}
