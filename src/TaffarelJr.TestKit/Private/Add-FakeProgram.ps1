using namespace System.Collections
using namespace System.Collections.Generic

function Add-FakeProgram {
    <#
    .SYNOPSIS
        Puts a program's fake where TaffarelJr.ProcessInvocation asks for it.
    .DESCRIPTION
        Not exported. Refuses when a loaded ProcessInvocation does not read the
        list of fakes (Assert-EveryProcessInvocationCopyReadsTheInterceptorSlot)
        or when no ProcessInvocation has created the list. Checks the answers,
        then registers a FakeProgram, which answers the calls to the program
        from then on, newest fake first.
    .PARAMETER Name
        The program, as the caller named it.
    .PARAMETER Answer
        One dictionary for each call, in order.
    .OUTPUTS
        A hashtable with Calls, the queue of call records, and Remove, a script
        block that takes this fake out of the list again and leaves any other
        fake of the same program where it was.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [IDictionary[]]$Answer
    )

    Assert-EveryProcessInvocationCopyReadsTheInterceptorSlot

    $registry = [AppDomain]::CurrentDomain.GetData($script:CommandLineInterceptorSlot)
    if ($registry -isnot [LinkedList[object]]) {
        throw 'No loaded TaffarelJr.ProcessInvocation can fake a command: import version 0.2.0 or later first.'
    }

    $allowed = 'ErrorOutput', 'ExitCode', 'Output', 'Started', 'TimedOut'
    $answers = @(foreach ($item in $Answer) {
            $copy = @{}
            foreach ($field in $item.PSBase.Keys) {
                if ($field -notin $allowed) {
                    throw "An answer has the key '$field', which is not one of: $($allowed -join ', ')."
                }

                $copy[$field] = $item[$field]
            }

            if ($copy.ContainsKey('ExitCode') -and $copy['ExitCode'] -isnot [int]) {
                throw 'An answer''s ExitCode must be an integer.'
            }

            foreach ($flag in 'Started', 'TimedOut') {
                if ($copy.ContainsKey($flag) -and $copy[$flag] -isnot [bool]) {
                    throw "An answer's $flag must be `$true or `$false."
                }
            }

            $copy
        })

    $fake = [FakeProgram]::new($Name, $answers)
    $fake.Register($registry)

    return @{
        Calls  = $fake.Calls
        Remove = { $fake.Unregister() }.GetNewClosure()
    }
}
