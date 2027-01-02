using namespace System.Diagnostics.CodeAnalysis
using namespace System.IO
using namespace System.Text

function Set-ConsoleEncoding {
    <#
    .SYNOPSIS
        Sets the console's output and input encodings, each only when its code
        page differs.
    .DESCRIPTION
        Not exported. Does nothing when there is no console at all (a service,
        a GUI host, a detached process), since then there is no console code
        page for a child to inherit.
    .PARAMETER OutputEncoding
        The encoding a program that writes to the console is to use, or $null
        to leave it as it is.
    .PARAMETER InputEncoding
        The encoding a program that reads from the console is to use, or $null
        to leave it as it is.
    #>
    [SuppressMessageAttribute(
        'PSAvoidUsingEmptyCatchBlock',
        '',
        Justification = 'With no console there is no code page to set.')]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Private: it is part of running a command, which the caller decided on.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowNull()]
        [Encoding]$OutputEncoding,

        [Parameter(Mandatory)]
        [AllowNull()]
        [Encoding]$InputEncoding
    )

    try {
        $current = Get-ConsoleEncoding
        if ($OutputEncoding -and $OutputEncoding.CodePage -ne $current.Output.CodePage) {
            [Console]::OutputEncoding = $OutputEncoding
        }

        if ($InputEncoding -and $InputEncoding.CodePage -ne $current.Input.CodePage) {
            [Console]::InputEncoding = $InputEncoding
        }
    }
    catch [IOException] {
    }
}
