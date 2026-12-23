#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$tryCall = {
    try {
        Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool'
    }
    catch {
        $_.Exception.Message
    }
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Started = $false; Output = "first reason`nsecond reason" } `
    -ScriptBlock $tryCall

# Assert
Assert-Equal -Expected 'Probing failed: could not run zz-tool (first reason second reason)' -Actual $run.Output[0] `
    -Message 'A command that did not start throws every line of its reason'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Started = $false; Output = "first reason`n`nsecond reason" } `
    -ScriptBlock $tryCall

# Assert
Assert-Equal -Expected 'Probing failed: could not run zz-tool (first reason second reason)' -Actual $run.Output[0] `
    -Message 'and an empty line in the reason is not a failure of its own'

exit (Complete-TestRun)
