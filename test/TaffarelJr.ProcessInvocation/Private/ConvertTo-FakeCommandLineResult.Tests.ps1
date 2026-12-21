#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$convert = {
    param($Answer, $Separate)
    ConvertTo-FakeCommandLineResult -Command 'zz-tool' -Answer $Answer -SeparateStderr:$Separate
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{} $false

# Assert
Assert-Equal -Expected $true -Actual $result.Started -Message 'An empty answer is a command that started'
Assert-Equal -Expected 0 -Actual $result.ExitCode -Message 'and exited 0'
Assert-Equal -Expected @() -Actual $result.Output -Message 'and printed nothing'
Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and wrote nothing to stderr'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and did not time out'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'a blank line in the middle'; Output = "a`n`nb"; Expected = @('a', '', 'b') }
    @{ Name = 'a lone CR'; Output = "a`rb"; Expected = @('a', 'b') }
    @{ Name = 'an array, each element a line'; Output = @('a', '', 'b'); Expected = @('a', '', 'b') }
    @{ Name = 'CRLF'; Output = "a`r`nb"; Expected = @('a', 'b') }
    @{ Name = 'no text'; Output = $null; Expected = @() }
    @{ Name = 'one line'; Output = 'a'; Expected = @('a') }
    @{ Name = 'the empty string'; Output = ''; Expected = @() }
    @{ Name = 'text ending in a line break'; Output = "a`nb`n"; Expected = @('a', 'b') }
)
foreach ($row in $rows) {
    # Act / Assert
    $result = & $module $convert @{ Output = $row.Output } $false
    Assert-Equal -Expected $row.Expected -Actual $result.Output -Message "Output as $($row.Name) is split into lines"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Output = 'a' } $false

# Assert
Assert-That -Condition ($result.Output -is [string[]]) -Message 'One line is still an array of strings'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ExitCode = 3 } $false

# Assert
Assert-Equal -Expected 3 -Actual $result.ExitCode -Message 'The exit code is the one given'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'e'; Output = 'o' } $false

# Assert
Assert-Equal -Expected @('o', 'e') -Actual $result.Output -Message 'Stderr follows stdout in the merged output'
Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and nothing is left apart'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'e'; Output = 'o' } $true

# Assert
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'With -SeparateStderr stdout is on its own'
Assert-Equal -Expected @('e') -Actual $result.ErrorOutput -Message 'and stderr is on its own'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Output = 'no such tool'; Started = $false } $false

# Assert
Assert-Equal -Expected $false -Actual $result.Started -Message 'A command that did not start says so'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
Assert-Equal -Expected @('no such tool') -Actual $result.Output -Message 'and the answer is the reason'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $false } $false

# Assert
Assert-Equal -Expected @("'zz-tool' is not a command on PATH, and not the path to one.") -Actual $result.Output `
    -Message 'A command that did not start, with no reason given, names the command'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ExitCode = 5; Output = 'partial'; TimedOut = $true } $false

# Assert
Assert-Equal -Expected $true -Actual $result.TimedOut -Message 'A timeout is reported'
Assert-Equal -Expected 124 -Actual $result.ExitCode -Message 'with exit code 124, whatever ExitCode says'
Assert-Equal -Expected @('partial') -Actual $result.Output -Message 'and what was printed before it is kept'

exit (Complete-TestRun)
