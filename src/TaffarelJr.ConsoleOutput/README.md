# TaffarelJr.ConsoleOutput

Everything this module prints follows the current indent:
`Push-Indent` adds a level, `Pop-Indent` takes one off,
and `Invoke-Indented` adds one for the length of a script block.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.ConsoleOutput
```

Requires PowerShell 7.6 or later.

## Usage

```powershell
Import-Module TaffarelJr.ConsoleOutput

Show-Info 'Building'
Invoke-Indented {
    Show-Success 'Compiled'
    Show-Skip 'Packages are already restored'
    Show-Warning 'The cache is stale'
    Show-Failure 'Tests failed'
    Show-Detail 'See test.log for the output.'
}

# ℹ️  Building
#   ✅ Compiled
#   ⏭️  Packages are already restored
#   ⚠️  The cache is stale
#   ❌ Tests failed
#      See test.log for the output.

# Push-Indent and Pop-Indent do the same without a block
Push-Indent
Show-Info 'one level in'
Pop-Indent
```

## Good to know

- Every `Show-*` command uses `Write-Host`, so `6>$null` silences it,
  and nothing it prints reaches the pipeline.
- The markers and the box-drawing characters need a UTF-8 output encoding:
  a Windows host whose `[Console]::OutputEncoding` is not UTF-8
  prints question marks in their place.
- A status line with line breaks in its text
  has its indent and marker on the first line only.
  A field's value is the same, in `Show-Field` and `Show-FieldList`:
  its later lines start at the left edge.
- `Show-Doing` leaves a line open, and every other command in this module
  that writes a line ends it first, so its text does not run on to the end
  of it.
  Output from anywhere else does:
  the built-in `Write-Warning` and `Write-Error`, a native command,
  and anything that reaches the host through the pipeline.
  `Pop-Indent` warns with `Write-Warning`, so its warning runs on too.
  End the line with `Show-Done` before any of those.
- Capturing the information stream (`6>&1`, `*>&1`)
  turns the open line and its outcome into separate records,
  and `6>$null` hides the line while `Show-Done` still tries to end it.
- `Show-Header`, `Show-Banner`, `Show-Field`, and `Show-FieldList`
  measure width in characters,
  so wide characters, emoji, and color codes in the text
  throw the alignment off:
  a banner's right border moves out of line,
  a header's rules come out a different width than the text shows,
  and a field's value drifts out of its column.
- `Invoke-Indented` puts the indent back even when its block throws.
  A script that fails between a `Push-Indent` and its `Pop-Indent`
  leaves its level behind for the rest of the session;
  `Reset-Indent` takes every level off at once.
- The indent and the open line are kept per PowerShell runspace.
- The exported `$DefaultIndentWidth` is a read-only number, 2:
  the width of a level when `-Width` is not given.
  Forcing another value into it does not change that width.
  Because it is read-only, remove the module with `Remove-Module -Force`:
  without it the removal fails part way
  and leaves the module listed with its commands gone.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A parameter that fails validation, such as an empty field name,
is PowerShell's own binding error:
it ends the call, `-ErrorAction` does not hide it,
and the script carries on unless it sets `$ErrorActionPreference = 'Stop'`.
`Show-FieldList` checks each entry as it prints it,
so the fields before an empty name are already shown.

An error from the script block given to `Invoke-Indented` or `Invoke-Doing`
comes out as it was raised,
and ends the caller's script unless a `try` and `catch` catches it;
`-ErrorAction SilentlyContinue` or `Ignore` on the call hides it.
`Invoke-Doing` ends its line with `failed` first.

The warning `Pop-Indent` writes when nothing was pushed
becomes an error under `-WarningAction Stop`.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.ConsoleOutput\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
