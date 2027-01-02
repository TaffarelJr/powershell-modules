# TaffarelJr.TestKit

A small test kit for PowerShell test files that are plain scripts,
not Pester blocks.
A test file imports the module, makes its assertions,
and ends with `exit (Complete-TestRun)`,
so the file reports through its exit code
and through the count it prints last.
The kit is not Pester and needs none.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.TestKit
```

Requires PowerShell 7.6 or later.

## Usage

```powershell
Import-Module TaffarelJr.TestKit

$exists = Test-Path -LiteralPath $path
Assert-That -Condition $exists -Message 'The file was created'
Assert-That -Condition ($items.Count -gt 0) -Message 'There is at least one item'
Assert-Equal -Expected 4 -Actual (2 + 2) -Message '2 + 2 is 4'
Assert-Throws -ScriptBlock { Get-Thing -Name '' } `
    -MessageLike '*Name*' -Message 'A blank name is refused'

$lines = @(Get-HostOutput { Show-Thing })
Assert-Equal -Expected @('Thing') -Actual $lines -Message 'It prints the thing'

$run = Use-FakeCommandLine -Fake @(
    @{ Command = 'gh'; Output = '[{"number":7}]'; ExitCode = 0 }
) -ScriptBlock {
    Get-PullRequest -State open
}
Assert-Equal -Expected @('pr', 'list', '--state=open') `
    -Actual $run.Calls[0].Arguments -Message 'It asks gh for the open pull requests'

$module = Get-Module TaffarelJr.Example
$run = Use-FakePowerShellCommand -Name Show-Success -Module $module -Body { } `
    -ScriptBlock { Invoke-Report }
Assert-Equal -Expected 'Done' -Actual $run.Calls[0]['Message'] `
    -Message 'It reports success through the command the module imported'

exit (Complete-TestRun)
```

Each case prints a line, `  ok - <message>` for a pass
and `  FAIL - <message> [Get-Thing.Tests.ps1:12]` for a failure,
with the file and line the assertion was made from.
The file ends with the count, such as `1 passed, 1 failed`,
and its exit code is the number of failures, at most 255.

`Assert-Equal` says what it saw when a case fails,
with both values written as compact JSON:

```text
  FAIL - Case counts (expected "Abc", got "abc") [Get-Thing.Tests.ps1:12]
```

## Good to know

- The kit requires no other module.
  It keeps its own count and prints its own lines,
  though `TaffarelJr.Tally` counts and `TaffarelJr.ConsoleOutput` prints.
  That is deliberate, and not for speed:
  a kit that has to be trusted to report a failure
  cannot depend on code that its own tests check.
  A test of Tally imports the Tally under test
  beside the copy the kit would have required,
  and the two would share one set of counts,
  so a fault in `Add-Tally` could lose a failure and report a pass.
  A program that runs test files is a process of its own,
  and can use those modules to show and total their results.
- `Assert-That` takes only `$true` or `$false`, as a comparison gives.
  A number, a string, or an object is refused with an error
  and is not counted as a case,
  since it would pass whenever it is not zero or empty.
  Write the comparison out: `$items.Count -gt 0`.
- `Assert-Equal` is strict, where PowerShell's own `-eq` is forgiving.
  `'Abc'` is not `'abc'`, and a string with a stray byte order mark
  is not the same string without it.
  A string never equals a number or a boolean,
  `0` is not `''`, and `$null` equals only `$null`.
  An array equals only an array with equal elements in the same order.
  Dictionary keys and object property names compare case-sensitively,
  and their values compare the same way, however deeply they nest.
  A value that contains itself is compared once, so the comparison ends.
- `Assert-Equal` compares numbers of different types by value, exactly:
  `1` equals `[long]1` and `[double]1`,
  a `[long]` past 2^53 is not the `[double]` next to it,
  and `NaN` equals `NaN`.
  A `[decimal]` equals a floating-point number only when it is the nearest one,
  so `[decimal]0.3` equals `0.3` but not `0.1 + 0.2`.
  The numbers are the built-in integer and floating-point types and decimal;
  any other numeric type, such as `[BigInteger]`,
  compares by type and `Equals`.
- Both `-Expected` and `-Actual` are required, even when one is `$null`,
  so a forgotten `-Actual` cannot pass by accident.
- A failed `Assert-Equal` shows a string, a number, a boolean, a list,
  a dictionary, or an object as compact JSON,
  for four levels of nesting, with anything deeper written as its type name.
  JSON keeps `"a b"` apart from `"a","b"`, `null` from `""`, and `1` from `"1"`.
  A date shows to the tick, an XML node as its markup,
  and any other object as its type name and its text, such as `[Process]`.
  The text is cut after 240 characters and ended with `...`.
  It shows no difference between two numbers of different types
  with the same digits, such as a `[float]` and a `[double]` `0.1`,
  so a failure of that kind reads `expected 0.1, got 0.1`.
- An object held inside a list or a dictionary is written property by property,
  so a failure that shows a process or an assembly inside a container
  can take a few seconds.
- `Assert-Throws` passes when the block throws.
  Give it `-MessageLike` or `-ExceptionType`:
  with neither, any error counts, including a typo in a command name.
- An error the block writes without throwing counts as a throw,
  so a function that reports a failure with `Write-Error`
  is caught the same way as one that throws.
  The block runs with `$ErrorActionPreference` set to `Stop`,
  in the caller's scope and globally, and both are put back afterwards.
  An `-ErrorAction SilentlyContinue` written inside the block is not overridden,
  so an error it hides is not seen.
- `-MessageLike` takes wildcard patterns, as `-like` does:
  ignoring case, whatever the culture,
  with `*`, `?`, and `[ ]` as wildcards.
  Escape literal text with `[WildcardPattern]::Escape()`,
  since `*[brackets]*` matches `brackets` with no brackets in it.
  Several patterns must each match.
- `-MessageLike` and `-ExceptionType` look at the exception that was thrown
  and every exception inside it,
  since PowerShell wraps a .NET method's exception in another,
  and an `AggregateException` holds several.
  A failure names the exceptions it found and the message it saw.
- A value the block returns is discarded.
- `Get-HostOutput` runs a block and returns what it printed with `Write-Host`
  or `Write-Information`, one string for each call.
  `Get-WarningOutput` does the same for `Write-Warning`.
  Values the block returns are dropped,
  and wrapping the call in `@()` gives an array for none or for one line.
  `$InformationPreference` or `$WarningPreference` is set to `Continue`
  while the block runs, in the caller's scope and globally,
  so a caller that had set `Ignore` or `SilentlyContinue`
  does not make a check that nothing was printed pass for nothing.
  An error the block throws or writes ends the call with that error.
- `Get-WhatIfOutput` runs a block, normally one call given `-WhatIf`,
  and returns an object with `Output`, what the block wrote to the pipeline,
  and `Messages`, each `What if:` line it printed, both arrays.
  `ShouldProcess` prints that line to the host on no stream a redirection catches,
  so the block runs under a transcript of its own, in a temporary file
  that is deleted afterwards, also when the block throws.
  A line counts when it starts with `What if: ` in that exact case,
  whoever printed it.
  A message about an operation on a target that holds line breaks
  is one message, with its lines joined by a line feed.
  `-CaptureError` returns what the block threw as `Error`
  instead of ending the call with it.
- `Use-SplitLocation` runs a block with PowerShell's location in one folder
  and the process's working directory in another,
  and puts both back, also when the block throws.
  `Set-Location` moves only PowerShell's location,
  and .NET resolves a relative path against the process's directory,
  so a function that hands `.\f.txt` to .NET reads the wrong file
  while PowerShell's own commands find the right one.
  The block runs in the caller's scope, so a variable it assigns is the caller's.
  The process folder must be a folder on disk.
- `Use-FakeCommandLine` runs a block with every command line
  that code runs through `TaffarelJr.ProcessInvocation` faked,
  and returns an object with `Calls`, `Output`, and `Error`.
  While the block runs, a call through `Invoke-CommandLine`,
  `Invoke-TolerantCommandLine`, or a helper built on them runs nothing,
  whatever the command, and whether or not the program is installed.
  A program run another way, with `&` or `Start-Process`,
  or outside the block, runs for real.
- `-Fake` lists what the test expects, one dictionary for each command,
  each on its own line:
  `Command`, and any of `Output`, `ErrorOutput`, `ExitCode`, `Started`,
  and `TimedOut`.
  `Command` is the name exactly as the code gives it, without regard to case,
  so `gh` is `GH`, but not `gh.exe` or a full path to it,
  and `python3.12` is not `python3.11`.
  A fake with only a `Command` succeeds and prints nothing.
  One with `Started` as `$false` gives its reason in `ErrorOutput`.
  Several fakes of one command answer its calls in the order listed,
  and the last one repeats.
- A call to a command that no fake names is recorded
  and answered as a program that could not be started,
  so `Invoke-CommandLine` throws, naming the command,
  and `Invoke-TolerantCommandLine` reports `Started` as `$false`.
  A command that only has to succeed is listed all the same:
  `@{ Command = 'git' }`.
- `Calls` holds one record for each call, to any command,
  in the order they arrived:
  `Command`, as the code gave it, `Arguments`, empty when there are none,
  and `StdIn`, `WorkingDirectory`, `Environment`, and `TimeoutSeconds`,
  each `$null` when the call did not give it,
  so a test of code that passes a secret in `Environment` uses a fake one.
  The fake is gone when the block ends, also when it throws.
  A block cannot be nested:
  a second `Use-FakeCommandLine` while one is in effect,
  in this runspace or another, is refused and leaves the first in place.
  As in `Get-WhatIfOutput`, the block runs with `$ErrorActionPreference`
  set to `Stop`, a variable it assigns is its own,
  and `-CaptureError` returns what it threw as `Error`.
- `Use-FakePowerShellCommand` fakes the PowerShell command that `-Name` gives,
  with an optional `-Body` that runs for each call
  and an optional `-Module` that puts the fake in a module's scope.
  The fake has the real command's own parameters,
  so a misspelled parameter, a value outside a `ValidateSet`,
  and a missing mandatory parameter fail as they would.
  `Calls` holds one hashtable for each call, the parameters the caller bound,
  by name, and a command that takes pipeline input is called for each record.
  `-Body` runs for each call with those parameters splatted into it,
  so a block that uses them declares them with `param()`,
  and what it writes is the command's output.
  Without `-Body`, or with `{ }`, the fake writes nothing.
  It runs in the test's scope, so it can record into the test's own variables
  with `$script:`.
  The fake is an alias to a generated function,
  so the real command is never touched,
  and a command that a module imported from another can be faked.
  With `-Module`, a module's `PSModuleInfo` or the name of a loaded module,
  the fake is in that module's scope: only the module sees it,
  and a private function of the module can be faked.
  Without it, the fake is global, so every caller sees it,
  and it is found before a module's own function of the same name.
  A name that is not a PowerShell command, such as a program like `gh`,
  is refused, and the message names `Use-FakeCommandLine`.
  The limits: a dynamic parameter is not part of the real command's metadata,
  a call written `Module\Command` skips the fake,
  and another runspace, as in `ForEach-Object -Parallel`,
  calls the real command.
- `Use-FakeCommandLine` refuses to run when no copy of
  `TaffarelJr.ProcessInvocation` is loaded,
  or when a copy loaded in the test's runspace does not read the slot of the fake,
  and says which copy and which version is needed,
  so a test is not left running the real program through an older one.
  Every loaded copy is checked, one a module under test imported for itself too,
  before the block and once more after it;
  the second check fails the call, but cannot undo a program
  the block already ran.
  A copy that only another runspace loads,
  such as one a `ForEach-Object -Parallel` worker imports, is not seen.
  A fake is seen by every runspace that uses a copy that reads the slot.
  The kit still requires no module:
  what it shares with `TaffarelJr.ProcessInvocation` is a slot in the process
  that module's README describes.
  A fake shows what the code sent, not whether the program accepts it,
  so a test that runs the real program is still what shows that.- A failed case is counted and printed, not thrown,
  so the cases after it still run.
- The exit code stops at 255
  because an exit status holds only eight bits:
  256 failures would otherwise exit as success.
- A file with no assertions fails, with exit code 1,
  since it looks the same as a bug that skipped them all.
  A file that is not running here ends with
  `exit (Skip-TestRun -Reason '...')`,
  which prints `skipped - <reason>` and a count of zero, and exits 0.
  A file that checks by throwing instead of asserting ends with
  `exit (Complete-TestRun -AllowEmpty)`,
  which prints `allowed empty - checks run by other means`
  just before its count.
- `Skip-TestRun` only returns the code,
  so a file that calls it without `exit` goes on to run its cases.
  It throws when assertions have already run:
  a file is either skipped or run.
- `Complete-TestRun` and `Skip-TestRun` empty the count,
  so files run one after another in one session
  count only their own cases.
- The count is kept for the whole process
  and shared by all its runspaces.
  A `ForEach-Object -Parallel` block imports the module itself,
  and its cases are counted with the rest.
  Removing or importing the module again keeps the count.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A failed assertion is not an error:
it is counted and printed, as above.

A call that is refused, such as `Assert-That` given a number,
`Assert-Equal` without `-Actual`, `Assert-Throws` with an empty `-MessageLike`,
`Use-SplitLocation` with a folder that does not exist,
`Use-FakeCommandLine` with a fake key it does not know or a fake without a `Command`,
`Use-FakePowerShellCommand` with a PowerShell command that does not exist,
or `Skip-TestRun` after an assertion, throws.
`-ErrorAction SilentlyContinue` and `Ignore` do not skip the throw,
and it ends the script unless the caller catches it
with `try` and `catch`.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.TestKit\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
