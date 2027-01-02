#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$invoke = {
    param($Parameters)
    Invoke-RealCommandLine -Request (New-CommandLineRequest @Parameters)
}
$here = (Get-Location).Path
$folder = (Get-Item -LiteralPath $PSScriptRoot).FullName

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$call = @{
    Command          = 'pwsh'
    Arguments        = '-NoProfile', '-NonInteractive', '-Command', '(Get-Location).Path'
    WorkingDirectory = $folder
}

# Act
$result = & $module $invoke $call

# Assert
Assert-Equal -Expected @($folder) -Actual $result.Output -Message 'The program runs in the request''s folder'
Assert-Equal -Expected $here -Actual (Get-Location).Path -Message 'and PowerShell is back where it was'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = & $module $invoke @{ Command = 'zz-no-such-tool'; WorkingDirectory = $folder }

# Assert
Assert-Equal -Expected $false -Actual $result.Started -Message 'A program that is not found did not start'
Assert-Equal -Expected @('''zz-no-such-tool'' is not a program on PATH, and not the path to one.') `
    -Actual $result.ErrorOutput -Message 'and the reason says so'
Assert-Equal -Expected $here -Actual (Get-Location).Path -Message 'and PowerShell is back where it was then too'

exit (Complete-TestRun)
