# powershell-modules

Independently versioned PowerShell modules, `TaffarelJr.<Name>`, each meant
for the PowerShell Gallery. Sources are under `src/<ModuleName>/`, tests mirror
them under `test/<ModuleName>/`, and each module's README says what it does.

## Rules

- PowerShell Core only, never Windows PowerShell, at the one version the
  manifests state in `PowerShellVersion`: every file that runs or imports alone
  opens with a `#Requires -Version` for that version, and every manifest says
  `CompatiblePSEditions = @('Core')`.
- Files are UTF-8 without a BOM, with CRLF line endings.
- Aim for 80 columns, 120 at most; break a long call at parameter boundaries
  or splat it. No comments except a non-obvious reason, on the line it explains.
- Functions stream their results one at a time (`return $results`, callers
  wrap in `@()`), never a leading-comma array.
- `PSScriptAnalyzerSettings.psd1` (root for `src`, `test/` for the tests) is
  the mechanical rule: a change leaves the analyzer clean on every file it
  touches, and a suppression carries a true justification.
- Every exported function has an approved verb, full comment-based help,
  `-WhatIf` when it changes state, and an `[OutputType()]` when it returns
  anything.
- Tests use `TaffarelJr.TestKit`, not Pester blocks, and every case marks
  `# Arrange`, `# Act` and `# Assert`. Run only the module you changed:
  `pwsh -NoProfile -File test/Invoke-Tests.ps1 -Module <Name>` (the unit
  tests, each file in a process of its own through `TaffarelJr.TestRunner`);
  add `-Integration` for the real-tool files. The test kit, the runner and
  the module's `RequiredModules` come from the Gallery, and the script
  installs any that is missing or older than the manifest asks. CI runs the
  same per affected module; a child `pwsh` in a test is only for a claim about
  the process exit status.
- A module runs a program only through `TaffarelJr.ProcessInvocation`
  (`Invoke-CommandLine`, `Invoke-TolerantCommandLine`, or a tool's helper built
  on them), never with `&`, `Start-Process` or `[Process]::Start` (a detached
  GUI launcher excepted), so a unit test fakes it with `Use-FakeCommandLine`
  and runs no real tool.
- The published package is one `.psm1` built by `build/Build-Module.ps1`, so
  a function file never uses `$PSScriptRoot`. The `Draft Release` and
  `Publish Module` workflows release one module at a time, on the tag
  `<Name>/vX.Y.Z`, where `<Name>` is the module without its `TaffarelJr.`
  prefix.
- No token, password, account login, machine name or local path in any file,
  test, commit or issue. Tests use fake values.
- Pull requests are opened as drafts, commits follow Conventional Commits, and
  only the owner marks a pull request ready and merges it.

## More

The detailed rules are the skills in `.claude/skills/`: `module-structure`,
`public-function-contract`, `module-tests`, `module-secrets`,
`wrapping-native-tools`, `module-review`, `repo-workflow` and
`publishing-modules`. Each is plain Markdown; read the one for your task.
