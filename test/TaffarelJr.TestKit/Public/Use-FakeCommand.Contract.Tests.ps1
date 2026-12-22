#Requires -Version 7.6

using namespace System.Collections.Concurrent
using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
if (-not (Get-Module -ListAvailable -Name TaffarelJr.ProcessInvocation)) {
    exit (Skip-TestRun -Reason 'TaffarelJr.ProcessInvocation is not installed.')
}

Import-Module -Name TaffarelJr.ProcessInvocation
$slot = 'TaffarelJr.ProcessInvocation.CommandLineInterceptors.v1'
if ([AppDomain]::CurrentDomain.GetData($slot) -isnot [LinkedList[object]]) {
    exit (Skip-TestRun -Reason 'The installed TaffarelJr.ProcessInvocation cannot fake a command; 0.2.0 or later can.')
}

$piManifest = Join-Path (Get-Module -Name TaffarelJr.ProcessInvocation).ModuleBase 'TaffarelJr.ProcessInvocation.psd1'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ ExitCode = 2; Output = 'o' } -ScriptBlock {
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
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'o' } -ScriptBlock {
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
$answer = @{ ExitCode = 3; Output = 'HTTP 404: Not Found' }
$run = Use-FakeCommand -Name 'zz-tool' -Answer $answer -CaptureError -ScriptBlock {
    Invoke-CommandLine -Command 'zz-tool' -Argument 'repo', 'view' -Activity 'Reading the repository'
}

# Assert
Assert-Equal -Expected "Reading the repository failed: zz-tool repo view (exit 3)`nHTTP 404: Not Found" `
    -Actual $run.Error.Exception.Message -Message 'A faked failure reads as a real one does'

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
$answers = @(0..($workers * $each - 1) | ForEach-Object { @{ ExitCode = $_ } })
$stop = [ConcurrentDictionary[string, bool]]::new()
$churn = [powershell]::Create()
$null = $churn.AddScript({
        param($kit, $stopFlag)
        Import-Module $kit
        $loops = 0
        while (-not $stopFlag.ContainsKey('stop')) {
            $null = Use-FakeCommand -Name 'zz-other' -Answer @{ Output = 'x' } -ScriptBlock { }
            $loops++
        }

        $loops
    }).AddArgument($modulePath).AddArgument($stop)

# Act
$handle = $churn.BeginInvoke()
try {
    $run = Use-FakeCommand -Name 'zz-tool' -Answer $answers -ScriptBlock {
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
}
finally {
    $stop['stop'] = $true
    $churned = $churn.EndInvoke($handle)
    $churn.Dispose()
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
Assert-That -Condition ($churned.Count -eq 1 -and $churned[0] -gt 0) `
    -Message 'Another runspace added and removed fakes of other programs meanwhile, without an error'

exit (Complete-TestRun)
