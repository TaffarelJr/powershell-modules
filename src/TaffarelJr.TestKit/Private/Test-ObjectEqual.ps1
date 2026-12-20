using namespace System.Collections.Generic

function Test-ObjectEqual {
    <#
    .SYNOPSIS
        Reports whether two PSCustomObjects have the same property names,
        compared case-sensitively, and equal values.
    .DESCRIPTION
        Not exported. Each pair of values is compared by Test-ValueEqual.
    .PARAMETER Expected
        The object the case requires.
    .PARAMETER Actual
        The object produced by the code under test.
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
        $Expected,

        [Parameter(Mandatory)]
        $Actual,

        [Parameter(Mandatory)]
        [List[object]]$Comparing
    )

    # PSObject.Properties looks a name up case-insensitively.
    $actualProperties = [Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($property in $Actual.PSObject.Properties) {
        $actualProperties[$property.Name] = $property.Value
    }

    $expectedProperties = @($Expected.PSObject.Properties)

    # PSBase: a property named Count would otherwise be read in place of the
    # count.
    if ($expectedProperties.Count -ne $actualProperties.PSBase.Count) {
        return $false
    }

    foreach ($property in $expectedProperties) {
        if (-not $actualProperties.ContainsKey($property.Name)) {
            return $false
        }

        $equal = Test-ValueEqual -Expected $property.Value `
            -Actual $actualProperties[$property.Name] `
            -Comparing $Comparing
        if (-not $equal) {
            return $false
        }
    }

    return $true
}
