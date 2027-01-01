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
$run = Use-FakeInSlot -Respond { @{ Output = "one`ntwo" } } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'list' -Activity 'Listing'
}

# Assert
Assert-Equal -Expected @('one', 'two') -Actual $run.Output `
    -Message 'An answer''s output is returned as the lines of a real call'
Assert-Equal -Expected 0 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 0'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ ExitCode = 3; Output = 'HTTP 404: Not Found' } } -ScriptBlock {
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
$run = Use-FakeInSlot -Respond { @{ Started = $false; ErrorOutput = 'gone' } } -ScriptBlock {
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
Assert-Equal -Expected 127 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 127, as a shell does'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{ TimedOut = $true } } -ScriptBlock {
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
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
    $call = @{
        Activity         = 'Probing'
        Argument         = 'api', 'a b'
        Command          = 'zz-tool'
        Environment      = $environment
        StdIn            = 'body'
        TimeoutSeconds   = 30
        WorkingDirectory = $here
    }
    Invoke-CommandLine @call
}
$request = $run.Requests[0]

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'A fake is asked once for a call'
Assert-Equal -Expected 'zz-tool' -Actual $request.Command -Message 'and is given the command as the caller wrote it'
Assert-Equal -Expected @('api', 'a b') -Actual $request.Arguments -Message 'and its arguments'
Assert-Equal -Expected 'body' -Actual $request.StdIn -Message 'and its stdin'
Assert-Equal -Expected (Convert-Path -LiteralPath $here) -Actual $request.WorkingDirectory `
    -Message 'and its working directory, in full'
Assert-Equal -Expected 'sentinel' -Actual $request.Environment['ZZ_ONE'] -Message 'and its environment'
Assert-Equal -Expected 30 -Actual $request.TimeoutSeconds -Message 'and its timeout'
Assert-Equal -Expected $null -Actual $request.PSObject.Properties['Kind'] `
    -Message 'and nothing about what kind of command it is, which no fake looked for'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-SplitLocation -Location $here -ProcessDirectory $PSScriptRoot -ScriptBlock {
    Use-FakeInSlot -Respond { @{} } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -WorkingDirectory '.'
    }
}

# Assert
Assert-Equal -Expected ([System.IO.Path]::TrimEndingDirectorySeparator($here)) `
    -Actual $run.Requests[0].WorkingDirectory `
    -Message 'A relative working directory reaches the fake resolved against PowerShell''s location'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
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

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -Mask 'SENTINEL_SECRET_123'
}

# Assert
Assert-Equal -Expected $null -Actual $run.Requests[0].PSObject.Properties['Mask'] `
    -Message 'A mask is a secret, so the request does not carry it'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$global:LASTEXITCODE = 0

# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { @{} } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -Mask ([securestring]::new())
    }
} -MessageLike '*SecureString*' -Message 'A SecureString as a mask is refused'
Assert-Equal -Expected 127 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 127, since nothing was started'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { $null } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'A fake that answers nothing is asked'
Assert-That -Condition ($run.Output[0] -like '*must answer with a dictionary, not with nothing*') `
    -Message 'and the call is refused, since a fake cannot decline: it runs nothing either way'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { throw 'SENTINEL_FAILURE' } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-That -Condition ($run.Output[0] -like '*SENTINEL_FAILURE*') `
    -Message 'An exception a fake throws reaches the caller'
Assert-That -Condition ($run.Output[0] -notlike '*could not run*') `
    -Message 'and is not reported as a command that could not start'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { 'text' } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
} -MessageLike '*must answer with a dictionary*' -Message 'An answer that is not a dictionary is refused'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { @{ TimedOut = $true } } -ScriptBlock {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Asking'
    }
} -MessageLike '*gave no -TimeoutSeconds*' `
    -Message 'A timeout for a call that allowed none is refused, as a real call cannot have one'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ Started = $false; ErrorOutput = 'no route to https://u:SENTINEL_SECRET_123@h.example/o/r' }

# Act
$run = Use-FakeInSlot -Respond { $answer } -ScriptBlock {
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
$run = Use-FakeInSlot -Respond { @{ Output = 'o' } } -ScriptBlock {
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
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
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
Assert-Equal -Expected 127 -Actual $LASTEXITCODE -Message 'and leaves $LASTEXITCODE at 127'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and the fake is not asked'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
    try {
        Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -WorkingDirectory $PSCommandPath
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected "Probing failed: could not run zz-tool (Working directory is not a folder: $PSCommandPath)" `
    -Actual $run.Output[0] -Message 'A working directory that is a file is reported as one, not as missing'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and the fake is not asked'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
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
Assert-Equal -Expected 127 -Actual $LASTEXITCODE -Message 'and a refused call leaves $LASTEXITCODE at 127 too'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and the fake is not asked'


#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'a&b', '%PATH%', '"' -Activity 'Probing'
}

# Assert
Assert-Equal -Expected @() -Actual $run.Output `
    -Message 'A program that is not a batch file is given cmd.exe''s characters as they are'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Equal -Expected 'TaffarelJr.ProcessInvocation.CommandLineFake.v1' `
    -Actual $module.PrivateData['CommandLineFakeSlot'] `
    -Message 'The manifest names the slot that TaffarelJr.TestKit puts its fake in'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = $module.PrivateData['CommandLineFakeSlot']

# Act
$run = Use-FakeInSlot -Respond { @{} } -ScriptBlock { [AppDomain]::CurrentDomain.GetData($slot) }
$after = [AppDomain]::CurrentDomain.GetData($slot)

# Assert
Assert-That -Condition ($null -ne $run.Output[0]) -Message 'The slot holds the fake while the block runs'
Assert-Equal -Expected $null -Actual $after -Message 'and nothing once the block ends'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-FakeInSlot -Respond { @{} } -ScriptBlock { throw 'SENTINEL_FAILURE' }
} -MessageLike '*SENTINEL_FAILURE*' -Message 'A block that throws ends the call with its error'
Assert-Equal -Expected $null -Actual ([AppDomain]::CurrentDomain.GetData($slot)) `
    -Message 'and still takes the fake out'

#───────────────────────────────────────────────────────────────────────────────
# Act
$result = Invoke-TolerantCommandLine -Command 'zz-no-such-tool' -Argument 'x'

# Assert
Assert-Equal -Expected $false -Actual $result.Started `
    -Message 'With no fake in place a call runs as usual, and finds no such command'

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
            Invoke-CommandLine -Command 'zz-tool' -Activity 'Probing' -WorkingDirectory $row.Path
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
