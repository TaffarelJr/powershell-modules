using namespace System.Collections.Concurrent
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Threading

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

function Use-CommandLineInterceptor {
    <#
    .SYNOPSIS
        Registers an interceptor while a block runs, then returns the requests
        it was asked about and what the block wrote.
    .DESCRIPTION
        The interceptor is an object whose Respond method records the request
        and runs -Respond with it; what -Respond writes is the answer, and
        writing nothing declines. It is registered as the newest interceptor and
        removed in a finally, so a nested call is asked before an enclosing one.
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
    $registry = [AppDomain]::CurrentDomain.GetData($module.PrivateData['CommandLineInterceptorSlot'])
    $requests = [List[object]]::new()
    $answerer = $Respond
    $handler = {
        param($request)
        $requests.Add($request)
        & $answerer $request
    }.GetNewClosure()
    $interceptor = [PSCustomObject]@{}
    $interceptor | Add-Member -MemberType ScriptMethod -Name Respond -Value $handler
    [Monitor]::Enter($registry)
    try {
        $node = $registry.AddFirst($interceptor)
    }
    finally {
        [Monitor]::Exit($registry)
    }

    try {
        $output = @(& $ScriptBlock)
    }
    finally {
        [Monitor]::Enter($registry)
        try {
            $registry.Remove([LinkedListNode[object]]$node)
        }
        finally {
            [Monitor]::Exit($registry)
        }
    }

    return [PSCustomObject]@{
        Requests = $requests.ToArray()
        Output   = $output
    }
}

function Use-FakeEntry {
    <#
    .SYNOPSIS
        Fakes one command while a block runs, then returns what the block wrote
        and the calls it made.
    .DESCRIPTION
        Fills the table the module reads as its contract says, empties the entry
        in a finally, and returns Output (what the block wrote, an array) and
        Calls (the records, in the order they arrived).
    .PARAMETER Name
        The command's name, without a path or an extension.
    .PARAMETER Answer
        One dictionary for each call, in order; the last one repeats.
    .PARAMETER ScriptBlock
        The code that calls the command.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [object[]]$Answer = @(),

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock
    )

    $module = Get-Module -Name TaffarelJr.ProcessInvocation
    $table = & $module { Get-FakeCommandTable }
    $entry = @{
        Answers = $Answer
        Calls   = [ConcurrentQueue[object]]::new()
        Next    = 0
    }
    $table[$Name] = $entry
    try {
        $output = @(& $ScriptBlock)
    }
    finally {
        $removed = $null
        $null = $table.TryRemove($Name, [ref]$removed)
    }

    return [PSCustomObject]@{
        Calls  = $entry.Calls.ToArray()
        Output = $output
    }
}
