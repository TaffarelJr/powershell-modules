using namespace System.Collections.Generic
using namespace System.Diagnostics

function Invoke-TestRun {
    <#
    .SYNOPSIS
        Runs test files that report through TaffarelJr.TestKit, each in a
        process of its own and several at once, shows each file's result as it
        ends, and returns the run.
    .DESCRIPTION
        Every file runs as pwsh -NoProfile -NonInteractive -File in its own
        folder, with its input closed, so a file that asks a question fails
        instead of waiting. A file still running at the time limit is stopped
        together with the processes it started.

        A file's result is read from what TestKit prints: its closing line of
        counts, the lines that mark a skip or an empty file, and its exit
        code. The verdict is one of:

        Passed      every case passed.
        Skipped     the file skipped itself, with a reason.
        Failed      a case failed.
        Errored     the file ended without its counts, ran no assertion and
                    did not say why, or exited with a code that is not its
                    number of failed cases, at most 255.
        TimedOut    the file was stopped at the time limit.
        NotStarted  the file could not be run at all.

        Each file is shown as it ends, in the order they end. A file that did
        not pass is shown with everything it printed except its passing cases.
        At the end the files that did not pass are listed again, then the
        counts of files and of cases, kept with TaffarelJr.Tally, and the time.

        The console's output encoding is held at UTF-8 for the run and put back
        afterwards, so the markers show whatever code page the console had.
        The run does not exit the process: the result carries ExitCode, for a
        script to exit with.
    .PARAMETER Path
        Test files, and folders to search for *.Tests.ps1, hidden files
        included. A path is taken literally, never as a wildcard, and a
        relative one from the current location. A file named here always runs.
    .PARAMETER Include
        Wildcard patterns over the names of the files a folder holds, without
        .Tests.ps1. With none, every file is included.
    .PARAMETER Exclude
        Wildcard patterns over the names of the files a folder holds, without
        .Tests.ps1. A file that matches any of them is left out.
    .PARAMETER ThrottleLimit
        How many files run at the same time. The default is the number of
        processors. With 1 the files run one after another.
    .PARAMETER TimeoutSeconds
        How long a file may run before it is stopped, from 1 to 86400. The
        default is 300.
    .INPUTS
        None.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. Succeeded (bool), ExitCode
        (int: the number of files that did not pass, at most 255), Duration
        (timespan), Verdicts (the number of files with each verdict), CasesPassed
        and CasesFailed (long), and Files: a result for each file, in order of
        path, with Name, Path, Verdict, Reason, Passed and Failed (the cases),
        ExitCode, Seconds, Output and ErrorOutput.
    .EXAMPLE
        $run = Invoke-TestRun -Path ./test/TaffarelJr.Tally
        exit $run.ExitCode

        Runs every test file under the folder, side by side, and exits with
        the number of files that did not pass.
    .EXAMPLE
        Invoke-TestRun -Path ./test -Exclude '*.Live' -ThrottleLimit 1

        Runs the files one after another, leaving out those whose names end
        in .Live.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.TestRunner/README.md
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string[]]$Path,

        [AllowEmptyCollection()]
        [string[]]$Include = @(),

        [AllowEmptyCollection()]
        [string[]]$Exclude = @(),

        [ValidateRange('Positive')]
        [int]$ThrottleLimit = [Environment]::ProcessorCount,

        [ValidateRange(1, 86400)]
        [int]$TimeoutSeconds = 300
    )

    $ErrorActionPreference = 'Stop'

    $locations = $ExecutionContext.SessionState.Path
    $full = foreach ($entry in $Path) {
        $locations.GetUnresolvedProviderPathFromPSPath($entry)
    }

    $files = @(Find-TestFile -Path $full -Include $Include -Exclude $Exclude)
    if ($files.Count -eq 0) {
        throw 'No test file was found.'
    }

    $worker = @{
        Item           = $files
        ModulePath     = Get-ProcessInvocationPath
        Program        = Join-Path -Path $PSHOME -ChildPath 'pwsh'
        ThrottleLimit  = $ThrottleLimit
        TimeoutSeconds = $TimeoutSeconds
    }
    $tags = Get-TestTallyTag
    $results = [List[object]]::new()
    $clock = [Stopwatch]::StartNew()
    $encoding = Enter-Utf8Output
    try {
        Clear-Tally -Tag $tags
        $noun = $files.Count -eq 1 ? 'file' : 'files'
        Show-Header "Running $($files.Count) test $noun, up to $ThrottleLimit at a time"
        Invoke-TestWorker @worker | ForEach-Object {
            $result = Read-TestResult -Record $_ -TimeoutSeconds $TimeoutSeconds
            Show-TestFileResult -Result $result
            Add-TestTally -Result $result
            $results.Add($result)
        }

        $total = Get-TestRunTotal
        $sorted = @($results | Sort-Object -Property Path)
        Show-TestSummary -Total $total -Result $sorted -Duration $clock.Elapsed
    }
    finally {
        Clear-Tally -Tag $tags
        Exit-Utf8Output -Original $encoding
    }

    $exitCode = [Math]::Min($total.Unpassed, 255)
    return [PSCustomObject]@{
        Succeeded   = $exitCode -eq 0
        ExitCode    = $exitCode
        Duration    = $clock.Elapsed
        Verdicts    = $total.Verdicts
        CasesPassed = $total.CasesPassed
        CasesFailed = $total.CasesFailed
        Files       = $sorted
    }
}
