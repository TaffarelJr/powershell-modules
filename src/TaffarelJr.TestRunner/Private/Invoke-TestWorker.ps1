function Invoke-TestWorker {
    <#
    .SYNOPSIS
        Runs test files at the same time, each in a process of its own, and
        emits one raw record for each as it ends.
    .DESCRIPTION
        The files are spread over parallel runspaces. A runspace starts empty, so
        the block it runs sees nothing of this module and imports
        ProcessInvocation by path, once: a runspace is reused for the next file.
        The block runs the file through Invoke-TolerantCommandLine, which gives it
        the time limit, kills the process tree at the limit, and reads both
        output streams without ever blocking the child. Reading the record is the
        caller's work, so that the block stays small.

        A file that cannot be run, and any error in the block, becomes a record
        like the rest, so no file is lost.
    .PARAMETER Item
        Objects with the Path of a file to run and its Name.
    .PARAMETER ModulePath
        The manifest of the ProcessInvocation module for a runspace to import.
    .PARAMETER Program
        The PowerShell executable that runs each file.
    .PARAMETER TimeoutSeconds
        How long a file may run before it is stopped.
    .PARAMETER ThrottleLimit
        How many files run at the same time.
    .OUTPUTS
        Item, Started, ExitCode, TimedOut, Output, ErrorOutput, Seconds and
        Failure (the text of an error, or $null), in the order the files end.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [object[]]$Item,

        [Parameter(Mandatory)]
        [string]$ModulePath,

        [Parameter(Mandatory)]
        [string]$Program,

        [Parameter(Mandatory)]
        [ValidateRange(1, 86400)]
        [int]$TimeoutSeconds,

        [Parameter(Mandatory)]
        [ValidateRange('Positive')]
        [int]$ThrottleLimit
    )

    $Item | ForEach-Object -ThrottleLimit $ThrottleLimit -Parallel {
        $file = $_
        $clock = [System.Diagnostics.Stopwatch]::StartNew()
        $record = @{
            Item        = $file
            Started     = $false
            ExitCode    = 127
            TimedOut    = $false
            Output      = [string[]]@()
            ErrorOutput = [string[]]@()
            Failure     = $null
        }

        try {
            if (-not (Get-Module -Name TaffarelJr.ProcessInvocation)) {
                Import-Module -Name $using:ModulePath -ErrorAction Stop
            }

            $call = @{
                Argument         = '-NoProfile', '-NonInteractive', '-File', $file.Path
                Command          = $using:Program
                SeparateStderr   = $true
                TimeoutSeconds   = $using:TimeoutSeconds
                Verbose          = $false
                WorkingDirectory = [System.IO.Path]::GetDirectoryName($file.Path)
            }
            $run = Invoke-TolerantCommandLine @call
            $record.Started = $run.Started
            $record.ExitCode = $run.ExitCode
            $record.TimedOut = $run.TimedOut
            $record.Output = $run.Output
            $record.ErrorOutput = $run.ErrorOutput
        }
        catch {
            $record.Failure = $_.Exception.Message
        }

        $record.Seconds = $clock.Elapsed.TotalSeconds
        [PSCustomObject]$record
    }
}
