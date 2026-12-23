#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$registry = [AppDomain]::CurrentDomain.GetData($module.PrivateData['CommandLineInterceptorSlot'])

#───────────────────────────────────────────────────────────────────────────────
# Act
$snapshot = @(& $module { Get-CommandLineInterceptorSnapshot })

# Assert
Assert-Equal -Expected @() -Actual $snapshot -Message 'With nothing registered the snapshot is empty'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$nodes = @($registry.AddFirst('older'), $registry.AddFirst('newer'))
try {
    # Act
    $snapshot = @(& $module { Get-CommandLineInterceptorSnapshot })
}
finally {
    foreach ($node in $nodes) {
        $registry.Remove([LinkedListNode[object]]$node)
    }
}

# Assert
Assert-Equal -Expected @('newer', 'older') -Actual $snapshot -Message 'The snapshot lists the interceptors newest first'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$node = $registry.AddFirst('only')
$snapshot = @(& $module { Get-CommandLineInterceptorSnapshot })

# Act
$registry.Remove([LinkedListNode[object]]$node)

# Assert
Assert-Equal -Expected @('only') -Actual $snapshot `
    -Message 'A snapshot is a copy: removing an interceptor afterwards does not change it'

exit (Complete-TestRun)
