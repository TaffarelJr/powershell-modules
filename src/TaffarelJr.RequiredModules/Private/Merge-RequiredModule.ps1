using namespace System.Collections.Generic

function Merge-RequiredModule {
    <#
    .SYNOPSIS
        Adds required modules to a table keyed by name, keeping, for a module
        named more than once, the one that asks for the highest minimum.
    .PARAMETER Table
        The table to add to, keyed by module name without regard to case.
    .PARAMETER Module
        Results from Get-RequiredModule.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [Dictionary[string, object]]$Table,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [PSCustomObject[]]$Module
    )

    foreach ($candidate in $Module) {
        $known = $null
        if ($Table.TryGetValue($candidate.Name, [ref]$known)) {
            $isStricter = $null -ne $candidate.MinimumVersion -and
                ($null -eq $known.MinimumVersion -or
                    $candidate.MinimumVersion -gt $known.MinimumVersion)
            if (-not $isStricter) {
                continue
            }
        }

        $Table[$candidate.Name] = $candidate
    }
}
