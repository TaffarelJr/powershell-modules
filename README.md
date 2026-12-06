# Custom PowerShell Modules

A personal collection of independently-versioned PowerShell modules,
published to the PowerShell Gallery for reuse
in scripts and GitHub Actions workflows across my repositories.

| Module                                                            | Description                                                                                                            | Version |
| :---------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------- | :------ |
| [ConsoleOutput](src/TaffarelJr.ConsoleOutput)                     | Indent-aware console output - banners, headers, progress lines, name and value lines and lists, and status lines.      | -       |
| [FileText](src/TaffarelJr.FileText)                               | Reads and writes text files - line ending, encoding, content, writing back as the file was, and replacing tokens.      | -       |
| [ProcessInvocation](src/TaffarelJr.ProcessInvocation)             | Hides what a message could leak - the credential a URL carries, and any secret value you name.                         | -       |
| [Tally](src/TaffarelJr.Tally)                                     | Tagged counters - add to the count of each tag, read the counts as names and values, or clear them.                    | -       |
| [TestKit](src/TaffarelJr.TestKit)                                 | A small test kit for test files written as plain scripts - assertions that are counted, an exit code, and skipping.    | -       |

The [wiki][wiki] has a page for every command of every module.

<!-- Other repositories -->

[wiki]: https://github.com/TaffarelJr/powershell-modules/wiki
