using namespace System.Management.Automation
using namespace System.Text

function Invoke-CommandLineOperator {
    <#
    .SYNOPSIS
        Runs a command through PowerShell's call operator and returns its exit
        code and output.
    .DESCRIPTION
        Not exported. The route Invoke-CommandLineCapture takes when a call
        needs neither a timeout nor an environment of its own.
        The command runs as it would at the prompt: a function or alias of the
        same name runs ahead of an executable, and a script or a batch
        file runs too.

        The caller's own state must not reach the command, so three things are
        pinned for the call: $PSNativeCommandUseErrorActionPreference, which
        would turn a reported failure into a throw;
        $PSNativeCommandArgumentPassing, which would drop empty arguments and
        strip quotes; and $OutputEncoding, which would encode -StdIn as the
        caller's profile chose, a byte-order mark included.

        An empty pipeline gives an executable an input already at its end, where
        no pipeline would hand it the console. A PowerShell command gets no
        pipeline at all unless -StdIn is given, so it binds exactly as it would
        called directly.

        The console is pinned to UTF-8 around the call.
    .PARAMETER Command
        The name the caller gave, for the message when nothing resolved.
    .PARAMETER Resolved
        The command that will really run, as Find-CommandLineTarget resolved it.
        $null when nothing was found, which is reported as not started rather
        than handed to the call operator, where a [ in the name would match a
        file the guards never saw. So is, on Windows, a file whose extension is
        not one of PATHEXT: the call operator would open it with whatever the
        shell associates with that extension, and report that as a success.
    .PARAMETER Arguments
        One element for each argument.
    .PARAMETER StdIn
        Piped to the command.
    .OUTPUTS
        A hashtable, as ConvertTo-CommandLineResult returns one; or,
        for a command that cannot be started, as
        Get-NotStartedResult returns one.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [AllowNull()]
        [CommandInfo]$Resolved,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @(),

        [string]$StdIn,

        [switch]$SeparateStderr
    )

    if ($null -eq $Resolved) {
        $reason = "'$Command' is not a command on PATH, and not the path to one."
        return Get-NotStartedResult -Reason (Hide-UrlCredential -Text $reason)
    }

    if ($IsWindows -and $Resolved -is [ApplicationInfo]) {
        $extensions = ($env:PATHEXT ?? '.COM;.EXE;.BAT;.CMD') -split ';'
        if ($Resolved.Extension -notin $extensions) {
            $reason = "'$Command' is a file, but not a program."
            return Get-NotStartedResult -Reason (Hide-UrlCredential -Text $reason)
        }
    }

    $PSNativeCommandUseErrorActionPreference = $false
    $PSNativeCommandArgumentPassing = if ($IsWindows) { 'Windows' } else { 'Standard' }
    $OutputEncoding = [UTF8Encoding]::new($false)

    $isPowerShellCommand = $Resolved -is [FunctionInfo] -or
    $Resolved -is [CmdletInfo] -or
    $Resolved -is [ExternalScriptInfo]
    $isPiped = $PSBoundParameters.ContainsKey('StdIn') -or -not $isPowerShellCommand
    $piped = @()
    if ($PSBoundParameters.ContainsKey('StdIn')) {
        $piped = @($StdIn)
    }

    Enter-Utf8Console
    try {
        if ($isPiped) {
            $items = $piped | & $Resolved @Arguments 2>&1
        }
        else {
            $items = & $Resolved @Arguments 2>&1
        }

        $exitCode = $LASTEXITCODE
    }
    catch [ApplicationFailedException], [CommandNotFoundException], [ParameterBindingException] {
        $reason = @($_.Exception.Message -split '\r?\n' | Hide-UrlCredential)
        return Get-NotStartedResult -Reason $reason
    }
    finally {
        Exit-Utf8Console
    }

    $outcome = @{
        Item           = @($items)
        ExitCode       = $exitCode
        SeparateStderr = $SeparateStderr
    }

    return ConvertTo-CommandLineResult @outcome
}
