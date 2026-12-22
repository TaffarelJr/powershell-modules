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
# Act / Assert
Assert-Throws -ScriptBlock {
    Invoke-CommandLine -Activity 'Probing' -Command 'pwsh' -Argument $sleep -TimeoutSeconds 2
} -MessageLike 'Probing failed: pwsh * (timed out after 2 seconds)*' `
    -Message 'A command that outlives -TimeoutSeconds throws that it timed out'
Assert-Equal -Expected 124 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 124'

exit (Complete-TestRun)
