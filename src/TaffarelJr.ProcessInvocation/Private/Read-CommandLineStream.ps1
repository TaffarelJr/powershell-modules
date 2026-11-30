function Read-CommandLineStream {
    <#
    .SYNOPSIS
        Takes in everything a stream reader has finished reading, and starts
        the next read.
    .DESCRIPTION
        Not exported. Appends each completed read to the reader's text and
        starts another, until a read returns nothing, which is the end of the
        stream: Pending is then $null. A read still in flight is left alone.
    .PARAMETER Reader
        A reader from Open-CommandLineStreamReader.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Reader
    )

    while ($null -ne $Reader.Pending -and $Reader.Pending.IsCompleted) {
        $count = $Reader.Pending.Result
        if ($count -eq 0) {
            $Reader.Pending = $null
        }
        else {
            $null = $Reader.Text.Append($Reader.Buffer, 0, $count)
            $Reader.Pending = $Reader.Stream.ReadAsync($Reader.Buffer, 0, $Reader.Buffer.Length)
        }
    }
}
