function Invoke-TestWorker {
    <#
    .SYNOPSIS
        Runs test files at the same time, each in a process of its own, and
        emits one raw record for each as it ends.
    .DESCRIPTION
        The units are spread over parallel runspaces, and the files of a unit run
        one after another in the runspace that took it. A runspace starts empty,
        so the block it runs sees nothing of this module and imports
        ProcessInvocation by path, once: a runspace is reused for the next unit.
        The block runs each file through Invoke-TolerantCommandLine, which gives
        it the time limit, kills the process tree at the limit, and reads both
        output streams without ever blocking the child. Reading the record is the
        caller's work, so that the block stays small.

        A file that cannot be run, and any error in the block, becomes a record
        like the rest, so no file is lost.
    .PARAMETER Item
        Units from Group-TestFile: each has the File to run, with the Path, Name
        and TimeoutSeconds of each.
    .PARAMETER ModulePath
        The manifest of the ProcessInvocation module for a runspace to import.
    .PARAMETER Program
        The PowerShell executable that runs each file.
    .PARAMETER ThrottleLimit
        How many units run at the same time.
    .OUTPUTS
        Item (the file), Started, ExitCode, TimedOut, Output, ErrorOutput,
        Seconds and Failure (the text of an error, or $null), in the order the
        files end.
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
        [ValidateRange('Positive')]
        [int]$ThrottleLimit
    )

    $Item | ForEach-Object -ThrottleLimit $ThrottleLimit -Parallel {
        $unit = @($_.File)
        for ($index = 0; $index -lt $unit.Count; $index++) {
            $file = $unit[$index]
            $clock =[System.Diagnostics.Stopwatch]::StartNew()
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
                    TimeoutSeconds   = $file.TimeoutSeconds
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
}
