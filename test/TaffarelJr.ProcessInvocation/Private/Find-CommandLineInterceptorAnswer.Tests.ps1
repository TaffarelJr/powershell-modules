#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
. (Join-Path $PSScriptRoot '..' 'ProcessInvocationTestHelper.ps1')
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$request = [PSCustomObject]@{ Command = 'zz-tool' }
$find = { & $module { param($Request) Find-CommandLineInterceptorAnswer -Request $Request } $request }

#───────────────────────────────────────────────────────────────────────────────
# Act
$answer = & $find

# Assert
Assert-Equal -Expected $null -Actual $answer -Message 'With no interceptor there is no answer'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'only' } } -ScriptBlock { & $find }

# Assert
Assert-Equal -Expected 'only' -Actual $run.Output[0]['Output'] `
    -Message 'An interceptor''s answer is returned as it gave it'
Assert-That -Condition ([object]::ReferenceEquals($request, $run.Requests[0])) `
    -Message 'and it was given the request itself'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'older' } } -ScriptBlock {
    Use-CommandLineInterceptor -Respond { @{ Output = 'newer' } } -ScriptBlock { & $find }
}
$inner = $run.Output[0]

# Assert
Assert-Equal -Expected 'newer' -Actual $inner.Output[0]['Output'] -Message 'The newest interceptor is asked first'
Assert-Equal -Expected 0 -Actual $run.Requests.Count -Message 'and the older one is not asked once it has answered'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{ Output = 'older' } } -ScriptBlock {
    Use-CommandLineInterceptor -Respond { $null } -ScriptBlock { & $find }
}
$inner = $run.Output[0]

# Assert
Assert-Equal -Expected 1 -Actual $inner.Requests.Count -Message 'The newest interceptor is asked, and declines'
Assert-Equal -Expected 'older' -Actual $inner.Output[0]['Output'] -Message 'so the next one answers'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { $null } -ScriptBlock {
    Use-CommandLineInterceptor -Respond { $null } -ScriptBlock { & $find }
}
$inner = $run.Output[0]

# Assert
Assert-Equal -Expected @() -Actual $inner.Output -Message 'When every interceptor declines there is no answer'
Assert-Equal -Expected 1 -Actual $run.Requests.Count -Message 'and each was asked'

#───────────────────────────────────────────────────────────────────────────────
# Act
$run = Use-CommandLineInterceptor -Respond { @{} } -ScriptBlock { & $find }

# Assert
Assert-Equal -Expected 1 -Actual $run.Output.Count -Message 'An empty dictionary is an answer, not a decline'

#───────────────────────────────────────────────────────────────────────────────
# Act / Assert
Assert-Throws -ScriptBlock {
    Use-CommandLineInterceptor -Respond { throw 'SENTINEL_FAILURE' } -ScriptBlock { & $find }
} -MessageLike '*SENTINEL_FAILURE*' -Message 'An exception an interceptor throws reaches the caller'

exit (Complete-TestRun)
