using namespace System.Collections.Generic
using namespace System.Threading

function Initialize-CommandLineInterceptorRegistry {
    <#
    .SYNOPSIS
        Returns the process-wide list of command line interceptors, creating
        it first when it does not exist.
    .DESCRIPTION
        Not exported. An interceptor is any object with a Respond method that
        takes the request of a command line and returns an answer, a dictionary,
        or $null to let the next one try. A test double is one: a call goes to
        the interceptors, newest first, before any command is looked for, and
        the first answer is the call's result.

        The list lives in the AppDomain, because every runspace that imports
        this module gets module state of its own, and a test fakes a command for
        all of them, the workers that code under test starts included. It is
        created under a lock so two runspaces arriving together cannot each
        create one. Whoever adds or removes an interceptor, and every call that
        reads the list, locks the list itself.

        The slot's name is PrivateData.CommandLineInterceptorSlot in this
        module's manifest, so a test kit can ask each loaded copy of the module
        which slot it reads, and refuse when one does not read the slot it
        fills. It ends in the version of the list's shape, because two copies of
        this module in one process share the slot.
    .OUTPUTS
        The list, a LinkedList of objects, written without unrolling it.
    #>
    [CmdletBinding()]
    [OutputType([LinkedList[object]])]
    param()

    $slot = $ExecutionContext.SessionState.Module.PrivateData['CommandLineInterceptorSlot']
    $domain = [AppDomain]::CurrentDomain
    $registry = $domain.GetData($slot)
    if ($null -eq $registry) {
        [Monitor]::Enter($domain)
        try {
            $registry = $domain.GetData($slot)
            if ($null -eq $registry) {
                $registry = [LinkedList[object]]::new()
                $domain.SetData($slot, $registry)
            }
        }
        finally {
            [Monitor]::Exit($domain)
        }
    }

    Write-Output -InputObject $registry -NoEnumerate
}
