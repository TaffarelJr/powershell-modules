function Invoke-FakeCommandLine {
    <#
    .SYNOPSIS
        Asks a fake to answer a request, and returns its answer as the result
        of a command line.
    .DESCRIPTION
        Not exported. A batch file's arguments are checked first, as for a real
        call, and a call that is refused never reaches the fake. No program is
        looked for, so what is a batch file is judged by the command's name
        alone: one named without its .cmd or .bat is not checked.
    .PARAMETER Fake
        The object that answers, through its Respond method.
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
        [object]$Fake,

        [Parameter(Mandatory)]
        [PSCustomObject]$Request
    )

    Assert-BatchFileArgumentHasNoCmdMetacharacter -Program $Request.Command -Arguments $Request.Arguments

    $answer = $Fake.Respond($Request)
    return ConvertTo-CommandLineResultFromFakeAnswer -Request $Request -Answer $answer
}
