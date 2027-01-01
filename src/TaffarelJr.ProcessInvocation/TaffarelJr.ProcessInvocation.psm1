#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot/Private, $PSScriptRoot/Public -Filter *.ps1) {
    . $file.FullName
}

$script:CommandLineFakeSlot = $ExecutionContext.SessionState.Module.PrivateData['CommandLineFakeSlot']
$script:ConsoleEncodingGate = Initialize-ConsoleEncodingGate

Export-ModuleMember -Function @(
    'Hide-SecretValue'
    'Hide-UrlCredential'
    'Invoke-CommandLine'
    'Invoke-TolerantCommandLine'
)
