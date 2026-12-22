#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
if (-not $IsWindows) {
    exit (Skip-TestRun -Reason 'Batch files exist only on Windows.')
}

$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
$names = @('zz-tool.BAT', 'zz-tool.cmd', 'zz-tool.cmd ', 'zz-tool.cmd.')
foreach ($name in $names) {
    # Act
    $run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
        Invoke-CommandLine -Command $name -Argument 'plain' -Activity 'Probing'
    }

    # Assert
    Assert-Equal -Expected 'BatchFile' -Actual $run.Requests[0].Kind -Message "The name '$name' is a batch file"
}

#───────────────────────────────────────────────────────────────────────────────
$characters = @('"', '%', '&', '<', '>', '^', '|')
foreach ($character in $characters) {
    # Act / Assert
    Assert-Throws -ScriptBlock {
        Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
            Invoke-CommandLine -Command 'zz-tool.cmd' -Argument "a${character}b" -Activity 'Probing'
        }
    } -MessageLike "Argument 1 for the batch file 'zz-tool.cmd' holds one of*" `
        -Message "An argument holding $character is refused for an answered batch file, as for a real one"
}

#───────────────────────────────────────────────────────────────────────────────
$extras = @(
    @{ Name = '-Environment'; Extra = @{ Environment = @{ ZZ_ONE = '1' } } }
    @{ Name = '-TimeoutSeconds'; Extra = @{ TimeoutSeconds = 5 } }
)
foreach ($row in $extras) {
    # Act / Assert
    $extra = $row.Extra
    Assert-Throws -ScriptBlock {
        Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock {
            Invoke-CommandLine -Command 'zz-tool.cmd' -Argument 'a&b' -Activity 'Probing' @extra
        }
    } -MessageLike '*Argument 1 for the batch file*' `
        -Message "The refusal holds when the batch file is run directly, as with $($row.Name)"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'ok' } } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool.cmd' -Argument 'plain', 'two words' -Activity 'Probing'
}

# Assert
Assert-Equal -Expected @('ok') -Actual $run.Output `
    -Message 'An answered batch file runs with arguments cmd.exe would not act on'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'ok' } } -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool.exe' -Argument 'a&b', '%PATH%' -Activity 'Probing'
}

# Assert
Assert-Equal -Expected 'Program' -Actual $run.Requests[0].Kind -Message 'A name ending in .exe is a program'
Assert-Equal -Expected @('ok') -Actual $run.Output -Message 'and is given cmd.exe''s characters as they are'

exit (Complete-TestRun)
