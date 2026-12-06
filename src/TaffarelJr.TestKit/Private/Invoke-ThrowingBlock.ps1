using namespace System.Management.Automation

function Invoke-ThrowingBlock {
    <#
    .SYNOPSIS
        Runs a script block and returns the error it threw, or nothing when it
        threw none.
    .DESCRIPTION
        Not exported. The block runs with $ErrorActionPreference set to Stop in
        the scope of the variable it is given and globally, so an error it
        writes without throwing becomes a throw, and both are put back
        afterwards, also when it throws. What the block returns is discarded, not
        just unused: it would otherwise leak into the output stream of the test
        file.

        The variable is the caller's own, which only the public command can reach
        through its session state: a private function's session state is the
        module's, so it would pin the wrong one and a caller whose preference was
        SilentlyContinue or Ignore would see a written error go unnoticed.
    .PARAMETER ScriptBlock
        The code to run.
    .PARAMETER PreferenceVariable
        The caller's ErrorActionPreference variable, as the public command's
        session state gives it.
    .OUTPUTS
        The error record that was thrown, or nothing.
    #>
    [CmdletBinding()]
    [OutputType('System.Management.Automation.ErrorRecord')]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [Parameter(Mandatory)]
        [PSVariable]$PreferenceVariable
    )

    $callerPreference = $PreferenceVariable.Value
    $globalPreference = $global:ErrorActionPreference
    try {
        $PreferenceVariable.Value = [ActionPreference]::Stop
        $global:ErrorActionPreference = [ActionPreference]::Stop
        $null = & $ScriptBlock
    }
    catch {
        return $_
    }
    finally {
        $PreferenceVariable.Value = $callerPreference
        $global:ErrorActionPreference = $globalPreference
    }
}
