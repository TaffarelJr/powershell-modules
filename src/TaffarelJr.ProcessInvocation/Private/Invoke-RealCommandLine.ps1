function Invoke-RealCommandLine {
    <#
    .SYNOPSIS
        Finds the program a request names, runs it in the request's working
        directory, and returns its result.
    .DESCRIPTION
        Not exported. Only a program is run: a PowerShell function, alias,
        cmdlet, or script of the same name is passed over. One that is not
        found is reported as not started, and an argument that cmd.exe would
        act on is refused for a batch file.

        The console's code pages are pinned to UTF-8 until the program has
        ended, so one that writes to the console's code page writes UTF-8, and
        one that reads standard input through it reads UTF-8.

        When the request has a working directory, PowerShell's location is moved
        there for the call: a relative program path is looked up from it, and
        the program starts in it.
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

    $hasOwnLocation = $null -ne $Request.WorkingDirectory
    $callerLocation = Get-Location
    try {
        # Inside the try, so a call stopped as the location moves goes back.
        if ($hasOwnLocation) {
            Set-Location -LiteralPath $Request.WorkingDirectory
        }

        $program = Find-ProgramPath -Command $Request.Command
        if (-not $program) {
            return New-NotStartedCommandLineResult -Reason (Get-ProgramNotFoundReason -Command $Request.Command)
        }

        Assert-BatchFileArgumentHasNoCmdMetacharacter -Program $program -Arguments $Request.Arguments

        $pin = @{ Held = $false }
        try {
            Enter-Utf8Console -Pin $pin
            return Invoke-CommandLineProcess -Program $program -Request $Request
        }
        finally {
            Exit-Utf8Console -Pin $pin
        }
    }
    finally {
        if ($hasOwnLocation) {
            Set-Location -LiteralPath $callerLocation.Path
        }
    }
}
