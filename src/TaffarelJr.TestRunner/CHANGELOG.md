# Changelog

The format follows [Keep a Changelog][changelog], and the module follows
[Semantic Versioning][semver].

## [Unreleased]

### Added

- Initial release: `Invoke-TestRun` runs test files written for
  TaffarelJr.TestKit, each in a process of its own and several at once, with a
  time limit that stops a file and the processes it started. It shows each
  file's result as it ends, and everything a file that did not pass printed
  except its passing cases, then the totals, and returns the run with an exit
  code. A file is Passed, Skipped, Failed, Errored, TimedOut or NotStarted, and
  one that ends without TestKit's counts has not passed.
- `TestSettings.psd1` in a folder: collections of files that run one after
  another, exclusive files that run alone after the rest, a time limit for the
  folder and for a single file, and the largest files first. A settings file
  that is wrong is refused, with every problem named, before any file starts.

<!-- Public URIs (alphabetical) -->

[changelog]: https://keepachangelog.com/en/1.1.0/
[semver]: https://semver.org/spec/v2.0.0.html
