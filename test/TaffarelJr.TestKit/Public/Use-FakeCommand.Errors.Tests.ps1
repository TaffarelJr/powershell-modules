#Requires -Version 7.6

using namespace System.Collections.Concurrent

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulePath = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.TestKit' 'TaffarelJr.TestKit.psd1'
Import-Module $modulePath
$slot = 'TaffarelJr.ProcessInvocation.Fakes.v1'
$comparer = [StringComparer]::OrdinalIgnoreCase
$table = [ConcurrentDictionary[string, object]]::new($comparer)
[AppDomain]::CurrentDomain.SetData($slot, $table)
$script:ran = $false

#───────────────────────────────────────────────────────────────────────────────
# Arrange
[AppDomain]::CurrentDomain.SetData($slot, $null)

# Act / Assert
try {
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { $script:ran = $true } } `
        -MessageLike '*TaffarelJr.ProcessInvocation*0.2.0*' `
        -Message 'Without a ProcessInvocation that can fake, the command is refused and says which version is needed'
}
finally {
    [AppDomain]::CurrentDomain.SetData($slot, $table)
}

Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run, so the real program cannot'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
[AppDomain]::CurrentDomain.SetData($slot, @{})

# Act / Assert
try {
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -ScriptBlock { } } `
        -MessageLike '*0.2.0*' -Message 'A slot that holds something else is refused the same way'
}
finally {
    [AppDomain]::CurrentDomain.SetData($slot, $table)
}

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
$misspelled = @{ Outpt = 'x' }
Assert-Throws -ScriptBlock {
    Use-FakeCommand -Name 'zz-tool' -Answer $misspelled -ScriptBlock { $script:ran = $true }
} -MessageLike @("*'Outpt'*", '*ErrorOutput, ExitCode, Output, Started, TimedOut*') `
    -Message 'An answer with a key that is not one of the five is refused, naming the key and the five'
Assert-Equal -Expected 0 -Actual $table.Count -Message 'and nothing is put in the table'
Assert-Equal -Expected $false -Actual $script:ran -Message 'and the block does not run'

#───────────────────────────────────────────────────────────────────────────────
$refusals = @(
    @{ Name = 'a bad flag'; Answer = @{ TimedOut = 'yes' }; Pattern = '*TimedOut must be*' }
    @{ Name = 'an ExitCode that is text'; Answer = @{ ExitCode = '1' }; Pattern = '*ExitCode must be an integer*' }
    @{ Name = 'a Started that is a number'; Answer = @{ Started = 0 }; Pattern = '*Started must be*' }
)
foreach ($refusal in $refusals) {
    # Act / Assert
    Assert-Throws -ScriptBlock { Use-FakeCommand -Name 'zz-tool' -Answer $refusal.Answer -ScriptBlock { } } `
        -MessageLike $refusal.Pattern -Message "$($refusal.Name) is refused"
}

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock { Use-FakeCommand -Name ' ' -ScriptBlock { } } `
    -MessageLike '*cannot be blank*' -Message 'A blank program name is refused'

exit (Complete-TestRun)
