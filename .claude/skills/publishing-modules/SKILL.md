---
name: publishing-modules
description: >-
  What a module from this repo must get right before it goes to the
  PowerShell Gallery, so it installs cleanly and looks professional: a
  complete manifest and PSData, explicit exports, full help, README and
  CHANGELOG, semantic and prerelease versions, dependencies published first,
  signing, and a CI publish with the API key held as a secret. Use when
  preparing a module for its first publish, publishing a new version, setting
  up the publish workflow, or reviewing a manifest for the Gallery.
when_to_use: >-
  Trigger phrases: publish to the Gallery, PowerShell Gallery,
  Publish-PSResource, release a module, prerelease, API key, IconUri,
  ReleaseNotes, Test-ModuleManifest, sign the module, publish workflow.
---

# Publishing modules

Nothing is published yet: every module stays `0.1.0` until the owner starts
real Gallery publishing (`repo-workflow`). This skill is what that first
publish, and every one after it, must get right. `checklist.md` is the list to
walk for a module; it cites the documentation behind each item.

A Gallery version is permanent. It can be unlisted, so it no longer shows in
search, but it stays installable by exact version and can never be replaced:
the next publish must carry a higher version. Page metadata (icon, tags, notes)
can be corrected on the Gallery's edit page without a new version, but then
page and manifest disagree, so the next version carries the same change. A
version is removed only by the Gallery's administrators, for infringing,
harmful or sensitive content; a published secret is that case, after the secret
is revoked. A bad version that stays is unlisted and marked `[YANKED]` in the
CHANGELOG. Get it right before pushing, not after.

## The manifest is the Gallery page

The Gallery builds the package page from the manifest: description, author,
copyright, tags, exported commands, editions, minimum PowerShell version,
dependencies, release notes, and the project, license and icon links. It does
not render the README, so `Description` must stand alone: one or two sentences
a stranger understands. A gap in the manifest is a gap on the page, and almost
nothing reports one: the packer refuses only a missing `Author` or
`Description`, the analyzer's `PSMissingModuleManifestField` flags only a
missing `ModuleVersion`, and no tool notices a missing link, tag or icon. The
checklist is the check.

- `Author`, `CompanyName` and `Copyright` follow `module-structure`.
- `PowerShellVersion` and `CompatiblePSEditions = @('Core')` match the
  `#Requires` line, and the tag `PSEdition_Core` says the same: the tag is what
  the Gallery's edition filter reads, the packer does not derive it, and a
  package without one is treated as Desktop-compatible. Add `Windows`, `Linux`
  or `MacOS` (that spelling) only for a platform the tests passed on. A tag is
  one word; the packer splits a phrase into several tags, so a phrase people
  search for goes in `Description`.
- `PrivateData.PSData`: `Tags`, `ProjectUri`, `LicenseUri`, `ReleaseNotes`, and
  `IconUri`: the collection's shared icon, `assets/icon_128.png` at its raw
  address on `main` (a 128x128 PNG with a transparent background, as a direct
  link; a GitHub `blob` address is a web page, and a file in the package is
  not reachable). Microsoft's page names 85x85 and NuGet recommends 128x128,
  so the image is 128x128: sharp on a high-density screen, and it shrinks
  well. The Gallery's package page currently draws its own default icon for
  every package, whatever `IconUri` holds (PowerShell/PowerShellGallery#323
  and #346), so the icon is not shown there. The public-surface test checks
  the field is set and is an https link to a `.png`.
  `LicenseUri` is what keeps the Gallery's own terms
  from applying to the package; the root `LICENSE` is not packed, so the link
  is the only license the page shows. `Prerelease` only for a prerelease.
- Exports are literal lists, never `'*'`: the Gallery lists them, and discovery
  and import are faster when PowerShell need not load the module to find out.
- `RequiredModules` names each dependency with `ModuleVersion`, which is a
  minimum (the package says `0.1.0`, meaning that version or higher). Only
  `RequiredVersion` pins, and `ModuleVersion` with `MaximumVersion` is a range.
  `Publish-PSResource` itself looks each dependency up in the target repository
  before it pushes, counting prereleases, so modules go out in dependency
  order and a stable module never depends on a prerelease-only one.
- Leave unset, each for a reason: `FileList` and `ModuleList` (the Gallery
  builds its own file list, and `Test-ModuleManifest` fails on a stale entry),
  `HelpInfoURI` (updatable XML help only), `DefaultCommandPrefix` (a consumer
  picks `-Prefix`, as each README says) and `RequireLicenseAcceptance` (it
  needs a `license.txt` in the module root and makes every unattended install,
  dependents included, fail without `-AcceptLicense`).

## The commands are the product

- Approved verbs (`Get-Verb`) and singular nouns: the Gallery's analyzer preset
  checks both, and an unapproved verb makes `Import-Module` warn.
- A function that changes state supports `-WhatIf` and `-Confirm`
  (`public-function-contract`).
- No `Write-Host` for data or progress: it bypasses the output pipeline, so a
  caller cannot take the text as a result. The analyzer's `PSAvoidUsingWriteHost`
  is a default rule, not a Gallery one. A module whose purpose is host output
  (`TaffarelJr.ConsoleOutput`) suppresses it where it applies, with a
  justification.
- Every exported function has full comment-based help: `.SYNOPSIS`,
  `.DESCRIPTION`, a `.PARAMETER` for every parameter, at least one `.EXAMPLE`,
  `.OUTPUTS`, and a `.LINK` to the module's README so `Get-Help -Online` lands
  somewhere. Comment-based help is enough; external XML help built with
  `Microsoft.PowerShell.PlatyPS` is worth it only for updatable or translated
  help.
- Each module's `README.md` and `CHANGELOG.md` sit inside its folder
  (`module-structure`), so they travel in the package and appear in its file
  list; the README's install line names the exact Gallery name.

## Versions and release notes

- Semantic Versioning: `MAJOR.MINOR.PATCH`, three numbers. A `0.y.z` module is
  in initial development and may change at any time; `1.0.0` is the first
  promise of a stable public API. After that, a breaking change to a command,
  parameter or output is a major version.
- A prerelease keeps a plain three-part `ModuleVersion` and puts its label in
  `PrivateData.PSData.Prerelease` (`'preview1'`): ASCII letters and digits,
  starting with a letter, no dot, no `+`, no leading hyphen. The packer checks
  none of this (a dot goes through, a `+build` part is dropped), so the
  checklist does. Labels sort as text, and a stable version outranks every
  prerelease of the same number, so a prerelease of a number already published
  stable is refused: decide before the first publish whether `0.1.0` is
  preceded by a `0.1.0` preview. Callers need `-Prerelease` to see one.
- Each module's `CHANGELOG.md` follows Keep a Changelog from the first publish:
  `## [Unreleased]` at the top, then one `## [X.Y.Z] - YYYY-MM-DD` per release,
  newest first, with `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed` and
  `Security` groups, and a line saying the module follows Semantic Versioning.
  `ReleaseNotes` is shown as given; a link to the `main` CHANGELOG shows every
  version the same, newest, file, which is the trade-off this repo accepts.
- The release tag is `<Name>/vX.Y.Z` (`module-structure`), `<Name>` being the
  module without its `TaffarelJr.` prefix. The publish workflow refuses a tag
  whose version differs from the one in the package's manifest, and does not
  publish a pre-release.

## What an install looks like

- `Install-PSResource` puts a module at `<modules root>/<Name>/<ModuleVersion>`
  in `CurrentUser` scope by default, with no elevation. A new version lands
  beside the old one, and `Import-Module` takes the highest. A prerelease lives
  in the folder of its three-part version, so `0.2.0-preview1` and `0.2.0`
  replace one another.
- Two versions can be loaded into one process, and whatever a module keeps at
  process scope (`[AppDomain]` data) is shared between them. Put the shape of
  the state into the slot name and change it when the shape changes, as
  `TaffarelJr.Tally` does.
- A root `.psm1` that dot-sources one file per function pays for each file at
  import: on a machine whose security software scans every script file that
  is a fraction of a second per file, so a module of a few dozen functions
  takes seconds to import where the same code in one file takes a fraction of
  one (TestKit: about five seconds from source, one and a half built). The
  repository keeps the file-per-function layout as its source, and the
  publish step builds a single `.psm1` with `build/Build-Module.ps1`: the
  root's preamble and `Export-ModuleMember` tail as they are, every
  `Private/` then `Public/` file in between as a `#region`, `using namespace`
  lines hoisted into one sorted set, `Scripts/` copied beside it. A function
  file therefore never uses `$PSScriptRoot` or `$PSCommandPath` (the build
  refuses it); a path next to the module comes from
  `$ExecutionContext.SessionState.Module.ModuleBase`. CI builds and imports
  every affected module the same way, so a tag-time build meets no surprise.

## Publishing

- A release is cut in two steps. `Draft Release` runs by itself when a change
  under a released module's folder reaches the default branch, whatever the
  commit type, because the folder is the package: a fix to a help comment is
  a release like any other. A module's first release, and any other, is drafted
  from the Actions tab on the default branch with a module, chosen from a list,
  and optionally a version; without one the version is worked out from the
  module's commits since its last release. A module keeps one draft, which a
  newer one replaces. It builds the module into one file, stamps the
  version and the release page link into the built manifest, writes the
  changelog into the package, saves the modules it requires from the Gallery
  (each at its minimum version or later), checks and packs it against them,
  attests it, and creates a draft release `<Name>/vX.Y.Z` with the `.nupkg`
  attached. So a minimum is checked against what is published, and a
  dependency that is not released yet stops the draft. Nothing is
  committed and no tag exists yet. Publishing the draft creates the tag and
  runs `Publish Module`, which downloads that package, checks it against the
  tag, verifies its attestation, pushes it to GitHub Packages and the Gallery,
  and then calls `Update Wiki` (see The wiki). A failed or
  partial publish is rerun from the Actions tab with the same tag: a version
  already on a feed is reported and left alone. The workflows do not check
  that a required module is already on the Gallery (`Publish-PSResource
  -NupkgPath` does not, and the Gallery accepts a package whose dependencies
  it lacks), so dependencies are released first, lowest in the chain first.
- GitHub Packages is the rehearsal and mirror, not a place to point users at:
  its NuGet feed is scoped to the account, needs a personal access token even
  to install a public package, and a package pushed by PSResourceGet lands
  private until the owner makes it public and links it to the repository once.
  The READMEs name only the Gallery.
- `Publish-PSResource` runs `Test-ModuleManifest` itself, and that fails when a
  `RequiredModules` entry is not installed in the session. In CI put the
  required modules on `PSModulePath` first (`build/Save-RequiredModule.ps1`
  saves them from the Gallery), or install them there; never
  `-SkipModuleManifestValidate`, which skips the other checks too. Run
  `Test-ModuleManifest -ErrorAction Stop` the same way beforehand: without
  `-ErrorAction Stop` a manifest with errors still returns a module object. It
  proves the listed files exist and the manifest loads; it does not check the
  Gallery's fields.
- Run the analyzer on `src` with the repo's settings. The Gallery scans every
  package with PSScriptAnalyzer and mails the account about what it finds; its
  `PSGallery` preset is a subset of the rules the repo's settings already run,
  so a second run adds nothing.
- Pack first with `Compress-PSResource -Path src/<ModuleName>`: it runs the
  publish step's manifest check and packing with no repository, and the
  `.nupkg` is a zip whose file list must be exactly what the module ships. Then
  rehearse against a local folder repository (`Register-PSResourceRepository`),
  save from it into a clean session, and import. A folder repository checks
  neither the API key nor the dependencies, and `Publish-PSResource -WhatIf`
  returns before any check, so neither proves the real publish will pass. The
  Gallery is not a place to test a publish.
- Publish from CI only, from the built folder: `Compress-PSResource -Path
  out/<ModuleName>` then `Publish-PSResource -NupkgPath <the .nupkg>
  -Repository PSGallery`; without `-Repository` it goes to the
  highest-priority registered repository. The packer packs every file under
  the folder, with no exclude, so nothing that is not part of the module may
  sit in it; which dot files it drops depends on the PSResourceGet version, so
  the workflow names the minimum it needs. The package id is the `.psd1` file
  name. A version already on the Gallery is refused, so the workflow looks it
  up first and reports it instead of failing.
- The API key is a GitHub Actions secret in an environment whose required
  reviewer is the owner, passed to the step through `env:`. Create it with the
  scope "Push new or update packages", a glob of `TaffarelJr.*`, and the
  longest expiry offered; a key always expires, so its renewal date goes in
  the tracking issue, and the Gallery mails the account before then. The value
  shows once. Never echo it, and never put it in the argument of a native
  command; `-ApiKey $env:NAME` is a cmdlet parameter.
- After the publish, open the package page, install the module into a clean
  session, check that the page lists the module's functions and that
  `Find-PSResource -CommandName <Command>` finds it (the packer writes none of
  the command tags PowerShellGet wrote; only a real publish shows whether the
  Gallery adds them), and watch the account's mailbox for the scan results.
- Signing is optional; the Gallery does not require it. An Authenticode
  signature on every `.ps1`, `.psm1` and `.psd1` is what
  `Install-PSResource -AuthenticodeCheck` verifies, on Windows only, file by
  file, so a signed
  catalog alone does not satisfy it; a catalog (`New-FileCatalog`, Windows
  only) serves PowerShellGet 2.x, and PowerShell never checks either at import.
  Until there is a code-signing certificate, publish unsigned and say so in the
  README.

## The wiki

The repository's wiki is the command reference, and it is output only: a
release writes it, and nobody edits it by hand.

- `Update Wiki` (`update-wiki.yml`) makes a module's pages from the package of
  one release, so they say what was published, and pushes them with the
  workflow's own token. `Publish Module` calls it after both feeds hold the
  package, as a job of its own, so a failure there leaves the release
  published. Run from the Actions tab with a release tag, it refreshes a module
  without releasing it, which is how a change to the generator reaches a module.
  A change merged to `main` reaches the wiki at the module's next release.
- Making the pages imports the released module, which runs its code and that
  of the modules it requires, saved from the Gallery first, so that job holds
  a token that can only read and does not keep it. It hands its one
  commit to a second job, as a git bundle, and that job holds the token that
  can write and runs nothing from the package: `Send-WikiChange.ps1` pushes
  only a single commit by the Actions bot, on top of the wiki's tip, that
  touches nothing but Home, the wiki's sidebar, and a module's pages.
- GitHub keeps one pending run per concurrency group and replaces an older
  pending one, so releases published close together can drop one wiki update:
  run `Update Wiki` again with its tag.
- Each module has a folder of the same short name: a page for every exported
  function, named for the function, from its comment-based help; `<Name>`, the
  README and a table of the commands; `<Name>-Changelog`; and a `_Sidebar.md`
  that lists those and links back to Home. Home and the wiki's own `_Sidebar.md`
  list the modules, each with the version of its newest release tag. A
  function that is gone loses its page, because the folder is rewritten whole.
- A wiki page is addressed by its name alone, so the folder organizes the
  sidebar and never the address, and no two pages may share a name, in any
  case: the generator refuses a function whose name another page already has,
  `Home`, a name that starts with an underscore, or one that is not letters,
  digits, dots and hyphens. A link to a page is its bare name.
- Help the pages are made from must be complete: a synopsis, a description, an
  example and a description of every parameter, or the generator refuses the
  module and names the function. Help is plain text, so it keeps to what
  Markdown shows as written, and a README holds web addresses only, because it
  is shown on the wiki as well as in the package: the generator refuses one that
  links to a file or a folder.
- GitHub serves wiki pages with `X-Robots-Tag: none`, so search engines skip
  them: people reach a command through the Gallery, the README or the wiki's
  own sidebar.
