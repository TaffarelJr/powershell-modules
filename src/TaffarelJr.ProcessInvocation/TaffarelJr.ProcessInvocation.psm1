#Requires -Version 7.6

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot/Private, $PSScriptRoot/Public -Filter *.ps1) {
    . $file.FullName
}

$script:CommandLineInterceptors = Initialize-CommandLineInterceptorRegistry
$null = Get-FakeCommandTable

Export-ModuleMember -Function @(
    'Hide-MaskedValue'
    'Hide-UrlCredential'
    'Invoke-CommandLine'
    'Invoke-TolerantCommandLine'
)
