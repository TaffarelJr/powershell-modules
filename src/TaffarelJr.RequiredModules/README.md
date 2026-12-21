# TaffarelJr.RequiredModules

Declares the PowerShell Gallery modules a script needs
in a small manifest of its own,
and checks whether each one is installed at the minimum version
the script needs.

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

`Get-RequiredModule` reads it, one object per module, in name order,
and `Test-RequiredModule` answers, for each, whether it is installed:

```powershell
Import-Module TaffarelJr.RequiredModules

Get-RequiredModule -Path ./RequiredModules.psd1

# Name             MinimumVersion DocumentationUrl
# ----             -------------- ----------------
# Pester           5.0.0          https://pester.dev
# TaffarelJr.Tally 0.2.0

Get-RequiredModule -Path ./RequiredModules.psd1 | Test-RequiredModule

# True
# False
```

A hashtable built in code works the same way, without a separate file.
`-Data` accepts pipeline input,
and so does `-Path`, from a piped file:

```powershell
Get-RequiredModule -Data @{ Pester = @{ MinimumVersion = '5.0.0' } }

Get-ChildItem -Recurse -Filter RequiredModules.psd1 | Get-RequiredModule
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
  Modules given to `Test-RequiredModule` as objects
  are checked by the same rules, so a name that is a pattern is refused
  rather than matched against every module.
- A `-Path` is read as data and never run,
  so a manifest cannot execute code.
- Versions compare as .NET `[Version]` values,
  the way `Import-Module -MinimumVersion` compares them,
  so a missing part is lower than a zero:
  a module whose own version is `5.0` does not meet a minimum of `5.0.0`.
  Write the minimum with as many parts as the module's version has.
- Modules come back in name order,
  compared character by character without regard to case,
  whatever order the manifest keeps them in.
- A module already loaded counts as installed,
  even one imported by its path rather than found on `PSModulePath`.
  That holds in this session only:
  a new process finds only what is on `PSModulePath`.
- A module already loaded at a good enough version is found
  without scanning `PSModulePath`,
  which takes seconds on a machine with many modules.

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
and a module object that is not valid,
each throw an error that ends the caller's script,
whatever `-ErrorAction` says,
unless a `try` and `catch` catches it.
The error for a file that cannot be read names the file
and never quotes its text, which may hold a secret.
A manifest with a mistaken entry returns nothing,
and `Test-RequiredModule` checks every module it is given
before it gives an answer.

A failing record in a pipeline stops the pipeline,
and the records before it were processed.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.RequiredModules\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
