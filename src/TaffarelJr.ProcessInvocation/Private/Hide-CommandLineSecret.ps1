function Hide-CommandLineSecret {
    <#
    .SYNOPSIS
        Returns text with the -Mask values and the credential a URL carries
        hidden.
    .DESCRIPTION
        Not exported. The one place the order is fixed: the -Mask values first,
        as Hide-MaskedValue hides them, then the credential, as
        Hide-UrlCredential hides it, so every message the module builds hides
        the same things the same way.
    .PARAMETER Text
        The text to hide the values in.
    .PARAMETER Mask
        Values to hide, as Hide-MaskedValue takes them.
    .OUTPUTS
        The text, as a string.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Text,

        [string[]]$Mask
    )

    $masked = Hide-MaskedValue -Text $Text -Mask $Mask
    return Hide-UrlCredential -Text $masked
}
