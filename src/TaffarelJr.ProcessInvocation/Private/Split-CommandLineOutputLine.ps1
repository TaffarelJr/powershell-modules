function Split-CommandLineOutputLine {
    <#
    .SYNOPSIS
        Splits the text a process wrote into lines.
    .DESCRIPTION
        Not exported. A line ends at CRLF, CR or LF. Splitting leaves one empty
        element where the text ended with a line break, or for no text at all,
        and that one is dropped, so a command that printed nothing gives no
        lines. A blank line in the middle stays a blank line.
    .PARAMETER Text
        What the process wrote.
    .OUTPUTS
        The lines, one at a time.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [AllowEmptyString()]
        [string]$Text = ''
    )

    $lines = [regex]::Split($Text, '\r\n|\r|\n')
    $count = $lines.Count
    if ($lines[-1] -eq '') {
        $count--
    }

    return $lines | Select-Object -First $count
}
