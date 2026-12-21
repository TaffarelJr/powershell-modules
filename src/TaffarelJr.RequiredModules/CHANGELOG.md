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

<!-- Public URIs (alphabetical) -->

[changelog]: https://keepachangelog.com/en/1.1.0/
[semver]: https://semver.org/spec/v2.0.0.html
