function Invoke-PinnedBlock {
    <#
    .SYNOPSIS
        Runs a script block with some preference variables set, and puts them
        back.
    .DESCRIPTION
        Not exported. Each preference is set where the block reads it: the
        caller's own variable, wherever it lives, and the global one, which
        module code reads. Both are put back afterwards, also when the block
        throws, and nothing is left behind as a local copy.

        The caller's variable has to be read by the public command and handed
        over: a private function's session state is the module's, so looking it
        up here would pin the wrong variable and a caller whose preference was
        SilentlyContinue or Ignore would not be covered.

        Whatever the block writes comes out of this function, in every stream,
        so a stream redirected on the call to this function is the block's.
    .PARAMETER ScriptBlock
        The code to run.
    .PARAMETER Pin
        One hashtable for each preference, with Variable, the caller's variable
        as the public command read it, and Value, the preference to set.
    .OUTPUTS
        Whatever the block writes to the pipeline.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [Parameter(Mandatory)]
        [hashtable[]]$Pin
    )

    $saved = foreach ($pinned in $Pin) {
        $global = Get-Variable -Name $pinned.Variable.Name -Scope Global
        [PSCustomObject]@{
            Variable    = $pinned.Variable
            Value       = $pinned.Variable.Value
            Global      = $global
            GlobalValue = $global.Value
        }
    }

    try {
        foreach ($pinned in $Pin) {
            $pinned.Variable.Value = $pinned.Value
            (Get-Variable -Name $pinned.Variable.Name -Scope Global).Value = $pinned.Value
        }

        & $ScriptBlock
    }
    finally {
        foreach ($was in $saved) {
            $was.Variable.Value = $was.Value
            $was.Global.Value = $was.GlobalValue
        }
    }
}
