#Requires -Version 7.6

using namespace System.Collections

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
if (-not (Get-Module -ListAvailable -Name TaffarelJr.ProcessInvocation)) {
    exit (Skip-TestRun -Reason 'TaffarelJr.ProcessInvocation is not installed.')
}

Import-Module -Name TaffarelJr.ProcessInvocation
$data = (Get-Module -Name TaffarelJr.ProcessInvocation).PrivateData
$declared = $data -is [IDictionary] ? $data['CommandLineFakeSlot'] : $null
if (-not [string]::Equals($declared, (Get-FakeSlotName), [StringComparison]::Ordinal)) {
    exit (Skip-TestRun -Reason 'The installed TaffarelJr.ProcessInvocation cannot be faked; 0.2.0 or later can.')
}

$piManifest = Join-Path (Get-Module -Name TaffarelJr.ProcessInvocation).ModuleBase 'TaffarelJr.ProcessInvocation.psd1'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; ExitCode = 2; Output = 'o' }) -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-tool' -Argument 'pr', 'list', '--state=open'
}

# Assert
Assert-Equal -Expected 2 -Actual $run.Output[0].ExitCode `
    -Message 'The real ProcessInvocation answers a faked call with the answer given'
Assert-Equal -Expected @('o') -Actual $run.Output[0].Output -Message 'and its output'
Assert-Equal -Expected @('pr', 'list', '--state=open') -Actual $run.Calls[0].Arguments `
    -Message 'and the call it recorded has the arguments sent'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'o' }) -ScriptBlock {
    $call = @{
        Argument       = 'api'
        Command        = 'zz-tool'
        Environment    = @{ ZZ_ONE = 'sentinel' }
        StdIn          = 'body'
        TimeoutSeconds = 30
    }
    Invoke-TolerantCommandLine @call
}

# Assert
Assert-Equal -Expected @('o') -Actual $run.Output[0].Output `
    -Message 'A call that would start a process is answered as well'
Assert-Equal -Expected 30 -Actual $run.Calls[0].TimeoutSeconds -Message 'and records its timeout'
Assert-Equal -Expected 'sentinel' -Actual $run.Calls[0].Environment['ZZ_ONE'] -Message 'and its environment'
Assert-Equal -Expected 'body' -Actual $run.Calls[0].StdIn -Message 'and its stdin'

#───────────────────────────────────────────────────────────────────────────────
# Act
$fakes = @(@{ Command = 'zz-tool'; ExitCode = 3; Output = 'HTTP 404: Not Found' })
$run = Use-FakeCommandLine -Fake $fakes -CaptureError -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'repo', 'view' -Activity 'Reading the repository'
}

# Assert
Assert-Equal -Expected "Reading the repository failed: zz-tool repo view (exit 3)`nHTTP 404: Not Found" `
    -Actual $run.Error.Exception.Message -Message 'A faked failure reads as a real one does'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -CaptureError -ScriptBlock {
    Invoke-CommandLine -Command 'zz-other' -Argument 'x' -Activity 'Reading the thing'
}

# Assert
Assert-That -Condition ("$($run.Error.Exception.Message)" -like "*zz-other*has no fake for 'zz-other'*") `
    -Message 'A command that no fake names makes Invoke-CommandLine throw, naming the command'
Assert-Equal -Expected @('x') -Actual $run.Calls[0].Arguments -Message 'and the call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool' }) -ScriptBlock {
    Invoke-TolerantCommandLine -Command 'zz-other'
}

# Assert
Assert-Equal -Expected $false -Actual $run.Output[0].Started `
    -Message 'A command that no fake names is reported by Invoke-TolerantCommandLine as not started'
Assert-Equal -Expected 'zz-other' -Actual $run.Calls[0].Command -Message 'and the call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Act
$after = Invoke-TolerantCommandLine -Command 'zz-tool'

# Assert
Assert-Equal -Expected $false -Actual $after.Started `
    -Message 'Once the block has ended the program is looked for as usual, and is not there'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$workers = 8
$each = 25
$fakes = @(0..($workers * $each - 1) | ForEach-Object { @{ Command = 'zz-tool'; ExitCode = $_ } })

# Act
$run = Use-FakeCommandLine -Fake $fakes -ScriptBlock {
    1..$workers | ForEach-Object -ThrottleLimit $workers -Parallel {
        Import-Module $using:piManifest
        $worker = $_
        foreach ($call in 1..$using:each) {
            $id = "$worker-$call"
            $result = Invoke-TolerantCommandLine -Command 'zz-tool' -Argument $id
            [PSCustomObject]@{ Id = $id; ExitCode = $result.ExitCode; Started = $result.Started }
        }
    }
}

$position = @{}
for ($index = 0; $index -lt $run.Calls.Count; $index++) {
    $position[$run.Calls[$index].Arguments[0]] = $index
}

$mispaired = @($run.Output | Where-Object { $position[$_.Id] -ne $_.ExitCode })
$notStarted = @($run.Output | Where-Object { -not $_.Started })

# Assert
Assert-Equal -Expected ($workers * $each) -Actual $run.Output.Count `
    -Message 'Calls from ForEach-Object -Parallel workers are answered by the fake of the block that started them'
Assert-Equal -Expected ($workers * $each) -Actual $run.Calls.Count -Message 'and recorded'
Assert-Equal -Expected 0 -Actual $notStarted.Count -Message 'None of them runs the real program'
Assert-Equal -Expected 0 -Actual $mispaired.Count -Message 'Each gets the answer for its place in the record of calls'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'first' }) -ScriptBlock {
    $other = [powershell]::Create()
    try {
        $null = $other.AddScript({
                param($kit, $processInvocation)
                Import-Module $processInvocation
                Import-Module $kit
                try {
                    $null = Use-FakeCommandLine -Fake @(@{ Command = 'zz-tool'; Output = 'second' }) -ScriptBlock { }
                    'not refused'
                }
                catch {
                    $_.Exception.Message
                }
            }).AddArgument($modulePath).AddArgument($piManifest)
        $refused = [string]@($other.Invoke())[0]
    }
    finally {
        $other.Dispose()
    }

    $refused
    Invoke-TolerantCommandLine -Command 'zz-tool'
}

# Assert
Assert-That -Condition ($run.Output[0] -like '*already in effect*cannot be nested*') `
    -Message 'A block started in another runspace while one is in effect is refused'
Assert-Equal -Expected @('first') -Actual $run.Output[1].Output `
    -Message 'and the fake of the first block goes on answering'

exit (Complete-TestRun)
