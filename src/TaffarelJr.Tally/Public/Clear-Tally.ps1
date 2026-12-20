using namespace System.Threading

function Clear-Tally {
    <#
    .SYNOPSIS
        Clears the count of each tag you give.
    .DESCRIPTION
        Clears only the tags you give: the counters are independent, so
        clearing A does not lower B, whatever was added under both. Names are
        not case-sensitive, so clearing aBC clears Abc, and the tag (untagged)
        clears the default counter. Clearing a tag nothing was added under
        changes nothing and is not an error.

        A call with no tag is refused, because there is no way to clear every
        counter. The counts are kept for the whole process and shared by every
        runspace, so a clear of everything would also wipe the counters other
        code in the process is keeping. They end with the process.
    .PARAMETER Tag
        The tags to clear: one line each, with no space at either end. At
        least one is required. A null, empty or blank tag, or an empty list,
        is refused, so a variable that turned out empty cannot clear anything
        by accident.
    .INPUTS
        None.
    .OUTPUTS
        None. The counts are cleared; nothing is written.
    .EXAMPLE
        Clear-Tally -Tag A, B

        Clears the counters of A and B, so a script that needs them to start
        from zero can begin here.
    .EXAMPLE
        Clear-Tally -Tag 'run 42:passed', 'run 42:failed'

        Clears the two counters of run 42.
    .EXAMPLE
        Get-Tally | Where-Object Name -Like 'run 42:*' |
            ForEach-Object { Clear-Tally -Tag $_.Name }

        Clears every counter of run 42, however many there are.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.Tally/README.md
    .LINK
        Add-Tally
    .LINK
        Get-Tally
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [Alias('Tags')]
        [ValidateNotNullOrEmpty()]
        [ValidatePattern(
            '^\S([^\r\n\u0085\p{Zl}\p{Zp}\u000B\u000C]*\S)?\z',
            ErrorMessage = 'A tag is one line with no space at either end.')]
        [string[]]$Tag
    )

    $ErrorActionPreference = 'Stop'

    if (-not $PSBoundParameters.ContainsKey('Tag')) {
        throw 'Clear-Tally needs at least one tag to clear.'
    }

    $state = Get-TallyState
    [Monitor]::Enter($state)
    try {
        foreach ($name in $Tag) {
            $null = $state.Remove($name)
        }
    }
    finally {
        [Monitor]::Exit($state)
    }
}
