using namespace System.Collections
using namespace System.Collections.Generic
using namespace System.Management.Automation

function Use-FakeCommandLine {
    <#
    .SYNOPSIS
        Runs a script block with every command line that code under test runs
        through TaffarelJr.ProcessInvocation answered by a fake, and returns
        the calls the block made.
    .DESCRIPTION
        While the block runs, a call through Invoke-CommandLine,
        Invoke-TolerantCommandLine, or a helper built on them, runs nothing,
        whatever the command, and whether or not the program is installed. Each
        call is recorded and answered from -Fake.

        A fake names its command, in Command, exactly as the code gives it,
        without regard to case: gh matches GH, but not gh.exe or a path to it.
        It may also give Output and ErrorOutput (text, or an array of lines),
        ExitCode (an integer, 0 by default), Started ($false for a program that
        could not be started, with the reason in ErrorOutput and no Output) and
        TimedOut ($true for a timeout). With none of these the call succeeds
        and prints nothing. Several fakes of one command answer its calls in
        the order given, and the last one repeats. An answer is copied, so
        changing it afterwards changes nothing.

        A call whose command no fake names is recorded and answered as a
        program that could not be started, so Invoke-CommandLine throws, naming
        the command, and Invoke-TolerantCommandLine reports Started as $false.
        A command that only has to succeed is listed all the same:
        @{ Command = 'git' }.

        Only calls through ProcessInvocation are faked. A program run any other
        way, with & or Start-Process, or outside the block, runs for real.

        The result's Calls holds one record for each call, to any command, in
        the order they arrived: Command (as the code gave it), Arguments (empty
        when there are none), and StdIn, WorkingDirectory (in full),
        Environment (a copy) and TimeoutSeconds, each $null when the call did
        not give it. Use fake values for a secret: Environment holds what the
        call gave.

        This needs TaffarelJr.ProcessInvocation 0.2.0 or later to be loaded
        before the call. It stops with an error, before the block runs, when
        none is loaded, when a copy loaded in this runspace does not read the
        slot of the fake, or when another Use-FakeCommandLine is in effect, in
        this runspace or another: a block cannot be nested. It checks the
        loaded copies once more after the block, in case it imported one of its
        own: that check fails the call, but cannot undo a program the block
        already ran. A copy that only another runspace loads, such as one a
        ForEach-Object -Parallel worker imports, is not seen. The fake is seen
        by every runspace that uses a copy that reads the slot.

        The block runs with $ErrorActionPreference set to Stop, in the caller's
        scope and globally, and both are put back afterwards, so a failing call
        ends it. A variable the block assigns is its own: return what the test
        needs. What it throws ends this command with that error unless
        -CaptureError is given. The fake is taken out in a finally, and only if
        it is still the one in place.

        A fake pins what the code sends, not whether the program accepts it: a
        test that runs the real program is what proves that.
    .PARAMETER Fake
        The fakes, one dictionary for each, each on its own line: Command, and
        any of Output, ErrorOutput, ExitCode, Started and TimedOut. None makes
        every call fail as a program that could not be started.
    .PARAMETER ScriptBlock
        The code that runs the commands. It sees the caller's variables and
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
        $run = Use-FakeCommandLine -Fake @(
            @{ Command = 'gh'; Output = '[{"number":7}]' }
        ) -ScriptBlock { Get-PullRequest -State open }
        Assert-Equal -Expected @('pr', 'list', '--state=open') `
            -Actual $run.Calls[0].Arguments `
            -Message 'It asks gh for the open pull requests'

        Runs Get-PullRequest with gh faked, and checks the command line it
        sent.
    .EXAMPLE
        $fakes = @(
            @{ Command = 'git'; ExitCode = 128; ErrorOutput = 'not a repository' }
        )
        $run = Use-FakeCommandLine -Fake $fakes -CaptureError `
            -ScriptBlock { Get-Branch }
        Assert-Equal -Expected 1 -Actual $run.Calls.Count `
            -Message 'It gives up at the first failure'
        Assert-That -Condition ($null -ne $run.Error) -Message 'and reports it'

        Makes git fail, and checks the code gave up after one call and reported
        the failure.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Use-FakePowerShellCommand
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [IDictionary[]]$Fake = @(),

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [switch]$CaptureError
    )

    $ErrorActionPreference = 'Stop'

    $faked = Add-FakeCommandLine -Fake $Fake

    $pins = @(
        @{
            Variable = $PSCmdlet.SessionState.PSVariable.Get('ErrorActionPreference')
            Value    = [ActionPreference]::Stop
        }
    )
    $output = [List[object]]::new()
    $thrown = $null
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
        & $faked.Remove
    }

    Assert-EveryProcessInvocationCopyReadsTheFakeSlot

    return [PSCustomObject]@{
        Calls  = $faked.Calls.ToArray()
        Output = $output.ToArray()
        Error  = $thrown
    }
}
