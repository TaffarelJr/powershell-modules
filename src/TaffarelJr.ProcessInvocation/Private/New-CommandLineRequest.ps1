using namespace System.Collections
using namespace System.Diagnostics.CodeAnalysis

function New-CommandLineRequest {
    <#
    .SYNOPSIS
        Returns one call as an object: what a fake is asked to answer, and what
        a real program is run from.
    .DESCRIPTION
        Not exported. It is a copy, so a fake that changes it changes nothing
        for the caller: Command (as the caller gave it), Arguments (empty when
        there are none), and StdIn, WorkingDirectory (resolved, in full),
        Environment and TimeoutSeconds, each $null when the call did not give
        it. -Mask is not part of it, because a mask is a secret.

        The names in Environment ignore case on Windows alone, as the system's
        own do.
    .PARAMETER Command
        The command as the caller gave it.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        What the call piped to the command.
    .PARAMETER WorkingDirectory
        The folder the call runs in, already resolved.
    .PARAMETER Environment
        The variables the call sets for the command alone.
    .PARAMETER TimeoutSeconds
        How long the call allows.
    .OUTPUTS
        The request, as an object.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Builds an object in memory; nothing outside the process changes.')]
    [SuppressMessageAttribute(
        'PSUseLiteralInitializerForHashtable',
        '',
        Justification = 'Case counts in a variable''s name off Windows, and a literal always ignores it.')]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$StdIn,

        [string]$WorkingDirectory,

        [IDictionary]$Environment,

        [int]$TimeoutSeconds
    )

    $request = [PSCustomObject]@{
        Command          = $Command
        Arguments        = [string[]]@($Arguments)
        StdIn            = $null
        WorkingDirectory = $null
        Environment      = $null
        TimeoutSeconds   = $null
    }

    if ($PSBoundParameters.ContainsKey('StdIn')) {
        $request.StdIn = $StdIn
    }

    if ($PSBoundParameters.ContainsKey('WorkingDirectory')) {
        $request.WorkingDirectory = $WorkingDirectory
    }

    if ($null -ne $Environment) {
        $nameComparer = $IsWindows ? [StringComparer]::OrdinalIgnoreCase : [StringComparer]::Ordinal
        $copy = [hashtable]::new($nameComparer)
        foreach ($variable in $Environment.GetEnumerator()) {
            $copy[$variable.Key] = $variable.Value
        }

        $request.Environment = $copy
    }

    if ($PSBoundParameters.ContainsKey('TimeoutSeconds')) {
        $request.TimeoutSeconds = $TimeoutSeconds
    }

    return $request
}
