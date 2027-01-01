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
$run = Use-FakeInSlot -Respond { $answer } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'pr', 'list'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected 'TaffarelJr.ProcessInvocation.CommandLineResult' -Actual $result.PSObject.TypeNames[0] `
    -Message 'An answer is returned as the object a real call returns'
Assert-Equal -Expected $false -Actual $result.Ok -Message 'and a failure is not Ok'
Assert-Equal -Expected $true -Actual $result.Started -Message 'An answered command that is not installed starts'
Assert-Equal -Expected 2 -Actual $result.ExitCode -Message 'with the exit code the answer gave'
Assert-Equal -Expected @('o') -Actual $result.Output -Message 'and its stdout in Output'
Assert-Equal -Expected @('e') -Actual $result.ErrorOutput -Message 'and its stderr in ErrorOutput'
Assert-Equal -Expected $false -Actual $result.TimedOut -Message 'and no timeout'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0, as for a tolerated failure'
Assert-Equal -Expected @('pr', 'list') -Actual $run.Requests[0].Arguments `
    -Message 'and the fake was given the arguments'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Started = $false; ErrorOutput = 'gone' } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $false -Actual $result.Started `
    -Message 'An answer that says the command did not start is reported, not thrown'
Assert-Equal -Expected 127 -Actual $result.ExitCode -Message 'with exit code 127'
Assert-Equal -Expected @('gone') -Actual $result.ErrorOutput -Message 'and the reason in ErrorOutput'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Started = $false; ErrorOutput = "first`n`nsecond" } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @('first', 'second') -Actual $run.Output[0].ErrorOutput `
    -Message 'A reason with a blank line is reported without it, not thrown'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Started = $false } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @("'zz-tool' is not a program on PATH, and not the path to one.") `
    -Actual $run.Output[0].ErrorOutput `
    -Message 'An answer that gives no reason gets the usual one'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$reason = "one https://u1:SENTINEL_SECRET_123@h.example/a`ntwo https://u2:SENTINEL_SECRET_456@h.example/b"

# Act
$run = Use-FakeInSlot -Respond { @{ Started = $false; ErrorOutput = $reason } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-Equal -Expected @('one https://***@h.example/a', 'two https://***@h.example/b') `
    -Actual $run.Output[0].ErrorOutput `
    -Message 'The credential in each line of a reason is hidden'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ Output = 'partial'; TimedOut = $true } } -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -TimeoutSeconds 5
}
$result = $run.Output[0]

# Assert
Assert-Equal -Expected $true -Actual $result.TimedOut -Message 'An answer that timed out is reported as one'
Assert-Equal -Expected 124 -Actual $result.ExitCode -Message 'with exit code 124'
Assert-Equal -Expected @('partial') -Actual $result.Output -Message 'and what was printed before it'
Assert-Equal -Expected 5 -Actual $run.Requests[0].TimeoutSeconds -Message 'and the fake was given the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { @{ TimedOut = $true } } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*gave no -TimeoutSeconds*' -Message 'A timeout for a call that allowed none is refused, not reported'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { $null } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*must answer with a dictionary, not with nothing*' `
    -Message 'An answer of nothing is refused, not reported, since a fake cannot decline'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { throw 'SENTINEL_FAILURE' } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*SENTINEL_FAILURE*' -Message 'An exception a fake throws reaches the caller, tolerant or not'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { 'text' } -ScriptBlock {
        Invoke-TolerantCommandLine -Command 'zz-tool'
    }
} -MessageLike '*must answer with a dictionary*' -Message 'An answer that is not a dictionary is refused, not reported'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Case = 'empty'; Path = '' }
    @{ Case = 'made of spaces'; Path = '  ' }
    @{ Case = '$null'; Path = $null }
)
foreach ($row in $rows) {
    # Act
    $run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
        try {
            Invoke-TolerantCommandLine -Command 'zz-tool' -WorkingDirectory $row.Path
        }
        catch {
            $_.Exception.Message
        }
    }

    # Assert
    Assert-That -Condition ("$($run.Output)" -like '*-WorkingDirectory is blank: give a folder, or leave it out.*') `
        -Message "A working directory that is $($row.Case) is refused"
    Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and nothing runs'
}

exit (Complete-TestRun)
