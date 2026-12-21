#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$here = [System.IO.Path]::GetTempPath()

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ ExitCode = 2; ErrorOutput = 'e'; Output = 'o' }

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer $answer -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'pr', 'list'
}

# Assert
Assert-Equal -Expected $true -Actual $run.Output[0].Started -Message 'A faked command that is not installed starts'
Assert-Equal -Expected 2 -Actual $run.Output[0].ExitCode -Message 'with the exit code arranged'
Assert-Equal -Expected @('o', 'e') -Actual $run.Output[0].Output -Message 'and its output merged with stderr'
Assert-Equal -Expected @('pr', 'list') -Actual $run.Calls[0].Arguments -Message 'and the call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ ExitCode = 4; ErrorOutput = 'e'; Output = 'o' }
$environment = @{ ZZ_ONE = 'sentinel' }

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer $answer -ScriptBlock {
    $call = @{
        Argument       = 'api', 'a b'
        Command        = 'zz-tool'
        Environment    = $environment
        SeparateStderr = $true
        StdIn          = 'body'
        TimeoutSeconds = 30
    }
    Invoke-TolerantCommandLine @call
}

# Assert
Assert-Equal -Expected 4 -Actual $run.Output[0].ExitCode -Message 'A call that would start a process is answered too'
Assert-Equal -Expected @('e') -Actual $run.Output[0].ErrorOutput -Message 'with stderr apart on request'
Assert-Equal -Expected @('api', 'a b') -Actual $run.Calls[0].Arguments -Message 'and its arguments recorded as given'
Assert-Equal -Expected 'body' -Actual $run.Calls[0].StdIn -Message 'and its stdin'
Assert-Equal -Expected 30 -Actual $run.Calls[0].TimeoutSeconds -Message 'and its timeout'
Assert-Equal -Expected 'sentinel' -Actual $run.Calls[0].Environment['ZZ_ONE'] -Message 'and its environment'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Started = $false } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'A faked command that does not start is reported, not thrown'
Assert-Equal -Expected 127 -Actual $run.Output[0].ExitCode -Message 'with exit code 127'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ TimedOut = $true } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -TimeoutSeconds 5
}

# Assert
Assert-Equal -Expected $true -Actual $run.Output[0].TimedOut -Message 'A faked timeout is reported as one'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-other-tool' -Argument 'x'
}

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'A command that is not faked is looked for as it would be'
Assert-Equal -Expected 0 -Actual $run.Calls.Count -Message 'and the fake of another command sees no call'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -WorkingDirectory $here
}

# Assert
Assert-Equal -Expected (Convert-Path -LiteralPath $here) -Actual $run.Calls[0].WorkingDirectory `
    -Message 'The working directory is recorded in full'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$missing = Join-Path $here "zz-missing-$([guid]::NewGuid().ToString('N'))"

# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -WorkingDirectory $missing
}

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'A working directory that does not exist is still reported'
Assert-Equal -Expected 0 -Actual $run.Calls.Count -Message 'and the command is not called'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeEntry -Name 'zz-tool' -Answer @{} -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool' -Environment @{ 'A=B' = 'x' }
    }
} -MessageLike '*Environment*' `
    -Message 'An environment name that cannot be a variable''s is refused for a faked command too'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeEntry -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'one', 'two' -Verbose 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [System.Management.Automation.VerboseRecord] })

# Assert
Assert-Equal -Expected 1 -Actual $verbose.Count -Message 'A faked call writes the verbose line a real one writes'
Assert-That -Condition ($verbose[0].Message -like 'Running: zz-tool one two*') -Message 'and it names the command line'

exit (Complete-TestRun)
