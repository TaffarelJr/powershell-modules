#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$names = 1..8 | ForEach-Object { "answer$_" }
$answers = @($names | ForEach-Object { @{ Output = $_ } })
$fake = New-FakeProgramForTest -Name 'zz-tool' -Answer $answers

# Act
$given = 1..8 | ForEach-Object -ThrottleLimit 8 -Parallel {
    $request = [PSCustomObject]@{
        Command          = 'zz-tool'
        Arguments        = [string[]]@("worker$_")
        StdIn            = $null
        WorkingDirectory = $null
        Environment      = $null
        TimeoutSeconds   = $null
    }
    ($using:fake).Respond($request)['Output']
}

# Assert
Assert-Equal -Expected $names -Actual @($given | Sort-Object) `
    -Message 'Eight runspaces calling at once each get a different answer'
Assert-Equal -Expected 8 -Actual $fake.Calls.Count -Message 'and all eight calls are recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$workers = 16
$each = 500
$total = $workers * $each
$answers = @(0..($total - 1) | ForEach-Object { @{ ExitCode = $_ } })
$fake = New-FakeProgramForTest -Name 'zz-tool' -Answer $answers

# Act
$results = 1..$workers | ForEach-Object -ThrottleLimit $workers -Parallel {
    $worker = $_
    $program = $using:fake
    foreach ($call in 1..$using:each) {
        $tag = "$worker-$call"
        $request = [PSCustomObject]@{
            Command          = 'zz-tool'
            Arguments        = [string[]]@($tag)
            StdIn            = $null
            WorkingDirectory = $null
            Environment      = $null
            TimeoutSeconds   = $null
        }
        [PSCustomObject]@{ Tag = $tag; Position = $program.Respond($request)['ExitCode'] }
    }
}
$recorded = @($fake.Calls.ToArray() | ForEach-Object { $_.Arguments[0] })
$mispaired = @($results | Where-Object { $recorded[$_.Position] -cne $_.Tag })

# Assert
Assert-Equal -Expected $total -Actual $results.Count -Message 'Every call from the many runspaces is answered'
Assert-Equal -Expected $total -Actual $recorded.Count -Message 'and recorded'
Assert-Equal -Expected $total -Actual @($results | Select-Object -ExpandProperty Position -Unique).Count `
    -Message 'and no two calls got the same answer'
Assert-Equal -Expected 0 -Actual $mispaired.Count `
    -Message 'The answer a call got is the one for its place in the record of calls'

exit (Complete-TestRun)
