#Requires -Version 7.6

using namespace System.Collections.Generic

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$newRequest = {
    param($Parameters)
    New-CommandLineRequest @Parameters
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$request = & $module $newRequest @{ Command = 'zz-tool' }

# Assert
Assert-Equal -Expected 'zz-tool' -Actual $request.Command -Message 'The command is as the caller gave it'
Assert-Equal -Expected @() -Actual $request.Arguments -Message 'a call with no arguments has none'
Assert-Equal -Expected $null -Actual $request.StdIn -Message 'StdIn is $null when the call gave none'
Assert-Equal -Expected $null -Actual $request.WorkingDirectory -Message 'and so is WorkingDirectory'
Assert-Equal -Expected $null -Actual $request.Environment -Message 'and Environment'
Assert-Equal -Expected $null -Actual $request.TimeoutSeconds -Message 'and TimeoutSeconds'
Assert-Equal -Expected $null -Actual $request.PSObject.Properties['Kind'] `
    -Message 'and says nothing of the kind of command'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$parameters = @{
    Command          = 'zz-tool'
    Arguments        = 'one', '', 'two'
    StdIn            = ''
    WorkingDirectory = [System.IO.Path]::GetTempPath()
    Environment      = @{ ZZ_ONE = '1' }
    TimeoutSeconds   = 7
}

# Act
$request = & $module $newRequest $parameters

# Assert
Assert-Equal -Expected @('one', '', 'two') -Actual $request.Arguments `
    -Message 'The arguments are kept, an empty one too'
Assert-Equal -Expected '' -Actual $request.StdIn -Message 'an empty StdIn is given, not absent'
Assert-Equal -Expected $parameters.WorkingDirectory -Actual $request.WorkingDirectory `
    -Message 'the working directory is kept'
Assert-Equal -Expected @{ ZZ_ONE = '1' } -Actual $request.Environment -Message 'the environment is kept'
Assert-Equal -Expected 7 -Actual $request.TimeoutSeconds -Message 'and so is the timeout'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$arguments = [string[]]('one', 'two')

# Act
$request = & $module $newRequest @{ Command = 'zz-tool'; Arguments = $arguments }
$request.Arguments[0] = 'changed'

# Assert
Assert-Equal -Expected 'one' -Actual $arguments[0] `
    -Message 'Changing the request''s arguments leaves the caller''s alone'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$environment = @{ ZZ_ONE = '1' }

# Act
$request = & $module $newRequest @{ Command = 'zz-tool'; Environment = $environment }
$request.Environment['ZZ_ONE'] = 'changed'

# Assert
Assert-Equal -Expected '1' -Actual $environment['ZZ_ONE'] `
    -Message 'Changing the request''s environment leaves the caller''s alone'

#───────────────────────────────────────────────────────────────────────────────
# Act
$request = & $module $newRequest @{ Command = 'zz-tool'; Environment = @{} }

# Assert
Assert-That -Condition ($null -ne $request.Environment) -Message 'An empty environment is given, not absent'
Assert-Equal -Expected 0 -Actual $request.Environment.Count -Message 'and has no variables'

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Name = 'Count'; Value = 'c' }
    @{ Name = 'Keys'; Value = 'k' }
    @{ Name = 'Values'; Value = 'v' }
)
foreach ($row in $rows) {
    # Arrange
    $environment = @{ $row.Name = $row.Value; ZZ_OTHER = 'o' }

    # Act
    $request = & $module $newRequest @{ Command = 'zz-tool'; Environment = $environment }

    # Assert
    Assert-Equal -Expected $row.Value -Actual $request.Environment[$row.Name] `
        -Message "A variable named $($row.Name) is copied with its value"
    Assert-Equal -Expected 'o' -Actual $request.Environment['ZZ_OTHER'] `
        -Message "and does not hide the others, as $($row.Name) did"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$request = & $module $newRequest @{ Command = 'zz-tool'; Environment = [ordered]@{ B = '2'; A = '1' } }

# Assert
Assert-Equal -Expected @('1', '2') -Actual @($request.Environment['A'], $request.Environment['B']) `
    -Message 'An ordered dictionary is copied as well'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$environment = [Dictionary[string, string]]::new()
$environment['zz_one'] = '1'
$environment['ZZ_ONE'] = '2'
$systemTellsThemApart = -not $IsWindows

# Act
$request = & $module $newRequest @{ Command = 'zz-tool'; Environment = $environment }

# Assert
Assert-Equal -Expected $systemTellsThemApart -Actual ($request.Environment.Count -eq 2) `
    -Message 'Names that differ in case alone are two variables only where the system says so'

exit (Complete-TestRun)
