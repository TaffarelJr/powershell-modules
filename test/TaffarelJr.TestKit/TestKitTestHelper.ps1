using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Threading

function Get-InterceptorSlotName {
    <#
    .SYNOPSIS
        Returns the name of the process-wide slot the list of fakes is kept in.
    .OUTPUTS
        The slot's name, as ProcessInvocation's manifest declares it.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return 'TaffarelJr.ProcessInvocation.CommandLineInterceptors.v1'
}

function New-InterceptorRegistry {
    <#
    .SYNOPSIS
        Puts an empty list of fakes in the process-wide slot, as importing
        ProcessInvocation does.
    .OUTPUTS
        An object with Registry, the list, and Previous, what the slot held.
        Put it back with Remove-InterceptorRegistry.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $slot = Get-InterceptorSlotName
    $previous = [AppDomain]::CurrentDomain.GetData($slot)
    $registry = [LinkedList[object]]::new()
    [AppDomain]::CurrentDomain.SetData($slot, $registry)

    return [PSCustomObject]@{
        Registry = $registry
        Previous = $previous
    }
}

function Remove-InterceptorRegistry {
    <#
    .SYNOPSIS
        Puts back what the slot held before New-InterceptorRegistry.
    .PARAMETER Fixture
        What New-InterceptorRegistry returned.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Fixture
    )

    [AppDomain]::CurrentDomain.SetData((Get-InterceptorSlotName), $Fixture.Previous)
}

function Get-StandInProcessInvocation {
    <#
    .SYNOPSIS
        Returns the loaded copies of ProcessInvocation that live under a folder.
    .PARAMETER Root
        The folder a stand-in was written to.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Root
    )

    $copies = @(Get-Module -Name TaffarelJr.ProcessInvocation -All)
    return $copies | Where-Object { $_.Path.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase) }
}

function New-StandInProcessInvocation {
    <#
    .SYNOPSIS
        Loads a module that stands for a copy of ProcessInvocation, so a test
        can say which copies are loaded.
    .DESCRIPTION
        The module has the name, a version and the manifest's PrivateData of a
        copy, and no commands. With -DeclareSlot it names the slot the list of
        fakes is in, as a copy that reads the list does; without, it is a copy
        released before the list existed.
    .PARAMETER Version
        The version the stand-in says it is.
    .PARAMETER DeclareSlot
        Names the slot in PrivateData.
    .PARAMETER SlotName
        The slot -DeclareSlot names; the real one by default.
    .PARAMETER OmitPrivateData
        Leaves PrivateData out of the manifest altogether.
    .PARAMETER Isolate
        Imports it from a module of its own, so it is listed by Get-Module -All
        but is not in the caller's scope, as a copy a module under test imported
        for itself is.
    .OUTPUTS
        An object with Root, the folder, and Module, the loaded stand-in.
        Remove it with Remove-StandInProcessInvocation.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [version]$Version,

        [switch]$DeclareSlot,

        [string]$SlotName = (Get-InterceptorSlotName),

        [switch]$OmitPrivateData,

        [switch]$Isolate
    )

    $root = Join-Path ([Path]::GetTempPath()) ('standin-' + [guid]::NewGuid().ToString('N'))
    $folder = Join-Path $root 'TaffarelJr.ProcessInvocation'
    $null = New-Item -ItemType Directory -Path $folder
    $psm1 = Join-Path $folder 'TaffarelJr.ProcessInvocation.psm1'
    $psd1 = Join-Path $folder 'TaffarelJr.ProcessInvocation.psd1'
    Set-Content -LiteralPath $psm1 -Value '$null = 0'
    $data = $DeclareSlot ? "@{ CommandLineInterceptorSlot = '$SlotName' }" : '@{ PSData = @{} }'
    $manifest = @(
        '@{'
        "    RootModule = 'TaffarelJr.ProcessInvocation.psm1'"
        "    ModuleVersion = '$Version'"
        "    GUID = '$([guid]::NewGuid())'"
    )
    if (-not $OmitPrivateData) {
        $manifest += "    PrivateData = $data"
    }

    $manifest += '}'
    Set-Content -LiteralPath $psd1 -Value $manifest

    $holderName = $null
    if ($Isolate) {
        $holderName = 'ZzHolder' + [guid]::NewGuid().ToString('N').Substring(0, 8)
        $holder = Join-Path $root "$holderName.psm1"
        Set-Content -LiteralPath $holder -Value "Import-Module '$psd1'"
        $null = Import-Module $holder
    }
    else {
        $null = Import-Module $psd1
    }

    $loaded = @(Get-StandInProcessInvocation -Root $root)

    return [PSCustomObject]@{
        Root   = $root
        Holder = $holderName
        Module = $loaded[0]
    }
}

function Remove-StandInProcessInvocation {
    <#
    .SYNOPSIS
        Unloads a stand-in and deletes its folder.
    .PARAMETER Fixture
        What New-StandInProcessInvocation returned.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Fixture
    )

    if ($null -ne $Fixture.Holder) {
        Remove-Module -Name $Fixture.Holder -Force -ErrorAction Ignore
    }

    foreach ($standIn in @(Get-StandInProcessInvocation -Root $Fixture.Root)) {
        Remove-Module -ModuleInfo $standIn -Force -ErrorAction Ignore
    }

    Remove-Item -LiteralPath $Fixture.Root -Recurse -Force -ErrorAction Ignore
}

function New-InterceptorRequest {
    <#
    .SYNOPSIS
        Builds the request ProcessInvocation hands each fake: Command,
        Arguments, StdIn, WorkingDirectory, Environment, TimeoutSeconds,
        SeparateStderr and Kind.
    .PARAMETER Command
        The program, as a caller would name it.
    .PARAMETER Argument
        What the call gave it.
    .PARAMETER StdIn
        What the call piped to it; $null in the request when not given.
    .PARAMETER WorkingDirectory
        The folder the call ran in; $null in the request when not given.
    .PARAMETER Environment
        The variables the call set; $null in the request when not given.
    .PARAMETER TimeoutSeconds
        The time the call allowed; $null in the request when not given.
    .OUTPUTS
        The request.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'It builds an object and changes nothing.')]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [string[]]$Argument = @(),

        [string]$StdIn,

        [string]$WorkingDirectory,

        [System.Collections.IDictionary]$Environment,

        [int]$TimeoutSeconds
    )

    return [PSCustomObject]@{
        Command          = $Command
        Arguments        = [string[]]$Argument
        StdIn            = $PSBoundParameters.ContainsKey('StdIn') ? $StdIn : $null
        WorkingDirectory = $PSBoundParameters.ContainsKey('WorkingDirectory') ? $WorkingDirectory : $null
        Environment      = $Environment
        TimeoutSeconds   = $PSBoundParameters.ContainsKey('TimeoutSeconds') ? $TimeoutSeconds : $null
        SeparateStderr   = $false
        Kind             = 'Program'
    }
}

function New-FakeProgramForTest {
    <#
    .SYNOPSIS
        Makes a FakeProgram, the class behind a fake of a program, without
        registering it.
    .PARAMETER Name
        The program, as the caller named it.
    .PARAMETER Answer
        One dictionary for each call, in order.
    .OUTPUTS
        The FakeProgram.
    #>
    [CmdletBinding()]
    [OutputType([object])]
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'It builds an object and changes nothing.')]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [object[]]$Answer = @()
    )

    $module = Get-Module -Name TaffarelJr.TestKit
    return & $module { param($program, $answers) [FakeProgram]::new($program, $answers) } $Name $Answer
}

function Get-InterceptorAnswer {
    <#
    .SYNOPSIS
        Asks the fakes about a call the way ProcessInvocation does, and returns
        the first answer.
    .DESCRIPTION
        Takes a copy of the list under its lock, newest first, builds the
        request ProcessInvocation builds, and returns what the first fake that
        answers returns, or nothing when every one declines.
    .PARAMETER Registry
        The list, as New-InterceptorRegistry made it.
    .PARAMETER Command
        The program, as a caller would name it.
    .PARAMETER Argument
        What the call gave it.
    .PARAMETER StdIn
        What the call piped to it.
    .PARAMETER WorkingDirectory
        The folder the call ran in.
    .PARAMETER Environment
        The variables the call set.
    .PARAMETER TimeoutSeconds
        The time the call allowed.
    .OUTPUTS
        The answer, a dictionary, or nothing.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [LinkedList[object]]$Registry,

        [Parameter(Mandatory)]
        [string]$Command,

        [string[]]$Argument = @(),

        [string]$StdIn,

        [string]$WorkingDirectory,

        [System.Collections.IDictionary]$Environment,

        [int]$TimeoutSeconds
    )

    $given = @{}
    foreach ($pair in $PSBoundParameters.GetEnumerator()) {
        $given[$pair.Key] = $pair.Value
    }

    $given.Remove('Registry')
    $request = New-InterceptorRequest @given

    [Monitor]::Enter($Registry)
    try {
        $snapshot = [object[]]::new($Registry.Count)
        $Registry.CopyTo($snapshot, 0)
    }
    finally {
        [Monitor]::Exit($Registry)
    }

    foreach ($interceptor in $snapshot) {
        $answer = $interceptor.Respond($request)
        if ($null -ne $answer) {
            return $answer
        }
    }
}

function New-FakeModuleFixture {
    <#
    .SYNOPSIS
        Loads two throwaway modules for a test of a fake of a PowerShell command.
    .DESCRIPTION
        ZzDep exports Get-ZzThing, which calls a private helper, and is imported
        globally. ZzMain imports it into its own scope and exports functions
        that call Get-ZzThing, a private function, and Get-ZzThing for each
        pipeline record. Remove the fixture with Remove-FakeModuleFixture.
    .OUTPUTS
        An object with Root, the folder, and Main and Dep, the loaded modules.
    #>
    [CmdletBinding()]
    param()

    $root = Join-Path ([Path]::GetTempPath()) ('fixture-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path (Join-Path $root 'ZzDep'), (Join-Path $root 'ZzMain')
    $depPath = Join-Path $root 'ZzDep' 'ZzDep.psm1'
    $mainPath = Join-Path $root 'ZzMain' 'ZzMain.psm1'
    Set-Content -LiteralPath $depPath -Value @'
function Get-ZzHelper { 'helper' }
function Get-ZzThing {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [ValidateSet('a', 'b')]
        [string]$Kind = 'a'
    )

    "real:${Name}:${Kind}:" + (Get-ZzHelper)
}

Export-ModuleMember -Function Get-ZzThing
'@
    Set-Content -LiteralPath $mainPath -Value @'
Import-Module (Join-Path $PSScriptRoot '..' 'ZzDep' 'ZzDep.psm1')

function Get-ZzPrivate { 'private-real' }

function Get-ZzViaMain {
    [CmdletBinding()]
    param([string]$Name, [string]$Kind = 'a')

    Get-ZzThing -Name $Name -Kind $Kind
}

function Get-ZzPrivateViaMain {
    [CmdletBinding()]
    param()

    Get-ZzPrivate
}

function Get-ZzEachViaMain {
    [CmdletBinding()]
    param([Parameter(ValueFromPipeline)][string]$Name)

    process { Get-ZzThing -Name $Name }
}

Export-ModuleMember -Function Get-ZzEachViaMain, Get-ZzPrivateViaMain, Get-ZzViaMain
'@
    $dep = Import-Module $depPath -Global -PassThru
    $main = Import-Module $mainPath -PassThru

    return [PSCustomObject]@{
        Root = $root
        Main = $main
        Dep  = $dep
    }
}

function Get-FakeLeftover {
    <#
    .SYNOPSIS
        Lists the generated functions and aliases a fake left behind.
    .PARAMETER Module
        The module whose scope to look in. Without it, the global scope.
    .OUTPUTS
        The names found, none when the scope is clean.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [PSModuleInfo]$Module
    )

    $find = {
        $found = [System.Collections.Generic.List[string]]::new()
        $functions = @(Get-ChildItem function: | Where-Object Name -Like 'FakeCommand_*')
        $aliases = @(Get-Alias | Where-Object Definition -Like 'FakeCommand_*')
        foreach ($item in $functions + $aliases) {
            $found.Add($item.Name)
        }
        return $found.ToArray()
    }
    if ($null -eq $Module) {
        return & $find
    }

    return & $Module $find
}

function Remove-FakeModuleFixture {
    <#
    .SYNOPSIS
        Unloads the fixture's modules and deletes its folder.
    .PARAMETER Fixture
        What New-FakeModuleFixture returned.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Fixture
    )

    Remove-Module -Name ZzMain, ZzDep -Force -ErrorAction Ignore
    Remove-Item -LiteralPath $Fixture.Root -Recurse -Force
}
