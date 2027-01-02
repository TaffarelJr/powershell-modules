#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$pinRecord = [AppDomain]::CurrentDomain.GetData('TaffarelJr.ProcessInvocation.ConsoleEncodingGate.v1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$stop = @{
    ModulePath       = $modulePath
    CommandName      = 'Enter-Utf8Console'
    WorkingDirectory = $PSScriptRoot
}

# Act
$where = Stop-CallAfterCommand @stop

# Assert
Assert-Equal -Expected 0 -Actual $pinRecord.Depth `
    -Message 'A call stopped just as it has pinned the console lets go of it'
Assert-Equal -Expected $where.Before -Actual $where.After -Message 'and PowerShell is back where it was'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$stop.CommandName = 'Set-Location'

# Act
$where = Stop-CallAfterCommand @stop

# Assert
Assert-Equal -Expected $where.Before -Actual $where.After `
    -Message 'A call stopped just as it has moved to its working directory goes back'

exit (Complete-TestRun)
