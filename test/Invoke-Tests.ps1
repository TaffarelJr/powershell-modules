#Requires -Version 7.6

<#
.SYNOPSIS
    Runs one module's tests with TaffarelJr.TestRunner.

.DESCRIPTION
    Builds the module into a stage in the temporary folder, beside a copy of
    its tests, so the tests import the single file the package ships. Every
    test file runs there with Invoke-TestRun, each in a process of its own,
    and the stage is removed afterwards. The repository is not written to.

    TaffarelJr.TestKit, TaffarelJr.TestRunner and the modules the module
    requires are not built here: they come from the PowerShell Gallery. The
    script installs each one that is missing, or older than the module asks
    for, for the current user, and stops when an install fails.

    Files named *.Live.Tests.ps1 and *.Contract.Tests.ps1 call the real tool,
    so they run only with -Integration. A TestSettings.psd1 in the module's
    test folder sets time limits, files that must not run at the same time
    and files that run alone; Get-Help Invoke-TestRun says how.

    The script ends with the number of test files that did not pass, at most
    255, so 0 means every file passed.

.PARAMETER Module
    The module to test, such as Tally. The folder under src/ is
    TaffarelJr.Tally, and either spelling is accepted.

.PARAMETER Filter
    A wildcard over the test files' names without .Tests.ps1, such as
    'Get-Tally*'. Without it every test file runs.

.PARAMETER Integration
    Also runs the files that call the real tool.

.PARAMETER ThrottleLimit
    How many files run at the same time. The default is the number of
    processors, and 1 runs them one after another.

.EXAMPLE
    pwsh -NoProfile -File ./test/Invoke-Tests.ps1 -Module Tally

    Runs the unit tests of the Tally module.

.EXAMPLE
    pwsh -NoProfile -File ./test/Invoke-Tests.ps1 -Module Tally -Filter 'Get-*'

    Runs the unit tests of Tally whose names start with Get-.
#>
using namespace System.Collections.Generic
using namespace System.IO

[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Module,

    [ValidatePattern('\S')]
    [string]$Filter,

    [switch]$Integration,

    [ValidateRange('Positive')]
    [int]$ThrottleLimit
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repository = [Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..'))
$buildFolder = Join-Path -Path $repository -ChildPath 'build'
$sourceRoot = Join-Path -Path $repository -ChildPath 'src'
. (Join-Path -Path $buildFolder -ChildPath 'ReleaseName.ps1')

$name = Resolve-ModuleName -Name $Module -SourceRoot $sourceRoot
$manifestPath = Join-Path -Path $sourceRoot -ChildPath $name -AdditionalChildPath "$name.psd1"
$manifest = Import-PowerShellDataFile -LiteralPath $manifestPath

$needed = [List[object]]::new()
foreach ($harness in 'TaffarelJr.TestKit', 'TaffarelJr.TestRunner') {
    $needed.Add([PSCustomObject]@{ Name = $harness; Version = [version]'0.0.0' })
}

if ($manifest.ContainsKey('RequiredModules')) {
    foreach ($entry in $manifest['RequiredModules']) {
        $table = $entry -is [hashtable]
        $required = $table ? $entry['ModuleName'] : $entry
        $minimum = '0.0.0'
        if ($table -and $entry.ContainsKey('ModuleVersion')) {
            $minimum = $entry['ModuleVersion']
        }

        $needed.Add([PSCustomObject]@{ Name = $required; Version = [version]$minimum })
    }
}

function Get-AbsentModule {
    <#
    .SYNOPSIS
        Returns the needed modules that have no installed version at the
        minimum, by name.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$Needed
    )

    $absent = [List[object]]::new()
    foreach ($item in $Needed) {
        $found = Get-Module -ListAvailable -Name $item.Name
        $installed = $found | Where-Object { $_.Version -ge $item.Version }
        if (-not $installed) {
            $absent.Add($item)
        }
    }

    return $absent | Sort-Object -Property Name
}

foreach ($item in @(Get-AbsentModule -Needed $needed)) {
    $message = "Installing $($item.Name) from the PowerShell Gallery ..."
    Write-Information -MessageData $message -InformationAction Continue
    $install = @{
        Name            = $item.Name
        Version         = "[$($item.Version), ]"
        Repository      = 'PSGallery'
        TrustRepository = $true
        ErrorAction     = 'Stop'
    }
    try {
        Install-PSResource @install
    }
    catch {
        throw "Could not install $($item.Name): $($_.Exception.Message)"
    }
}

$remaining = @(Get-AbsentModule -Needed $needed)
if ($remaining.Count -gt 0) {
    throw "Still missing after installing: $($remaining.Name -join ', ')"
}

$unique = [guid]::NewGuid().ToString('N')
$stage = Join-Path -Path ([Path]::GetTempPath()) -ChildPath "TaffarelJr.Tests.$unique"
$exitCode = 1
try {
    Import-Module -Name TaffarelJr.TestRunner -ErrorAction Stop
    $stageArguments = @{
        Module         = $name
        OutputPath     = $stage
        RepositoryPath = $repository
    }
    $staged = & (Join-Path -Path $buildFolder -ChildPath 'New-TestStage.ps1') @stageArguments

    $run = @{ Path = $staged.TestPath }
    if (-not $Integration) {
        $run.Exclude = '*.Contract', '*.Live'
    }

    if ($PSBoundParameters.ContainsKey('Filter')) {
        $run.Include = $Filter
    }

    if ($PSBoundParameters.ContainsKey('ThrottleLimit')) {
        $run.ThrottleLimit = $ThrottleLimit
    }

    $result = Invoke-TestRun @run
    $exitCode = $result.ExitCode
}
finally {
    if (Test-Path -LiteralPath $stage) {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}

exit $exitCode
