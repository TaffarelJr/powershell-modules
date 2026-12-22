using namespace System.Collections
using namespace System.Management.Automation

function Invoke-CommandLineCapture {
    <#
    .SYNOPSIS
        Runs an external command and returns its exit code and output.
    .DESCRIPTION
        Not exported - the one place output is captured, so
        Invoke-TolerantCommandLine and every command built on it cannot
        disagree about it.

        By default stderr is merged into the output, in the order it arrived:
        many tools write ordinary progress there even on success, and some
        write their error bodies to stdout, so a caller needs both whichever a
        tool favors. -SeparateStderr keeps it apart instead, for a caller that
        parses stdout and cannot have a warning in it. A blank line on stderr
        stays a blank line.

        The command never reads the console: with no -StdIn its input is already
        at its end, so a tool that asks a question reads no answer instead of
        waiting, unseen, for one.

        Output is decoded as UTF-8, and the console's code pages are pinned to
        UTF-8 for the call, so a tool that writes to the console's code page
        writes UTF-8, and one that reads -StdIn through it reads UTF-8.

        An argument that cmd.exe would act on is refused for a batch file, and
        an argument that is exactly --% is refused for a program, because
        PowerShell drops it, unless the program is run directly.

        -Environment and -TimeoutSeconds are what PowerShell's call operator
        cannot do, so a call using either goes to Invoke-CommandLineProcess,
        which runs the program directly: it must be an executable,
        not a PowerShell function, alias, or script.

        A command that cannot be started at all, whether not found, not
        executable, given arguments a PowerShell command cannot bind, or in no
        such working directory, is reported rather than thrown, so each caller
        decides what that means: Started is $false, ExitCode is 127 (the
        shell's own "command not found"), and Output is the reason, with any
        credential a URL in it carries hidden.

        It is the one place every call passes through, so it is where the
        command line is written to the verbose stream, before anything runs.
        What it returns is not masked: each caller decides what to show.

        A call an interceptor answers, as a test double does, is answered here,
        before any command is looked for, whichever route the call would have
        taken (Find-CommandLineInterceptorAnswer). Its arguments are checked
        as for a real command, by its name alone, since none is looked for.
        A command a test has faked in the table is answered the same way
        (Get-FakeCommandLineResult).
    .PARAMETER Command
        The command to run. Through the call operator a PowerShell function or
        alias of the same name runs ahead of an executable, as it would typed at
        the prompt.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Piped to the command, as UTF-8 with no byte-order mark, followed by a
        line break.
    .PARAMETER WorkingDirectory
        The folder to run in.
    .PARAMETER Environment
        Variables set for the command alone. Runs the command directly.
    .PARAMETER TimeoutSeconds
        How long the whole call may take before the command is killed. Runs the
        command directly.
    .PARAMETER SeparateStderr
        Returns stderr as ErrorOutput instead of merging it into Output.
    .PARAMETER Mask
        Values to hide in the verbose line and in a refusal that names the
        working directory.
    .OUTPUTS
        A hashtable with Started, ExitCode, Output (string[]), ErrorOutput
        (string[]) and TimedOut.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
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

        [switch]$SeparateStderr,

        [string[]]$Mask
    )

    Assert-CommandLineEnvironment -Environment $Environment

    $global:LASTEXITCODE = 0

    $verbose = @{
        Command   = $Command
        Arguments = $Arguments
        Mask      = $Mask
    }
    if ($WorkingDirectory) {
        $verbose.WorkingDirectory = $WorkingDirectory
    }

    Write-CommandLineVerboseLine @verbose

    $location = $null
    if ($WorkingDirectory) {
        $directory = Resolve-CommandLineWorkingDirectory -Path $WorkingDirectory -Mask $Mask
        if (-not $directory.Found) {
            $shown = Hide-UrlCredential -Text $WorkingDirectory
            return Get-NotStartedResult -Reason "Working directory not found: $shown"
        }

        $location = $directory.Path
    }

    $fake = @{
        Command        = $Command
        Arguments      = $Arguments
        SeparateStderr = $SeparateStderr
    }
    if ($location) {
        $fake.WorkingDirectory = $location
    }

    foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $fake[$name] = $PSBoundParameters[$name]
        }
    }

    $isDirect = $Environment -or $TimeoutSeconds -gt 0

    if ($script:CommandLineInterceptors.Count -gt 0) {
        $request = New-CommandLineRequest @fake
        $answer = Find-CommandLineInterceptorAnswer -Request $request
        if ($null -ne $answer) {
            Assert-ArgumentsReachCommandUnchanged -Kind $request.Kind -Name $Command -Arguments $Arguments `
                -IsDirect:$isDirect

            $intercepted = ConvertTo-CommandLineResultFromInterceptorAnswer -Request $request -Answer $answer
            if ($intercepted.Started) {
                $global:LASTEXITCODE = $intercepted.ExitCode
            }

            return $intercepted
        }
    }

    $faked = Get-FakeCommandLineResult @fake
    if ($null -ne $faked) {
        if ($faked.Started) {
            $global:LASTEXITCODE = $faked.ExitCode
        }

        return $faked
    }

    if ($location) {
        Push-Location -LiteralPath $location
    }

    try {
        $resolved = Find-CommandLineTarget -Command $Command -ApplicationOnly:$isDirect

        $kind = Get-CommandLineKind -Resolved $resolved
        $found = $kind -eq 'Other' ? '' : $resolved.Source
        Assert-ArgumentsReachCommandUnchanged -Kind $kind -Name $found -Arguments $Arguments -IsDirect:$isDirect

        if ($isDirect) {
            $direct = @{
                Command        = $Command
                Resolved       = $resolved
                Arguments      = $Arguments
                SeparateStderr = $SeparateStderr
            }
            foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds') {
                if ($PSBoundParameters.ContainsKey($name)) {
                    $direct[$name] = $PSBoundParameters[$name]
                }
            }

            return Invoke-CommandLineDirect @direct
        }

        $run = @{
            Command        = $Command
            Resolved       = $resolved
            Arguments      = $Arguments
            SeparateStderr = $SeparateStderr
        }
        if ($PSBoundParameters.ContainsKey('StdIn')) {
            $run.StdIn = $StdIn
        }

        return Invoke-CommandLineOperator @run
    }
    finally {
        if ($location) {
            Pop-Location
        }
    }
}
