#Requires -Version 7.6

using namespace System.Security

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -TimeoutSeconds 0 } `
    -MessageLike '*TimeoutSeconds*' -Message '-TimeoutSeconds below 1 is refused'
Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -TimeoutSeconds 86401 } `
    -MessageLike '*TimeoutSeconds*' -Message 'and so is one above 86400'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$secure = [SecureString]::new()
$secure.AppendChar('x')

# Act / Assert
Assert-Throws -ScriptBlock { Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -Mask $secure } `
    -MessageLike '*SecureString*' -Message 'A SecureString in -Mask is refused'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -Arguments 'list', 'all'
}

# Assert
Assert-Equal -Expected @('list', 'all') -Actual $run.Calls[0].Arguments -Message '-Arguments is an alias of -Argument'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-CommandLine 'zz-tool' @('list', 'all') -Activity 'Probing'
}

# Assert
Assert-Equal -Expected 'zz-tool' -Actual $run.Calls[0].Command -Message 'The command is the first positional parameter'
Assert-Equal -Expected @('list', 'all') -Actual $run.Calls[0].Arguments -Message 'and the arguments are the second'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -Argument $null
}

# Assert
Assert-Equal -Expected @() -Actual $run.Calls[0].Arguments -Message '$null for -Argument means no arguments'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-CommandLine -Activity 'Probing' -Command 'zz-tool' -Argument @('a', '', 'b')
}

# Assert
Assert-Equal -Expected @('a', '', 'b') -Actual $run.Calls[0].Arguments -Message 'An empty string is a legal argument'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { Invoke-TolerantCommandLine -Command 'zz-tool' -TimeoutSeconds 0 } `
    -MessageLike '*TimeoutSeconds*' -Message 'Invoke-TolerantCommandLine refuses -TimeoutSeconds below 1'
Assert-Throws -ScriptBlock { Invoke-TolerantCommandLine -Command 'zz-tool' -TimeoutSeconds 86401 } `
    -MessageLike '*TimeoutSeconds*' -Message 'and one above 86400'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-TolerantCommandLine 'zz-tool' @('list', 'all')
}

# Assert
Assert-Equal -Expected @('list', 'all') -Actual $run.Calls[0].Arguments `
    -Message 'Invoke-TolerantCommandLine takes the arguments as its second positional parameter'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-InterceptedProgram -Name 'zz-tool' -Answer @{ Output = 'ok' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Arguments 'list'
}

# Assert
Assert-Equal -Expected @('list') -Actual $run.Calls[0].Arguments -Message 'and -Arguments is an alias of -Argument'

exit (Complete-TestRun)
