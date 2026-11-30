using namespace System.Management.Automation
using namespace System.Text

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

        The command never reads the console: with no -StdIn its input is
        already at its end, so a tool that asks a question reads no answer
        instead of waiting, unseen, for one.

        Output is decoded as UTF-8, and the console's code pages are pinned to
        UTF-8 for the call, so a tool that writes to the console's code page
        writes UTF-8, and one that reads -StdIn through it reads UTF-8.

        An argument that cmd.exe would act on is refused for a batch file, and
        an argument that is exactly --% is refused for a program, because
        PowerShell drops it.

        The caller's own state must not reach the command, so four things are
        pinned for the call: $LASTEXITCODE, which a command that is a function
        or alias never sets, so a stale value would be read as its result;
        $PSNativeCommandUseErrorActionPreference, which would turn a reported
        failure into a throw; $PSNativeCommandArgumentPassing, which would
        drop empty arguments and strip quotes; and $OutputEncoding, which would
        encode -StdIn as the caller's profile chose, a byte-order mark
        included. $LASTEXITCODE is left holding the command's exit code.

        A command that cannot be started at all - not found, not executable,
        or no such working directory - is reported rather than thrown, so each
        caller decides what that means: Started is $false, ExitCode is 127 (the
        shell's own "command not found"), and Output is the reason, with any
        credential a URL in it carries hidden.

        It is the one place every call passes through, so it is where the
        command line is written to the verbose stream, before anything runs.
        What it returns is not masked: each caller decides what to show.
    .PARAMETER Command
        The command to run. A PowerShell function or alias of the same name
        runs ahead of an executable, as it would typed at the prompt.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Piped to the command, as UTF-8 with no byte-order mark, ended with one
        newline.
    .PARAMETER WorkingDirectory
        The folder to run in.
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

        [switch]$SeparateStderr,

        [string[]]$Mask
    )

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

    if ($location) {
        Push-Location -LiteralPath $location
    }

    try {
        $resolved = Find-CommandLineTarget -Command $Command

        Assert-BatchFileArgument -Command $resolved -Arguments $Arguments
        Assert-StopParsingArgument -Command $resolved -Arguments $Arguments

        $global:LASTEXITCODE = 0
        $PSNativeCommandUseErrorActionPreference = $false
        $PSNativeCommandArgumentPassing = if ($IsWindows) { 'Windows' } else { 'Standard' }
        $OutputEncoding = [UTF8Encoding]::new($false)

        $isPowerShellCommand = $resolved -is [FunctionInfo] -or
        $resolved -is [CmdletInfo] -or
        $resolved -is [ExternalScriptInfo]
        $isPiped = $PSBoundParameters.ContainsKey('StdIn') -or -not $isPowerShellCommand
        $piped = @()
        if ($PSBoundParameters.ContainsKey('StdIn')) {
            $piped = @($StdIn)
        }

        $target = $Command
        if ($null -ne $resolved) {
            $target = $resolved
        }

        Enter-Utf8Console
        try {
            if ($isPiped) {
                $items = $piped | & $target @Arguments 2>&1
            }
            else {
                $items = & $target @Arguments 2>&1
            }

            $exitCode = $LASTEXITCODE
        }
        catch [CommandNotFoundException], [ApplicationFailedException] {
            $reason = @($_.Exception.Message -split '\r?\n' | Hide-UrlCredential)
            return Get-NotStartedResult -Reason $reason
        }
        finally {
            Exit-Utf8Console
        }
    }
    finally {
        if ($location) {
            Pop-Location
        }
    }

    $outcome = @{
        Item           = @($items)
        ExitCode       = $exitCode
        SeparateStderr = $SeparateStderr
    }

    return ConvertTo-CommandLineResult @outcome
}
