using namespace System.Collections.Concurrent
using namespace System.Management.Automation

function Add-FakePowerShellCommand {
    <#
    .SYNOPSIS
        Puts a fake of a PowerShell command in place of the real one.
    .DESCRIPTION
        Not exported. Builds a function with the real command's own parameters,
        and an alias that points the command's name at it, in the module's scope
        or, with no module, the global one. An alias is found before a function
        or a cmdlet, so the real command is never touched and nothing has to be
        put back but the alias and the generated function.

        What a call bound is queued as a hashtable, and the body, when there is
        one, is called with it splatted. The queue and the body wait in a slot
        of the process, named by a new GUID, that the generated function reads.
    .PARAMETER Name
        The command, without a module name.
    .PARAMETER Module
        The module whose scope gets the fake: its PSModuleInfo, or the name of a
        loaded module. Without it, the fake is global.
    .PARAMETER Body
        What the fake runs for each call.
    .OUTPUTS
        A hashtable with Calls, the queue of what each call bound, and Remove, a
        script block that takes the fake out again.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [object]$Module,

        [scriptblock]$Body
    )

    if ($Name -match '[\\/]') {
        throw "Name the command without its module: '$Name' is a path. Give -Module for a command in a module's scope."
    }

    if ([WildcardPattern]::ContainsWildcardCharacters($Name)) {
        throw "A command's name cannot hold wildcard characters: '$Name'."
    }

    $scope = $null
    if ($null -ne $Module) {
        $scope = $Module
        if ($Module -isnot [PSModuleInfo]) {
            $scope = Get-Module -Name $Module | Select-Object -First 1
            if ($null -eq $scope) {
                throw "No module named '$Module' is loaded."
            }
        }
    }

    $find = { param($n) Get-Command -Name $n -ErrorAction SilentlyContinue | Select-Object -First 1 }
    $original = if ($null -eq $scope) { & $find $Name } else { & $scope $find $Name }
    $where = if ($null -eq $scope) { '' } else { " in module '$($scope.Name)'" }
    if ($null -eq $original) {
        throw "There is no PowerShell command named '$Name'$where to fake. " +
            "Give -Module for a command in a module's scope."
    }

    if ($original.CommandType -eq 'Alias') {
        if ($original.Definition -like 'FakeCommand_*') {
            throw "'$Name' is already faked by an enclosing Use-FakePowerShellCommand."
        }

        throw "'$Name' is an alias: fake the command it points to, '$($original.Definition)'."
    }

    if ($original.CommandType -notin 'Cmdlet', 'Filter', 'Function') {
        throw "'$Name' is not a PowerShell command, it is of type " +
            "$($original.CommandType): fake a program with Use-FakeCommandLine."
    }

    $fakeName = 'FakeCommand_' + [guid]::NewGuid().ToString('N')
    $slot = 'TaffarelJr.TestKit.' + $fakeName
    $queue = [ConcurrentQueue[object]]::new()
    $metadata = [CommandMetadata]::new($original)
    $template = @'
@@BINDING@@
param(@@PARAMETERS@@)
process {
    $state = [AppDomain]::CurrentDomain.GetData('@@SLOT@@')
    $call = @{}
    foreach ($key in $PSBoundParameters.Keys) {
        $call[$key] = $PSBoundParameters[$key]
    }

    $state.Calls.Enqueue($call)
    if ($null -ne $state.Body) {
        & $state.Body @PSBoundParameters
    }
}
'@
    $text = $template.
        Replace('@@BINDING@@', [ProxyCommand]::GetCmdletBindingAttribute($metadata)).
        Replace('@@PARAMETERS@@', [ProxyCommand]::GetParamBlock($metadata)).
        Replace('@@SLOT@@', $slot)

    # Runs after a partial install too, when some of what it removes is not there.
    $remove = {
        [AppDomain]::CurrentDomain.SetData($slot, $null)
        if ($null -eq $scope) {
            Remove-Alias -Name $Name -Scope Global -Force -ErrorAction Ignore
            Remove-Item -LiteralPath "function:$fakeName" -Force -ErrorAction Ignore
        }
        else {
            & $scope {
                param($n, $f)
                Remove-Alias -Name $n -Scope Script -Force -ErrorAction Ignore
                Remove-Item -LiteralPath "function:$f" -Force -ErrorAction Ignore
            } $Name $fakeName
        }
    }.GetNewClosure()

    [AppDomain]::CurrentDomain.SetData($slot, @{ Calls = $queue; Body = $Body })
    try {
        $block = [scriptblock]::Create($text)
        if ($null -eq $scope) {
            Set-Item -Path "function:global:$fakeName" -Value $block
            Set-Alias -Name $Name -Value $fakeName -Scope Global
        }
        else {
            & $scope {
                param($n, $f, $b)
                Set-Item -Path "function:script:$f" -Value $b
                Set-Alias -Name $n -Value $f -Scope Script
            } $Name $fakeName $block
        }
    }
    catch {
        & $remove
        throw
    }

    return @{ Calls = $queue; Remove = $remove }
}
