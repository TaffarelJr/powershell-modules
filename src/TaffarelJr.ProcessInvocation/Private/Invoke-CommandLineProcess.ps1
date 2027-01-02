using namespace System.Diagnostics
using namespace System.IO
using namespace System.Text
using namespace System.Threading
using namespace System.Threading.Tasks

function Invoke-CommandLineProcess {
    <#
    .SYNOPSIS
        Runs a program as its own process, and returns its exit code and
        output.
    .DESCRIPTION
        Not exported. The program is started through
        System.Diagnostics.Process, which can give it an environment of its own
        and kill it when its time is up. However the call ends, stopped with
        Ctrl+C included, a process still running then is killed rather than
        left behind.

        Each of stdout and stderr is a pipe of its own, copied into memory in
        the background as the process writes, so a program that writes a lot is
        never held up by PowerShell, and two pipes cannot deadlock on a full
        buffer. Standard input is written in the background too. Reading stops
        when the call ends, whatever still holds a pipe open.

        Output is read as UTF-8. A child that encodes to the console's code page
        writes UTF-8 only while the console is pinned to it, which is
        Invoke-RealCommandLine's job: this function leaves the console alone.

        The process starts in PowerShell's current location, which the caller
        sets before the call.
    .PARAMETER Program
        The full path of the program, as Find-ProgramPath returns it.
    .PARAMETER Request
        The call, as New-CommandLineRequest makes it. StdIn is written to the
        process, followed by a line break, and closed. When StdIn is $null the
        process gets an input that is already at its end, so a tool that asks a
        question reads no answer instead of waiting on the console. Command and
        WorkingDirectory are not read.
    .OUTPUTS
        TaffarelJr.ProcessInvocation.CommandLineResult, as
        New-CommandLineResult makes it. A process that could not be started has
        Started $false, ExitCode 127, and the reason as ErrorOutput; a
        timed-out one has TimedOut $true, ExitCode 124, the code GNU timeout
        uses, and the output read so far.
    #>
    [CmdletBinding()]
    [OutputType('TaffarelJr.ProcessInvocation.CommandLineResult')]
    param(
        [Parameter(Mandatory)]
        [string]$Program,

        [Parameter(Mandatory)]
        [PSCustomObject]$Request
    )

    $startInfo = @{
        Program     = $Program
        Arguments   = $Request.Arguments
        Environment = $Request.Environment
    }
    $info = Get-CommandLineStartInfo @startInfo
    $outputBytes = [MemoryStream]::new()
    $errorBytes = [MemoryStream]::new()

    try {
        $process = [Process]::Start($info)
    }
    catch {
        $reason = Hide-UrlCredential -Text ($_.Exception.InnerException ?? $_.Exception).Message
        return New-NotStartedCommandLineResult -Reason $reason
    }

    $reading = [CancellationTokenSource]::new()
    $streams = $process.StandardOutput.BaseStream, $process.StandardError.BaseStream
    $copying = @(
        $streams[0].CopyToAsync($outputBytes, $reading.Token)
        $streams[1].CopyToAsync($errorBytes, $reading.Token)
    )

    try {
        $writing = [Task]::CompletedTask
        if ($null -ne $Request.StdIn) {
            $writing = $process.StandardInput.WriteAsync($Request.StdIn + [Environment]::NewLine)
        }

        $wait = @{
            Process        = $process
            InputWrite     = $writing
            OutputCopy     = $copying
            TimeoutSeconds = $Request.TimeoutSeconds
        }
        $inTime = Wait-ProcessOrKillAtDeadline @wait
        $exitCode = $inTime ? $process.ExitCode : 124
    }
    finally {
        try {
            if (-not $process.HasExited) {
                $process.Kill($true)
            }
        }
        finally {
            Close-ProcessOutput -Output $streams -OutputCopy $copying -Cancellation $reading
            $process.Dispose()
        }
    }

    $decoder = [UTF8Encoding]::new($false)
    $result = @{
        Started     = $true
        ExitCode    = $exitCode
        Output      = @(Split-CommandLineOutputLine -Text $decoder.GetString($outputBytes.ToArray()))
        ErrorOutput = @(Split-CommandLineOutputLine -Text $decoder.GetString($errorBytes.ToArray()))
        TimedOut    = -not $inTime
    }

    return New-CommandLineResult @result
}
