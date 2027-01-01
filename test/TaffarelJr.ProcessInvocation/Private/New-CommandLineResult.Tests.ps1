#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$newResult = {
    param($Parameter)
    New-CommandLineResult @Parameter
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $newResult @{
    Started     = $true
    ExitCode    = 3
    Output      = 'o'
    ErrorOutput = 'e1', ''
    TimedOut    = $false
}

# Assert
Assert-Equal -Expected 'TaffarelJr.ProcessInvocation.CommandLineResult' -Actual $result.PSObject.TypeNames[0] `
    -Message 'A result has a type name of its own'
Assert-Equal -Expected 'Ok', 'Started', 'ExitCode', 'Output', 'ErrorOutput', 'TimedOut' `
    -Actual @($result.PSObject.Properties.Name) -Message 'and these properties, in this order'
Assert-Equal -Expected $true -Actual $result.Started -Message 'Started is as given'
Assert-Equal -Expected 3 -Actual $result.ExitCode -Message 'and so is the exit code'
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'One line of output is an array all the same'
Assert-Equal -Expected @('e1', '') -Actual $result.ErrorOutput -Message 'An empty line is kept'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'TimedOut is as given'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $newResult @{ Started = $true; ExitCode = 0 }

# Assert
Assert-Equal -Expected @() -Actual $result.Output -Message 'With no output given, Output is an empty array'
Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and so is ErrorOutput'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and it did not time out'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Case = 'started and exited 0'; Started = $true; ExitCode = 0; TimedOut = $false; Ok = $true }
    @{ Case = 'exited with another code'; Started = $true; ExitCode = 1; TimedOut = $false; Ok = $false }
    @{ Case = 'timed out, whatever its code'; Started = $true; ExitCode = 0; TimedOut = $true; Ok = $false }
    @{ Case = 'did not start, whatever its code'; Started = $false; ExitCode = 0; TimedOut = $false; Ok = $false }
)
foreach ($row in $rows) {
    # Act
    $result = & $module $newResult @{
        Started  = $row.Started
        ExitCode = $row.ExitCode
        TimedOut = $row.TimedOut
    }

    # Assert
    Assert-Equal -Expected $row.Ok -Actual $result.Ok -Message "Ok is $($row.Ok) for a command that $($row.Case)"
}

exit (Complete-TestRun)
