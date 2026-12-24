#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$names = 1..8 | ForEach-Object { "answer$_" }
$entries = @($names | ForEach-Object { @{ Command = 'zz-tool'; Output = $_ } })
$fake = New-FakeCommandLineForTest -Fake $entries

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
$entries = @(0..($total - 1) | ForEach-Object { @{ Command = 'zz-tool'; ExitCode = $_ } })
$fake = New-FakeCommandLineForTest -Fake $entries

# Act
$results = 1..$workers | ForEach-Object -ThrottleLimit $workers -Parallel {
    $worker = $_
    $faked = $using:fake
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
        [PSCustomObject]@{ Tag = $tag; Position = $faked.Respond($request)['ExitCode'] }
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

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$workers = 8
$rounds = 300
$prefix = "zz-race-$([guid]::NewGuid().ToString('N'))"
$slots = @(1..$rounds | ForEach-Object { "$prefix-$_" })
$fakes = @(1..$workers | ForEach-Object { New-FakeCommandLineForTest -Fake @() })
$barrier = [System.Threading.Barrier]::new($workers)

# Act
try {
    $claims = 1..$workers | ForEach-Object -ThrottleLimit $workers -Parallel {
        $fake = ($using:fakes)[$_ - 1]
        $gate = $using:barrier
        foreach ($slot in $using:slots) {
            $gate.SignalAndWait()
            [PSCustomObject]@{ Slot = $slot; Won = $fake.Claim($slot) }
        }
    }
}
finally {
    foreach ($slot in $slots) {
        [AppDomain]::CurrentDomain.SetData($slot, $null)
    }
}

$winners = @($claims | Where-Object { $_.Won } | Group-Object -Property Slot)
$contested = @($winners | Where-Object { $_.Count -ne 1 })

# Assert
Assert-Equal -Expected ($workers * $rounds) -Actual $claims.Count -Message 'Every claim is answered'
Assert-Equal -Expected $rounds -Actual $winners.Count `
    -Message 'Eight runspaces claiming one slot at once leave it won in every round'
Assert-Equal -Expected 0 -Actual $contested.Count -Message 'and by exactly one of them'

exit (Complete-TestRun)
