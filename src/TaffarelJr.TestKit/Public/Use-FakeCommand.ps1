using namespace System.Collections
using namespace System.Collections.Generic
using namespace System.Management.Automation

function Use-FakeCommand {
    <#
    .SYNOPSIS
        Fakes a program or a PowerShell command while a script block runs, and
        returns the calls the block made to it.
    .DESCRIPTION
        A program, such as gh or git, is faked with -Answer. Code under test
        that runs it through TaffarelJr.ProcessInvocation (Invoke-CommandLine,
        Invoke-TolerantCommandLine, or a helper built on them) reaches the fake
        instead of the program: by either route, with or without a timeout or
        an environment, and whether or not the program is installed. Nothing
        runs. Each call is answered from -Answer and recorded.

        The program is named by its file name, without regard to case and
        without a final .exe, .cmd, .bat or .com, so gh, GH.exe and a full path
        to it are one program, and python3.12 is not python3.11. A program run
        any other way, with & or Start-Process, is not caught.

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

        This needs TaffarelJr.ProcessInvocation 0.2.0 or later to be loaded
        before the call. It stops with an error, before the block runs, when a
        copy loaded in this runspace does not read the list of fakes, and
        checks the loaded copies once more after the block, in case it
        imported one of its own: that check fails the call, but cannot undo a
        program the block already ran. A copy that only another runspace
        loads, such as one a ForEach-Object -Parallel worker imports, is not
        seen. A fake is seen by every runspace that uses a copy that reads
        the list.

        A PowerShell command is faked with -Body, -Module or both, and its name
        is given without a module. The fake has the real command's own
        parameters, so it binds as the real one does: a misspelled parameter, a
        value outside a ValidateSet and a missing mandatory parameter fail as
        they would. It is an alias to a generated function, and an alias is
        found before a function or a cmdlet, so the real command is never
        touched and a command that a module imported from another is covered.
        Without -Module the fake is global: every caller sees it, and it is
        found before a module's own function of the same name. With -Module it
        is in that module's scope, which is where the module looks first,
        private functions included, and only that module sees it.

        -Body runs for each call, with the parameters the call bound splatted
        into it; a block that uses them declares them with param(). What it
        writes is the command's output, and Write-Error or a throw fails the
        call as the real command would. Without -Body the fake writes nothing.
        The result's Calls holds one hashtable for each call: the parameters
        the caller bound, by name. A command that takes pipeline input is
        called for each record.

        A dynamic parameter is not in the real command's metadata, so the fake
        lacks it, and a call written Module\Command skips the fake. The fake is
        in this runspace only: another one, such as a ForEach-Object -Parallel
        block, calls the real command.

        The block runs with $ErrorActionPreference set to Stop, in the caller's
        scope and globally, and both are put back afterwards, so a failing call
        ends it. A variable the block assigns is its own: return what the test
        needs. What it throws ends this command with that error unless
        -CaptureError is given. The fake is removed in a finally, and a fake of
        the same program that was already in place answers again. A PowerShell
        command already faked by an enclosing call is refused.

        A fake pins what the code sends, not whether the program accepts it: a
        test that runs the real program is what proves that.
    .PARAMETER Name
        The program to fake, such as gh or git, or the PowerShell command, such
        as Get-Date.
    .PARAMETER Answer
        One answer for each call, in order. A single dictionary is the answer to
        every call. Makes the fake a program.
    .PARAMETER Module
        The module whose scope gets the fake of a PowerShell command: its
        PSModuleInfo, or the name of a loaded module. Without it, the fake is
        global.
    .PARAMETER Body
        What the fake of a PowerShell command runs for each call.
    .PARAMETER ScriptBlock
        The code that runs the command. It sees the caller's variables and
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
    .EXAMPLE
        $module = Get-Module TaffarelJr.Example
        $run = Use-FakeCommand -Name Show-Success -Module $module `
            -ScriptBlock { Invoke-Report }
        Assert-Equal -Expected 1 -Actual $run.Calls.Count `
            -Message 'It reports success once'

        Fakes a command that the module imported from another, only inside that
        module, and checks the module called it once.
    .EXAMPLE
        $run = Use-FakeCommand -Name Get-Date -Body { [datetime]'2026-01-02' } `
            -ScriptBlock { Get-Today }

        Makes Get-Date return a fixed day for every caller while Get-Today runs.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Get-HostOutput
    #>
    [CmdletBinding(DefaultParameterSetName = 'Program')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('\S', ErrorMessage = 'The command''s name cannot be blank.')]
        [string]$Name,

        [Parameter(ParameterSetName = 'Program')]
        [IDictionary[]]$Answer = @(),

        [Parameter(ParameterSetName = 'PowerShell')]
        [object]$Module,

        [Parameter(ParameterSetName = 'PowerShell')]
        [scriptblock]$Body,

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [switch]$CaptureError
    )

    $ErrorActionPreference = 'Stop'

    if ($PSCmdlet.ParameterSetName -eq 'PowerShell') {
        $fake = Add-FakePowerShellCommand -Name $Name -Module $Module -Body $Body
    }
    else {
        if (-not $PSBoundParameters.ContainsKey('Answer')) {
            $command = Get-Command -Name $Name -CommandType Alias, Cmdlet, Filter, Function -ErrorAction Ignore
            if ($command) {
                throw "'$Name' is a PowerShell command: give -Body to fake it, " +
                    'or -Answer to fake a program of that name.'
            }
        }

        $fake = Add-FakeProgram -Name $Name -Answer $Answer
    }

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
        & $fake.Remove
    }

    if ($PSCmdlet.ParameterSetName -eq 'Program') {
        Assert-EveryProcessInvocationCopyReadsTheInterceptorSlot
    }

    return [PSCustomObject]@{
        Calls  = $fake.Calls.ToArray()
        Output = $output.ToArray()
        Error  = $thrown
    }
}
