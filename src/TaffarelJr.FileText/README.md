# TaffarelJr.FileText

Made for scripts that rewrite text files without disturbing them.
Text that a rewrite would corrupt,
such as Windows-1252 text read as UTF-8,
is refused rather than turned into replacement characters.

Part of the [powershell-modules] collection.

## Install

```powershell
Install-PSResource -Name TaffarelJr.FileText
```

Requires PowerShell 7.6 or later.

## Usage

The example works in a scratch folder that it makes first,
holding a UTF-8 file with a byte order mark
and two C# files, one UTF-16 and one UTF-8:

```powershell
Import-Module TaffarelJr.FileText

$null = New-Item -ItemType Directory -Path ./scratch
Set-Location ./scratch
$utf8Bom = [Text.UTF8Encoding]::new($true)
$utf16 = [Text.Encoding]::Unicode
Write-TextFile -Path ./README.md -Content "hi`r`n" -Encoding $utf8Bom
Write-TextFile -Path ./a.cs -Content 'class A {}' -Encoding $utf16
Write-TextFile -Path ./b.cs -Content 'class B {}'

(Get-LineEnding -Content "one`r`ntwo`r`n") -eq "`r`n"
# True
(Get-FileEncoding -Path ./README.md).WebName
# utf-8

Get-ChildItem -File -Filter *.cs | Get-FileEncoding | ForEach-Object WebName
# utf-16
# utf-8

$file = Read-TextFile -Path ./README.md
$file.Content.Length
# 4
$file.Encoding.WebName
# utf-8
$file.LineEnding -eq "`r`n"
# True

Write-TextFile -Path ./README.md -Content ($file.Content -replace 'hi', 'bye')
(Read-TextFile -Path ./README.md).Content.Length
# 5
(Get-FileEncoding -Path ./README.md).GetPreamble().Length
# 3

Update-FileToken -Path ./README.md -From 'bye' -To 'hello'
# True
(Read-TextFile -Path ./README.md).Content.Length
# 7
```

`Get-LineEnding` returns the line ending a piece of text already uses,
so a rewrite can keep it.
It returns ``"`r`n"`` or ``"`n"``, whichever the text has more of,
and ``"`r`n"`` when the two are equal.
Text with no line ending at all gets this process's own default.

`Get-FileEncoding` returns the encoding a file is written in,
read from the byte order mark it starts with,
as a `System.Text.Encoding` object.
UTF-8, UTF-16, and UTF-32 marks are recognized,
in both byte orders where there is a choice.
A file with no mark is UTF-8 without one.

`Read-TextFile` returns an object with the file's `Content`,
its `Encoding`, and its `LineEnding`.
The content comes back without the byte order mark,
so what is read can be put back the way it was read.
A file with no mark that is not valid UTF-8,
such as one in Windows-1252, is refused;
`-Encoding` says what to read it as:

```powershell
$windows1252 = [Text.Encoding]::GetEncoding(1252)
$file = Read-TextFile -Path ./legacy.txt -Encoding $windows1252
```

`Write-TextFile` writes text over a file
in the encoding the file already has, byte order mark included.
`-Content` is written exactly as given.
`-Line` takes lines,
joins them with the line ending the file already uses,
and ends the file with one:

```powershell
Write-TextFile -Path ./notes.txt -Line 'first', 'second'
Write-TextFile -Path ./notes.txt -Content $file.Content -Encoding $file.Encoding
```

A file that does not exist yet is UTF-8 without a mark,
with this process's line ending,
unless `-LikeFilePath` names a sibling to copy both from.
`-CreateDirectory` makes the folders on the way,
and `-Encoding` writes in an encoding of its own choosing.

`Update-FileToken` replaces a token in one file's content,
in the encoding and with the line endings the file already has,
and returns whether it rewrote the file:

```powershell
Update-FileToken -Path ./Program.cs -From 'OldName' -To 'NewName'

Get-ChildItem -File -Filter *.cs -Recurse |
    Update-FileToken -From 'OldName' -To 'NewName'
```

The match is literal and case-sensitive,
and every occurrence is replaced.
A file without the token is left alone, whatever it holds.

`Rename-Token` does the same for a whole folder:
it replaces a token in the content of every file under it,
then in every file and folder name.
It returns how many files it edited and how many names it renamed:

```powershell
$result = Rename-Token -Path ./MyProject -From 'Placeholder' -To 'MyProject'
$result.FilesEdited
$result.PathsRenamed
$result.Warning.Count

Rename-Token -Path ./MyProject -From 'Placeholder' -To 'MyProject' -WhatIf
```

It skips `.git`, `bin`, `node_modules`, and `obj` unless `-Exclude` says otherwise,
and does not read the content of files with extensions such as `.png`,
`.zip`, and `.exe`, which `-SkipExtension` lists.
The folder given keeps its own name.

## Good to know

- A path is literal, `-LikeFilePath` included:
  wildcards are not expanded,
  and a name such as `notes[1].txt` is that file.
  A relative path is relative to PowerShell's location,
  not the process's.
  A path on a drive that is not the file system,
  such as `Env:` or `Variable:`, is refused.
- Text that is not valid in its encoding is refused,
  never decoded with replacement characters
  that a rewrite would make permanent.
  A file with no byte order mark is read as UTF-8,
  so one in a legacy encoding such as Windows-1252
  is refused once it holds a byte that UTF-8 cannot decode:
  `Read-TextFile` throws, and so does `Write-TextFile` writing over it,
  until `-Encoding` says what it is,
  and `Update-FileToken` and `Rename-Token` refuse it
  if it holds the token,
  `Rename-Token` naming it in the error it throws at the end.
- `-Encoding`, on `Read-TextFile` and `Write-TextFile`,
  takes a `System.Text.Encoding` object,
  such as `[Text.Encoding]::GetEncoding(1252)`,
  not a name such as `utf8`.
- `Rename-Token` and `Update-FileToken` leave binary content alone.
  Content is binary when its first 8 KB hold a NUL byte
  that no UTF-16 or UTF-32 byte order mark accounts for,
  or when the text it decodes to holds a NUL character;
  UTF-16 or UTF-32 text without a mark looks the same.
  Binary content that holds the token is left as it was
  and named in a warning.
- `Rename-Token`, `Update-FileToken`, and `Write-TextFile`
  honor `-Confirm`, `-Verbose`, and `-WhatIf`
  when a function in another module that was run with them calls them.
- The marks overlap in one place:
  `FF FE 00 00` starts both UTF-32 little endian text
  and UTF-16 little endian text whose first character is U+0000.
  It is read as UTF-32.

Every function ships full comment-based help -
run `Get-Help <FunctionName> -Full` for its parameters and examples.

## Errors

A parameter that fails validation,
such as a blank path or a blank token,
is PowerShell's own binding error:
it ends the call, `-ErrorAction` does not hide it,
and the script carries on unless it sets `$ErrorActionPreference = 'Stop'`.

The module's own failures, such as a file or folder that is not there,
text that is not valid in its encoding,
or a file `Write-TextFile` has no encoding for,
throw an error that ends the caller's script,
whatever `-ErrorAction` says,
unless a `try` and `catch` catches it.
A command given several paths through the pipeline
stops at the one that fails,
and the paths before it were already processed.

`Rename-Token` does not stop at the first file it cannot change.
It carries on with the others,
and throws once at the end, naming each one it could not change.

## Name collisions

Another module may export a command with the same name as one of this module's,
and the last one imported wins.
Call it module-qualified (`TaffarelJr.FileText\<Command>`)
or import this module with `-Prefix`.

<!-- Public URIs (alphabetical) -->

[powershell-modules]: https://github.com/TaffarelJr/powershell-modules
