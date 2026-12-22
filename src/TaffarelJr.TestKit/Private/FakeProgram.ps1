using namespace System.Collections.Concurrent
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Threading

[NoRunspaceAffinity()]
class FakeProgram {
    [string]$Key
    [object[]]$Answers
    [ConcurrentQueue[object]]$Calls
    hidden [object]$Gate
    hidden [int]$Next
    hidden [LinkedList[object]]$Registry
    hidden [LinkedListNode[object]]$Node

    FakeProgram([string]$name, [object[]]$answers) {
        $this.Key = [FakeProgram]::KeyOf($name)
        $this.Answers = $answers
        $this.Calls = [ConcurrentQueue[object]]::new()
        $this.Gate = [object]::new()
        $this.Next = 0
    }

    static [string] KeyOf([string]$name) {
        $file = [Path]::GetFileName($name)
        foreach ($extension in '.bat', '.cmd', '.com', '.exe') {
            if ($file.EndsWith($extension, [StringComparison]::OrdinalIgnoreCase)) {
                return $file.Substring(0, $file.Length - $extension.Length)
            }
        }

        return $file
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

    static [object] NewAnswer([object[]]$answers, [int]$position) {
        $copy = @{}
        if ($answers.Count -gt 0) {
            $source = $answers[[Math]::Min($position, $answers.Count - 1)]
            foreach ($pair in $source.GetEnumerator()) {
                $copy[$pair.Key] = $pair.Value
            }
        }

        return $copy
    }

    [object] Respond([object]$request) {
        $called = [FakeProgram]::KeyOf([string]$request.Command)
        if (-not [string]::Equals($called, $this.Key, [StringComparison]::OrdinalIgnoreCase)) {
            return $null
        }

        $record = [FakeProgram]::NewCallRecord($request)
        $position = 0
        [Monitor]::Enter($this.Gate)
        try {
            $position = $this.Next
            $this.Next = $position + 1
            $this.Calls.Enqueue($record)
        }
        finally {
            [Monitor]::Exit($this.Gate)
        }

        return [FakeProgram]::NewAnswer($this.Answers, $position)
    }

    [void] Register([LinkedList[object]]$list) {
        [Monitor]::Enter($list)
        try {
            $this.Registry = $list
            $this.Node = $list.AddFirst($this)
        }
        finally {
            [Monitor]::Exit($list)
        }
    }

    [void] Unregister() {
        $list = $this.Registry
        if ($null -eq $list) {
            return
        }

        [Monitor]::Enter($list)
        try {
            if ($null -ne $this.Node.List) {
                $list.Remove([LinkedListNode[object]]$this.Node)
            }
        }
        finally {
            [Monitor]::Exit($list)
        }
    }
}
