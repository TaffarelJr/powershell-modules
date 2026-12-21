# Changelog

The format follows [Keep a Changelog][changelog], and the module follows
[Semantic Versioning][semver].

## [Unreleased]

### Added

- Initial release: a manifest of required modules. It is a hashtable keyed by
  module name, with an optional `MinimumVersion` and `DocumentationUrl` for
  each, read from a data file or built in code. `Get-RequiredModule` reads it,
  checks every entry, and returns one object per module in name order, and
  `Test-RequiredModule` reports whether each module is installed at its minimum
  version or later, counting a module already loaded in the session.
  `Assert-RequiredModule` installs every module that is missing or too old, from
  the PowerShell Gallery for the current user and without a prompt, checks that
  each is then found, and fails with the reason, the command to run by hand and
  the documentation link when it is not. `Install-RequiredModule` installs and
  returns without checking. `Import-RequiredModule` imports the modules into the
  global session, leaving one already loaded at a good enough version as it is.
  `Update-RequiredModule` brings the modules to the newest stable version the
  Gallery has, whether or not they meet their minimum, and installs any that is
  missing.

<!-- Public URIs (alphabetical) -->

[changelog]: https://keepachangelog.com/en/1.1.0/
[semver]: https://semver.org/spec/v2.0.0.html
