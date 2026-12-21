#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot/Private, $PSScriptRoot/Public -Filter *.ps1) {
    . $file.FullName
}

Export-ModuleMember -Function @(
    'Assert-Equal'
    'Assert-That'
    'Assert-Throws'
    'Complete-TestRun'
    'Get-HostOutput'
    'Get-WarningOutput'
    'Get-WhatIfOutput'
    'Skip-TestRun'
    'Use-FakeCommand'
    'Use-SplitLocation'
)
