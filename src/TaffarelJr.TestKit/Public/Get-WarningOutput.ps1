using namespace System.Collections.Generic
using namespace System.Management.Automation

function Get-WarningOutput {
    <#
    .SYNOPSIS
        Runs a script block and returns the text of each warning it wrote, one
        line for each warning.
    .DESCRIPTION
        The warning stream is merged into the output here, and only its records
        are kept: anything the block returned is discarded.

        $WarningPreference is set to Continue while the block runs, in the
        variable the caller sees, wherever it lives, and globally, where module
        code reads it, and is put back afterwards. A preference of
        SilentlyContinue would otherwise hide every warning, so a check that
        there were none would pass whatever the code did, and Stop would turn
        the first warning into an error.

        An error the block writes or throws ends this command with that error:
        the block runs with $ErrorActionPreference set to Stop, in the caller's
        scope and globally, and both are put back afterwards, so a wrapper that
        reports a failure with Write-Error cannot slip past a check of what was
        warned.
    .PARAMETER ScriptBlock
        The code to run and capture the warnings of.
    .INPUTS
        None.
    .OUTPUTS
        System.String. The text of each warning, one at a time. Wrap the call in
        @() to collect it as an array.
    .EXAMPLE
        $warnings = @(Get-WarningOutput { Write-Warning 'careful' })
        Assert-Equal -Expected @('careful') -Actual $warnings `
            -Message 'The warning was written'

        Captures the text of each warning the block wrote, and checks it.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Get-HostOutput
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock
    )

    $ErrorActionPreference = 'Stop'

    $pins = @(
        @{
            Variable = $PSCmdlet.SessionState.PSVariable.Get('WarningPreference')
            Value    = [ActionPreference]::Continue
        }
        @{
            Variable = $PSCmdlet.SessionState.PSVariable.Get('ErrorActionPreference')
            Value    = [ActionPreference]::Stop
        }
    )
    $records = Invoke-PinnedBlock -ScriptBlock $ScriptBlock -Pin $pins 3>&1

    $messages = [List[string]]::new()
    foreach ($record in $records) {
        if ($record -is [WarningRecord]) {
            $messages.Add($record.Message)
        }
    }

    return $messages.ToArray()
}
