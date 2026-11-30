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
`ACTIVITY failed: COMMAND (timed out after N seconds)`.
Either one runs the command directly, so it must be an executable.

```powershell
$read = Invoke-TolerantCommandLine -Command 'git' -Argument @('fetch', 'origin') `
    -Environment @{ GIT_TERMINAL_PROMPT = '0' } -TimeoutSeconds 60
if ($read.TimedOut) {
    Write-Warning 'git fetch took longer than a minute.'
}
```

To show a message that may hold a URL a caller gave,
hide its credential first:

```powershell
$url = 'https://x-access-token:SENTINEL_TOKEN@github.com/o/r'
Hide-UrlCredential -Text "Cloning $url"

# Cloning https://***@github.com/o/r
```

`Hide-UrlCredential` replaces the user information of a URL,
the part before its `@`, with `***`,
and keeps everything else as it was.
Text with no credential comes back as given,
so it is safe to pass anything a person will read.

It takes the text as an argument or from the pipeline.
To hide the lines of a log, pipe them in,
so each line is read on its own:

```powershell
Get-Content -LiteralPath ./build.log | Hide-UrlCredential
```

A secret that is not part of a URL,
and has to travel as an argument,
is hidden by naming it.
`Hide-MaskedValue` replaces each value you give with `***`:

```powershell
$password = 'SENTINEL_PASSWORD'
Hide-MaskedValue -Text "Signing in with $password" -Mask $password

# Signing in with ***
```

A message that can hold either goes through both,
in either order:

```powershell
$line = 'Cloning https://x:SENTINEL_TOKEN@github.com/o/r with SENTINEL_PASSWORD'
Hide-UrlCredential -Text (Hide-MaskedValue -Text $line -Mask 'SENTINEL_PASSWORD')

# Cloning https://***@github.com/o/r with ***
```

## Good to know

- A failure of `Invoke-CommandLine` hides the credential a URL carries,
  as `Hide-UrlCredential` does, in the activity, in the command name,
  in each word of the command line, and in each line the command printed,
  each on its own, so an `@` in one cannot hide another.
  A secret that is not part of a URL is shown as it is
  unless `-Mask` names it,
  and it belongs in `-StdIn` or `-Environment` where the tool allows.
  `-Mask` hides each value wherever the message shows it,
  and does not change what the command returns,
  or what an error raised by a PowerShell function run as the command says.
- A command that cannot be started, or a `-WorkingDirectory` that does not
  exist, is a failure of `Invoke-CommandLine` too:
  `ACTIVITY failed: could not run COMMAND (REASON)`.
- `-SeparateStderr` returns only stdout, so a warning on stderr
  cannot end up in what you parse.
  The failure message still shows stderr.
- `$LASTEXITCODE` is left holding the command's exit code
  after a failure of `Invoke-CommandLine`, 124 after a timeout,
  and 0 after a success.
- `Invoke-TolerantCommandLine` reports a command that cannot be started
  as `Started` false with `ExitCode` 127, the shell's own "command not found",
  and the reason as its only output.
  A command that ran and failed is started, with its own exit code.
- What the command printed comes back exactly as printed.
  Run it through `Hide-UrlCredential`, a line at a time,
  and `Hide-MaskedValue`, before showing it.
  `-Mask` hides values in the verbose line and in the message of a refused
  `-WorkingDirectory`, and does not change what the command returns.
- `-Argument` is also accepted as `-Arguments`.
  The arguments of a PowerShell function, cmdlet, or script are positional:
  `@('-Y', 'why')` binds `-Y` as the first positional value,
  not as the parameter `-Y`.
- A function or alias with the command's name runs ahead of an executable,
  as it would at the prompt, and a script file or a batch file runs too.
  A PowerShell function gets no pipeline input unless `-StdIn` is given,
  so it binds as it would called directly.
  With `-Environment` or `-TimeoutSeconds` only an executable is run:
  a function, alias, cmdlet, or script file is reported as a command
  that could not be started.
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
  with a credential in it hidden.
  The values of `-Environment` are never shown.
- A wildcard character in `-Command` is part of the name:
  only a command of exactly that name,
  or a file at exactly that path, is run,
  never another one the name would match as a pattern.
- A relative `-Command` is looked up where the command runs:
  in `-WorkingDirectory` when one is given.
  A relative `-WorkingDirectory` is relative to PowerShell's location.
  A working directory that does not exist is reported as a command
  that could not be started.
  One on another provider, such as `Env:\`, is refused with a throw.
- The command never reads the console.
  Without `-StdIn` its input is already at its end,
  so a tool that asks a question gets no answer
  instead of waiting, unseen, for one.
  `-StdIn` goes as UTF-8 with no byte order mark, ended with one newline,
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
  An argument holding any of `"` `&` `|` `<` `>` `^` `%`,
  even a single `%`, is refused with a throw,
  because there those characters would run commands, redirect,
  or expand variables, and the arguments are joined into one command line,
  so a `%` in one can pair with a `%` in the next.
  Call the program's real `.exe`,
  or pass the value through `-StdIn`, `-Environment`, or a file.
  Other commands get every one of those characters as they are.
- An argument that is exactly `--%` is refused for a program,
  because PowerShell drops it there even quoted.
  A PowerShell function, cmdlet, or script gets it as it is,
  and so does a program run with `-Environment` or `-TimeoutSeconds`.
- Merged output keeps the order the lines arrived in.
  With `-Environment` or `-TimeoutSeconds` the command is a process of its own,
  and merged output is all of stdout followed by all of stderr.
- `$LASTEXITCODE` is reset to 0 before `Invoke-TolerantCommandLine` returns,
  so a tolerated failure does not leave a phantom for a later check.
  The caller's `$PSNativeCommandUseErrorActionPreference`,
  `$PSNativeCommandArgumentPassing`, and `$OutputEncoding` are not changed.
- `-Verbose` writes the command line to the verbose stream before the command
  runs, with the credential a URL carries and the `-Mask` values hidden.
  What goes to `-StdIn`, and the values of `-Environment`, are never shown.
  A caller's own `-Verbose`, or its `$VerbosePreference`,
  reaches the call even from another module.
- A credential is `USER:PASSWORD@` with or without a scheme,
  a user name or token alone after `://`,
  or, in text with no scheme,
  a token alone at the start of a word whose `@` a host and a slash follow,
  as in `TOKEN@HOST/OWNER/REPO`.
  The user of an SSH address, as in `git@github.com:o/r.git`, is not a credential.
- A password may hold `@`, `/`, `:`, `%`, `#`, `?`, brackets, or spaces,
  and a user name an `@`, so a credential ends at the last `@`
  that can end it.
- It errs toward hiding too much.
  An `@` later in the text, such as in a path after a credential,
  after `HOST:PORT`, or in an e-mail address after any colon,
  hides everything up to it too.
  That leaves part of the text unreadable, and shows no secret.
- Some credentials are not hidden whole:
  a password holding `://` is hidden only after it,
  a user name holding a slash only after the slash,
  and, without a scheme, a user name alone that holds white space
  only after the white space.
- A token in a query string, as in `?access_token=...`,
  is not user information and is not hidden.
- One text is read as one,
  so an `@` on a later line can hide the lines before it.
  Pipe lines in to hide each on its own.
- The time taken grows with the length of the text, never with its square,
  so a long line of output is cheap to hide.
- Hiding text that was already hidden gives the same text back.
- `$null` and empty text give empty text.
- `Hide-MaskedValue` matches each value exactly,
  as the text it is and not as a pattern,
  so case counts and a `*` or `$` in a value is just that character.
  The longest value is hidden first,
  so a value that holds another is hidden whole.
- A value of fewer than four characters is not hidden:
  hiding it would garble the text and protect nothing real.
  A `$null` or empty value, and a `$null` or empty list, hide nothing.
- `-Mask` takes plain text.
  A `SecureString` is refused,
  since it would hide only its type name.
  Any other value is hidden as the text PowerShell shows for it,
  so a hashtable hides nothing real.
- `Hide-MaskedValue` changes only the text it is given:
  it does not change what a secret was given to.
  A secret belongs on standard input or in the environment
  where the tool allows, and not in an argument.
- Pipe lines in to `Hide-MaskedValue` as well:
  the values are read once and applied to every line.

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
a `-WorkingDirectory` that is not a folder on disk,
an `-Environment` name that cannot be a variable's,
an argument a batch file cannot be trusted with,
and a `--%` argument given to a program.
Both invokers refuse the last three before the command runs.
An error raised by a PowerShell function or script run as the command
ends the call too, as calling it directly would.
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
as in `@{A=1}`, and is then hidden as text.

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
