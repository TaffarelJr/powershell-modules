# TaffarelJr.ProcessInvocation

Runs an external program with its output captured,
optionally with an environment of its own and a time limit,
throwing a clear error when it fails,
or reporting what happened instead,
and hides what a message could leak:
the credential a URL carries,
and any secret value you name.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.ProcessInvocation
```

Requires PowerShell 7.6 or later.

## Usage

```powershell
Import-Module TaffarelJr.ProcessInvocation

$root = Invoke-CommandLine -Activity 'Finding the repository' -Command 'git' `
    -Argument @('rev-parse', '--show-toplevel')

$read = Invoke-TolerantCommandLine -Command 'git' -Argument @('rev-parse', '--show-toplevel')
$read.Ok        # True inside a repository, False outside one
$read.Output    # one string per line git printed: the repository's folder
```

`Invoke-CommandLine` returns what the command wrote to stdout,
one line at a time, and throws when it fails.
The message says what was being attempted and why it failed:
the command line, quoted so it can be pasted back into PowerShell,
the exit code, and what the command printed, stdout and then stderr.
Wrap the call in `@()` to collect the lines as an array:
one line, or none, would otherwise come back as a string or `$null`.

```text
Finding the repository failed: git rev-parse --show-toplevel (exit 128)
fatal: not a git repository (or any of the parent directories): .git
```

Use it where a non-zero exit is an error.
Where the failure is itself an answer, use `Invoke-TolerantCommandLine`,
which never throws for what the command does.
It returns one object,
a `TaffarelJr.ProcessInvocation.CommandLineResult`,
with `Ok`, `Started`, `ExitCode`, `Output`, `ErrorOutput`, and `TimedOut`.
`Output` is what the command wrote to stdout
and `ErrorOutput` what it wrote to stderr, always apart,
so a warning cannot end up in what you parse.
`Started` is false only when the command could not be run at all,
and then `ExitCode` is 127 and `ErrorOutput` holds the reason.

```powershell
$read = Invoke-TolerantCommandLine -Command 'git' -Argument @('rev-parse', '--show-toplevel')
if (-not $read.Started) {
    throw 'git is not installed.'
}

$root = if ($read.Ok) { $read.Output[0] }
```

`-StdIn` pipes text to the command instead of putting it in its arguments,
and `-WorkingDirectory` says where it runs.

`-Environment` sets variables for the command alone,
and a `$null` value removes one.
`-TimeoutSeconds` bounds the whole call:
when the time is up the command is killed,
along with the processes it started,
and `Invoke-TolerantCommandLine` returns `TimedOut` true, `Ok` false,
and `ExitCode` 124, with what the command had printed by then.
`Invoke-CommandLine` throws instead:
`ACTIVITY failed: COMMAND LINE (timed out after N seconds)`.

```powershell
$read = Invoke-TolerantCommandLine -Command 'git' -Argument @('fetch', 'origin') `
    -Environment @{ GIT_TERMINAL_PROMPT = '0' } -TimeoutSeconds 60
if ($read.TimedOut) {
    Write-Warning 'git fetch took longer than a minute.'
}
```

To show a message that may hold a secret, hide it first.
`Hide-UrlCredential` replaces the user information of a URL, the part before
its `@`, and `Hide-SecretValue` replaces each value you name.
Pipe in the lines of a log to hide each on its own:

```powershell
$url = 'https://x-access-token:SENTINEL_TOKEN@github.com/o/r'
Hide-UrlCredential -Text "Cloning $url"

# Cloning https://***@github.com/o/r

$password = 'SENTINEL_PASSWORD'
Hide-SecretValue -Text "Signing in with $password" -Mask $password

# Signing in with ***

Get-Content -LiteralPath ./build.log | Hide-UrlCredential
```

A message that can hold either goes through both.

## Good to know

- A failure of `Invoke-CommandLine` hides the credential a URL carries
  in the activity, in the command name, in each word of the command line,
  and in each line the command printed, each on its own,
  so an `@` in one cannot hide another.
  A secret that is not part of a URL is shown as it is unless `-Mask` names it,
  and it belongs in `-StdIn` or `-Environment` where the tool allows.
  `-Mask` does not change what the command returns.
- What the command printed comes back exactly as printed,
  from `Invoke-TolerantCommandLine` always
  and from `Invoke-CommandLine` on success.
  Run it through `Hide-UrlCredential`, a line at a time,
  and `Hide-SecretValue`, before showing it.
- A command that cannot be started,
  or a `-WorkingDirectory` that does not exist or is not a folder,
  is a failure of `Invoke-CommandLine` too:
  `ACTIVITY failed: could not run COMMAND (REASON)`.
  `Invoke-TolerantCommandLine` reports it as `Started` false
  with `ExitCode` 127, the shell's own "command not found",
  and the reason in `ErrorOutput`.
  On Windows a file whose extension is not in `PATHEXT`, such as a `.txt`,
  is not a program and is reported the same way, never opened.
- `$LASTEXITCODE` is left holding the command's exit code
  after a failure of `Invoke-CommandLine`, 124 after a timeout,
  127 when nothing was started, and 0 after a success.
  `Invoke-TolerantCommandLine` resets it to 0 before it returns,
  so a tolerated failure does not leave a phantom for a later check.
- Only an external program is run, a batch file included.
  A PowerShell function, alias, cmdlet, or script file with the command's name
  is never run: a function called `git` does not stand in for git.
  Call PowerShell code directly, or run a script with `pwsh -File`.
  A wildcard character in `-Command` is part of the name,
  never a pattern.
- `-TimeoutSeconds` takes 1 to 86400.
  It covers writing `-StdIn`, the command itself,
  and reading its output to the end,
  which a process the command started can hold open after the command exits.
  The processes the command started are killed with it,
  but one whose own parent has already exited may not be found,
  and then keeps running;
  after a short grace the call gives up on the output it holds open
  and closes it, so anything it writes there later fails.
  A name given to `-Environment` that is empty, blank,
  or holds `=` is refused with a throw,
  and the values of `-Environment` are never shown.
- The command never reads the console.
  Without `-StdIn` its input is already at its end,
  so a tool that asks a question gets no answer
  instead of waiting, unseen, for one.
  `-StdIn` goes as UTF-8 with no byte order mark,
  followed by a line break,
  whatever `$OutputEncoding` the caller has.
- Output is decoded as UTF-8,
  and the console's code pages are pinned to UTF-8 for the call,
  so a tool that writes to the console's code page writes UTF-8,
  and one that reads `-StdIn` through it reads UTF-8.
  The code pages are put back when the last call that pinned them ends,
  also when several calls of one process overlap,
  as in `ForEach-Object -Parallel`.
  Another process in the same console that uses this module keeps its own count,
  so it can put them back just before a command of yours starts,
  and that command's non-ASCII output comes back garbled.
  Give a process that runs alongside another a console of its own.
  A tool that always writes UTF-16 or a legacy code page comes back garbled.
- A Windows batch file (`.cmd`, `.bat`) has its arguments parsed again
  by cmd.exe.
  An argument holding any of `"` `&` `|` `<` `>` `^` `%`
  is refused with a throw,
  because there those characters would run commands, redirect,
  or expand variables.
  Call the program's real `.exe`,
  or pass the value through `-StdIn`, `-Environment`, or a file.
  cmd.exe also splits an argument at `;` `,` and `=`, and drops an empty one,
  so the batch file's own `%1` and `%2` can be shifted.
- Many tools write progress or a warning to stderr even when they succeed.
  `Invoke-CommandLine` shows stderr only in a failure message,
  so a call that needs it from a command that succeeds
  uses `Invoke-TolerantCommandLine`.
- `-Verbose` writes the command line to the verbose stream before the command
  runs, with the credential a URL carries and the `-Mask` values hidden.
  What goes to `-StdIn` is never shown.
  A caller's own `-Verbose`, or its `$VerbosePreference`,
  reaches the call even from another module.
- A test can put a fake in the module's way,
  so that every call is answered and nothing runs.
  The fake is an object in a process-wide slot,
  so every runspace that imports the module sees it,
  the workers that code under test starts included.
  The manifest names the slot in `PrivateData.CommandLineFakeSlot`.
  While the slot holds an object,
  each call goes to its `Respond` method, whatever the command,
  and what that returns is the call's result.
  An exception `Respond` throws reaches the caller;
  it is not reported as a command that could not be started.
  A request has `Command` as the caller gave it,
  `Arguments`, empty when there are none,
  and `StdIn`, `WorkingDirectory` in full, `Environment`,
  and `TimeoutSeconds`, each `$null` when the call did not give it.
  It is a copy, and never holds `-Mask`, because a mask is a secret.
  An answer is a dictionary of any kind,
  its keys matched without regard to case,
  with `Output`, `ErrorOutput`, `ExitCode`, `Started`, and `TimedOut`,
  each optional, and an empty one is a success that printed nothing.
  A text is split into lines as a process's is.
  An answer that is not a dictionary, `$null` included, is refused,
  and so is one a real call could not have:
  `TimedOut` for a call that gave no `-TimeoutSeconds`,
  or `Output` from a command that did not start.
  The reason a command did not start is the answer's `ErrorOutput`,
  shown with the credential a URL in it carries hidden.
  The checks that come before a command is looked for still run:
  an `-Environment` name that cannot be a variable's,
  a `-WorkingDirectory` that is missing or not a folder, and the verbose line.
  So does the check on a batch file's arguments, judged by the name alone,
  since nothing is looked for:
  a name ending in `.cmd` or `.bat` is a batch file on Windows.
  A call that fails one never reaches the fake.
  A request's `Environment` holds the values the call gave,
  so a test that answers a call uses fake values.
- `Hide-UrlCredential` errs toward hiding too much:
  an `@` later in the text hides everything up to it too.
  It does not hide a token in a query string, as in `?access_token=...`.
  `Hide-SecretValue` takes plain text and ignores a value
  of fewer than four characters.
  Neither changes what a secret was given to.
  The help of each lists the rest.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A failing call is a terminating error for that call:
the function stops where it failed,
also under `-ErrorAction SilentlyContinue` and `Ignore`.
`Invoke-CommandLine` throws when the command exits with a non-zero code,
times out, cannot be started,
or is given a working directory that is missing or not a folder,
and returns no output for a call that failed.
The other failures of the module's own are a `SecureString` given as `-Mask`,
a `-WorkingDirectory` on a provider other than the file system,
an answer from a fake that a real call cannot give,
an `-Environment` name that cannot be a variable's,
and an argument a batch file cannot be trusted with.
Both invokers refuse the last two before the command runs.
Nothing the command itself does makes `Invoke-TolerantCommandLine` throw:
a non-zero exit, a timeout, and a command that cannot be started,
including a blank command name,
are reported in the result.
The rest are PowerShell's own binding errors:
`-Text` given an array,
no text given at all,
an empty `-Command`,
a blank `-WorkingDirectory`, `$null` included,
or a `-TimeoutSeconds` outside 1 to 86400.
A piped object that is not a string becomes the string PowerShell shows for it,
as `System.Collections.Hashtable` for `@{A=1}`, and is then hidden as text.

PowerShell's default error view quotes the line of the calling script,
so a secret written literally in that line is shown there;
give a secret by variable.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.ProcessInvocation\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
