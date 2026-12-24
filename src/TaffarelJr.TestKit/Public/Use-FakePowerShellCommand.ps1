using namespace System.Collections.Generic
using namespace System.Management.Automation

function Use-FakePowerShellCommand {
    <#
    .SYNOPSIS
        Fakes a PowerShell command while a script block runs, and returns the
        calls the block made to it.
    .DESCRIPTION
        Fakes the PowerShell command that -Name gives, with an optional -Body
        that runs for each call and an optional -Module that puts the fake in
        that module's scope. A program, such as gh or git, is faked with
        Use-FakeCommandLine instead.

        The fake has the real command's own parameters, so it binds as the real
        one does: a misspelled parameter, a value outside a ValidateSet and a
        missing mandatory parameter fail as they would. It is an alias to a
        generated function, and an alias is found before a function or a
        cmdlet, so the real command is never touched and a command that a
        module imported from another is covered. Without -Module the fake is
        global: every caller sees it, and it is found before a module's own
        function of the same name. With -Module it is in that module's scope,
        which is where the module looks first, private functions included, and
        only that module sees it.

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
        -CaptureError is given. The fake is removed in a finally. A PowerShell
        command already faked by an enclosing call is refused.
    .PARAMETER Name
        The PowerShell command to fake, such as Get-Date.
    .PARAMETER Module
        The module whose scope gets the fake: its PSModuleInfo, or the name of a
        loaded module. Without it, the fake is global.
    .PARAMETER Body
        What the fake runs for each call.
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
        $module = Get-Module TaffarelJr.Example
        $run = Use-FakePowerShellCommand -Name Show-Success -Module $module `
            -ScriptBlock { Invoke-Report }
        Assert-Equal -Expected 1 -Actual $run.Calls.Count `
            -Message 'It reports success once'

        Fakes a command that the module imported from another, only inside that
        module, and checks the module called it once.
    .EXAMPLE
        $run = Use-FakePowerShellCommand -Name Get-Date `
            -Body { [datetime]'2026-01-02' } -ScriptBlock { Get-Today }

        Makes Get-Date return a fixed day for every caller while Get-Today runs.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Use-FakeCommandLine
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('\S', ErrorMessage = 'The command''s name cannot be blank.')]
        [string]$Name,

        [object]$Module,

        [scriptblock]$Body,

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [switch]$CaptureError
    )

    $ErrorActionPreference = 'Stop'

    $fake = Add-FakePowerShellCommand -Name $Name -Module $Module -Body $Body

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

    return [PSCustomObject]@{
        Calls  = $fake.Calls.ToArray()
        Output = $output.ToArray()
        Error  = $thrown
    }
}
