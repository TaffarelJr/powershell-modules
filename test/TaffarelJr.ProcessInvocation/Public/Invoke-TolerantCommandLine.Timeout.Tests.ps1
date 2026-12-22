#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$sleep = '-NoProfile', '-NonInteractive', '-Command', 'Start-Sleep -Seconds 120'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = Invoke-TolerantCommandLine -Command 'pwsh' -Argument $sleep -TimeoutSeconds 2

# Assert
Assert-Equal -Expected $true -Actual $result.TimedOut `
    -Message 'A command that outlives -TimeoutSeconds is reported as timed out'
Assert-Equal -Expected $true -Actual $result.Started -Message 'it did start'
Assert-Equal -Expected $false -Actual $result.Ok -Message 'is not Ok'
Assert-Equal -Expected 124 -Actual $result.ExitCode -Message 'and has exit code 124, the code GNU timeout uses'

exit (Complete-TestRun)
