using namespace System.Diagnostics.CodeAnalysis
using namespace System.Management

function Get-BaseValue {
    <#
    .SYNOPSIS
        Returns a value without the PSObject wrapper PowerShell puts around
        some of them.
    .DESCRIPTION
        Not exported. Many cmdlet results carry the wrapper, so a type test on
        one answers for the wrapper. A PSCustomObject keeps it, since that is
        what it is. The value comes back as one object even when it is an array.
    .PARAMETER Value
        The value to unwrap.
    .OUTPUTS
        The value.
    #>
    [CmdletBinding()]
    [SuppressMessageAttribute(
        'PSUseOutputTypeCorrectly',
        '',
        Justification = 'The value is any type, and the comma keeps an array as one value.')]
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [AllowEmptyCollection()]
        $Value
    )

    if ($Value -is [PSObject]) {
        $base = $Value.PSObject.BaseObject
        # [PSCustomObject] is PowerShell's name for PSObject, so it cannot tell
        # the two apart; the real type is in this namespace.
        if ($base -isnot [Automation.PSCustomObject]) {
            return , $base
        }
    }

    return , $Value
}
