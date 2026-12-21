using namespace System.Text

function Exit-Utf8Output {
    <#
    .SYNOPSIS
        Puts back the console output encoding that Enter-Utf8Output replaced.
    .PARAMETER Original
        What Enter-Utf8Output returned. With nothing, nothing is changed.
    #>
    [CmdletBinding()]
    param(
        [Encoding]$Original
    )

    if ($null -ne $Original) {
        [Console]::OutputEncoding = $Original
    }
}
