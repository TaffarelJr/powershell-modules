#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$notStarted = {
    param($Reason)
    New-NotStartedCommandLineResult -Reason $Reason
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $notStarted @('first', 'second')

# Assert
Assert-Equal -Expected $false -Actual $result.Started -Message 'The command did not start'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with the shell''s own "command not found" exit code'
Assert-Equal -Expected @('first', 'second') -Actual $result.ErrorOutput -Message 'and the reason lines in ErrorOutput'
Assert-Equal -Expected @() -Actual $result.Output -Message 'and no output, as it never ran'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and did not time out'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'an empty line in the middle'; Reason = @('first', '', 'second'); Expected = @('first', 'second') }
    @{ Name = 'an empty line first'; Reason = @('', 'first'); Expected = @('first') }
    @{ Name = 'a line of spaces'; Reason = @('first', '   ', 'second'); Expected = @('first', 'second') }
    @{ Name = 'an empty line last'; Reason = @('first', ''); Expected = @('first') }
)
foreach ($row in $rows) {
    # Act / Assert
    $result = & $module $notStarted $row.Reason
    Assert-Equal -Expected $row.Expected -Actual $result.ErrorOutput `
        -Message "A reason with $($row.Name) keeps only the text"
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'an empty collection'; Reason = @() }
    @{ Name = 'one empty line'; Reason = @('') }
    @{ Name = 'only blank lines'; Reason = @('', '  ', '') }
)
foreach ($row in $rows) {
    # Act / Assert
    $result = & $module $notStarted $row.Reason
    Assert-Equal -Expected @('no reason was given') -Actual $result.ErrorOutput `
        -Message "A reason that is $($row.Name) becomes a generic one"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $notStarted @('only')

# Assert
Assert-That -Condition ($result.ErrorOutput -is [string[]]) -Message 'One line is still an array of strings'

exit (Complete-TestRun)
