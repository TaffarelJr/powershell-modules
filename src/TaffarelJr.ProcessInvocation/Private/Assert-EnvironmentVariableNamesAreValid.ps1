using namespace System.Collections

function Assert-EnvironmentVariableNamesAreValid {
    <#
    .SYNOPSIS
        Throws when an environment holds a name that cannot be a variable's.
    .DESCRIPTION
        Not exported. A name that is empty, blank, or contains '=' cannot be a
        variable's, and handing it to a process would fail in a way that names
        nothing the caller wrote. It is refused here, before anything runs,
        with the name in the message and the credential a URL in it carries
        hidden.
    .PARAMETER Environment
        The variables the caller asked for.
    #>
    [CmdletBinding()]
    param(
        [IDictionary]$Environment
    )

    if (-not $Environment) {
        return
    }

    # PSBase: a variable named Keys would otherwise be read in place of every
    # name.
    foreach ($name in $Environment.PSBase.Keys) {
        if ("$name" -notmatch '\S' -or "$name".Contains('=')) {
            $shown = Hide-UrlCredential -Text "$name"
            throw "-Environment name '$shown' is not a valid variable name:" +
            " it must not be empty, blank, or contain '='."
        }
    }
}
