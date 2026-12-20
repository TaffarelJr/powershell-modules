# TaffarelJr.TestRunner

Runs test files that report through TaffarelJr.TestKit,
each in a process of its own and several at once,
stops a file that runs too long,
and shows every file's result as it ends, then the totals.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.TestRunner
```

Requires PowerShell 7.6 or later.
The modules it needs are installed with it.
The test files import TaffarelJr.TestKit themselves.

## Usage

```powershell
Import-Module TaffarelJr.TestRunner

$run = Invoke-TestRun -Path ./test/TaffarelJr.Tally
exit $run.ExitCode
```

`-Path` takes test files and folders.
A folder is searched for `*.Tests.ps1`, subfolders and hidden files included,
and `-Include` and `-Exclude` choose among the files it holds
by their names without `.Tests.ps1`:

```powershell
Invoke-TestRun -Path ./test -Exclude '*.Live', '*.Contract'
```

`-ThrottleLimit` is how many files run at the same time,
the number of processors unless given,
and `1` runs them one after another.
`-TimeoutSeconds` is how long a file may run, 300 unless given.

A folder given to `-Path` may hold a `TestSettings.psd1`,
a data file, so nothing in it runs,
which says what the files in the folder need.
Every setting is optional:

```powershell
@{
    TimeoutSeconds = 120
    Timeouts       = @{ 'Slow.Tests.ps1' = 900 }
    Collections    = @{
        GitConfig = @('Get-GitConfig.Tests.ps1', 'Set-GitConfig.Tests.ps1')
    }
    Exclusive      = @('Timing.Tests.ps1')
}
```

- `TimeoutSeconds` is how long the folder's files may run
  when the call does not give `-TimeoutSeconds`.
  `Timeouts` gives a file's own limit, which wins over both.
- The files of a collection run one after another, in the order listed,
  while the other files run beside them.
- An exclusive file runs alone, after every other file has ended,
  and a collection that lists one runs alone as a whole.
- A file is named by its path under the folder and ends in `.Tests.ps1`.
  A file that `-Include` or `-Exclude` leaves out
  is left out of its collection too.

Of the files that can start together, the largest start first,
so that a long file does not start last.

Each file's result is shown as it ends.
A file that passed is a single line.
A file that did not pass is shown with everything it printed
except its passing cases, so its failing cases and what it wrote
to its error stream are in front of you.
At the end the files that did not pass are listed again,
then the counts of files and of cases, and the time.

`Invoke-TestRun` returns the run:
`Succeeded`, `ExitCode`, `Duration`, the number of files with each verdict
in `Verdicts`, `CasesPassed`, `CasesFailed`,
and a result for each file in `Files`.

## Good to know

- A file runs as `pwsh -NoProfile -NonInteractive -File`,
  in its own folder, with its input closed.
  A file that asks a question fails instead of waiting.
- A file's verdict comes from what TaffarelJr.TestKit prints
  and from its exit code:
  **Passed**, **Skipped**, **Failed** (a case failed),
  **Errored** (it ended without its counts, ran no assertion
  and did not say why, or exited with a code that is not its number
  of failed cases, at most 255),
  **TimedOut** (it was stopped at the time limit, with the processes it
  started) and **NotStarted** (it could not be run at all).
  A file that exits cleanly without reaching its counts has not passed.
- `ExitCode` is the number of files that did not pass, at most 255.
  A skipped file does not count against the run.
- The files print as they are:
  nothing is hidden from the display, so a file that prints a secret
  shows it.
- The console's output encoding is held at UTF-8 while the run lasts
  and put back after it.
- The counts are kept with TaffarelJr.Tally under tags that start
  with `TestRunner.`, cleared at the start and at the end.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A parameter that fails validation,
such as a time limit or a throttle limit that is out of range,
is PowerShell's own binding error:
it ends the call, `-ErrorAction` does not hide it,
and the script carries on unless it sets `$ErrorActionPreference = 'Stop'`.

The module's own failures are of another kind.
A path that does not exist, a search that finds no test file,
and a `TestSettings.psd1` that is wrong
each throw an error that ends the caller's script,
whatever `-ErrorAction` says,
unless a `try` and `catch` catches it.
A settings file with an unknown setting, a value of the wrong kind,
a file that does not exist, or a file listed twice
is refused with all of its problems in one error, before any file starts.
A file that fails is not an error:
`Invoke-TestRun` returns normally, and `Succeeded` and `ExitCode` say how it went.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.TestRunner\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
