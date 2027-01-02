using namespace System.Collections

function Invoke-CommandLine {
    <#
    .SYNOPSIS
        Runs an external command with its output captured, and throws if it
        fails.
    .DESCRIPTION
        Only for calls where a non-zero exit is genuinely an error. A call
        whose failure is itself a meaningful answer rather than an error
        should use Invoke-TolerantCommandLine instead.

        Every failure throws a message saying what was being attempted and why
        it failed: the command line, quoted so it can be pasted back into
        PowerShell, with the exit code and the command's own output, or, for a
        command that could not be started at all, the reason. Any credential a
        URL carries is hidden there, as Hide-UrlCredential hides it: in the
        activity, in each word of the command line, and in each line the
        command printed, each on its own, so an @ in one cannot hide another.
        A secret that is not part of a URL, and has to travel as an argument,
        is named in -Mask and hidden the same way, as Hide-SecretValue hides
        it.

        It runs external programs only: a PowerShell function, alias, cmdlet,
        or script of the same name is never run.

        The command never reads the console: with no -StdIn its input is
        already at its end, so a tool that asks a question reads no answer
        instead of waiting, unseen, for one.

        Output is decoded as UTF-8, and the console's code pages are pinned to
        UTF-8 for the call, so a tool that writes to the console's code page
        writes UTF-8. A tool that always writes UTF-16 or a legacy code page
        comes back garbled.

        An argument that cmd.exe would act on, any of " & | < > ^ %, is refused
        with a throw for a batch file. cmd.exe also splits a batch file's
        argument at ; , and =, and drops an empty one, so the batch file's own
        %1 and %2 can be shifted.

        Only stdout is returned, so a warning or progress the command writes to
        stderr cannot end up in what the caller parses. A failure message shows
        both, stdout first. To read what a command that succeeds writes to
        stderr, use Invoke-TolerantCommandLine, which returns each on its own.

        $LASTEXITCODE is left holding the command's exit code, 124 after a
        timeout, or 127 when nothing was started.

        With -Verbose, the command line is written to the verbose stream before
        the command runs, with credentials and -Mask values hidden as in a
        failure message. What goes to -StdIn, and the values of -Environment,
        are never shown. A caller's own -Verbose, or its $VerbosePreference,
        reaches this command even from another module.

        A failure is a terminating error for this call. Under -ErrorAction
        SilentlyContinue or Ignore it still ends the call, so no output is
        returned for a command that failed.

        This command has no -WhatIf of its own: it runs what the caller hands
        it, so the caller that decided to change something holds the guard.
    .PARAMETER Activity
        What was being attempted, as a phrase that reads before "failed".
    .PARAMETER Command
        The program to run: a name to find on PATH, or a path. A PowerShell
        function, alias, cmdlet, or script of the same name is never run; for a
        script, run pwsh with -File. A relative path is looked up where the
        command runs: in -WorkingDirectory when one is given. A wildcard
        character in it is part of the name, not a pattern.
    .PARAMETER Argument
        One element per argument, as an explicit array; -Arguments is an alias.
        An empty string, an empty array, and $null are all allowed.
    .PARAMETER StdIn
        Piped to the command instead of appearing in its arguments, as UTF-8
        with no byte order mark, followed by a line break. Use this for a value
        that must not reach the console: the failure message renders the whole
        argument vector, so a secret passed as an argument, other than a URL's
        credential, would be printed by it unless -Mask names it. A command
        that exits without reading it is not a failure.
    .PARAMETER WorkingDirectory
        The directory to run in, a folder on disk. A missing one, or a path that
        is not a folder, throws as a command that could not start; one on
        another provider, such as HKCU:\Software or Env:\, is refused with a
        throw naming it. A relative one is relative to PowerShell's current
        location, which is also where the command runs when this is left out. A
        blank one, $null included, is refused, so a variable that was never set
        cannot run the command in the wrong folder.
    .PARAMETER Environment
        Variables set for the command alone, over a copy of this process's; a
        $null value removes one. A name that is empty, blank, or contains '='
        cannot be a variable's and is refused with a throw.
    .PARAMETER TimeoutSeconds
        How long the whole call may take, 1 to 86400 seconds, before the
        command is killed, along with the processes it started, and the call
        throws, leaving $LASTEXITCODE at 124. One whose own parent has already
        exited may not be found, and then keeps running. After a short grace
        the call gives up on the output it holds open and closes it, so
        anything it writes there later fails.
    .PARAMETER Mask
        Values to hide wherever this command shows them: in the failure message
        - the activity, each word of the command line, the reason, and each
        line the command printed - and in the verbose line. Each is replaced by
        *** as Hide-SecretValue does, so a value of fewer than four characters
        is ignored, and $null or an empty entry is too. In the lines the
        command printed, a value that holds a line break is hidden a line of it
        at a time. What the command returns on success is not changed. Plain
        text only: a SecureString is refused, since it would hide just its type
        name. Give a secret by variable: PowerShell's own error view quotes the
        line of the calling script, so a secret written in it is shown there.
    .INPUTS
        None.
    .OUTPUTS
        System.String. The command's stdout, one line at a time. Wrap the call
        in @() to collect it as an array: one line, or none, would otherwise
        come back as a string or $null.
    .EXAMPLE
        $files = @(Invoke-CommandLine -Activity 'Listing tracked files' -Command 'git' -Argument @('ls-files'))

        Collects a command's output as an array, and throws "Listing tracked
        files failed: git ls-files (exit 128)" followed by git's own message
        when the folder is not a repository.
    .EXAMPLE
        Invoke-CommandLine 'gh' @('auth', 'login', '--with-token') -StdIn $token -Activity 'Saving the token'

        Hands a secret over on standard input, where a failure message never
        shows it.
    .EXAMPLE
        Invoke-CommandLine 'some-tool' @('login', '--password', $password) -Activity 'Signing in' -Mask $password

        Hides the password, which the tool takes only as an argument, in the
        failure message and in the verbose line.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/README.md
    .LINK
        Invoke-TolerantCommandLine
    .LINK
        Hide-SecretValue
    .LINK
        Hide-UrlCredential
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Activity,

        [Parameter(Mandatory, Position = 0)]
        [string]$Command,

        [Parameter(Position = 1)]
        [Alias('Arguments')]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Argument = @(),

        [string]$StdIn,

        [ValidatePattern('\S', ErrorMessage = '-WorkingDirectory is blank: give a folder, or leave it out.')]
        [string]$WorkingDirectory,

        [IDictionary]$Environment,

        [ValidateRange(1, 86400)]
        [int]$TimeoutSeconds,

        [object[]]$Mask
    )

    $ErrorActionPreference = 'Stop'

    if (-not $PSBoundParameters.ContainsKey('Verbose')) {
        $VerbosePreference = $PSCmdlet.GetVariableValue('VerbosePreference')
    }

    # A refused call throws before there is a result.
    $global:LASTEXITCODE = 127

    $masks = @(ConvertTo-MaskList -Mask $Mask)
    if ($null -eq $Argument) {
        $Argument = @()
    }

    $call = @{
        Command   = $Command
        Arguments = $Argument
        Mask      = $masks
    }
    foreach ($name in 'Environment', 'StdIn', 'TimeoutSeconds', 'WorkingDirectory') {
        if ($PSBoundParameters.ContainsKey($name)) {
            $call[$name] = $PSBoundParameters[$name]
        }
    }

    $result = Invoke-CommandLineAfterCheck @call
    $global:LASTEXITCODE = $result.ExitCode
    if (-not $result.Ok) {
        $failure = @{
            Activity  = $Activity
            Command   = $Command
            Arguments = $Argument
            Result    = $result
            Mask      = $masks
        }
        if ($PSBoundParameters.ContainsKey('TimeoutSeconds')) {
            $failure.TimeoutSeconds = $TimeoutSeconds
        }

        throw (Get-CommandLineFailureMessage @failure)
    }

    return $result.Output
}
