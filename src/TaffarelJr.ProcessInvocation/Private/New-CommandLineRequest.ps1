using namespace System.Collections
using namespace System.Diagnostics.CodeAnalysis

function New-CommandLineRequest {
    <#
    .SYNOPSIS
        Returns the request an interceptor is asked to answer: the call as the
        caller made it.
    .DESCRIPTION
        Not exported. What an interceptor reads is a copy, so changing it
        changes nothing for the call or the caller: Command (as the caller gave
        it), Arguments, StdIn, WorkingDirectory (resolved, in full),
        Environment (a copy of what the call set), TimeoutSeconds, each $null
        when the call did not give it; SeparateStderr, true or false; and Kind,
        as Get-CommandLineKind judges the command by its name. -Mask is not part
        of it, because a mask is a secret.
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
    .PARAMETER SeparateStderr
        Keeps stderr apart, as the real call would.
    .OUTPUTS
        The request, as an object.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    [SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Builds an object in memory; nothing outside the process changes.')]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$StdIn,

        [string]$WorkingDirectory,

        [IDictionary]$Environment,

        [int]$TimeoutSeconds,

        [switch]$SeparateStderr
    )

    $request = [PSCustomObject]@{
        Command          = $Command
        Arguments        = [string[]]@($Arguments)
        StdIn            = $null
        WorkingDirectory = $null
        Environment      = $null
        TimeoutSeconds   = $null
        SeparateStderr   = [bool]$SeparateStderr
        Kind             = Get-CommandLineKind -Name $Command
    }

    if ($PSBoundParameters.ContainsKey('StdIn')) {
        $request.StdIn = $StdIn
    }

    if ($PSBoundParameters.ContainsKey('WorkingDirectory')) {
        $request.WorkingDirectory = $WorkingDirectory
    }

    if ($null -ne $Environment) {
        $copy = @{}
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
