# TaffarelJr.RequiredModules

Declares the PowerShell Gallery modules a script needs
in a small manifest of its own,
then checks them, installs what is missing or too old without a prompt,
brings them up to date, and imports them,
on a developer's machine and in CI alike.
When an install does not work it fails clearly,
instead of leaving someone to guess what is missing.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.RequiredModules
```

Requires PowerShell 7.6 or later.

## Usage

The manifest is a hashtable keyed by module name.
Each value is a hashtable with, optionally,
`MinimumVersion` and `DocumentationUrl`;
an empty `@{}` means any version will do.
`RequiredModules.psd1`:

```powershell
@{
    Pester             = @{
        MinimumVersion   = '5.0.0'
        DocumentationUrl = 'https://pester.dev'
    }
    'TaffarelJr.Tally' = @{ MinimumVersion = '0.2.0' }
}
```

`Assert-RequiredModule` installs every module that is missing or too old,
then checks that each one is now found at its minimum version;
it does not import them. `Import-RequiredModule` does that:

```powershell
Import-Module TaffarelJr.RequiredModules

Assert-RequiredModule -Path ./RequiredModules.psd1

# Installing TaffarelJr.Tally 0.2.0 or later ... done

Get-RequiredModule -Path ./RequiredModules.psd1 | Import-RequiredModule
```

`Update-RequiredModule` brings the modules to the newest version
the Gallery has, whether or not they already meet their minimum,
and installs any that is missing:

```powershell
Get-RequiredModule -Path ./RequiredModules.psd1 | Update-RequiredModule
```

`Assert-RequiredModule`, `Install-RequiredModule`
and `Update-RequiredModule` support `-WhatIf` and `-Confirm`;
with `-WhatIf` they report what they would do and change nothing.

`Get-RequiredModule` reads a manifest, one object per module, in name order,
and `Test-RequiredModule` answers, for each, whether it is installed.
`Install-RequiredModule` installs what is missing and returns,
without checking the result:

```powershell
Get-RequiredModule -Path ./RequiredModules.psd1

# Name             MinimumVersion DocumentationUrl
# ----             -------------- ----------------
# Pester           5.0.0          https://pester.dev
# TaffarelJr.Tally 0.2.0

Get-RequiredModule -Path ./RequiredModules.psd1 | Test-RequiredModule

# True
# False

Get-RequiredModule -Path ./RequiredModules.psd1 | Install-RequiredModule
```

A hashtable built in code works the same way, without a separate file.
`-Data` accepts pipeline input,
and so does `-Path`, from a piped file:

```powershell
Assert-RequiredModule -Data @{ Pester = @{ MinimumVersion = '5.0.0' } }

@{ Pester = @{ MinimumVersion = '5.0.0' } } | Assert-RequiredModule

Get-ChildItem -Recurse -Filter RequiredModules.psd1 | Assert-RequiredModule
```

## Good to know

- A manifest is checked entry by entry before anything is returned,
  and a mistake is named:
  a module name that is not a plain package name
  (a wildcard, a path, a leading `-`),
  a `MinimumVersion` that is not a quoted version such as `'5.0.0'`
  (an unquoted `5.10` is the number 5.1, so every number is refused;
  a prerelease label is not supported),
  or a key other than `MinimumVersion` and `DocumentationUrl`.
  A manifest written for another tool, such as PSDepend,
  has other keys or plain strings and is refused the same way.
  Modules given to `Test-RequiredModule`, `Install-RequiredModule`,
  `Import-RequiredModule` and `Update-RequiredModule` as objects
  are checked by the same rules,
  so a name that is a pattern is refused
  rather than matched against every module.
- A `-Path` is read as data and never run,
  so a manifest cannot execute code.
- Versions compare as .NET `[Version]` values,
  the way `Import-Module -MinimumVersion` compares them,
  so a missing part is lower than a zero:
  a module whose own version is `5.0` does not meet a minimum of `5.0.0`.
  Write the minimum with as many parts as the module's version has.
- Modules are handled in name order,
  compared character by character without regard to case,
  whatever order the manifest keeps them in.
  A module named in more than one piped manifest
  is checked once, at the highest minimum.
- A module already loaded counts as installed,
  even one imported by its path rather than found on `PSModulePath`.
  That holds in this session only:
  a new process finds only what is on `PSModulePath`.
- `Import-RequiredModule` leaves a module loaded at a good enough version
  as it is, with the state it holds, rather than reloading it.
  When only an older version is loaded,
  the newer one is imported as well and its commands are the ones that run.
  Modules are imported into the global session,
  so they stay loaded for the caller.
- A module already loaded at a good enough version is found
  without scanning `PSModulePath`,
  which takes seconds on a machine with many modules.
- This module cannot install itself:
  a script installs it first, with the `Install-PSResource` line above.
- Installs use `Install-PSResource`
  from the PowerShell Gallery only, whichever other repositories are registered,
  for the current user,
  with the Gallery trusted for the install so no prompt appears.
  A module with a minimum gets the newest stable version at or above it;
  one without gets the newest stable version there is.
- `Assert-RequiredModule` asks nobody anything by default.
  An install that fails, or that still leaves the module not found
  or too old, stops it at once with the reason,
  the install command to run by hand, and the documentation link.
- `-Confirm` makes it ask before each install,
  as does a `$ConfirmPreference` of `Medium` or lower;
  a module said no to is skipped,
  and every one skipped is named in a single failure at the end.
  Where no one can answer (`pwsh -NonInteractive`), the question is an error.
  `-Confirm:$false` is the same as leaving it out.
- With `-WhatIf`, `Assert-RequiredModule` names each module it would install
  and does not fail for them.
- `Install-RequiredModule` skips a module that is already satisfied,
  so running it again downloads nothing new;
  `Assert-RequiredModule` is the one that verifies and fails.
- `Update-RequiredModule` runs `Update-PSResource` for each module
  that is installed, and installs one that is not.
  Like an install, it asks nobody unless given `-Confirm`,
  and it does not check the result.
  The newest stable version is installed beside the older ones,
  which stay, and it is not loaded into the session:
  import it, or start a new session, to use it.
- With `-Verbose`, an install or an update shows the `Install-PSResource`
  or `Update-PSResource` command before it runs.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A parameter that fails binding,
such as a string where `-Data` takes a hashtable,
is PowerShell's own binding error:
it ends the call, `-ErrorAction` does not hide it,
and the script carries on unless it sets `$ErrorActionPreference = 'Stop'`.

The module's own failures are of another kind.
A manifest that is missing, is not a data file, or holds a mistaken entry,
a module object that is not valid,
an install or an update that fails,
a requirement that is still not met,
and a module that cannot be imported
each throw an error that ends the caller's script,
whatever `-ErrorAction` says,
unless a `try` and `catch` catches it.
The error for a file that cannot be read names the file
and never quotes its text, which may hold a secret.
A manifest with a mistaken entry returns nothing,
and `Install-RequiredModule`, `Import-RequiredModule`
and `Update-RequiredModule` check every module they are given
before they touch the first.

A failing record in a pipeline stops the pipeline,
and the records before it were processed;
`Assert-RequiredModule` gathers its input first and acts on it at the end,
so a failing record means nothing was done.
When an install or an update fails,
the modules handled before it stay as they were left
and the ones after it are not tried.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
A module named `RequiredModules` on the PowerShell Gallery,
for example, also exports `Install-RequiredModule`.
Call the command module-qualified (`TaffarelJr.RequiredModules\<Command>`)
or import this module with `-Prefix` to keep them apart.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
