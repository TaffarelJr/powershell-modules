using namespace System.Text
using namespace System.Threading

function Enter-Utf8Console {
    <#
    .SYNOPSIS
        Pins the console's output and input encodings to UTF-8 for the calling
        command.
    .DESCRIPTION
        Not exported. A child writes to the console's output code page, and
        reads the text it is sent on standard input with the input code page,
        so both are pinned: the child then writes UTF-8 and reads the UTF-8 it
        is sent.

        Every runspace sees the same encoding, so concurrent callers, such as
        ForEach-Object -Parallel runspaces, share one pin: the first in records
        the original encodings and the last out, through Exit-Utf8Console,
        restores them. Pinning and restoring per call lets an overlapping call
        restore a value another call already pinned, leaving UTF-8 behind, or
        restore the original under a call that is still decoding. The count is
        this process's own: another process in the same console that lets go
        of its pin restores the original under this one.

        Call it inside the try whose finally calls Exit-Utf8Console with the
        same -Pin. A call can be stopped, with Ctrl+C say, before this starts
        or as it ends, and only what it writes in -Pin tells the two apart.
    .PARAMETER Pin
        A hashtable of the caller's own, with Held $false. Held is $true once
        there is something for Exit-Utf8Console to undo, also when this
        function fails after that.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Pin
    )

    $gate = $script:ConsoleEncodingGate
    [Monitor]::Enter($gate)
    try {
        $gate.Depth++
        $Pin.Held = $true
        if ($gate.Depth -gt 1) {
            return
        }

        $utf8 = [UTF8Encoding]::new($false)
        $before = Get-ConsoleEncoding
        if ($before.Output.CodePage -ne $utf8.CodePage) {
            $gate.Original = $before.Output
        }

        if ($before.Input.CodePage -ne $utf8.CodePage) {
            $gate.OriginalInput = $before.Input
        }

        Set-ConsoleEncoding -OutputEncoding $utf8 -InputEncoding $utf8
    }
    finally {
        [Monitor]::Exit($gate)
    }
}
