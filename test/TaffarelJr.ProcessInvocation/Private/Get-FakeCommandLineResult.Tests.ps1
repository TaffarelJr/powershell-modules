#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$ask = {
    param($Command, $Arguments)
    Get-FakeCommandLineResult -Command $Command -Arguments $Arguments
}
$here = [System.IO.Path]::GetTempPath()

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-other' -Answer @{ Output = 'x' } -ScriptBlock { & $module $ask 'zz-tool' @('a') }

# Assert
Assert-Equal -Expected 0 -Actual $run.Output.Count -Message 'A command that is not in the table is left alone'
Assert-Equal -Expected 0 -Actual $run.Calls.Count -Message 'and no call is recorded for the entry of another command'

#───────────────────────────────────────────────────────────────────────────────
$spellings = @(
    @{ Name = 'a full path'; Command = (Join-Path $here 'bin' 'zz-tool.exe') }
    @{ Name = 'a name in other case'; Command = 'ZZ-Tool' }
    @{ Name = 'the bare name'; Command = 'zz-tool' }
    @{ Name = 'the name with .cmd'; Command = 'zz-tool.cmd' }
    @{ Name = 'the name with .exe'; Command = 'zz-tool.exe' }
)
foreach ($spelling in $spellings) {
    # Act / Assert
    $run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = 'faked' } -ScriptBlock {
        & $module $ask $spelling.Command @()
    }
    Assert-Equal -Expected @('faked') -Actual $run.Output[0].Output `
        -Message "$($spelling.Name) reaches the fake of zz-tool"
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$full = Join-Path $here 'bin' 'zz-tool.exe'

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{} -ScriptBlock { & $module $ask $full @('pr', 'list', '') }

# Assert
Assert-Equal -Expected $full -Actual $run.Calls[0].Command -Message 'The call records the command as the caller gave it'
Assert-Equal -Expected @('pr', 'list', '') -Actual $run.Calls[0].Arguments `
    -Message 'and each argument, an empty one too'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{} -ScriptBlock { & $module $ask 'zz-tool' @() }

# Assert
Assert-Equal -Expected $null -Actual $run.Calls[0].StdIn -Message 'A call that gave no stdin records $null for it'
Assert-Equal -Expected $null -Actual $run.Calls[0].WorkingDirectory -Message 'and none for the working directory'
Assert-Equal -Expected $null -Actual $run.Calls[0].Environment -Message 'and none for the environment'
Assert-Equal -Expected $null -Actual $run.Calls[0].TimeoutSeconds -Message 'and none for the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$variables = @{ ZZ_ONE = 'sentinel' }
$askEverything = {
    param($Variables, $Folder)
    $call = @{
        Command          = 'zz-tool'
        Arguments        = @('x')
        Environment      = $Variables
        StdIn            = ''
        TimeoutSeconds   = 30
        WorkingDirectory = $Folder
    }
    Get-FakeCommandLineResult @call
}

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{} -ScriptBlock {
    & $module $askEverything $variables $here
}
$variables['ZZ_ONE'] = 'changed'

# Assert
Assert-Equal -Expected '' -Actual $run.Calls[0].StdIn -Message 'An empty stdin is recorded as empty, not as none'
Assert-Equal -Expected $here -Actual $run.Calls[0].WorkingDirectory -Message 'The working directory is recorded'
Assert-Equal -Expected 30 -Actual $run.Calls[0].TimeoutSeconds -Message 'The timeout is recorded'
Assert-Equal -Expected 'sentinel' -Actual $run.Calls[0].Environment['ZZ_ONE'] `
    -Message 'The environment is a copy: changing the caller''s afterwards leaves the record alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answers = @(@{ Output = 'one' }, @{ Output = 'two' })

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer $answers -ScriptBlock {
    & $module $ask 'zz-tool' @()
    & $module $ask 'zz-tool' @()
    & $module $ask 'zz-tool' @()
}

# Assert
Assert-Equal -Expected @('one', 'two', 'two') -Actual @($run.Output | ForEach-Object { $_.Output[0] }) `
    -Message 'Answers are used in order, and the last one repeats'
Assert-Equal -Expected 3 -Actual $run.Calls.Count -Message 'and every call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -ScriptBlock { & $module $ask 'zz-tool' @() }

# Assert
Assert-Equal -Expected 0 -Actual $run.Output[0].ExitCode -Message 'With no answers a call succeeds'
Assert-Equal -Expected @() -Actual $run.Output[0].Output -Message 'and prints nothing'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ ExitCode = 9; Started = $false } -ScriptBlock {
    & $module $ask 'zz-tool' @('x')
}

# Assert
Assert-Equal -Expected 1 -Actual $run.Calls.Count -Message 'A call is recorded whatever the answer is'
Assert-Equal -Expected $false -Actual $run.Output[0].Started -Message 'and a command that did not start is answered'

exit (Complete-TestRun)
