using namespace System.Collections

function Invoke-CommandLineCapture {
    <#
    .SYNOPSIS
        Runs an external program and returns its exit code and output.
    .DESCRIPTION
        Not exported - the one place output is captured, so
        Invoke-TolerantCommandLine and every command built on it cannot
        disagree about it.

        Only a program is run: a PowerShell function, alias, cmdlet, or script
        of the same name is passed over.

        By default stderr is merged into the output, after stdout: many tools
        write ordinary progress there even on success, and some write their
        error bodies to stdout, so a caller needs both whichever a tool favors.
        -SeparateStderr keeps it apart instead, for a caller that parses stdout
        and cannot have a warning in it.

        Output is decoded as UTF-8, and the console's code pages are pinned to
        UTF-8 for the call, so a tool that writes to the console's code page
        writes UTF-8, and one that reads -StdIn through it reads UTF-8.

        An argument that cmd.exe would act on is refused for a batch file.

        A program that cannot be started at all, whether not found, not
        executable, or in no such working directory, is reported rather than
        thrown, so each caller decides what that means: Started is $false,
        ExitCode is 127 (the shell's own "command not found"), and Output is
        the reason, with any credential a URL in it carries hidden.

        It is the one place every call passes through, so it is where the
        command line is written to the verbose stream, before anything runs.
        What it returns is not masked: each caller decides what to show.

        While a test has put a fake in the slot the manifest names, every call
        is answered by it and nothing runs, before any program is looked for.
        The call's arguments are checked first, as for a real program, by its
        name alone, since none is looked for, so a call a real one refuses is
        refused and the fake never sees it.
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

    $call = @{
        Arguments      = $Arguments
        SeparateStderr = $SeparateStderr
    }
    foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $call[$name] = $PSBoundParameters[$name]
        }
    }

    $fake = [AppDomain]::CurrentDomain.GetData($script:CommandLineFakeSlot)
    if ($null -ne $fake) {
        Assert-BatchFileArgumentHasNoCmdMetacharacter -Program $Command -Arguments $Arguments

        if ($location) {
            $call.WorkingDirectory = $location
        }

        $request = New-CommandLineRequest -Command $Command @call
        $answer = $fake.Respond($request)
        $faked = ConvertTo-CommandLineResultFromFakeAnswer -Request $request -Answer $answer
        if ($faked.Started) {
            $global:LASTEXITCODE = $faked.ExitCode
        }

        return $faked
    }

    if ($location) {
        Push-Location -LiteralPath $location
    }

    try {
        $program = Find-ProgramPath -Command $Command
        if (-not $program) {
            $reason = "'$Command' is not a program on PATH, and not the path to one."
            return Get-NotStartedResult -Reason (Hide-UrlCredential -Text $reason)
        }

        Assert-BatchFileArgumentHasNoCmdMetacharacter -Program $program -Arguments $Arguments

        Enter-Utf8Console
        try {
            $result = Invoke-CommandLineProcess -Program $program @call
        }
        finally {
            Exit-Utf8Console
        }

        if ($result.Started) {
            $global:LASTEXITCODE = $result.ExitCode
        }

        return $result
    }
    finally {
        if ($location) {
            Pop-Location
        }
    }
}
