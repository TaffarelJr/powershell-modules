# TaffarelJr.Tally

Each tag a script chooses,
such as a category, a file extension, or the id of a run,
keeps a count of its own.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.Tally
```

Requires PowerShell 7.6 or later.

## Usage

```powershell
Import-Module TaffarelJr.Tally

# Counters outlive a re-import, so start these from zero
Clear-Tally -Tag A, B

Add-Tally 5 -Tag A, B
Add-Tally 3 -Tag A
Add-Tally 1 -Tag B

Get-Tally

# Name       Value
# ----       -----
# (untagged)     0
# A              8
# B              6

# A second dimension goes in the tag
Add-Tally -Tag 'run 42:passed', 'run 42:failed'
Add-Tally 2 -Tag 'run 42:passed'
$run = Get-Tally -Tag 'run 42:passed', 'run 42:failed'

[long]$total = 0
foreach ($pair in $run) { $total += $pair.Value }
$total

# 4
```

`Clear-Tally` clears only the tags it is given,
so a run clears its own counters by name
and leaves everyone else's alone:

```powershell
Get-Tally |
    Where-Object Name -Like 'run 42:*' |
    ForEach-Object { Clear-Tally -Tag $_.Name }
```

To hand counts to another process,
print them as JSON in one and merge them in the other:

```powershell
Clear-Tally -Tag hit, miss
Add-Tally 3 -Tag hit
Add-Tally 1 -Tag miss
$json = Get-Tally -Tag hit, miss | ConvertTo-Json -Compress
$json

# [{"Name":"hit","Value":3},{"Name":"miss","Value":1}]

# In the other process, with that text in $json
$json | ConvertFrom-Json | Add-Tally
```

## Good to know

- `-Tags` works as well as `-Tag`.
- The counts are kept for the whole process:
  a re-import of the module keeps them, and every runspace shares them.
  Only `Clear-Tally` resets them, and only the tags it is given:
  there is no way to clear every counter,
  so one script cannot wipe the counts another is keeping.
  Counts do not pass between processes except by being merged in,
  as above.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A parameter that fails validation,
such as a blank tag or an amount that is not a number,
is PowerShell's own binding error:
it ends the call, `-ErrorAction` does not hide it,
and the script carries on unless it sets `$ErrorActionPreference = 'Stop'`.

The module's own failures are of another kind.
A count that is not a whole number of an accepted type,
a name a tag cannot have,
a `Clear-Tally` with no tag,
and an add that would take a count past what a `[long]` holds
each throw an error that ends the caller's script,
whatever `-ErrorAction` says,
unless a `try` and `catch` catches it.
A failed add changes no count,
and a dictionary given to `-Counts` is merged all or nothing.
Pairs piped in are merged one at a time,
so the pairs before a bad one stay added.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.Tally\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
