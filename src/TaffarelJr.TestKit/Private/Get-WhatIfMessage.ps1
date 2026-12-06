using namespace System.Collections.Generic

function Get-WhatIfMessage {
    <#
    .SYNOPSIS
        Returns each 'What if:' message found in the lines of a transcript.
    .DESCRIPTION
        Not exported. A line that starts with 'What if: ', in that exact case,
        is a message, whoever printed it.

        A message about an operation and a target ("Performing the operation
        ... on target ...") whose target holds line breaks comes back as one
        entry, its lines joined with a line feed. That message is told by its
        last line ending in a quote and a period; any other message is its first
        line alone.
    .PARAMETER Line
        The lines of the transcript.
    .OUTPUTS
        The messages, one at a time.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Line = @()
    )

    $ordinal = [StringComparison]::Ordinal
    $messages = [List[string]]::new()
    for ($index = 0; $index -lt $Line.Count; $index++) {
        $message = $Line[$index]
        if (-not $message.StartsWith('What if: ', $ordinal)) {
            continue
        }

        # Such a message ends its last line with a quote and a period, which is
        # how a target that holds line breaks is seen to span several.
        $standard = $message.StartsWith('What if: Performing the operation "', $ordinal)
        if ($standard -and -not $message.EndsWith('".', $ordinal)) {
            $last = $index + 1
            while ($last -lt $Line.Count -and -not $Line[$last].EndsWith('".', $ordinal)) {
                $last++
            }

            if ($last -lt $Line.Count) {
                $message = $Line[$index..$last] -join "`n"
                $index = $last
            }
        }

        $messages.Add($message)
    }

    return $messages.ToArray()
}
