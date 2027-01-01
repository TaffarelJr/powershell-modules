#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$secret = 'SENTINEL_SECRET_123'
$notStartedMessage = {
    param($Reason, $Mask)
    $result = @{ Started = $false; ExitCode = 127; Output = [string[]]@(); ErrorOutput = [string[]]$Reason }
    Get-CommandLineFailureMessage -Activity 'Probing' -Command 'zz-tool' -Result $result -Mask $Mask
}
$failedMessage = {
    param($Output, $ErrorOutput)
    $result = @{
        Started     = $true
        ExitCode    = 3
        Output      = [string[]]$Output
        ErrorOutput = [string[]]$ErrorOutput
        TimedOut    = $false
    }
    Get-CommandLineFailureMessage -Activity 'Probing' -Command 'zz-tool' -Result $result
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'both'; Output = @('o1', 'o2'); ErrorOutput = @('e'); Expected = "`no1`no2`ne" }
    @{ Name = 'neither'; Output = @(); ErrorOutput = @(); Expected = '' }
    @{ Name = 'stderr only'; Output = @(); ErrorOutput = @('e'); Expected = "`ne" }
    @{ Name = 'stdout only'; Output = @('o'); ErrorOutput = @(); Expected = "`no" }
)
foreach ($row in $rows) {
    # Act / Assert
    Assert-Equal -Expected "Probing failed: zz-tool (exit 3)$($row.Expected)" `
        -Actual (& $module $failedMessage $row.Output $row.ErrorOutput) `
        -Message "A failure that printed to $($row.Name) shows it, stdout before stderr"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$message = & $module $notStartedMessage @('not found') $null

# Assert
Assert-Equal -Expected 'Probing failed: could not run zz-tool (not found)' -Actual $message `
    -Message 'A command that did not start is reported with its reason'

#───────────────────────────────────────────────────────────────────────────────
# Act
$message = & $module $notStartedMessage @('first reason', 'second reason') $null

# Assert
Assert-Equal -Expected 'Probing failed: could not run zz-tool (first reason second reason)' -Actual $message `
    -Message 'A reason of several lines is reported whole, the lines joined by a space'

#───────────────────────────────────────────────────────────────────────────────
# Act
$message = & $module $notStartedMessage @('first reason', '', 'second reason') $null

# Assert
Assert-Equal -Expected 'Probing failed: could not run zz-tool (first reason second reason)' -Actual $message `
    -Message 'and an empty line adds nothing'

#───────────────────────────────────────────────────────────────────────────────
# Act
$message = & $module $notStartedMessage @('first reason', "key is $secret") @($secret)

# Assert
Assert-Equal -Expected $false -Actual $message.Contains($secret) `
    -Message 'A -Mask value is hidden in every line of the reason'
Assert-Equal -Expected $true -Actual $message.Contains('first reason') -Message 'and the rest of the reason stays'

#───────────────────────────────────────────────────────────────────────────────
# Act
$message = & $module $notStartedMessage @('first reason', 'see https://user:SENTINEL_PASSWORD_456@h.example/o/r') $null

# Assert
Assert-Equal -Expected $false -Actual $message.Contains('SENTINEL_PASSWORD_456') `
    -Message 'A credential in a URL is hidden in every line of the reason'
Assert-Equal -Expected $true -Actual $message.Contains('h.example/o/r') -Message 'and the rest of the URL stays'

exit (Complete-TestRun)
