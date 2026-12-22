#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ ExitCode = 2; ErrorOutput = 'e'; Output = 'o' }

# Act
$run = Use-CommandLineInterceptor -Respond { $answer } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'pr', 'list'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $true -Actual $result.Started -Message 'An answered command that is not installed starts'
Assert-Equal -Expected 2 -Actual $result.ExitCode -Message 'with the exit code the answer gave'
Assert-Equal -Expected @('o', 'e') -Actual $result.Output -Message 'and its output merged with stderr'
Assert-Equal -Expected @() -Actual $result.ErrorOutput -Message 'and nothing apart'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and no timeout'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0, as for a tolerated failure'
Assert-Equal -Expected @('pr', 'list') -Actual $run.Requests[0].Arguments `
    -Message 'and the interceptor was given the arguments'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ ErrorOutput = 'e'; Output = 'o' } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -SeparateStderr
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'With -SeparateStderr stdout is on its own'
Assert-Equal -Expected @('e') -Actual $result.ErrorOutput -Message 'and stderr is on its own'
Assert-Equal -Expected $true -Actual $run.Requests[0].SeparateStderr -Message 'and the interceptor was told'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Started = $false; Output = 'gone' } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $false -Actual $result.Started `
    -Message 'An answer that says the command did not start is reported, not thrown'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
Assert-Equal -Expected @('gone') -Actual $result.Output -Message 'and the reason as its output'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Started = $false; Output = "first`n`nsecond" } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @('first', 'second') -Actual $run.Output[0].Output `
    -Message 'A reason with a blank line is reported without it, not thrown'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Started = $false } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @("'zz-tool' is not a command on PATH, and not the path to one.") -Actual $run.Output[0].Output `
    -Message 'An answer that gives no reason gets the usual one'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$reason = "one https://u1:SENTINEL_SECRET_123@h.example/a`ntwo https://u2:SENTINEL_SECRET_456@h.example/b"

# Act
$run = Use-CommandLineInterceptor -Respond { @{ Started = $false; Output = $reason } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @('one https://***@h.example/a', 'two https://***@h.example/b') -Actual $run.Output[0].Output `
    -Message 'The credential in each line of a reason is hidden'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'partial'; TimedOut = $true } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -TimeoutSeconds 5
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $true -Actual $result.TimedOut -Message 'An answer that timed out is reported as one'
Assert-Equal -Expected 124 -Actual $result.ExitCode -Message 'with exit code 124'
Assert-Equal -Expected @('partial') -Actual $result.Output -Message 'and what was printed before it'
Assert-Equal -Expected 5 -Actual $run.Requests[0].TimeoutSeconds -Message 'and the interceptor was given the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { @{ TimedOut = $true } } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*gave no -TimeoutSeconds*' -Message 'A timeout for a call that allowed none is refused, not reported'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { $null } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-no-such-tool' -Argument 'x'
}

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'An interceptor that declines is asked'
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'and the call goes on as a real call, which finds no such command'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { throw 'SENTINEL_FAILURE' } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*SENTINEL_FAILURE*' -Message 'An exception an interceptor throws reaches the caller, tolerant or not'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { 'text' } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*must answer with a dictionary*' -Message 'An answer that is not a dictionary is refused, not reported'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$stopParsing = '--%'

# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool' -Argument $stopParsing
    }
} -MessageLike "*Argument 1 is '--%'*" -Message 'A program given --% through the call operator is refused, not reported'

exit (Complete-TestRun)
