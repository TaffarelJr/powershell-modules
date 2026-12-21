using namespace System.Collections
using namespace System.Collections.Concurrent
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Management.Automation

function Use-FakeCommand {
    <#
    .SYNOPSIS
        Fakes a command-line program while a script block runs, and returns the
        calls the block made to it.
    .DESCRIPTION
        Code under test that runs a program through TaffarelJr.ProcessInvocation
        (Invoke-CommandLine, Invoke-TolerantCommandLine, or a helper built on
        them) reaches the fake instead of the program: by either route, with or
        without a timeout or an environment, and whether or not the program is
        installed. Nothing runs. Each call is answered from -Answer and
        recorded.

        The program is named by its file name without the extension and without
        regard to case, so gh, GH.exe and a full path to it are one program. A
        program run any other way, with & or Start-Process, is not caught.

        An answer is a dictionary with any of Output and ErrorOutput (text, or
        an array of lines), ExitCode (an integer, 0 by default), Started (false
        for a program that could not be started) and TimedOut (true for a
        timeout). Give one answer for each call, in order; the last one repeats.
        With none, a call succeeds and prints nothing. The answer is copied, so
        changing it afterwards changes nothing.

        The result's Calls holds one record for each call, in the order they
        arrived: Command (as the code gave it), Arguments, StdIn,
        WorkingDirectory (in full), Environment (a copy) and TimeoutSeconds,
        each $null when the call did not give it. Use fake values for a secret:
        Environment holds what the call gave.

        The block runs with $ErrorActionPreference set to Stop, in the caller's
        scope and globally, and both are put back afterwards, so a failing call
        ends it. A variable the block assigns is its own: return what the test
        needs. What it throws ends this command with that error unless
        -CaptureError is given. The fake is removed in a finally, and a fake of
        the same program that was already in place is put back.

        This needs TaffarelJr.ProcessInvocation 0.2.0 or later to be loaded
        before the call, and stops with an error when none is, so a version that
        cannot fake never lets the real program run.

        A fake pins what the code sends, not whether the program accepts it: a
        test that runs the real program is what proves that.
    .PARAMETER Name
        The program to fake, such as gh or git.
    .PARAMETER Answer
        One answer for each call, in order. A single dictionary is the answer to
        every call.
    .PARAMETER ScriptBlock
        The code that runs the program. It sees the caller's variables and
        functions.
    .PARAMETER CaptureError
        Returns what the block threw as the result's Error instead of throwing
        it, with the calls made before the throw. Without it, Error is always
        $null.
    .INPUTS
        None.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. One object with Calls, the
        record of each call (an array, empty when there were none); Output, the
        objects the block wrote to the pipeline (an array); and Error, the
        ErrorRecord the block threw when -CaptureError is given, otherwise
        $null.
    .EXAMPLE
        $answer = @{ Output = '[{"number":7}]'; ExitCode = 0 }
        $run = Use-FakeCommand -Name gh -Answer $answer -ScriptBlock {
            Get-PullRequest -State open
        }
        Assert-Equal -Expected @('pr', 'list', '--state=open') `
            -Actual $run.Calls[0].Arguments `
            -Message 'It asks gh for the open pull requests'

        Runs Get-PullRequest with gh faked, and checks the command line it
        sent.
    .EXAMPLE
        $answers = @(@{ ExitCode = 1; ErrorOutput = 'rate limited' }, @{})
        $run = Use-FakeCommand -Name gh -Answer $answers -CaptureError `
            -ScriptBlock { Get-PullRequest -State open }
        Assert-Equal -Expected 1 -Actual $run.Calls.Count `
            -Message 'It stops at the first failure'

        Makes the first call fail, and checks the code gave up and reported it.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Get-HostOutput
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('\S', ErrorMessage = 'The program''s name cannot be blank.')]
        [string]$Name,

        [IDictionary[]]$Answer = @(),

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [switch]$CaptureError
    )

    $ErrorActionPreference = 'Stop'

    $table = [AppDomain]::CurrentDomain.GetData('TaffarelJr.ProcessInvocation.Fakes.v1')
    if ($table -isnot [ConcurrentDictionary[string, object]]) {
        throw 'No loaded TaffarelJr.ProcessInvocation can fake a command: import version 0.2.0 or later first.'
    }

    $allowed = 'ErrorOutput', 'ExitCode', 'Output', 'Started', 'TimedOut'
    $answers = @(foreach ($item in $Answer) {
            $copy = @{}
            foreach ($field in $item.PSBase.Keys) {
                if ($field -notin $allowed) {
                    throw "An answer has the key '$field', which is not one of: $($allowed -join ', ')."
                }

                $copy[$field] = $item[$field]
            }

            if ($copy.ContainsKey('ExitCode') -and $copy['ExitCode'] -isnot [int]) {
                throw 'An answer''s ExitCode must be an integer.'
            }

            foreach ($flag in 'Started', 'TimedOut') {
                if ($copy.ContainsKey($flag) -and $copy[$flag] -isnot [bool]) {
                    throw "An answer's $flag must be `$true or `$false."
                }
            }

            $copy
        })

    $pins = @(
        @{
            Variable = $PSCmdlet.SessionState.PSVariable.Get('ErrorActionPreference')
            Value    = [ActionPreference]::Stop
        }
    )
    $key = [Path]::GetFileNameWithoutExtension($Name)
    $entry = @{
        Answers = $answers
        Calls   = [ConcurrentQueue[object]]::new()
        Next    = 0
    }
    $output = [List[object]]::new()
    $thrown = $null
    $previous = $null
    $hadPrevious = $table.TryGetValue($key, [ref]$previous)
    $table[$key] = $entry
    try {
        try {
            Invoke-PinnedBlock -ScriptBlock $ScriptBlock -Pin $pins | ForEach-Object { $output.Add($_) }
        }
        catch {
            if (-not $CaptureError) {
                throw
            }

            $thrown = $_
        }
    }
    finally {
        if ($hadPrevious) {
            $table[$key] = $previous
        }
        else {
            $removed = $null
            $null = $table.TryRemove($key, [ref]$removed)
        }
    }

    return [PSCustomObject]@{
        Calls  = $entry.Calls.ToArray()
        Output = $output.ToArray()
        Error  = $thrown
    }
}
