#Requires -Version 7.6

using namespace System.Collections.Concurrent

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$here = [System.IO.Path]::GetTempPath()
$domain = [AppDomain]::CurrentDomain
$notFaked = {
    param($command)
    @{ Started = $false; ErrorOutput = "Use-FakeCommandLine has no fake for '$command'." }
}

#───────────────────────────────────────────────────────────────────────────────
$program = Join-Path $here 'bin' 'gh'
$namings = @(
    @{ Case = 'a call in capitals'; Fake = 'gh'; Called = 'GH'; Answer = @{ Output = 'hit' } }
    @{ Case = 'a call that starts the fake''s name'; Fake = 'gh'; Called = 'g'; Answer = (& $notFaked 'g') }
    @{ Case = 'a call with .exe'; Fake = 'gh'; Called = 'gh.exe'; Answer = (& $notFaked 'gh.exe') }
    @{ Case = 'a fake in capitals'; Fake = 'GH'; Called = 'gh'; Answer = @{ Output = 'hit' } }
    @{ Case = 'a fake that starts the call''s name'; Fake = 'g'; Called = 'gh'; Answer = (& $notFaked 'gh') }
    @{ Case = 'a fake with .exe'; Fake = 'gh.exe'; Called = 'gh'; Answer = (& $notFaked 'gh') }
    @{ Case = 'a full path'; Fake = 'gh'; Called = $program; Answer = (& $notFaked $program) }
    @{ Case = 'another version'; Fake = 'python3.11'; Called = 'python3.12'; Answer = (& $notFaked 'python3.12') }
    @{ Case = 'mixed case on both sides'; Fake = 'Git'; Called = 'gIT'; Answer = @{ Output = 'hit' } }
    @{ Case = 'the same name'; Fake = 'gh'; Called = 'gh'; Answer = @{ Output = 'hit' } }
)
foreach ($row in $namings) {
    # Arrange
    $fake = New-FakeCommandLineForTest -Fake @(@{ Command = $row.Fake; Output = 'hit' })

    # Act
    $answer = $fake.Respond((New-FakeRequest -Command $row.Called))

    # Assert
    Assert-Equal -Expected $row.Answer -Actual $answer `
        -Message "A fake for '$($row.Fake)' and a call to '$($row.Called)': $($row.Case)"
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })

# Act
$answer = $fake.Respond((New-FakeRequest -Command 'zz-other' -Argument 'x'))

# Assert
Assert-Equal -Expected (& $notFaked 'zz-other') -Actual $answer `
    -Message 'A call to a command no fake names is not started, with a reason that names the command'
Assert-Equal -Expected 1 -Actual $fake.Calls.Count -Message 'and is recorded all the same'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @()

# Act
$answer = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected $false -Actual $answer['Started'] -Message 'With no fakes every call is not started'
Assert-Equal -Expected 1 -Actual $fake.Calls.Count -Message 'and recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })
$program = Join-Path $here 'bin' 'zz-tool.exe'

# Act
$null = $fake.Respond((New-FakeRequest -Command $program -Argument 'pr', 'list', ''))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected $program -Actual $record.Command -Message 'The call records the command as the caller gave it'
Assert-Equal -Expected @('pr', 'list', '') -Actual $record.Arguments -Message 'and each argument, an empty one too'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })

# Act
$null = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected $null -Actual $record.StdIn -Message 'A call that gave no stdin records $null for it'
Assert-Equal -Expected $null -Actual $record.WorkingDirectory -Message 'and none for the working directory'
Assert-Equal -Expected $null -Actual $record.Environment -Message 'and none for the environment'
Assert-Equal -Expected $null -Actual $record.TimeoutSeconds -Message 'and none for the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })
$variables = @{ ZZ_ONE = 'sentinel' }
$arguments = [string[]]@('x')
$request = New-FakeRequest -Command 'zz-tool' -Argument $arguments -StdIn '' -WorkingDirectory $here `
    -Environment $variables -TimeoutSeconds 30

# Act
$null = $fake.Respond($request)
$variables['ZZ_ONE'] = 'changed'
$arguments[0] = 'changed'
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected '' -Actual $record.StdIn -Message 'An empty stdin is recorded as empty, not as none'
Assert-Equal -Expected $here -Actual $record.WorkingDirectory -Message 'The working directory is recorded'
Assert-Equal -Expected 30 -Actual $record.TimeoutSeconds -Message 'The timeout is recorded'
Assert-Equal -Expected 'sentinel' -Actual $record.Environment['ZZ_ONE'] `
    -Message 'The environment is a copy: changing the caller''s afterwards leaves the record alone'
Assert-Equal -Expected @('x') -Actual $record.Arguments `
    -Message 'The arguments are a copy: changing the caller''s afterwards leaves the record alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })

# Act
$null = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected @('Arguments', 'Command', 'Environment', 'StdIn', 'TimeoutSeconds', 'WorkingDirectory') `
    -Actual @($record.PSObject.Properties.Name | Sort-Object) -Message 'A record has these six fields and no more'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-one' }, @{ Command = 'zz-two' })

# Act
$null = $fake.Respond((New-FakeRequest -Command 'zz-two' -Argument 'first'))
$null = $fake.Respond((New-FakeRequest -Command 'zz-one' -Argument 'second'))
$null = $fake.Respond((New-FakeRequest -Command 'zz-other' -Argument 'third'))
$null = $fake.Respond((New-FakeRequest -Command 'zz-two' -Argument 'fourth'))

# Assert
Assert-Equal -Expected @('first', 'second', 'third', 'fourth') `
    -Actual @($fake.Calls.ToArray() | ForEach-Object { $_.Arguments[0] }) `
    -Message 'Calls to every command are recorded in the order they arrived'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(
    @{ Command = 'zz-tool'; Output = 'one' }
    @{ Command = 'zz-tool'; Output = 'two' }
)

# Act
$first = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$second = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$third = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected @('one', 'two', 'two') -Actual @($first['Output'], $second['Output'], $third['Output']) `
    -Message 'Fakes of one command answer in the order listed, and the last one repeats'
Assert-Equal -Expected 3 -Actual $fake.Calls.Count -Message 'and every call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(
    @{ Command = 'gh'; Output = 'gh1' }
    @{ Command = 'git'; Output = 'git1' }
    @{ Command = 'gh'; Output = 'gh2' }
)

# Act
$given = foreach ($called in 'gh', 'git', 'gh', 'gh', 'git') {
    $fake.Respond((New-FakeRequest -Command $called))['Output']
}

# Assert
Assert-Equal -Expected @('gh1', 'git1', 'gh2', 'gh2', 'git1') -Actual @($given) `
    -Message 'Each command works through its own fakes, whatever else is called in between'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(
    @{ Command = 'zz-tool'; Output = 'upper' }
    @{ Command = 'ZZ-TOOL'; Output = 'lower' }
)

# Act
$first = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$second = $fake.Respond((New-FakeRequest -Command 'Zz-Tool'))

# Assert
Assert-Equal -Expected @('upper', 'lower') -Actual @($first['Output'], $second['Output']) `
    -Message 'Fakes that differ only in case are fakes of one command'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool' })

# Act
$answer = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected @{} -Actual $answer -Message 'A fake with only a Command answers with an empty dictionary'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(
    @{ Command = 'zz-tool'; Output = 'x'; ErrorOutput = 'e'; ExitCode = 3; Started = $true; TimedOut = $false }
)

# Act
$answer = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected @{ Output = 'x'; ErrorOutput = 'e'; ExitCode = 3; Started = $true; TimedOut = $false } `
    -Actual $answer -Message 'The answer holds what the fake gave, and not its Command'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool'; Output = 'x' })

# Act
$first = $fake.Respond((New-FakeRequest -Command 'zz-tool'))
$first['Output'] = 'changed'
$second = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected 'x' -Actual $second['Output'] `
    -Message 'Each call gets its own copy of the answer, so changing one leaves the next alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$entry = @{ Command = 'zz-tool'; Output = 'x' }
$fake = New-FakeCommandLineForTest -Fake @($entry)

# Act
$entry['Output'] = 'changed'
$entry['Command'] = 'zz-other'
$answer = $fake.Respond((New-FakeRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected 'x' -Actual $answer['Output'] `
    -Message 'Changing a fake''s entry after the fact changes neither its answer nor its command'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @(@{ Command = 'zz-tool'; ExitCode = 9; Started = $false })

# Act
$answer = $fake.Respond((New-FakeRequest -Command 'zz-tool' -Argument 'x'))

# Assert
Assert-Equal -Expected $false -Actual $answer['Started'] -Message 'A fake of a command that did not start answers so'
Assert-Equal -Expected 1 -Actual $fake.Calls.Count -Message 'and a call is recorded whatever the answer is'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeCommandLineForTest -Fake @()

# Act / Assert
Assert-That -Condition ($fake.Calls -is [ConcurrentQueue[object]]) -Message 'The calls are kept in a queue'
Assert-Equal -Expected 0 -Actual $fake.Calls.Count -Message 'that starts empty'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$fake = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $claimed = $fake.Claim($slot)
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-Equal -Expected $true -Actual $claimed -Message 'Claiming an empty slot succeeds'
Assert-That -Condition ([object]::ReferenceEquals($held, $fake)) -Message 'and puts the fake in the slot'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$first = New-FakeCommandLineForTest -Fake @()
$second = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $null = $first.Claim($slot)
    $claimed = $second.Claim($slot)
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-Equal -Expected $false -Actual $claimed -Message 'Claiming a slot that holds a fake fails'
Assert-That -Condition ([object]::ReferenceEquals($held, $first)) -Message 'and leaves the first fake in it'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$fake = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $null = $fake.Claim($slot)
    $fake.Release()
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-Equal -Expected $null -Actual $held -Message 'Releasing a fake that holds the slot empties it'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$first = New-FakeCommandLineForTest -Fake @()
$second = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $null = $first.Claim($slot)
    $first.Release()
    $null = $second.Claim($slot)
    $first.Release()
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-That -Condition ([object]::ReferenceEquals($held, $second)) `
    -Message 'Releasing a fake a second time leaves the fake that took the slot since'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$holder = New-FakeCommandLineForTest -Fake @()
$never = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $null = $holder.Claim($slot)
    $never.Release()
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-That -Condition ([object]::ReferenceEquals($held, $holder)) `
    -Message 'A fake that never claimed a slot releases nothing'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$slot = "zz-slot-$([guid]::NewGuid().ToString('N'))"
$first = New-FakeCommandLineForTest -Fake @()
$second = New-FakeCommandLineForTest -Fake @()

# Act
try {
    $null = $first.Claim($slot)
    $null = $second.Claim($slot)
    $second.Release()
    $held = $domain.GetData($slot)
}
finally {
    $domain.SetData($slot, $null)
}

# Assert
Assert-That -Condition ([object]::ReferenceEquals($held, $first)) `
    -Message 'A fake whose claim was refused releases nothing of the one that holds the slot'

exit (Complete-TestRun)
