# Changelog

The format follows [Keep a Changelog][changelog], and the module follows
[Semantic Versioning][semver].

## [Unreleased]

### Added

- Initial release: running a command and hiding what a message could leak.
  `Invoke-CommandLine` runs an external command with its output captured and
  throws, saying what was being attempted and why it failed, when it does not
  succeed. `Invoke-TolerantCommandLine` runs one and reports whether it worked,
  whether it started, its exit code, and what it printed, instead of throwing
  when it fails. `Hide-UrlCredential` replaces the credential a URL carries in
  any text with `***`, in time that grows with the length of the text,
  and `Hide-MaskedValue` replaces each value you name, the longest first,
  so a secret that is not part of a URL can be hidden too.

<!-- Public URIs (alphabetical) -->

[changelog]: https://keepachangelog.com/en/1.1.0/
[semver]: https://semver.org/spec/v2.0.0.html
