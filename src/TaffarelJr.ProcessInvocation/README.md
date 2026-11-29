# TaffarelJr.ProcessInvocation

Hides what a message could leak,
so a message, a command line, or a line a command printed
can be shown safely:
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
The one failure of the module's own is a `SecureString` given as `-Mask`.
The rest are PowerShell's own binding errors:
`-Text` given an array,
or no text given at all.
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
