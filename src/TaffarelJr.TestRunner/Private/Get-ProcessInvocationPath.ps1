function Get-ProcessInvocationPath {
    <#
    .SYNOPSIS
        Returns the manifest of the ProcessInvocation module this module calls,
        which a worker runspace imports by path.
    .DESCRIPTION
        A parallel runspace starts empty and cannot see this module's imports,
        so it loads the very copy this module uses, not whichever one a search
        of the module path finds first.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $command = Get-Command -Name Invoke-TolerantCommandLine -CommandType Function
    $module = $command.Module
    return Join-Path -Path $module.ModuleBase -ChildPath "$($module.Name).psd1"
}
