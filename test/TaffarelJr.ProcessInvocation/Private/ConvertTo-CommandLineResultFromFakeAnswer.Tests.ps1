#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$convert = {
    param($Answer, $Timeout = $null)
    $request = [PSCustomObject]@{
        Command        = 'zz-tool'
        TimeoutSeconds = $Timeout
    }
    ConvertTo-CommandLineResultFromFakeAnswer -Request $request -Answer $Answer
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{}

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
    $result = & $module $convert @{ Output = $row.Output }
    Assert-Equal -Expected $row.Expected -Actual $result.Output -Message "Output as $($row.Name) is split into lines"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Output = 'a' }

# Assert
Assert-That -Condition ($result.Output -is [string[]]) -Message 'One line is still an array of strings'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ExitCode = 3 }

# Assert
Assert-Equal -Expected 3 -Actual $result.ExitCode -Message 'The exit code is the one given'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $true; Output = 'o' }

# Assert
Assert-Equal -Expected $true -Actual $result.Started -Message 'An answer that says Started is a command that started'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'e'; Output = 'o' }

# Assert
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'Output is stdout on its own'
Assert-Equal -Expected @('e') -Actual $result.ErrorOutput -Message 'and ErrorOutput is stderr on its own'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'e' }

# Assert
Assert-Equal -Expected @() -Actual $result.Output -Message 'A command that wrote only to stderr has no Output'
Assert-That -Condition ($result.ErrorOutput -is [string[]]) -Message 'and one line of stderr is still an array'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'no such tool'; Started = $false }

# Assert
Assert-Equal -Expected $false -Actual $result.Started -Message 'A command that did not start says so'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
Assert-Equal -Expected @('no such tool') -Actual $result.ErrorOutput -Message 'and its ErrorOutput is the reason'
Assert-Equal -Expected @() -Actual $result.Output -Message 'and it printed nothing'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $convert @{ Output = 'no such tool'; Started = $false } } `
    -MessageLike '*A fake answered Output for a command that did not start*Give the reason as ErrorOutput.*' `
    -Message 'Output from a command that did not start is refused, as a real call cannot have it'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ErrorOutput = 'gone'; Output = ''; Started = $false }

# Assert
Assert-Equal -Expected @('gone') -Actual $result.ErrorOutput -Message 'but an empty Output is none'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $false }

# Assert
Assert-Equal -Expected @("'zz-tool' is not a program on PATH, and not the path to one.") -Actual $result.ErrorOutput `
    -Message 'A command that did not start, with no reason given, names the command'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $false; ErrorOutput = "first`nsecond" }

# Assert
Assert-Equal -Expected @('first', 'second') -Actual $result.ErrorOutput `
    -Message 'A reason of several lines is kept in full'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $false; ErrorOutput = "first`n`nsecond" }

# Assert
Assert-Equal -Expected @('first', 'second') -Actual $result.ErrorOutput -Message 'A blank line in a reason is dropped'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Started = $false; ErrorOutput = "`n" }

# Assert
Assert-Equal -Expected @("'zz-tool' is not a program on PATH, and not the path to one.") -Actual $result.ErrorOutput `
    -Message 'A reason of blank lines only is no reason, so the usual one is given'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ Started = $false; ErrorOutput = 'no route to https://user:SENTINEL_SECRET_123@h.example/o/r' }

# Act
$result = & $module $convert $answer

# Assert
Assert-Equal -Expected @('no route to https://***@h.example/o/r') -Actual $result.ErrorOutput `
    -Message 'The credential a URL in a reason carries is hidden'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{
    Started     = $false
    ErrorOutput = "one https://u1:SENTINEL_SECRET_123@h.example/a`ntwo https://u2:SENTINEL_SECRET_456@h.example/b"
}

# Act
$result = & $module $convert $answer

# Assert
Assert-Equal -Expected @('one https://***@h.example/a', 'two https://***@h.example/b') -Actual $result.ErrorOutput `
    -Message 'The credential in each line of a reason is hidden'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ ExitCode = 5; Output = 'partial'; TimedOut = $true } 7

# Assert
Assert-Equal -Expected $true -Actual $result.TimedOut -Message 'A timeout is reported'
Assert-Equal -Expected 124 -Actual $result.ExitCode -Message 'with exit code 124, whatever ExitCode says'
Assert-Equal -Expected @('partial') -Actual $result.Output -Message 'and what was printed before it is kept'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ TimedOut = $false; ExitCode = 2 }

# Assert
Assert-Equal -Expected $false -Actual $result.TimedOut `
    -Message 'An answer that says it did not time out is allowed without a timeout'
Assert-Equal -Expected 2 -Actual $result.ExitCode -Message 'and keeps its exit code'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { & $module $convert @{ TimedOut = $true } } `
    -MessageLike '*A fake answered TimedOut for a call that gave no -TimeoutSeconds*' `
    -Message 'A timeout for a call that allowed none is refused, as a real call cannot have one'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'a string'; Answer = 'text'; Type = 'System.String' }
    @{ Name = 'an array'; Answer = @('a', 'b'); Type = 'System.Object[]' }
    @{ Name = 'a number'; Answer = 5; Type = 'System.Int32' }
    @{
        Name   = 'an object'
        Answer = [PSCustomObject]@{ Output = 'o' }
        Type   = 'System.Management.Automation.PSCustomObject'
    }
    @{ Name = 'nothing'; Answer = $null; Type = 'nothing' }
)
foreach ($row in $rows) {
    # Arrange
    $type = [WildcardPattern]::Escape($row.Type)

    # Act / Assert
    Assert-Throws -ScriptBlock { & $module $convert $row.Answer } `
        -MessageLike "*A fake must answer with a dictionary, not with $type.*" `
        -Message "An answer that is $($row.Name) is refused, with its type named"
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = [Dictionary[string, object]]::new()

# Act
$result = & $module $convert $answer

# Assert
Assert-Equal -Expected $true -Actual $result.Started -Message 'An empty typed dictionary is a command that started'
Assert-Equal -Expected 0 -Actual $result.ExitCode -Message 'and exited 0'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = [Dictionary[string, object]]::new()
$answer['ExitCode'] = 4
$answer['Output'] = 'o'

# Act
$result = & $module $convert $answer

# Assert
Assert-Equal -Expected 4 -Actual $result.ExitCode -Message 'A typed dictionary''s exit code is read'
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'and so is its output'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = [Dictionary[string, object]]::new()
$answer['exitcode'] = 9

# Act
$result = & $module $convert $answer

# Assert
Assert-Equal -Expected 9 -Actual $result.ExitCode `
    -Message 'The keys of a typed dictionary match without regard to case, as a hashtable''s do'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert ([ordered]@{ ExitCode = 6; Output = 'o' })

# Assert
Assert-Equal -Expected 6 -Actual $result.ExitCode -Message 'An ordered dictionary''s exit code is read'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $convert @{ Count = 9; Keys = 'k'; ExitCode = 8 }

# Assert
Assert-Equal -Expected 8 -Actual $result.ExitCode `
    -Message 'An answer with keys named Count and Keys is read by its own keys'

exit (Complete-TestRun)
