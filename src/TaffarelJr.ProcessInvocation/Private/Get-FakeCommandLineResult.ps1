using namespace System.Collections
using namespace System.IO
using namespace System.Threading

function Get-FakeCommandLineResult {
    <#
    .SYNOPSIS
        Answers a call for a command a test has faked, or returns nothing.
    .DESCRIPTION
        Not exported. Looks the command up in the table Get-FakeCommandTable
        returns, by its file name without the extension and without regard to
        case, so gh, gh.exe and a full path to it are one command and a path
        cannot slip past a fake to the real tool. A command that is not in the
        table returns nothing and the call goes on as it would.

        A faked call is recorded, whatever the answer, as Command, Arguments,
        StdIn, WorkingDirectory, Environment (a copy) and TimeoutSeconds, each
        $null when the call did not give it. The answers are used in order and
        the last one repeats; the position moves under a lock on the entry, so
        runspaces calling at once never share an answer.

        A call that reaches here has passed the checks that need no command:
        the environment's names, the working directory, and the verbose line.
        What needs a real command, a batch file's arguments and a --%, is not
        checked, since there is none.
    .PARAMETER Command
        The command as the caller gave it.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        What the call piped to the command.
    .PARAMETER WorkingDirectory
        The folder the call ran in, already resolved.
    .PARAMETER Environment
        The variables the call set for the command alone.
    .PARAMETER TimeoutSeconds
        How long the call allowed.
    .PARAMETER SeparateStderr
        Keeps stderr apart, as the real call would.
    .OUTPUTS
        The result as a hashtable, as ConvertTo-FakeCommandLineResult returns
        it, or nothing when the command is not faked.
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

        [switch]$SeparateStderr
    )

    $table = Get-FakeCommandTable
    $entry = $null
    $key = [Path]::GetFileNameWithoutExtension($Command)
    if ($table.IsEmpty -or -not $table.TryGetValue($key, [ref]$entry)) {
        return
    }

    $call = [PSCustomObject]@{
        Command          = $Command
        Arguments        = [string[]]$Arguments
        StdIn            = $null
        WorkingDirectory = $null
        Environment      = $null
        TimeoutSeconds   = $null
    }
    if ($PSBoundParameters.ContainsKey('StdIn')) {
        $call.StdIn = $StdIn
    }

    if ($PSBoundParameters.ContainsKey('WorkingDirectory')) {
        $call.WorkingDirectory = $WorkingDirectory
    }

    if ($Environment) {
        $copy = @{}
        foreach ($name in $Environment.Keys) {
            $copy[$name] = $Environment[$name]
        }

        $call.Environment = $copy
    }

    if ($PSBoundParameters.ContainsKey('TimeoutSeconds')) {
        $call.TimeoutSeconds = $TimeoutSeconds
    }

    [Monitor]::Enter($entry)
    try {
        $answers = @($entry.Answers)
        $position = [Math]::Min($entry.Next, $answers.Count - 1)
        $entry.Next++
    }
    finally {
        [Monitor]::Exit($entry)
    }

    $entry.Calls.Enqueue($call)

    $result = @{
        Command        = $Command
        Answer         = @{}
        SeparateStderr = $SeparateStderr
    }
    if ($answers.Count -gt 0) {
        $result.Answer = $answers[$position]
    }

    return ConvertTo-FakeCommandLineResult @result
}
