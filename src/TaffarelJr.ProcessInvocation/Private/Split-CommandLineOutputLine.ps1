using namespace System.Collections.Generic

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

    $lines = [List[string]]::new()
    foreach ($line in [regex]::Split($Text, '\r\n|\r|\n')) {
        $lines.Add($line)
    }

    if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') {
        $lines.RemoveAt($lines.Count - 1)
    }

    Write-Output $lines
}
