using namespace System.Collections

function Assert-EveryProcessInvocationCopyReadsTheInterceptorSlot {
    <#
    .SYNOPSIS
        Throws when a loaded copy of TaffarelJr.ProcessInvocation would not ask
        the fakes before it runs a program.
    .DESCRIPTION
        Not exported. A copy asks the fakes when its manifest names, in
        PrivateData.CommandLineInterceptorSlot, the slot this module puts them
        in. A copy that does not, such as one released before the interceptor
        list existed, runs the real program whatever is faked, and
        Get-Module -All lists every copy a module under test may have imported
        for itself, so each is checked. A version number cannot tell the copies
        apart, because the released and the unreleased one both say 0.1.0.

        Only the copies loaded in this runspace are seen. Nothing loaded is no
        copy to refuse.
    #>
    [CmdletBinding()]
    param()

    foreach ($copy in @(Get-Module -Name TaffarelJr.ProcessInvocation -All)) {
        $data = $copy.PrivateData
        $declared = $data -is [IDictionary] ? $data['CommandLineInterceptorSlot'] : $null
        if (-not [string]::Equals($declared, $script:CommandLineInterceptorSlot, [StringComparison]::Ordinal)) {
            throw "The loaded TaffarelJr.ProcessInvocation $($copy.Version) at '$($copy.Path)' does not read the" +
            ' list of fakes this module fills, so a call through it would run the real program.' +
            ' Import version 0.2.0 or later of it instead.'
        }
    }
}
