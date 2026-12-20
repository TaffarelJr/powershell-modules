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

exit (Complete-TestRun)
```

Each case prints a line, `  ok - <message>` for a pass
and `  FAIL - <message> [Get-Thing.Tests.ps1:12]` for a failure,
with the file and line the assertion was made from.
The file ends with the count, such as `1 passed, 1 failed`,
and its exit code is the number of failures, at most 255.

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
- A failed case is counted and printed, not thrown,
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
