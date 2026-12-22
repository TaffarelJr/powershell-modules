#Requires -Version 7.6

using namespace System.Collections.Concurrent

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
$comparer = [StringComparer]::OrdinalIgnoreCase
$table = [ConcurrentDictionary[string, object]]::new($comparer)
[AppDomain]::CurrentDomain.SetData('TaffarelJr.ProcessInvocation.Fakes.v1', $table)

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ ExitCode = 2; Output = 'o' } -ScriptBlock { $table['zz-tool'] }
$entry = $run.Output[0]

# Assert
Assert-Equal -Expected 1 -Actual $entry.Answers.Count -Message 'The table holds one answer for the one given'
Assert-Equal -Expected 2 -Actual $entry.Answers[0]['ExitCode'] -Message 'and it is the answer given'
Assert-Equal -Expected 0 -Actual $entry.Next -Message 'The first answer is the next one'
Assert-That -Condition ($entry.Calls -is [ConcurrentQueue[object]]) -Message 'and calls are kept in a queue'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'one' }, @{ Output = 'two' } -ScriptBlock {
    $table['zz-tool']
}

# Assert
Assert-Equal -Expected @('one', 'two') -Actual @($run.Output[0].Answers | ForEach-Object { $_['Output'] }) `
    -Message 'Several answers are kept in the order given'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $table['zz-tool'] }

# Assert
Assert-Equal -Expected 0 -Actual @($run.Output[0].Answers).Count `
    -Message 'Without an answer the entry has none, and a call succeeds'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer ([ordered]@{ Output = 'x' }) -ScriptBlock { $table['zz-tool'] }

# Assert
Assert-Equal -Expected 'x' -Actual $run.Output[0].Answers[0]['Output'] -Message 'An ordered dictionary is an answer too'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$answer = @{ Output = 'x' }

# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer $answer -ScriptBlock {
    $answer['Output'] = 'y'
    $table['zz-tool'].Answers[0]['Output']
}

# Assert
Assert-Equal -Expected 'x' -Actual $run.Output[0] `
    -Message 'The answer is copied, so changing it afterwards changes nothing'

#───────────────────────────────────────────────────────────────────────────────
# Act
$null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { }

# Assert
Assert-That -Condition (-not $table.ContainsKey('zz-tool')) -Message 'The fake is gone when the block ends'

#───────────────────────────────────────────────────────────────────────────────
# Act
$thrown = $null
try {
    Use-FakeCommand -Name 'zz-tool' -ScriptBlock { throw 'boom' }
}
catch {
    $thrown = $_
}

# Assert
Assert-Equal -Expected 'boom' -Actual $thrown.Exception.Message `
    -Message 'What the block throws ends the command with that error'
Assert-That -Condition (-not $table.ContainsKey('zz-tool')) -Message 'and the fake is gone'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -CaptureError -ScriptBlock {
    $table['zz-tool'].Calls.Enqueue('before')
    throw 'boom'
}

# Assert
Assert-Equal -Expected 'boom' -Actual $run.Error.Exception.Message -Message 'With -CaptureError the error is returned'
Assert-Equal -Expected @('before') -Actual $run.Calls -Message 'with the calls made before it'
Assert-That -Condition (-not $table.ContainsKey('zz-tool')) -Message 'and the fake is gone'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -CaptureError -ScriptBlock { Write-Error 'bad' }

# Assert
Assert-Equal -Expected 'bad' -Actual $run.Error.Exception.Message `
    -Message 'A non-terminating error in the block counts as a throw'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock {
    $calls = $table['zz-tool'].Calls
    $calls.Enqueue('first')
    $calls.Enqueue('second')
}

# Assert
Assert-Equal -Expected @('first', 'second') -Actual $run.Calls `
    -Message 'The calls are returned in the order they arrived'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { 'a'; 'b' }

# Assert
Assert-Equal -Expected @('a', 'b') -Actual $run.Output -Message 'What the block writes is returned, one item at a time'
Assert-Equal -Expected @() -Actual $run.Calls -Message 'and no calls is an empty array'
Assert-Equal -Expected $null -Actual $run.Error -Message 'and no error is $null'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $ErrorActionPreference }

# Assert
Assert-Equal -Expected 'Stop' -Actual "$($run.Output[0])" `
    -Message 'The block runs with $ErrorActionPreference set to Stop'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$ErrorActionPreference = 'Continue'

# Act
$null = Use-FakeCommand -Name 'zz-tool' -ScriptBlock { }
$after = $ErrorActionPreference
$ErrorActionPreference = 'Stop'

# Assert
Assert-Equal -Expected 'Continue' -Actual "$after" -Message 'The caller''s $ErrorActionPreference is put back'

#───────────────────────────────────────────────────────────────────────────────
$names = @(
    @{ Name = 'a full path'; Value = (Join-Path ([System.IO.Path]::GetTempPath()) 'bin' 'zz-tool.exe') }
    @{ Name = 'a name in other case'; Value = 'ZZ-Tool' }
    @{ Name = 'the name with .exe'; Value = 'zz-tool.exe' }
)
foreach ($name in $names) {
    # Act / Assert
    $run = Use-FakeCommand -Name $name.Value -ScriptBlock { $table.ContainsKey('zz-tool') }
    Assert-Equal -Expected $true -Actual $run.Output[0] -Message "$($name.Name) fakes the program zz-tool"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-one' -ScriptBlock {
    $inner = Use-FakeCommand -Name 'zz-two' -ScriptBlock {
        $table.ContainsKey('zz-one') -and $table.ContainsKey('zz-two')
    }
    $inner.Output[0]
}

# Assert
Assert-Equal -Expected $true -Actual $run.Output[0] `
    -Message 'Two programs can be faked at once, one call inside the other'
Assert-Equal -Expected 0 -Actual $table.Count -Message 'and both are gone afterwards'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'outer' } -ScriptBlock {
    $outer = $table['zz-tool']
    $null = Use-FakeCommand -Name 'zz-tool' -Answer @{ Output = 'inner' } -ScriptBlock { }
    [object]::ReferenceEquals($outer, $table['zz-tool'])
}

# Assert
Assert-Equal -Expected $true -Actual $run.Output[0] `
    -Message 'A fake of the same program is put back when the inner one ends'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-FakeCommand -Name 'Get-Date' -Answer @{ Output = 'x' } -ScriptBlock { $table.ContainsKey('Get-Date') }

# Assert
Assert-Equal -Expected $true -Actual $run.Output[0] `
    -Message 'With -Answer a name that is also a PowerShell command is faked as a program'

exit (Complete-TestRun)
