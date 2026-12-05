using namespace System.Diagnostics.CodeAnalysis

function Assert-That {
    <#
    .SYNOPSIS
        Records one pass or fail case against a boolean condition.
    .DESCRIPTION
        Prints the case with its message: "ok" for a pass, and "FAIL" for a
        failure, which also says where in the test file the assertion was made.
        A failure is counted and printed, not thrown: Complete-TestRun turns
        the count into the exit code of the file.

        Every runspace of the process shares one tally, so an assertion made in
        a ForEach-Object -Parallel block is counted as well.
    .PARAMETER Condition
        The condition being asserted: $true or $false, as a comparison gives.
        Anything else is refused with an error and is not counted as a case,
        since a number or a text read as a boolean passes whenever it is not
        zero or empty. Write the comparison out, such as $items.Count -gt 0.
    .PARAMETER Message
        Names the case: what was checked, under what condition.
    .INPUTS
        None.
    .OUTPUTS
        None. The case is counted and printed.
    .EXAMPLE
        $exists = Test-Path -LiteralPath $path
        Assert-That -Condition $exists -Message 'The file was created'

        Records one passed or failed case, and prints it with the message.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestKit/README.md
    .LINK
        Complete-TestRun
    #>
    [CmdletBinding()]
    [SuppressMessageAttribute(
        'PSAvoidUsingWriteHost',
        '',
        Justification = 'Reports a test result to the person at the console; it is not data.')]
    param(
        [Parameter(Mandatory)]
        [object]$Condition,

        [Parameter(Mandatory)]
        [string]$Message
    )

    $ErrorActionPreference = 'Stop'

    if ($Condition -isnot [bool]) {
        $type = $Condition.GetType().Name
        throw [ArgumentException]::new(
            "-Condition must be `$true or `$false, not $type; write the comparison out, " +
            'such as $items.Count -gt 0.',
            'Condition')
    }

    Add-TestResult -Passed $Condition
    if ($Condition) {
        Write-Host "  ok - $Message" -ForegroundColor Green
    }
    else {
        Write-Host "  FAIL - $Message$(Get-TestCaller)" -ForegroundColor Red
    }
}
