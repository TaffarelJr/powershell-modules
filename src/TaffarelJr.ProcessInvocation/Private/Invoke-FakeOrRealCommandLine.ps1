function Invoke-FakeOrRealCommandLine {
    <#
    .SYNOPSIS
        Lets the fake answer a request when a test has put one in place, and
        runs the real program when none is.
    .DESCRIPTION
        Not exported. The one place that looks for a fake. It is in the
        process-wide slot the manifest names, so every runspace sees it. While
        it is there, no program is looked for and nothing runs.
    .PARAMETER Request
        The call, as New-CommandLineRequest makes it.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult, as
        New-CommandLineResult makes it.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Request
    )

    $fake = [AppDomain]::CurrentDomain.GetData($script:CommandLineFakeSlot)
    if ($null -ne $fake) {
        return Invoke-FakeCommandLine -Fake $fake -Request $Request
    }

    return Invoke-RealCommandLine -Request $Request
}
