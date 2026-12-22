# TaffarelJr.ProcessInvocation

Runs an external command with its output captured,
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

`Invoke-CommandLine` returns the output, one line at a time,
and throws when the command fails.
The message says what was being attempted and why it failed:
the command line, quoted so it can be pasted back into PowerShell,
the exit code, and what the command printed.
Wrap the call in `@()` to collect the lines as an array:
one line, or none, would otherwise come back as a string or `$null`.

```text
Finding the repository failed: git rev-parse --show-toplevel (exit 128)
fatal: not a git repository (or any of the parent directories): .git
```

Use it where a non-zero exit is an error.
Where the failure is itself an answer, use `Invoke-TolerantCommandLine`,
which never throws for what the command does.
It returns a hashtable with `Ok`, `Started`, `ExitCode`, `Output`,
`ErrorOutput`, and `TimedOut`:
`Started` is false only when the command could not be run at all,
and then `ExitCode` is 127 and `Output` holds the reason.

```powershell
$read = Invoke-TolerantCommandLine -Command 'git' `
    -Argument @('rev-parse', '--show-toplevel') -SeparateStderr
if (-not $read.Started) {
    throw 'git is not installed.'
}

$root = if ($read.Ok) { $read.Output[0] }
```

`-SeparateStderr` keeps stderr out of `Output`,
for a command whose output you parse.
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
its `@`, and `Hide-MaskedValue` replaces each value you name.
Pipe in the lines of a log to hide each on its own:

```powershell
$url = 'https://x-access-token:SENTINEL_TOKEN@github.com/o/r'
Hide-UrlCredential -Text "Cloning $url"

# Cloning https://***@github.com/o/r

$password = 'SENTINEL_PASSWORD'
Hide-MaskedValue -Text "Signing in with $password" -Mask $password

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
  `-Mask` does not change what the command returns,
  or what an error raised by a PowerShell function run as the command says.
- What the command printed comes back exactly as printed,
  from `Invoke-TolerantCommandLine` always
  and from `Invoke-CommandLine` on success.
  Run it through `Hide-UrlCredential`, a line at a time,
  and `Hide-MaskedValue`, before showing it.
- A command that cannot be started,
  or a `-WorkingDirectory` that does not exist,
  is a failure of `Invoke-CommandLine` too:
  `ACTIVITY failed: could not run COMMAND (REASON)`.
  `Invoke-TolerantCommandLine` reports it as `Started` false
  with `ExitCode` 127, the shell's own "command not found",
  and the reason as its only output.
  On Windows a file whose extension is not in `PATHEXT`, such as a `.txt`,
  is not a program and is reported the same way, never opened.
- `$LASTEXITCODE` is left holding the command's exit code
  after a failure of `Invoke-CommandLine`, 124 after a timeout,
  and 0 after a success.
  `Invoke-TolerantCommandLine` resets it to 0 before it returns,
  so a tolerated failure does not leave a phantom for a later check.
  The caller's `$PSNativeCommandUseErrorActionPreference`,
  `$PSNativeCommandArgumentPassing`, and `$OutputEncoding` are not changed.
- A function or alias with the command's name runs ahead of an executable,
  as it would at the prompt, and a script file or a batch file runs too.
  A PowerShell function gets no pipeline input unless `-StdIn` is given,
  so it binds as it would called directly.
  With `-Environment` or `-TimeoutSeconds` only an executable is run:
  a function, alias, cmdlet, or script file is reported as a command
  that could not be started.
  A wildcard character in `-Command` is part of the name,
  never a pattern.
- `-TimeoutSeconds` takes 1 to 86400.
  It covers writing `-StdIn`, the command itself,
  and reading its output to the end,
  which a process the command started can hold open after the command exits.
  The processes the command started are killed with it,
  but one whose own parent has already exited cannot be found
  and keeps running;
  the call gives up on the output it holds open after a short grace.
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
  also when several calls overlap, as in `ForEach-Object -Parallel`.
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
  An argument that is exactly `--%` is refused for a program,
  because PowerShell drops it there even quoted,
  unless `-Environment` or `-TimeoutSeconds` runs the program directly,
  which passes it as it is.
- Merged output keeps the order the lines arrived in.
  With `-Environment` or `-TimeoutSeconds` the command is a process of its own,
  and merged output is all of stdout followed by all of stderr.
- `-Verbose` writes the command line to the verbose stream before the command
  runs, with the credential a URL carries and the `-Mask` values hidden.
  What goes to `-StdIn` is never shown.
  A caller's own `-Verbose`, or its `$VerbosePreference`,
  reaches the call even from another module.
- A test can let an object answer a call, so that nothing runs.
  The module keeps a process-wide list of such objects, newest first,
  for a test kit to fill.
  The slot the list is in is named by
  `PrivateData.CommandLineInterceptorSlot` in the module's manifest,
  and it holds a `System.Collections.Generic.LinkedList[object]`.
  Whoever adds or removes an object locks the list itself,
  and a call takes a copy under that lock before it asks anyone.
  An object has a `Respond` method that takes the request
  and returns an answer, or `$null` to let the next object try.
  A call nobody answers goes on as usual.
  An exception `Respond` throws reaches the caller as it is,
  not as a command that could not be started.
  A request has `Command` as the caller gave it, `Arguments`, `StdIn`,
  `WorkingDirectory` in full, `Environment`, and `TimeoutSeconds`,
  each `$null` when the call did not give it;
  `SeparateStderr`, true or false;
  and `Kind`, `BatchFile`, `Program`, or `Other`.
  It is a copy, and never holds `-Mask`, because a mask is a secret.
  Nothing is looked for, so `Kind` is judged by the name alone:
  a name ending in `.cmd` or `.bat` is a batch file on Windows,
  and any other is a program.
  An answer is a dictionary of any kind,
  its keys matched without regard to case,
  with `Output`, `ErrorOutput`, `ExitCode`, `Started`, and `TimedOut`,
  each optional, and an empty one is a success that printed nothing.
  A text is split into lines as a process's is.
  An answer that is not a dictionary is refused,
  and so is one that says `TimedOut` for a call that gave no `-TimeoutSeconds`,
  which a real call cannot do.
  The reason of a command that did not start is shown
  with the credential a URL in it carries hidden.
  The checks that come before a command is looked for still run:
  an `-Environment` name that cannot be a variable's,
  a `-WorkingDirectory` that does not exist, and the verbose line.
  The checks that depend on what the command is run after it has answered,
  by `Kind`: a batch file's arguments, and `--%` for a program,
  so a call that breaks one is refused after the object was asked.
  The table below is asked after the list.
- A test can also fake a command, so that a call is answered and nothing runs.
  The module creates a table for them when it is imported,
  in the process-wide slot `TaffarelJr.ProcessInvocation.Fakes.v1`,
  and `TaffarelJr.TestKit` is what fills it.
  A command is matched by its file name
  without the extension and without regard to case,
  so `gh`, `gh.exe`, and a full path to it are one command.
  A faked command is answered by either route,
  whether it is installed or not.
  An entry is a hashtable of `Answers`,
  one dictionary for each call in order, the last one repeating;
  `Calls`, a queue that takes a record of each call;
  and `Next`, the position of the next answer.
  An answer has `Output`, `ErrorOutput`, `ExitCode`, `Started`, and `TimedOut`,
  each optional, and a call without one is a success that printed nothing.
  A record has `Command`, `Arguments`, `StdIn`, `WorkingDirectory`,
  `Environment`, and `TimeoutSeconds`,
  each `$null` when the call did not give it.
  The checks that come before a command is looked for still run:
  an `-Environment` name that cannot be a variable's,
  a `-WorkingDirectory` that does not exist, and the verbose line.
  The checks that need a real command, a batch file's arguments and `--%`,
  cannot.
  The record's `Environment` holds the values the call gave,
  so a test that fakes a command uses fake values.
- `Hide-UrlCredential` errs toward hiding too much:
  an `@` later in the text hides everything up to it too.
  It does not hide a token in a query string, as in `?access_token=...`.
  `Hide-MaskedValue` takes plain text and ignores a value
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
or runs in a working directory that does not exist,
and returns no output for a call that failed.
The other failures of the module's own are a `SecureString` given as `-Mask`,
a `-WorkingDirectory` on a provider other than the file system,
an answer from an interceptor that a real call cannot give,
an `-Environment` name that cannot be a variable's,
an argument a batch file cannot be trusted with,
and a `--%` argument given to a program.
Both invokers refuse the last three before the command runs.
An error raised by a PowerShell function or script run as the command
ends the call too, as calling it directly would;
arguments that PowerShell command cannot bind are reported as not started.
Nothing the command itself does makes `Invoke-TolerantCommandLine` throw:
a non-zero exit, a timeout, and a command that cannot be started,
including a blank command name,
are reported in the result.
The rest are PowerShell's own binding errors:
`-Text` given an array,
no text given at all,
an empty `-Command`,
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
