using namespace System.Diagnostics
using namespace System.Diagnostics.CodeAnalysis
using namespace System.IO

function Close-ProcessInput {
    <#
    .SYNOPSIS
        Closes a process's standard input, so the process reads its end.
    .DESCRIPTION
        Not exported. A process may exit without reading all of its input, and
        that is not a failure. On Linux and macOS closing the input then
        throws, because the pipe is broken, so that error is ignored.
    .PARAMETER Process
        The process, with its standard input redirected and nothing still
        writing to it.
    #>
    [SuppressMessageAttribute(
        'PSAvoidUsingEmptyCatchBlock',
        '',
        Justification = 'A process may exit without reading its input; that is not a failure.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [Process]$Process
    )

    try {
        $Process.StandardInput.Close()
    }
    catch [IOException] {
    }
}
