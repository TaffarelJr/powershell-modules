using namespace System.Collections
using namespace System.Diagnostics
using namespace System.Diagnostics.CodeAnalysis
using namespace System.IO
using namespace System.Text
using namespace System.Threading.Tasks

function Invoke-CommandLineProcess {
    <#
    .SYNOPSIS
        Runs an executable directly, as its own process, and returns its exit
        code and output.
    .DESCRIPTION
        Not exported. The path Invoke-CommandLineCapture takes when a call needs
        what PowerShell's call operator cannot give: a timeout the process can
        be killed on, or an environment that belongs to the child alone.
        The program is started through System.Diagnostics.Process,
        so it must be an executable: a PowerShell function, alias,
        or script is not supported here.

        Output is read as UTF-8. A child that encodes to the console's code page
        writes UTF-8 only while the console is pinned to it, which is
        Invoke-CommandLineCapture's job: this function leaves the console alone.

        Stdout and stderr stay separate pipes: when they are merged, all of
        stdout comes first, then all of stderr, where the call operator would
        interleave them as they arrived. Each pipe is copied into memory by
        .NET as the process writes, whatever the loop is doing, so a program
        that writes a lot is never held up by PowerShell, and two pipes cannot
        deadlock on a full buffer.

        The wait happens one task at a time, in short slices, so stopping the
        pipeline, with Ctrl+C say, lands within a moment, and a process still
        running then is killed rather than left behind. It is never one wait on
        several tasks: that one misses completions and sleeps out its whole
        slice.

        The timeout covers the whole call: writing -StdIn, the process itself,
        and reading its output to the end, which a process it started can hold
        open after it exits. At the deadline the process is killed along with
        the processes still traceable to it, and the output read so far is
        kept. A process that outlived its own parent cannot be traced, so it is
        left running; the call gives up on the output it holds open after a
        short grace.

        The process starts in PowerShell's current location, which the caller
        sets before the call.
    .PARAMETER Program
        The full path of the executable, as Find-CommandLineTarget resolved it.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Written to the process, followed by a line break, and closed. A process
        that exits without reading it all is not a failure. Omit it and the
        process gets an input that is already at its end, so a tool that asks a
        question reads no answer instead of waiting on the console.
    .PARAMETER Environment
        Variables set for the process alone, over a copy of this process's. A
        $null value removes one.
    .PARAMETER TimeoutSeconds
        How long the whole call may take before the process is killed. Zero
        waits for ever.
    .PARAMETER SeparateStderr
        Keeps stderr out of Output and returns it as ErrorOutput.
    .PARAMETER KillGraceMilliseconds
        How long a killed process is given to close its output pipes before the
        call gives up on the output still held open.
    .OUTPUTS
        A hashtable: Started, ExitCode, Output, ErrorOutput, and TimedOut. A
        process that could not be started has Started $false, ExitCode 127, and
        the reason as Output; a timed-out one has TimedOut $true and ExitCode
        124, the code GNU timeout uses.
    #>
    [SuppressMessageAttribute(
        'PSAvoidUsingEmptyCatchBlock',
        '',
        Justification = 'A process may exit without reading its input; that is not a failure.')]
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Program,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$StdIn,

        [IDictionary]$Environment,

        [int]$TimeoutSeconds,

        [switch]$SeparateStderr,

        [ValidateRange('NonNegative')]
        [int]$KillGraceMilliseconds = 2000
    )

    $startInfo = @{
        Program   = $Program
        Arguments = $Arguments
    }
    if ($Environment) {
        $startInfo.Environment = $Environment
    }

    $info = Get-CommandLineStartInfo @startInfo
    try {
        $process = [Process]::Start($info)
    }
    catch {
        $reason = Hide-UrlCredential -Text ($_.Exception.InnerException ?? $_.Exception).Message
        return Get-NotStartedResult -Reason $reason
    }

    $outputBytes = [MemoryStream]::new()
    $errorBytes = [MemoryStream]::new()
    try {
        $clock = [Stopwatch]::StartNew()
        $deadline = if ($TimeoutSeconds -gt 0) { $TimeoutSeconds * 1000L } else { [long]::MaxValue }
        $timedOut = $false
        $exited = $process.WaitForExitAsync()
        $copies = @(
            $process.StandardOutput.BaseStream.CopyToAsync($outputBytes)
            $process.StandardError.BaseStream.CopyToAsync($errorBytes)
        )

        $writing = $null
        if ($PSBoundParameters.ContainsKey('StdIn')) {
            $writing = $process.StandardInput.WriteAsync($StdIn + [Environment]::NewLine)
        }
        else {
            $process.StandardInput.Close()
        }

        while ($true) {
            if ($null -ne $writing -and $writing.IsCompleted) {
                $writing = $null
                try {
                    $process.StandardInput.Close()
                }
                catch [IOException] {
                    # The process exited without reading all of its input,
                    # which it is entitled to do.
                }
            }

            $tasks = @($writing, $exited, $copies[0], $copies[1])
            $pending = $tasks.Where({ $null -ne $_ -and -not $_.IsCompleted })
            if ($pending.Count -eq 0) {
                break
            }

            if ($clock.ElapsedMilliseconds -ge $deadline) {
                # Killing closes the pipes, so a short grace collects what was
                # still in them; a pipe still open after it is held by a
                # process the kill could not reach, and is given up on.
                if ($timedOut) {
                    break
                }

                $timedOut = $true
                $process.Kill($true)

                $deadline = $clock.ElapsedMilliseconds + $KillGraceMilliseconds
                continue
            }

            $null = [Task]::WaitAny([Task[]]@($pending[0]), 100)
        }

        $exitCode = if ($timedOut) { 124 } else { $process.ExitCode }
    }
    finally {
        try {
            if (-not $process.HasExited) {
                $process.Kill($true)
            }
        }
        finally {
            $process.Dispose()
        }
    }

    $decoder = [UTF8Encoding]::new($false)
    $outputLines = @(Split-CommandLineOutputLine -Text $decoder.GetString($outputBytes.ToArray()))
    $errorLines = @(Split-CommandLineOutputLine -Text $decoder.GetString($errorBytes.ToArray()))
    if (-not $SeparateStderr) {
        $outputLines += $errorLines
        $errorLines = @()
    }

    return @{
        Started     = $true
        ExitCode    = $exitCode
        Output      = [string[]]$outputLines
        ErrorOutput = [string[]]$errorLines
        TimedOut    = $timedOut
    }
}
