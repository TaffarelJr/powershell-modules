using namespace System.Collections
using namespace System.Management.Automation

function Invoke-CommandLineDirect {
    <#
    .SYNOPSIS
        Runs an executable as a process of its own and returns its exit code and
        output.
    .DESCRIPTION
        Not exported. The route Invoke-CommandLineCapture takes when a call asks
        for an environment of its own or a timeout. The command must be an
        executable: nothing that is not one is looked up, so a PowerShell
        function, alias or script of the same name is never run, and a command
        that resolved to nothing is reported as not started.

        The console is pinned to UTF-8 around the call, as for the call
        operator, so a tool that writes to the console's code page writes UTF-8.
        $LASTEXITCODE is left holding the exit code of a process that started.
    .PARAMETER Command
        The name the caller gave, for the message when it is not an executable.
    .PARAMETER Resolved
        The executable, as Find-CommandLineTarget resolved it with
        -ApplicationOnly. $null when there is none.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Written to the process.
    .PARAMETER Environment
        Variables set for the process alone.
    .PARAMETER TimeoutSeconds
        How long the whole call may take.
    .PARAMETER SeparateStderr
        Keeps stderr apart.
    .OUTPUTS
        A hashtable, as Invoke-CommandLineProcess returns one.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [AllowNull()]
        [CommandInfo]$Resolved,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$StdIn,

        [IDictionary]$Environment,

        [int]$TimeoutSeconds,

        [switch]$SeparateStderr
    )

    $global:LASTEXITCODE = 0
    if ($null -eq $Resolved) {
        $reason = "'$Command' is not an executable on PATH, and not the path to one."
        return Get-NotStartedResult -Reason (Hide-UrlCredential -Text $reason)
    }

    $run = @{
        Program        = $Resolved.Source
        Arguments      = $Arguments
        SeparateStderr = $SeparateStderr
    }
    foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $run[$name] = $PSBoundParameters[$name]
        }
    }

    Enter-Utf8Console
    try {
        $result = Invoke-CommandLineProcess @run
    }
    finally {
        Exit-Utf8Console
    }

    if ($result.Started) {
        $global:LASTEXITCODE = $result.ExitCode
    }

    return $result
}
