using namespace System.Management.Automation

function Test-WildcardMatch {
    <#
    .SYNOPSIS
        Says whether any of the wildcard patterns matches the text.
    .PARAMETER Pattern
        The patterns. With none, nothing matches.
    .PARAMETER Text
        The text to match.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [WildcardPattern[]]$Pattern,

        [Parameter(Mandatory)]
        [string]$Text
    )

    foreach ($candidate in $Pattern) {
        if ($candidate.IsMatch($Text)) {
            return $true
        }
    }

    return $false
}
