#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module TaffarelJr.TestKit
$sourceRoot = Join-Path $PSScriptRoot '..' '..' '..' 'src' 'TaffarelJr.ProcessInvocation'
$modulePath = Join-Path $sourceRoot 'TaffarelJr.ProcessInvocation.psd1'
Import-Module $modulePath
$module = Get-Module -Name TaffarelJr.ProcessInvocation
$pinRecord = [AppDomain]::CurrentDomain.GetData('TaffarelJr.ProcessInvocation.ConsoleEncodingGate.v1')

#───────────────────────────────────────────────────────────────────────────────
# Act
$set = @(& $module {
        # These two stand in for the console, which fails the first time it is set.
        function Get-ConsoleEncoding {
            [PSCustomObject]@{
                Output = [System.Text.Encoding]::GetEncoding(437)
                Input  = [System.Text.Encoding]::GetEncoding(850)
            }
        }

        function Set-ConsoleEncoding {
            param($OutputEncoding, $InputEncoding)
            $calls.Add(@($OutputEncoding.CodePage, $InputEncoding.CodePage))
            if ($calls.Count -eq 1) {
                throw 'the console refused'
            }
        }

        $calls = [System.Collections.Generic.List[object]]::new()
        try {
            Invoke-RealCommandLine -Request (New-CommandLineRequest -Command 'pwsh' -Arguments '-Version')
        }
        catch {
            $_.Exception.Message
        }

        $calls
    })

# Assert
Assert-Equal -Expected 'the console refused' -Actual $set[0] -Message 'An error while the console is pinned is thrown'
Assert-Equal -Expected @(65001, 65001) -Actual $set[1] -Message 'after both encodings were set to UTF-8'
Assert-Equal -Expected @(437, 850) -Actual $set[2] -Message 'and both are then put back'
Assert-Equal -Expected 0 -Actual $pinRecord.Depth -Message 'and the pin is let go of'

#───────────────────────────────────────────────────────────────────────────────
# Act
$seen = & $module {
    function Set-ConsoleEncoding {
        param($OutputEncoding)
        $calls.Add($OutputEncoding)
    }

    $calls = [System.Collections.Generic.List[object]]::new()
    $first = @{ Held = $false }
    $second = @{ Held = $false }
    Enter-Utf8Console -Pin $first
    Enter-Utf8Console -Pin $second
    Exit-Utf8Console -Pin $first
    $callsWhileHeld = $calls.Count
    Exit-Utf8Console -Pin $second
    [PSCustomObject]@{
        WhileHeld = $callsWhileHeld
        AtTheEnd  = $calls.Count
        Held      = $first.Held, $second.Held
    }
}

# Assert
Assert-Equal -Expected 1 -Actual $seen.WhileHeld `
    -Message 'Of two overlapping pins the first sets the encoding, and letting go of one of them restores nothing'
Assert-Equal -Expected 2 -Actual $seen.AtTheEnd -Message 'The last to let go restores it'
Assert-Equal -Expected @($false, $false) -Actual $seen.Held -Message 'and neither pin is held any more'

#───────────────────────────────────────────────────────────────────────────────
# Act
& $module {
    $pin = @{ Held = $false }
    Exit-Utf8Console -Pin $pin
}

# Assert
Assert-Equal -Expected 0 -Actual $pinRecord.Depth -Message 'Letting go of a pin that was never taken changes nothing'

#───────────────────────────────────────────────────────────────────────────────
# Arrange
$pinRecord.Depth = 1
$pinRecord.Original = $null
$pinRecord.OriginalInput = $null

# Act
$set = @(& $module {
        function Set-ConsoleEncoding {
            param($OutputEncoding, $InputEncoding)
            $calls.Add(@($OutputEncoding, $InputEncoding))
        }

        $calls = [System.Collections.Generic.List[object]]::new()
        $pin = @{ Held = $false }
        Enter-Utf8Console -Pin $pin
        $script:ConsoleEncodingGate.Depth--
        Exit-Utf8Console -Pin $pin
        $calls
    })

# Assert
Assert-Equal -Expected @($null, $null) -Actual $set[0] `
    -Message 'The last to let go restores nothing when another version of the module pinned first and changed nothing'
Assert-Equal -Expected 0 -Actual $pinRecord.Depth -Message 'and the pin is let go of then too'

#───────────────────────────────────────────────────────────────────────────────
# Act
$set = @(& $module {
        # These two stand in for the console.
        function Get-ConsoleEncoding {
            $console
        }

        function Set-ConsoleEncoding {
            param($OutputEncoding, $InputEncoding)
            $calls.Add(@($OutputEncoding, $InputEncoding))
        }

        $calls = [System.Collections.Generic.List[object]]::new()
        foreach ($codePage in 437, 65001) {
            $encoding = [System.Text.Encoding]::GetEncoding($codePage)
            $console = [PSCustomObject]@{
                Output = $encoding
                Input  = $encoding
            }
            $pin = @{ Held = $false }
            Enter-Utf8Console -Pin $pin
            Exit-Utf8Console -Pin $pin
        }

        $calls
    })

# Assert
Assert-Equal -Expected @(437, 437) -Actual $set[1].CodePage -Message 'A console that was not UTF-8 is put back'
Assert-Equal -Expected @($null, $null) -Actual $set[3] `
    -Message 'and one that was UTF-8 already has nothing to put back, whatever an earlier pin restored'

#───────────────────────────────────────────────────────────────────────────────
# Act
$thrown = & $module {
    try {
        Set-ConsoleEncoding -OutputEncoding $null -InputEncoding $null
    }
    catch {
        $_.Exception.Message
    }
}

# Assert
Assert-Equal -Expected $null -Actual $thrown -Message 'Setting the console to nothing is allowed'

exit (Complete-TestRun)
