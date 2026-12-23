#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$here = [System.IO.Path]::GetTempPath()

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = "one`ntwo" } } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'list' -Activity 'Listing'
}

# Assert
Assert-Equal -Expected @('one', 'two') -Actual $run.Output `
    -Message 'An answer''s output is returned as the lines of a real call'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ ExitCode = 3; Output = 'HTTP 404: Not Found' } } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Argument 'repo', 'view' -Activity 'Reading the repository'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected "Reading the repository failed: zz-tool repo view (exit 3)`nHTTP 404: Not Found" `
    -Actual $run.Output[0] `
    -Message 'An answer that fails throws the message a real failure does, with the tool''s own words'
Assert-Equal -Expected 3 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at the exit code'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Started = $false; Output = 'gone' } } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Running it'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 'Running it failed: could not run zz-tool (gone)' -Actual $run.Output[0] `
    -Message 'An answer that says the command did not start throws the not-started message'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ TimedOut = $true } } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Waiting' -TimeoutSeconds 7
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 'Waiting failed: zz-tool (timed out after 7 seconds)' -Actual $run.Output[0] `
    -Message 'An answer that timed out throws the timeout message'
Assert-Equal -Expected 124 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 124'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$environment = @{ ZZ_ONE = 'sentinel' }

# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    $call = @{
        Activity         = 'Probing'
        Argument         = 'api', 'a b'
        Command          = 'zz-tool'
        Environment      = $environment
        SeparateStderr   = $true
        StdIn            = 'body'
        TimeoutSeconds   = 30
        WorkingDirectory = $here
    }
    Invoke-CommandLine @call
}
$request = $run.Requests[0]

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'An interceptor is asked once for a call'
Assert-Equal -Expected 'zz-tool' -Actual $request.Command -Message 'and is given the command as the caller wrote it'
Assert-Equal -Expected @('api', 'a b') -Actual $request.Arguments -Message 'and its arguments'
Assert-Equal -Expected 'body' -Actual $request.StdIn -Message 'and its stdin'
Assert-Equal -Expected (Convert-Path -LiteralPath $here) -Actual $request.WorkingDirectory `
    -Message 'and its working directory, in full'
Assert-Equal -Expected 'sentinel' -Actual $request.Environment['ZZ_ONE'] -Message 'and its environment'
Assert-Equal -Expected 30 -Actual $request.TimeoutSeconds -Message 'and its timeout'
Assert-Equal -Expected $true -Actual $request.SeparateStderr -Message 'and whether stderr is kept apart'
Assert-Equal -Expected 'Program' -Actual $request.Kind -Message 'and what kind of command the name says it is'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing'
}
$request = $run.Requests[0]

# Assert
Assert-Equal -Expected @() -Actual $request.Arguments `
    -Message 'A call given nothing but a command asks for no arguments'
Assert-Equal -Expected $null -Actual $request.StdIn -Message 'and no stdin'
Assert-Equal -Expected $null -Actual $request.WorkingDirectory -Message 'and no working directory'
Assert-Equal -Expected $null -Actual $request.Environment -Message 'and no environment'
Assert-Equal -Expected $null -Actual $request.TimeoutSeconds -Message 'and no timeout'
Assert-Equal -Expected $false -Actual $request.SeparateStderr -Message 'and stderr merged'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -Mask 'SENTINEL_SECRET_123'
}

# Assert
Assert-Equal -Expected $null -Actual $run.Requests[0].PSObject.Properties['Mask'] `
    -Message 'A mask is a secret, so the request does not carry it'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { $null } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-no-such-tool' -Activity 'Looking'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'An interceptor that declines is asked'
Assert-That -Condition ($run.Output[0] -like 'Looking failed: could not run zz-no-such-tool (*') `
    -Message 'and the call goes on as a real call, which finds no such command'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { throw 'SENTINEL_FAILURE' } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-That -Condition ($run.Output[0] -like '*SENTINEL_FAILURE*') `
    -Message 'An exception an interceptor throws reaches the caller'
Assert-That -Condition ($run.Output[0] -notlike '*could not run*') `
    -Message 'and is not reported as a command that could not start'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { 'text' } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
} -MessageLike '*must answer with a dictionary*' -Message 'An answer that is not a dictionary is refused'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { @{ TimedOut = $true } } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
} -MessageLike '*gave no -TimeoutSeconds*' `
    -Message 'A timeout for a call that allowed none is refused, as a real call cannot have one'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ Started = $false; Output = 'no route to https://u:SENTINEL_SECRET_123@h.example/o/r' }

# Act
$run = Use-CommandLineInterceptor -Respond { $answer } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Running it'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 'Running it failed: could not run zz-tool (no route to https://***@h.example/o/r)' `
    -Actual $run.Output[0] -Message 'The credential a URL in an answer''s reason carries is hidden'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'o' } } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'one', 'two' -Activity 'Probing' -Verbose 4>&1
}
$verbose = @($run.Output | Where-Object { $_ -is [System.Management.Automation.VerboseRecord] })

# Assert
Assert-Equal -Expected 1 -Actual $verbose.Count -Message 'An answered call writes the verbose line a real one writes'
Assert-That -Condition ($verbose[0].Message -like 'Running: zz-tool one two*') -Message 'and it names the command line'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$missing = Join-Path $here "zz-missing-$([guid]::NewGuid().ToString('N'))"

# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -WorkingDirectory $missing
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-That -Condition ($run.Output[0] -like 'Probing failed: could not run zz-tool (Working directory not found:*') `
    -Message 'A working directory that does not exist is reported'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and no interceptor is asked'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -Environment @{ 'A=B' = 'x' }
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-That -Condition ($run.Output[0] -like '*Environment*') `
    -Message 'An environment name that cannot be a variable''s is refused'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and no interceptor is asked'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$stopParsing = '--%'

# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Argument $stopParsing -Activity 'Probing'
    }
} -MessageLike "*Argument 1 is '--%'*" `
    -Message 'A program given --% through the call operator is refused, as for a real one'

#───────────────────────────────────────────────────────────────────────────────
$calls = @(
    @{ Name = '-TimeoutSeconds'; Extra = @{ TimeoutSeconds = 5 } }
    @{ Name = '-Environment'; Extra = @{ Environment = @{ ZZ_ONE = '1' } } }
)
foreach ($row in $calls) {
    # Act
    $extra = $row.Extra
    $run = Use-CommandLineInterceptor -Respond { @{ Output = 'ok' } } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Argument $stopParsing -Activity 'Probing' @extra
    }

    # Assert
    Assert-Equal -Expected @('ok') -Actual $run.Output `
        -Message "--% is allowed for a program run directly, as with $($row.Name)"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'a&b', '%PATH%', '"' -Activity 'Probing'
}

# Assert
Assert-Equal -Expected @() -Actual $run.Output `
    -Message 'A program that is not a batch file is given cmd.exe''s characters as they are'

#───────────────────────────────────────────────────────────────────────────────
# Act
$count = & $module { $script:CommandLineInterceptors.Count }

# Assert
Assert-Equal -Expected 0 -Actual $count -Message 'Registering an interceptor for a block leaves none behind'

exit (Complete-TestRun)
