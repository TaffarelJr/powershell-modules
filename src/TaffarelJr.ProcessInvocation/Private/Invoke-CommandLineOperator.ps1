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

        The caller's own state must not reach the command, so four things are
        pinned for the call: $LASTEXITCODE, which a command that is a function or
        alias never sets, so a stale value would be read as its result;
        $PSNativeCommandUseErrorActionPreference, which would turn a reported
        failure into a throw; $PSNativeCommandArgumentPassing, which would drop
        empty arguments and strip quotes; and $OutputEncoding, which would encode
        -StdIn as the caller's profile chose, a byte-order mark included.

        An empty pipeline gives an executable an input already at its end, where
        no pipeline would hand it the console. A PowerShell command gets no
        pipeline at all unless -StdIn is given, so it binds exactly as it would
        called directly.

        The console is pinned to UTF-8 around the call.
    .PARAMETER Command
        The name the caller gave, used when nothing resolved, so the call
        operator reports it.
    .PARAMETER Resolved
        The command that will really run, as Find-CommandLineTarget resolved it.
        $null when nothing was found.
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

    $global:LASTEXITCODE = 0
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

    $target = $Command
    if ($null -ne $Resolved) {
        $target = $Resolved
    }

    Enter-Utf8Console
    try {
        if ($isPiped) {
            $items = $piped | & $target @Arguments 2>&1
        }
        else {
            $items = & $target @Arguments 2>&1
        }

        $exitCode = $LASTEXITCODE
    }
    catch [CommandNotFoundException], [ApplicationFailedException] {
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
