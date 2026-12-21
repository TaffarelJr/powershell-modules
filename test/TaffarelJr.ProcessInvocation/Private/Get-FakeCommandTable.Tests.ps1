#Requires -Version 7.6

using namespace System.Collections.Concurrent

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$slot = 'TaffarelJr.ProcessInvocation.Fakes.v1'

#───────────────────────────────────────────────────────────────────────────────
# Act
$stored = [AppDomain]::CurrentDomain.GetData($slot)

# Assert
Assert-That -Condition ($stored -is [ConcurrentDictionary[string, object]]) `
    -Message 'Importing the module creates the table, before any call asks for it'

#───────────────────────────────────────────────────────────────────────────────
# Act
$first = & $module { Get-FakeCommandTable }
$second = & $module { Get-FakeCommandTable }

# Assert
Assert-That -Condition ([object]::ReferenceEquals($first, $second)) -Message 'Every call returns the same table'
Assert-That -Condition ([object]::ReferenceEquals($first, $stored)) `
    -Message 'and it is the one stored in the AppDomain under the versioned name'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$entry = @{ Answers = @(); Calls = [ConcurrentQueue[object]]::new(); Next = 0 }
$first['Zz-Tool'] = $entry

# Act
$found = $null
$read = $first.TryGetValue('zz-TOOL', [ref]$found)
$null = $first.TryRemove('Zz-Tool', [ref]$found)

# Assert
Assert-That -Condition $read -Message 'A name is found whatever its case'

#───────────────────────────────────────────────────────────────────────────────
# Act
Import-Module $modulePath -Force
$again = & (Get-Module -Name TaffarelJr.ProcessInvocation) { Get-FakeCommandTable }

# Assert
Assert-That -Condition ([object]::ReferenceEquals($first, $again)) `
    -Message 'Importing the module again keeps the table, and what a test put in it'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$shell = [powershell]::Create()
try {
    $null = $shell.AddScript("[AppDomain]::CurrentDomain.GetData('$slot')")

    # Act
    $seen = $shell.Invoke()
}
finally {
    $shell.Dispose()
}

# Assert
Assert-That -Condition ([object]::ReferenceEquals($first, $seen[0].PSObject.BaseObject)) `
    -Message 'Another runspace in the process sees the same table'

exit (Complete-TestRun)
