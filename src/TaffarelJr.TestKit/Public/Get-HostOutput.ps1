using namespace System.Collections.Generic
using namespace System.Management.Automation

function Get-HostOutput {
    <#
    .SYNOPSIS
        Runs a script block and returns what it printed with Write-Host or
        Write-Information, one line for each call.
    .DESCRIPTION
        Write-Host writes to the information stream, not to standard output, so
        a normal capture never sees it. The stream is merged into the output
        here, and only its records are kept: anything the block returned is
        discarded.

        $InformationPreference is set to Continue while the block runs, in the
        variable the caller sees, wherever it lives, and globally, where module
        code reads it, and is put back afterwards. A preference of Ignore would
        otherwise discard every line, so a check that nothing was printed would
        pass whatever the code did, and Stop would turn the first line into an
        error.

        An error the block writes or throws ends this command with that error:
        the block runs with $ErrorActionPreference set to Stop, in the caller's
        scope and globally, and both are put back afterwards, so a wrapper that
        reports a failure with Write-Error cannot slip past a check of what was
        printed.
    .PARAMETER ScriptBlock
        The code to run and capture the printed output of.
    .INPUTS
        None.
    .OUTPUTS
        System.String. The text of each call, one at a time. Wrap the call in
        @() to collect it as an array.
    .EXAMPLE
        $lines = @(Get-HostOutput { Write-Host 'a'; Write-Information 'b' })
        Assert-Equal -Expected @('a', 'b') -Actual $lines `
            -Message 'Both lines were printed'

        Captures what the block printed, one line for each call, and checks it.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Get-WarningOutput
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
            Variable = $PSCmdlet.SessionState.PSVariable.Get('InformationPreference')
            Value    = [ActionPreference]::Continue
        }
        @{
            Variable = $PSCmdlet.SessionState.PSVariable.Get('ErrorActionPreference')
            Value    = [ActionPreference]::Stop
        }
    )
    $records = Invoke-PinnedBlock -ScriptBlock $ScriptBlock -Pin $pins 6>&1

    $lines = [List[string]]::new()
    foreach ($record in $records) {
        if ($record -is [InformationRecord]) {
            $data = $record.MessageData
            if ($data -is [HostInformationMessage]) {
                $lines.Add($data.Message)
            }
            else {
                $lines.Add("$data")
            }
        }
    }

    return $lines.ToArray()
}
