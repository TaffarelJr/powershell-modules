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

# Counters outlive a re-import, so start from zero
Clear-Tally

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

To hand counts to another process,
print them as JSON in one and merge them in the other:

```powershell
Clear-Tally
Add-Tally 3 -Tag hit
Add-Tally 1 -Tag miss
$json = Get-Tally | ConvertTo-Json -Compress
$json

# [{"Name":"(untagged)","Value":0},{"Name":"hit","Value":3},{"Name":"miss","Value":1}]

# In the other process, with that text in $json
$json | ConvertFrom-Json | Add-Tally
```

## Good to know

- `-Tags` works as well as `-Tag`.
- The counts are kept for the whole process:
  a re-import of the module keeps them, and every runspace shares them.
  Only `Clear-Tally` resets them.
  Counts do not pass between processes except by being merged in,
  as above.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.Tally\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
