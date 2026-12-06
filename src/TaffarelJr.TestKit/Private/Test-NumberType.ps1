function Test-NumberType {
    <#
    .SYNOPSIS
        Reports whether a value is a number Assert-Equal compares by value.
    .DESCRIPTION
        Not exported. The numbers are the primitive integer and floating-point
        types, and decimal. A boolean, a character and the two pointer types are
        primitive but are not numbers here.
    .PARAMETER Value
        The value to look at.
    .OUTPUTS
        True for such a number.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [AllowNull()]
        $Value
    )

    if ($null -eq $Value) {
        return $false
    }

    $type = $Value.GetType()
    if ($type -eq [decimal]) {
        return $true
    }

    return $type.IsPrimitive -and $type -notin [bool], [char], [IntPtr], [UIntPtr]
}
