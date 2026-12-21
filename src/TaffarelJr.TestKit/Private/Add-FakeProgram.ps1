using namespace System.Collections
using namespace System.Collections.Concurrent
using namespace System.IO

function Add-FakeProgram {
    <#
    .SYNOPSIS
        Puts a program's answers where TaffarelJr.ProcessInvocation reads them.
    .DESCRIPTION
        Not exported. Checks the answers, then sets the entry for the program in
        the process-wide table that ProcessInvocation 0.2.0 or later creates,
        and refuses when no loaded ProcessInvocation has created it.
    .PARAMETER Name
        The program, as the caller named it.
    .PARAMETER Answer
        One dictionary for each call, in order.
    .OUTPUTS
        A hashtable with Calls, the queue of call records, and Remove, a script
        block that puts back the entry that was there before, or removes it.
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

    $table = [AppDomain]::CurrentDomain.GetData('TaffarelJr.ProcessInvocation.Fakes.v1')
    if ($table -isnot [ConcurrentDictionary[string, object]]) {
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

    $key = [Path]::GetFileNameWithoutExtension($Name)
    $entry = @{
        Answers = $answers
        Calls   = [ConcurrentQueue[object]]::new()
        Next    = 0
    }
    $previous = $null
    $hadPrevious = $table.TryGetValue($key, [ref]$previous)
    $table[$key] = $entry

    return @{
        Calls  = $entry.Calls
        Remove = {
            if ($hadPrevious) {
                $table[$key] = $previous
            }
            else {
                $removed = $null
                $null = $table.TryRemove($key, [ref]$removed)
            }
        }.GetNewClosure()
    }
}
