using namespace System.IO
using namespace System.Text

function Enter-Utf8Output {
    <#
    .SYNOPSIS
        Sets the console's output encoding to UTF-8, and returns the encoding it
        replaced, or nothing when it changed none.
    .DESCRIPTION
        The markers ConsoleOutput prints are outside the legacy code pages, and
        the test files, which share the console, write in the same encoding.
        Pass what this returns to Exit-Utf8Output to put the old one back.
    #>
    [CmdletBinding()]
    [OutputType([Encoding])]
    param()

    $current = [Console]::OutputEncoding
    if ($current.CodePage -eq 65001) {
        return
    }

    try {
        [Console]::OutputEncoding = [UTF8Encoding]::new($false)
    }
    catch [IOException] {
        # With no console there is no code page to set, so nothing changed.
        return
    }

    return $current
}
