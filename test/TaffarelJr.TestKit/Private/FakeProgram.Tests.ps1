#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'TestKitTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.TestKit
$keyOf = { param($program) [FakeProgram]::KeyOf($program) }
$here = [System.IO.Path]::GetTempPath()

#───────────────────────────────────────────────────────────────────────────────
$keys = @(
    @{ Case = 'a bare name'; Program = 'gh'; Key = 'gh' }
    @{ Case = 'a name in capitals with .EXE'; Program = 'GH.EXE'; Key = 'GH' }
    @{ Case = 'a full path'; Program = (Join-Path $here 'bin' 'gh.cmd'); Key = 'gh' }
    @{ Case = 'a name with .bat'; Program = 'gh.bat'; Key = 'gh' }
    @{ Case = 'a name with .com'; Program = 'gh.com'; Key = 'gh' }
    @{ Case = 'a name with .exe twice'; Program = 'gh.exe.exe'; Key = 'gh.exe' }
    @{ Case = 'a dotted version'; Program = 'python3.12'; Key = 'python3.12' }
    @{ Case = 'a name that starts with a dot'; Program = '.tool'; Key = '.tool' }
    @{ Case = 'a script'; Program = 'tool.ps1'; Key = 'tool.ps1' }
)
foreach ($row in $keys) {
    # Act / Assert
    Assert-Equal -Expected $row.Key -Actual (& $module $keyOf $row.Program) -Message "The key of $($row.Case)"
}

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$answer = $fake.Respond((New-InterceptorRequest -Command 'zz-other'))

# Assert
Assert-Equal -Expected $null -Actual $answer -Message 'A call to another program is declined'
Assert-Equal -Expected 0 -Actual $fake.Calls.Count -Message 'and is not recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'
$program = Join-Path $here 'bin' 'zz-tool.exe'

# Act
$null = $fake.Respond((New-InterceptorRequest -Command $program -Argument 'pr', 'list', ''))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected $program -Actual $record.Command -Message 'The call records the command as the caller gave it'
Assert-Equal -Expected @('pr', 'list', '') -Actual $record.Arguments -Message 'and each argument, an empty one too'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$null = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected $null -Actual $record.StdIn -Message 'A call that gave no stdin records $null for it'
Assert-Equal -Expected $null -Actual $record.WorkingDirectory -Message 'and none for the working directory'
Assert-Equal -Expected $null -Actual $record.Environment -Message 'and none for the environment'
Assert-Equal -Expected $null -Actual $record.TimeoutSeconds -Message 'and none for the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'
$variables = @{ ZZ_ONE = 'sentinel' }
$arguments = [string[]]@('x')
$request = New-InterceptorRequest -Command 'zz-tool' -Argument $arguments -StdIn '' -WorkingDirectory $here `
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
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$null = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))
$record = $fake.Calls.ToArray()[0]

# Assert
Assert-Equal -Expected @('Arguments', 'Command', 'Environment', 'StdIn', 'TimeoutSeconds', 'WorkingDirectory') `
    -Actual @($record.PSObject.Properties.Name | Sort-Object) -Message 'A record has these six fields and no more'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$null = $fake.Respond((New-InterceptorRequest -Command 'zz-tool' -Argument 'first'))
$null = $fake.Respond((New-InterceptorRequest -Command 'zz-tool' -Argument 'second'))
$null = $fake.Respond((New-InterceptorRequest -Command 'zz-tool' -Argument 'third'))

# Assert
Assert-Equal -Expected @('first', 'second', 'third') `
    -Actual @($fake.Calls.ToArray() | ForEach-Object { $_.Arguments[0] }) `
    -Message 'Calls are recorded in the order they arrived'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool' -Answer @{ Output = 'one' }, @{ Output = 'two' }

# Act
$first = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))
$second = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))
$third = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected @('one', 'two', 'two') -Actual @($first['Output'], $second['Output'], $third['Output']) `
    -Message 'Answers are used in order, and the last one repeats'
Assert-Equal -Expected 3 -Actual $fake.Calls.Count -Message 'and every call is recorded'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$answer = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected @{} -Actual $answer -Message 'With no answers a call is answered with an empty dictionary'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool' -Answer @{ Output = 'x' }

# Act
$first = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))
$first['Output'] = 'changed'
$second = $fake.Respond((New-InterceptorRequest -Command 'zz-tool'))

# Assert
Assert-Equal -Expected 'x' -Actual $second['Output'] `
    -Message 'Each call gets its own copy of the answer, so changing one leaves the next alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool' -Answer @{ ExitCode = 9; Started = $false }

# Act
$answer = $fake.Respond((New-InterceptorRequest -Command 'zz-tool' -Argument 'x'))

# Assert
Assert-Equal -Expected $false -Actual $answer['Started'] -Message 'A command that did not start is answered'
Assert-Equal -Expected 1 -Actual $fake.Calls.Count -Message 'and a call is recorded whatever the answer is'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$list = [LinkedList[object]]::new()
$older = New-FakeProgramForTest -Name 'zz-tool' -Answer @{ Output = 'older' }
$newer = New-FakeProgramForTest -Name 'zz-tool' -Answer @{ Output = 'newer' }

# Act
$older.Register($list)
$newer.Register($list)

# Assert
Assert-Equal -Expected 2 -Actual $list.Count -Message 'Registering puts the fake in the list'
Assert-That -Condition ([object]::ReferenceEquals($list.First.Value, $newer)) -Message 'and the newest fake first'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$list = [LinkedList[object]]::new()
$older = New-FakeProgramForTest -Name 'zz-tool'
$newer = New-FakeProgramForTest -Name 'zz-tool'
$older.Register($list)
$newer.Register($list)

# Act
$older.Unregister()

# Assert
Assert-Equal -Expected 1 -Actual $list.Count -Message 'Unregistering the older fake first takes out only that one'
Assert-That -Condition ([object]::ReferenceEquals($list.First.Value, $newer)) `
    -Message 'and leaves the newer one in place'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$list = [LinkedList[object]]::new()
$fake = New-FakeProgramForTest -Name 'zz-tool'
$fake.Register($list)
$fake.Unregister()

# Act
$fake.Unregister()

# Assert
Assert-Equal -Expected 0 -Actual $list.Count -Message 'Unregistering again changes nothing'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$fake = New-FakeProgramForTest -Name 'zz-tool'

# Act
$fake.Unregister()

# Assert
Assert-Equal -Expected 0 -Actual $fake.Calls.Count `
    -Message 'A fake that was never registered unregisters without an error'

exit (Complete-TestRun)
