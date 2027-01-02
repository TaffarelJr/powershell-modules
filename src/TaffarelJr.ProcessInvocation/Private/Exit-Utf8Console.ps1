using namespace System.Threading

function Exit-Utf8Console {
    <#
    .SYNOPSIS
        Lets go of the UTF-8 pin Enter-Utf8Console took, restoring the original
        encodings when the last holder lets go.
    .DESCRIPTION
        Not exported. Call it from a finally block. A pin that is not held is
        left alone, so it is safe when Enter-Utf8Console never ran.
    .PARAMETER Pin
        The hashtable Enter-Utf8Console was given. Held is $false afterwards.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Pin
    )

    if (-not $Pin.Held) {
        return
    }

    $gate = $script:ConsoleEncodingGate
    [Monitor]::Enter($gate)
    try {
        $Pin.Held = $false
        $gate.Depth--
        if ($gate.Depth -eq 0) {
            Set-ConsoleEncoding -OutputEncoding $gate.Original -InputEncoding $gate.OriginalInput
            $gate.Original = $null
            $gate.OriginalInput = $null
        }
    }
    finally {
        [Monitor]::Exit($gate)
    }
}
