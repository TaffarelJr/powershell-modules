using namespace System.Text

function Hide-UrlCredential {
    <#
    .SYNOPSIS
        Returns text with every credential a URL in it carries replaced by
        ***.
    .DESCRIPTION
        For text a person reads - a message, a -WhatIf target, a command line -
        that may hold a URL a caller gave, as in
        https://x-access-token:<token>@github.com/o/r: the user information of
        such a URL is replaced by ***, and everything else is kept as it is.

        A credential is:
        - USER:PASSWORD@, with or without a scheme in front: from the start of
          the user name to the last @ before the next ://, so the password may
          hold @, /, :, %, #, ?, brackets, or spaces, and the user name an @
          (an e-mail address), brackets, digits, spaces, or colons (the first
          colon is read as the start of the password, and both are hidden);
        - after ://, a user name or token alone, up to the last @ before the
          first slash or colon;
        - in text without a scheme, a user name or token alone whose @ a host
          and a slash follow, as in TOKEN@HOST/OWNER/REPO. The SSH form's user,
          as in git@HOST:OWNER/REPO, is not a credential and is kept.

        Hiding errs toward hiding too much: an @ later in the text, such as in
        a path after a credential, after HOST:PORT, or in an e-mail address
        after any colon, hides everything up to it too, which leaves that part
        unreadable but shows no secret. Not hidden whole: a password holding
        ://, a user name holding a slash, and, without a scheme, a user name
        alone that holds white space. A token in a query string
        (?access_token=...) is not user information and is not hidden.

        The text is read as one, line breaks included, so an @ on a later line
        can hide earlier ones; pipe several lines in to hide each on its own.
        The time taken grows with the length of the text, never with its
        square, so a long line of output is cheap to hide. Hiding what it
        returns gives the same text back.
    .PARAMETER Text
        The text to hide credentials in. $null and empty text give empty text.
    .INPUTS
        System.String. The text, one string at a time.
    .OUTPUTS
        System.String. The text, with every credential replaced by ***.
    .EXAMPLE
        Hide-UrlCredential -Text 'Cloning https://user:SENTINEL_TOKEN@github.com/o/r'

        Returns 'Cloning https://***@github.com/o/r'.
    .EXAMPLE
        Get-Content -LiteralPath ./build.log | Hide-UrlCredential

        Hides credentials in each line of a log on its own, so an @ on one line
        cannot hide the lines before it.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/README.md
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Text
    )

    process {
        $ErrorActionPreference = 'Stop'

        $spans = @(Find-UrlCredentialSpan -Text $Text)
        if ($spans.Count -eq 0) {
            return $Text
        }

        $shown = [StringBuilder]::new($Text.Length)
        $kept = 0
        foreach ($span in $spans) {
            $null = $shown.Append($Text, $kept, $span.Start - $kept).Append('***@')
            $kept = $span.End + 1
        }

        return $shown.Append($Text, $kept, $Text.Length - $kept).ToString()
    }
}
