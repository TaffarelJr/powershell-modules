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

function Stop-CallAfterCommand {
    <#
    .SYNOPSIS
        Runs a command line in a runspace of its own, and stops it at the
        moment one command inside the module has done its work.
    .DESCRIPTION
        As Ctrl+C would at that moment. The command is wrapped, inside that
        runspace's copy of the module, in one that waits after it until the
        pipeline is being stopped.
    .PARAMETER ModulePath
        The manifest of ProcessInvocation.
    .PARAMETER CommandName
        The command to stop after: one of the module's own, or a cmdlet.
    .PARAMETER WorkingDirectory
        The -WorkingDirectory of the call.
    .OUTPUTS
        An object with Before and After, where the runspace was before the call
        and is after it.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Stops only a pipeline it started itself.')]
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [string]$ModulePath,

        [Parameter(Mandatory)]
        [string]$CommandName,

        [Parameter(Mandatory)]
        [string]$WorkingDirectory
    )

    $where = {
        param($Shell)
        $Shell.Commands.Clear()
        $Shell.AddScript('(Get-Location).Path').Invoke()[0]
    }
    $finished = [System.Threading.ManualResetEventSlim]::new()
    $stopping = [System.Threading.ManualResetEventSlim]::new()
    $shell = [powershell]::Create()
    try {
        $null = $shell.AddScript({
                param($ModulePath, $CommandName, $Finished, $Stopping)
                $module = Import-Module $ModulePath -PassThru
                & $module {
                    $name, $done, $resume = $args
                    $real = Get-Command -Name $name
                    if ($real -is [System.Management.Automation.FunctionInfo]) {
                        $real = $real.ScriptBlock
                    }

                    Set-Item -LiteralPath "function:script:$name" -Value {
                        & $real @args
                        $done.Set()
                        $resume.Wait()
                    }.GetNewClosure()
                } $CommandName $Finished $Stopping
            }).AddArgument($ModulePath).AddArgument($CommandName).AddArgument($finished).AddArgument($stopping).Invoke()
        $before = & $where $shell

        $shell.Commands.Clear()
        $null = $shell.AddCommand('Invoke-TolerantCommandLine').AddParameter('Command', 'pwsh')
        $null = $shell.AddParameter('WorkingDirectory', $WorkingDirectory)
        $null = $shell.BeginInvoke()
        if (-not $finished.Wait(30000)) {
            throw "The call never ran $CommandName."
        }

        $stop = $shell.BeginStop($null, $null)
        while ($shell.InvocationStateInfo.State -ne 'Stopping') {
            [System.Threading.Thread]::Sleep(10)
        }

        $stopping.Set()
        $shell.EndStop($stop)
        $after = & $where $shell
    }
    finally {
        $stopping.Set()
        $shell.Dispose()
    }

    return [PSCustomObject]@{
        Before = $before
        After  = $after
    }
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
