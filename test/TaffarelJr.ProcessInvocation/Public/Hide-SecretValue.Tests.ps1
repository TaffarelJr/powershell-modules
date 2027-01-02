#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Case = 'every occurrence of a value'; Text = 'abcd x abcd'; Mask = 'abcd'; Expected = '*** x ***' }
    @{ Case = 'each of several values'; Text = 'one1 two2'; Mask = 'one1', 'two2'; Expected = '*** ***' }
    @{ Case = 'a value that holds another, whole'; Text = 'secret99'; Mask = 'secret', 'secret99'; Expected = '***' }
    @{ Case = 'a value holding pattern characters'; Text = 'a.*b axxb'; Mask = 'a.*b'; Expected = '*** axxb' }
)
foreach ($row in $rows) {
    # Act / Assert
    Assert-Equal -Expected $row.Expected -Actual (Hide-SecretValue -Text $row.Text -Mask $row.Mask) `
        -Message "It hides $($row.Case)"
}

#───────────────────────────────────────────────────────────────────────────────
$rows = @(
    @{ Case = 'a value of fewer than four characters'; Mask = 'abc' }
    @{ Case = 'a value in another case'; Mask = 'ABCD' }
    @{ Case = 'an empty list'; Mask = @() }
    @{ Case = 'an empty value'; Mask = '' }
    @{ Case = 'no value'; Mask = $null }
)
foreach ($row in $rows) {
    # Act / Assert
    Assert-Equal -Expected 'abcd' -Actual (Hide-SecretValue -Text 'abcd' -Mask $row.Mask) `
        -Message "Given $($row.Case), it leaves the text as it is"
}

#───────────────────────────────────────────────────────────────────────────────
# Act
$lines = @('a SENTINEL', '', 'b' | Hide-SecretValue -Mask 'SENTINEL')

# Assert
Assert-Equal -Expected @('a ***', '', 'b') -Actual $lines -Message 'Piped lines are hidden one at a time'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Equal -Expected '' -Actual (Hide-SecretValue -Text $null -Mask 'SENTINEL') -Message 'No text gives empty text'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$secure = [securestring]::new()

# Act / Assert
Assert-Throws -ScriptBlock { Hide-SecretValue -Text 'SENTINEL' -Mask $secure } -MessageLike '*SecureString*' `
    -Message 'A SecureString is refused, since it would hide only its type name'

exit (Complete-TestRun)
