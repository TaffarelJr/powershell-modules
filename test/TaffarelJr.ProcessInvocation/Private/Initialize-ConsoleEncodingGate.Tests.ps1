#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$slot = 'TaffarelJr.ProcessInvocation.ConsoleEncodingGate.v1'

#───────────────────────────────────────────────────────────────────────────────
# Act
$record = [AppDomain]::CurrentDomain.GetData($slot)

# Assert
Assert-Equal -Expected 0 -Actual $record.Depth `
    -Message 'Importing the module makes the record, with nobody holding the pin'
Assert-Equal -Expected $null -Actual $record.Original -Message 'and no output encoding to restore'
Assert-Equal -Expected $null -Actual $record.OriginalInput -Message 'and no input encoding to restore'

#───────────────────────────────────────────────────────────────────────────────
# Act
$again = & $module { Initialize-ConsoleEncodingGate }

# Assert
Assert-That -Condition ([object]::ReferenceEquals($again, $record)) `
    -Message 'A record that is there is returned, not replaced'

#───────────────────────────────────────────────────────────────────────────────
# Act
$other = 1 | ForEach-Object -Parallel {
    $copy = Import-Module $using:modulePath -PassThru
    & $copy { $script:ConsoleEncodingGate }
}

# Assert
Assert-That -Condition ([object]::ReferenceEquals($other, $record)) `
    -Message 'The module''s copy in another runspace shares the same record'

exit (Complete-TestRun)
