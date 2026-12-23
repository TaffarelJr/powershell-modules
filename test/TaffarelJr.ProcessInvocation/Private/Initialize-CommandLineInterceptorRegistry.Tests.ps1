#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$slot = 'TaffarelJr.ProcessInvocation.CommandLineInterceptors.v1'

#───────────────────────────────────────────────────────────────────────────────
# Act
$declared = $module.PrivateData['CommandLineInterceptorSlot']

# Assert
Assert-Equal -Expected $slot -Actual $declared -Message 'The manifest names the slot a test kit fills'

#───────────────────────────────────────────────────────────────────────────────
# Act
$registry = & $module { Initialize-CommandLineInterceptorRegistry }

# Assert
Assert-That -Condition ($registry -is [LinkedList[object]]) -Message 'The registry is one list, not its elements'
Assert-Equal -Expected 0 -Actual $registry.Count -Message 'and nothing is registered by default'

#───────────────────────────────────────────────────────────────────────────────
# Act
$again = & $module { Initialize-CommandLineInterceptorRegistry }

# Assert
Assert-That -Condition ([object]::ReferenceEquals($registry, $again)) `
    -Message 'A second call returns the list the first made'

#───────────────────────────────────────────────────────────────────────────────
# Act
$kept = & $module { Write-Output -InputObject $script:CommandLineInterceptors -NoEnumerate }

# Assert
Assert-That -Condition ([object]::ReferenceEquals($registry, $kept)) -Message 'The module keeps that list for its calls'

#───────────────────────────────────────────────────────────────────────────────
# Act
$shared = [AppDomain]::CurrentDomain.GetData($slot)

# Assert
Assert-That -Condition ([object]::ReferenceEquals($registry, $shared)) `
    -Message 'and it is the one in the process-wide slot'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
[AppDomain]::CurrentDomain.SetData($slot, $null)
try {
    # Act
    $created = & $module { Initialize-CommandLineInterceptorRegistry }
}
finally {
    [AppDomain]::CurrentDomain.SetData($slot, $registry)
}

# Assert
Assert-That -Condition (-not [object]::ReferenceEquals($registry, $created)) -Message 'An empty slot gets a new list'
Assert-Equal -Expected 0 -Actual $created.Count -Message 'which is empty'

exit (Complete-TestRun)
