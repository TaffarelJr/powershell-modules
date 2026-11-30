using namespace System.IO
using namespace System.Text

function Open-CommandLineStreamReader {
    <#
    .SYNOPSIS
        Returns a reader that collects what a process writes to one stream,
        without waiting for it.
    .DESCRIPTION
        Not exported. The reader starts one asynchronous read and keeps what
        arrives in a buffer of its own, so reading two streams cannot deadlock
        on a full pipe, and a process that writes more than a pipe holds is
        never left waiting. Pending is the read in flight, and $null once the
        stream has ended.
    .PARAMETER Stream
        The standard output or standard error of the process.
    .OUTPUTS
        An object with Stream, Buffer, Text (a [StringBuilder]) and Pending.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [StreamReader]$Stream
    )

    $buffer = [char[]]::new(8192)
    return [PSCustomObject]@{
        Stream  = $Stream
        Buffer  = $buffer
        Text    = [StringBuilder]::new()
        Pending = $Stream.ReadAsync($buffer, 0, $buffer.Length)
    }
}
