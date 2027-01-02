using namespace System.Collections

function Invoke-TolerantCommandLine {
    <#
    .SYNOPSIS
        Runs an external command whose failure is survivable, and returns
        whether it worked along with what it said.
    .DESCRIPTION
        For a read whose failure must not end the run, but must not be mistaken
        for an answer either: the exit code is reported rather than discarded,
        and the output is kept whatever it was. Output is what the command
        wrote to stdout and ErrorOutput what it wrote to stderr, always apart,
        so a warning cannot end up in what a caller parses. Which of the two a
        tool explains a failure on is up to the tool: some write their error
        bodies to stdout.

        What the command printed comes back exactly as printed: run it through
        Hide-UrlCredential, a line at a time, before showing it.

        Nothing the command does makes this throw. A command that cannot be
        started at all - not found, not executable, or given a working
        directory that is missing or not a folder - reports Started and Ok as
        false with ExitCode 127, the shell's own "command not found", and the
        reason in ErrorOutput, with any credential a URL in it carries hidden.
        What still throws is a mistake in the call itself, such as a
        -WorkingDirectory on another provider. Such a throw is a terminating
        error for this call, and under -ErrorAction SilentlyContinue or Ignore
        it still ends the call.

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

        $LASTEXITCODE is reset to 0 before this returns, so a tolerated failure
        does not leave a phantom behind for a later, unrelated check to trip on.

        With -Verbose, the command line is written to the verbose stream before
        the command runs, with credentials a URL carries and the values of
        -Mask hidden. What goes to -StdIn, and the values of -Environment, are
        never shown. A caller's own -Verbose, or its $VerbosePreference,
        reaches this command even from another module.

        This command has no -WhatIf of its own: it runs what the caller hands
        it, so the caller that decided to change something holds the guard.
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
        with no byte order mark, followed by a line break. A command that exits
        without reading it is not a failure.
    .PARAMETER WorkingDirectory
        The directory to run in, a folder on disk. A missing one, or a path that
        is not a folder, is reported as a command that could not start; one on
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
        command is killed, along with the processes it started. One whose own
        parent has already exited may not be found, and then keeps running.
        After a short grace the call gives up on the output it holds open and
        closes it, so anything it writes there later fails. A call that times
        out reports Ok as false, TimedOut as true, and ExitCode 124, the code
        GNU timeout uses, with whatever the command had printed by then.
    .PARAMETER Mask
        Values to hide in the verbose line, as Hide-SecretValue hides them, and
        in the message of a throw that names the working directory. Output and
        ErrorOutput come back with the values still in them, so pass them
        through Hide-SecretValue before showing them. A value of fewer than
        four characters is ignored, and so is $null or an empty entry. Plain
        text only: a SecureString is refused, since it would hide just its type
        name. Give a secret by variable: PowerShell's own error view quotes the
        line of the calling script, so a secret written in it is shown there.
    .INPUTS
        None.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult. One object with Ok
        (bool, true only for a command that exited 0), Started (bool, false only
        when the command could not be run at all), ExitCode (int), Output
        (string[], its stdout), ErrorOutput (string[], its stderr, or the reason
        it could not be run), and TimedOut (bool). The arrays are never $null.
    .EXAMPLE
        $read = Invoke-TolerantCommandLine 'git' @('rev-parse', '--show-toplevel')
        if (-not $read.Started) {
            throw 'git is not installed.'
        }

        $root = if ($read.Ok) { $read.Output[0] }

        Reads a value that may legitimately be missing - outside a repository
        git fails, and $root stays empty - while still telling that apart from
        a tool that is not there at all.
    .EXAMPLE
        $read = Invoke-TolerantCommandLine 'some-tool' @('check', '--key', $key) -Mask $key

        Hides the key, which the tool takes only as an argument, in the verbose
        line.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.ProcessInvocation/README.md
    .LINK
        Hide-SecretValue
    .LINK
        Hide-UrlCredential
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    param(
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
    $global:LASTEXITCODE = 0

    return $result
}
