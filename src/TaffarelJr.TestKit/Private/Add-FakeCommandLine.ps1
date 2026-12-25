using namespace System.Collections

function Add-FakeCommandLine {
    <#
    .SYNOPSIS
        Puts the fake of every command line in the slot where
        TaffarelJr.ProcessInvocation asks for it.
    .DESCRIPTION
        Not exported. Refuses when no ProcessInvocation is loaded, when a loaded
        one does not read the slot (see
        Assert-EveryProcessInvocationCopyReadsTheFakeSlot), when an entry is not
        valid, or when a fake is already in the slot, put there from this
        runspace or another. Otherwise it makes a FakeCommandLine, which
        answers every call from then on, and takes the slot under the same lock
        that checked it was empty.
    .PARAMETER Fake
        One dictionary for each fake: Command, and any of Output, ErrorOutput,
        ExitCode, Started and TimedOut.
    .OUTPUTS
        A hashtable with Calls, the queue of call records, and Remove, a script
        block that empties the slot again, only when it still holds this fake.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [IDictionary[]]$Fake
    )

    Assert-EveryProcessInvocationCopyReadsTheFakeSlot

    if (@(Get-Module -Name TaffarelJr.ProcessInvocation -All).Count -eq 0) {
        throw 'No TaffarelJr.ProcessInvocation is loaded: import version 0.2.0 or later first.'
    }

    $allowed = 'Command', 'ErrorOutput', 'ExitCode', 'Output', 'Started', 'TimedOut'
    $entries = @(foreach ($item in $Fake) {
            $copy = @{}
            foreach ($field in $item.PSBase.Keys) {
                if ($field -notin $allowed) {
                    throw "A fake has the key '$field', which is not one of: $($allowed -join ', ')."
                }

                $copy[$field] = $item[$field]
            }

            if ($copy['Command'] -isnot [string] -or $copy['Command'] -notmatch '\S') {
                throw 'A fake needs a Command: the name the code under test gives, such as gh.'
            }

            if ($copy.ContainsKey('ExitCode') -and $copy['ExitCode'] -isnot [int]) {
                throw 'A fake''s ExitCode must be an integer.'
            }

            foreach ($flag in 'Started', 'TimedOut') {
                if ($copy.ContainsKey($flag) -and $copy[$flag] -isnot [bool]) {
                    throw "A fake's $flag must be `$true or `$false."
                }
            }

            $copy
        })

    $fakeCommandLine = [FakeCommandLine]::new($entries)
    if (-not $fakeCommandLine.Claim($script:CommandLineFakeSlot)) {
        throw 'Use-FakeCommandLine is already in effect, in this runspace or another:' +
            ' a block cannot be nested.'
    }

    return @{
        Calls  = $fakeCommandLine.Calls
        Remove = { $fakeCommandLine.Release() }.GetNewClosure()
    }
}
