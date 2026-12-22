using namespace System.IO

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
