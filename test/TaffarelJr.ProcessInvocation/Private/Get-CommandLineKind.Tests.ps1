#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$byName = {
    param($Name)
    Get-CommandLineKind -Name $Name
}
$byResolved = {
    param($Resolved)
    Get-CommandLineKind -Resolved $Resolved
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'gh' }
    @{ Name = 'gh.exe' }
    @{ Name = '/usr/bin/gh' }
    @{ Name = 'python3.12' }
    @{ Name = 'Get-Thing' }
)
foreach ($row in $rows) {
    # Act
    $kind = & $module $byName $row.Name

    # Assert
    Assert-Equal -Expected 'Program' -Actual $kind -Message "The name $($row.Name) is a program"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$kind = & $module $byResolved $null

# Assert
Assert-Equal -Expected 'Other' -Actual $kind `
    -Message 'A command that was not found is neither a program nor a batch file'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$cmdlet = Get-Command -Name Get-ChildItem -CommandType Cmdlet

# Act
$kind = & $module $byResolved $cmdlet

# Assert
Assert-Equal -Expected 'Other' -Actual $kind -Message 'A cmdlet is Other'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$pwsh = Get-Command -Name pwsh -CommandType Application | Select-Object -First 1

# Act
$kind = & $module $byResolved $pwsh

# Assert
Assert-Equal -Expected 'Program' -Actual $kind -Message 'An application is a program'

exit (Complete-TestRun)
