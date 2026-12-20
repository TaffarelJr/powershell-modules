function Hide-MaskedValue {
    <#
    .SYNOPSIS
        Returns text with every occurrence of each given value replaced by ***.
    .DESCRIPTION
        For text a person reads - a message, a command line, a line a command
        printed - that may hold a secret the caller passed as a value rather
        than inside a URL, such as a password given as an argument. The caller
        names the values; each is hidden wherever it appears, and everything
        else is kept as it is.

        Values are matched exactly: by ordinal comparison, so case counts and
        no culture changes the result. The longest value is matched first, so a
        value that holds another is hidden whole. A value of fewer than four
        characters is ignored: hiding it would garble the text and protect
        nothing real. A $null or empty value is ignored too, and so is a $null
        or empty list.

        This does not hide the credential a URL carries; Hide-UrlCredential
        does, and a message that can hold either goes through both. The text is
        taken as an argument or from the pipeline, one string at a time, as
        Hide-UrlCredential takes it.

        A secret belongs on standard input or in the environment, where nothing
        shows it; this is for the one that has to travel as an argument.
    .PARAMETER Text
        The text to hide the values in. $null and empty text give empty text.
        An object that is not a string, a hashtable for one, becomes its type
        name, so give the text a person would read.
    .PARAMETER Mask
        The values to hide, as plain text: a SecureString is refused, since it
        would hide only its type name. $null, an empty list, and $null or empty
        entries are allowed and ignored, so a caller passes the list it was
        given whether or not it holds anything. An entry of fewer than four
        characters is ignored.
    .INPUTS
        System.String. The text, one string at a time.
    .OUTPUTS
        System.String. The text, with every occurrence of each value replaced
        by ***.
    .EXAMPLE
        $line = 'git config password SENTINEL_SECRET_123'
        Hide-MaskedValue -Text $line -Mask 'SENTINEL_SECRET_123'

        Returns 'git config password ***'.
    .EXAMPLE
        Get-Content -LiteralPath ./build.log | Hide-MaskedValue -Mask $secret

        Hides the value in each line of a log.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/README.md
    .LINK
        Hide-UrlCredential
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Text,

        [Parameter(Mandatory, Position = 1)]
        [AllowNull()]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [object[]]$Mask
    )

    begin {
        $ErrorActionPreference = 'Stop'

        $pattern = Get-MaskPattern -Mask @(ConvertTo-MaskList -Mask $Mask)
    }

    process {
        if ($null -eq $pattern) {
            return $Text
        }

        return $pattern.Replace($Text, '***')
    }
}
