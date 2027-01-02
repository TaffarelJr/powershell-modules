using namespace System.Collections

function Invoke-CommandLineAfterCheck {
    <#
    .SYNOPSIS
        Checks a call, writes its command line to the verbose stream, runs it,
        and returns the result.
    .DESCRIPTION
        Not exported. Every call goes through here, so Invoke-CommandLine and
        Invoke-TolerantCommandLine cannot disagree about what one does.

        A mistake in the call itself, such as an environment name that cannot be
        a variable's, throws. A program that cannot be started at all, whether
        not found, not executable, or given a working directory that is missing
        or not a folder, is reported instead, so each caller decides what that
        means: Started is $false, ExitCode is 127 (the shell's own "command not
        found"), and ErrorOutput is the reason, with any credential a URL in it
        carries hidden.

        The result is not masked: each caller decides what to show.
    .PARAMETER Command
        The program to run: a name to find on PATH, or a path.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Written to the program, as UTF-8 with no byte-order mark, followed by a
        line break.
    .PARAMETER WorkingDirectory
        The folder to run in.
    .PARAMETER Environment
        Variables set for the program alone.
    .PARAMETER TimeoutSeconds
        How long the whole call may take before the program is killed.
    .PARAMETER Mask
        Values to hide in the verbose line and in a refusal that names the
        working directory. They are not part of the request.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult, as
        New-CommandLineResult makes it.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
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

        [string[]]$Mask
    )

    Assert-EnvironmentVariableNamesAreValid -Environment $Environment

    $verbose = @{
        Command   = $Command
        Arguments = $Arguments
        Mask      = $Mask
    }
    if ($WorkingDirectory) {
        $verbose.WorkingDirectory = $WorkingDirectory
    }

    Write-CommandLineVerboseLine @verbose

    $call = @{
        Command   = $Command
        Arguments = $Arguments
    }
    foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $call[$name] = $PSBoundParameters[$name]
        }
    }

    if ($WorkingDirectory) {
        $directory = Resolve-CommandLineWorkingDirectory -Path $WorkingDirectory -Mask $Mask
        if ($directory.Reason) {
            return New-NotStartedCommandLineResult -Reason $directory.Reason
        }

        $call.WorkingDirectory = $directory.Path
    }

    return Invoke-FakeOrRealCommandLine -Request (New-CommandLineRequest @call)
}
