using namespace System.Collections.Generic
using namespace System.IO

function New-ChildScriptFolder {
    <#
    .SYNOPSIS
        Creates a folder holding the two scripts a child pwsh runs in these
        tests.
    .DESCRIPTION
        emit.ps1 takes an exit code, the lines to write to stdout and the lines
        to write to stderr, the lines of each set joined with a bar, and
        ignores any further arguments. echo.ps1 writes its arguments as one line
        of JSON, so a test sees exactly what the child was handed. stdin.ps1
        writes everything it reads from standard input as one JSON string.
    .OUTPUTS
        An object with Folder, Emit, Echo and StdIn, the paths. Remove Folder
        when the test is done.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $folder = Join-Path ([Path]::GetTempPath()) "pi-test-$([guid]::NewGuid().ToString('N'))"
    $null = New-Item -ItemType Directory -Path $folder
    $emit = Join-Path $folder 'emit.ps1'
    $echo = Join-Path $folder 'echo.ps1'
    $emitBody = @'
$code = [int]$args[0]
foreach ($line in ($args[1] -split '\|')) { if ($line) { [Console]::Out.WriteLine($line) } }
foreach ($line in ($args[2] -split '\|')) { if ($line) { [Console]::Error.WriteLine($line) } }
exit $code
'@
    Set-Content -LiteralPath $emit -Value $emitBody
    Set-Content -LiteralPath $echo -Value '$args | ConvertTo-Json -Compress -AsArray'
    $stdin = Join-Path $folder 'stdin.ps1'
    Set-Content -LiteralPath $stdin -Value '[Console]::In.ReadToEnd() | ConvertTo-Json -Compress'

    return [PSCustomObject]@{
        Folder = $folder
        Emit   = $emit
        Echo   = $echo
        StdIn  = $stdin
    }
}

function Get-ChildArgument {
    <#
    .SYNOPSIS
        Returns the arguments that make pwsh run a script file and nothing else.
    .PARAMETER Script
        The script to run.
    .PARAMETER Argument
        What the script is handed.
    .OUTPUTS
        The argument vector, as an array.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$Script,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Argument = @()
    )

    return @('-NoProfile', '-NonInteractive', '-File', $Script) + $Argument
}

function Get-ProcessNamedInFile {
    <#
    .SYNOPSIS
        Waits for a script to write a process id to a file, then returns that
        process.
    .PARAMETER Path
        The file the script writes the id to, on a line of its own.
    .OUTPUTS
        The process. Kill and dispose it when the test is done.
    #>
    [CmdletBinding()]
    [OutputType([System.Diagnostics.Process])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $deadline = [DateTime]::UtcNow.AddSeconds(60)
    while ([DateTime]::UtcNow -lt $deadline) {
        $text = Get-Content -LiteralPath $Path -Raw -ErrorAction Ignore
        if ($text -match '\A(\d+)\r?\n') {
            $process = Get-Process -Id $Matches[1]
            # An open handle keeps the id from being given to another process.
            $null = $process.SafeHandle
            return $process
        }

        Start-Sleep -Milliseconds 50
    }

    throw "No process id was written to '$Path' in time."
}

function Use-FakeInSlot {
    <#
    .SYNOPSIS
        Puts a fake in the slot while a block runs, then returns the requests
        it was asked about and what the block wrote.
    .DESCRIPTION
        The fake is an object whose Respond method records the request and
        runs -Respond with it; what -Respond writes is the answer. It sits in
        the slot the manifest names, and is taken out again in a finally.
    .PARAMETER Respond
        Runs for each request, with the request as its argument.
    .PARAMETER ScriptBlock
        The code that makes the calls.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$Respond,

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock
    )

    $module = Get-Module -Name TaffarelJr.ProcessInvocation
    $slot = $module.PrivateData['CommandLineFakeSlot']
    $requests = [List[object]]::new()
    $answerer = $Respond
    $handler = {
        param($request)
        $requests.Add($request)
        & $answerer $request
    }.GetNewClosure()
    $fake = [PSCustomObject]@{}
    $fake | Add-Member -MemberType ScriptMethod -Name Respond -Value $handler

    [AppDomain]::CurrentDomain.SetData($slot, $fake)
    try {
        $output = @(& $ScriptBlock)
    }
    finally {
        [AppDomain]::CurrentDomain.SetData($slot, $null)
    }

    return [PSCustomObject]@{
        Requests = $requests.ToArray()
        Output   = $output
    }
}
