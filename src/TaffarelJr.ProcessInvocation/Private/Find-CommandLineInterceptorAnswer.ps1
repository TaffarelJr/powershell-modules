function Find-CommandLineInterceptorAnswer {
    <#
    .SYNOPSIS
        Asks the interceptors, newest first, to answer a request, and returns
        the first answer, or nothing when every one declines.
    .DESCRIPTION
        Not exported. An exception an interceptor throws reaches the caller, as
        an exception of its own and not as a command that could not start.
    .PARAMETER Request
        The request, as New-CommandLineRequest makes it.
    .OUTPUTS
        What the first interceptor that answered returned.
    #>
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Request
    )

    foreach ($interceptor in @(Get-CommandLineInterceptorSnapshot)) {
        $answer = $interceptor.Respond($Request)
        if ($null -ne $answer) {
            return $answer
        }
    }
}
