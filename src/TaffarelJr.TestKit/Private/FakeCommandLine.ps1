using namespace System.Collections.Concurrent
using namespace System.Collections.Generic
using namespace System.Threading

[NoRunspaceAffinity()]
class FakeCommandLine {
    [ConcurrentQueue[object]]$Calls
    hidden [Dictionary[string, object[]]]$Answers
    hidden [Dictionary[string, int]]$Used
    hidden [object]$Gate
    hidden [string]$Slot

    FakeCommandLine([object[]]$entries) {
        $this.Calls = [ConcurrentQueue[object]]::new()
        $this.Answers = [Dictionary[string, object[]]]::new([StringComparer]::OrdinalIgnoreCase)
        $this.Used = [Dictionary[string, int]]::new([StringComparer]::OrdinalIgnoreCase)
        $this.Gate = [object]::new()

        $listed = [Dictionary[string, List[object]]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($entry in $entries) {
            $command = [string]$entry['Command']
            if (-not $listed.ContainsKey($command)) {
                $listed[$command] = [List[object]]::new()
            }

            $template = @{}
            foreach ($pair in $entry.GetEnumerator()) {
                if ($pair.Key -ne 'Command') {
                    $template[$pair.Key] = $pair.Value
                }
            }

            $listed[$command].Add($template)
        }

        foreach ($command in $listed.Keys) {
            $this.Answers[$command] = $listed[$command].ToArray()
            $this.Used[$command] = 0
        }
    }

    static [object] NewCallRecord([object]$request) {
        $environment = $null
        if ($null -ne $request.Environment) {
            $environment = @{}
            foreach ($pair in $request.Environment.GetEnumerator()) {
                $environment[$pair.Key] = $pair.Value
            }
        }

        return [PSCustomObject]@{
            Command          = [string]$request.Command
            Arguments        = [string[]]@($request.Arguments)
            StdIn            = $request.StdIn
            WorkingDirectory = $request.WorkingDirectory
            Environment      = $environment
            TimeoutSeconds   = $request.TimeoutSeconds
        }
    }

    static [object] NewAnswer([object]$template) {
        $copy = @{}
        foreach ($pair in $template.GetEnumerator()) {
            $copy[$pair.Key] = $pair.Value
        }

        return $copy
    }

    static [object] NewNotFakedAnswer([string]$command) {
        return @{
            Started     = $false
            ErrorOutput = "Use-FakeCommandLine has no fake for '$command'."
        }
    }

    [object] Respond([object]$request) {
        $called = [string]$request.Command
        $record = [FakeCommandLine]::NewCallRecord($request)
        $found = $null
        $place = 0
        [Monitor]::Enter($this.Gate)
        try {
            $this.Calls.Enqueue($record)
            if ($this.Answers.ContainsKey($called)) {
                $found = $this.Answers[$called]
                $place = $this.Used[$called]
                $this.Used[$called] = $place + 1
            }
        }
        finally {
            [Monitor]::Exit($this.Gate)
        }

        if ($null -eq $found) {
            return [FakeCommandLine]::NewNotFakedAnswer($called)
        }

        return [FakeCommandLine]::NewAnswer($found[[Math]::Min($place, $found.Count - 1)])
    }

    [bool] Claim([string]$slot) {
        $domain = [AppDomain]::CurrentDomain
        [Monitor]::Enter($domain)
        try {
            if ($null -ne $domain.GetData($slot)) {
                return $false
            }

            $domain.SetData($slot, $this)
            $this.Slot = $slot
            return $true
        }
        finally {
            [Monitor]::Exit($domain)
        }
    }

    [void] Release() {
        $domain = [AppDomain]::CurrentDomain
        [Monitor]::Enter($domain)
        try {
            if ([object]::ReferenceEquals($domain.GetData($this.Slot), $this)) {
                $domain.SetData($this.Slot, $null)
            }
        }
        finally {
            [Monitor]::Exit($domain)
        }
    }
}
