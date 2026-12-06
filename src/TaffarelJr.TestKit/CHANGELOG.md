# Changelog

The format follows [Keep a Changelog][changelog], and the module follows
[Semantic Versioning][semver].

## [Unreleased]

### Added

- Initial release: test files written as plain scripts. `Assert-That` counts
  and prints one case against a `$true` or `$false` condition, and says where
  in the test file a failure was made. `Assert-Equal` compares two values
  strictly, strings by code point, numbers by exact value whatever their types,
  and arrays, dictionaries and objects deeply, and shows both when they differ.
  `Assert-Throws` checks that a script block throws, or writes an error, and
  optionally that the message matches wildcard patterns and that the exception,
  or one inside it, is of a type, looking through the exceptions PowerShell and
  .NET wrap around the real one. `Complete-TestRun` prints the count of passed
  and failed cases and returns it as the exit code of the file, at most 255; a
  file that asserted nothing fails unless it says `-AllowEmpty`. `Skip-TestRun`
  marks a file that is not running here. The count is kept for the whole
  process, shared by every runspace, and survives importing the module again.

<!-- Public URIs (alphabetical) -->

[changelog]: https://keepachangelog.com/en/1.1.0/
[semver]: https://semver.org/spec/v2.0.0.html
