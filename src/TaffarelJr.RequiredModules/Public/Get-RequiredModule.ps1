using namespace System.Collections
using namespace System.Collections.Generic

function Get-RequiredModule {
    <#
    .SYNOPSIS
        Reads a required-modules manifest,
        returning one object per required module, in name order.
    .DESCRIPTION
        The manifest is this module's own format: a hashtable keyed by module
        name, each value a hashtable with, optionally, MinimumVersion and
        DocumentationUrl. An entry with no MinimumVersion (an empty hashtable,
        say) means any version of the module will do. A manifest written for
        another tool, such as PSDepend or PSResourceGet, has other keys or
        plain strings for its entries and is refused with a message naming
        the entry.

        -Path is read as data and never run, so a manifest cannot execute
        code. Either way, every entry is validated before anything is
        returned, so a malformed manifest fails with a clear message here
        instead of a confusing error somewhere else.

        MinimumVersion is a plain numeric version such as '5.0.0', written as a
        string. A prerelease label is not supported. Versions compare as .NET
        [Version] values, the way Import-Module -MinimumVersion compares them,
        so a missing part is lower than a zero: a module whose ModuleVersion
        is '5.0' does not meet a minimum of '5.0.0'. Write the minimum with as
        many parts as the module's own version has.

        Names are returned in ordinal order, without regard to case.

        A manifest that is missing, cannot be read, or holds a mistaken entry
        is a terminating error for the call, and in a pipeline it stops the
        pipeline. The error for a file that cannot be read names the file and
        the rule it broke, and never quotes the file's text, which may hold a
        secret.
    .PARAMETER Path
        The path to a .psd1 file holding the manifest.
        Binds from the FullName or PSPath of a piped file.
    .PARAMETER Data
        The manifest itself, in the same shape - for a caller that builds it
        in code instead of maintaining a separate .psd1 file. Accepts pipeline
        input, one manifest after another.
    .INPUTS
        System.String. The path of a manifest file; or any object with a
        FullName, PSPath, or Path property, such as the files Get-ChildItem
        returns.

        System.Collections.IDictionary. A manifest built in code.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. One per module: Name,
        MinimumVersion (a [Version], or $null when the entry gives none), and
        DocumentationUrl ($null when the manifest gives none).
    .EXAMPLE
        Get-RequiredModule -Path ./RequiredModules.psd1 | Test-RequiredModule

        Returns $true or $false for each module the manifest names.
    .EXAMPLE
        Get-RequiredModule -Data @{
            Pester = @{
                MinimumVersion   = '5.3.0'
                DocumentationUrl = 'https://pester.dev'
            }
        }

        Returns one object, for Pester 5.3.0 or later.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.RequiredModules/README.md
    .LINK
        Test-RequiredModule
    #>
    [CmdletBinding(DefaultParameterSetName = 'ByData')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(
            Mandatory,
            Position = 0,
            ParameterSetName = 'ByPath',
            ValueFromPipelineByPropertyName
        )]
        [Alias('FullName', 'PSPath')]
        [string]$Path,

        [Parameter(
            Mandatory,
            Position = 0,
            ParameterSetName = 'ByData',
            ValueFromPipeline
        )]
        [IDictionary]$Data
    )

    process {
        $ErrorActionPreference = 'Stop'

        if ($PSCmdlet.ParameterSetName -eq 'ByPath') {
            $Data = Read-RequiredModuleFile -Path $Path
        }

        $names = [List[string]]::new()
        foreach ($key in $Data.PSBase.Keys) {
            if ($key -isnot [string]) {
                throw 'A RequiredModules manifest is keyed by module name, ' +
                    "but has a key of type $($key.GetType().Name)."
            }

            $names.Add($key)
        }

        $names.Sort([StringComparer]::OrdinalIgnoreCase)
        $entries = @(
            foreach ($name in $names) {
                Get-RequiredModuleEntry -Name $name -Entry $Data[$name]
            }
        )

        Write-Output $entries
    }
}
