using namespace System.Collections
using namespace System.Globalization
using namespace System.Xml

function Format-TestValue {
    <#
    .SYNOPSIS
        Returns the text a failure message shows for a value.
    .DESCRIPTION
        Not exported. A string, a number, a boolean, a list, a dictionary or a
        PSCustomObject is shown as compact JSON, four levels of containers deep
        with anything below written as its type name, which keeps "a b" from
        "a","b", null from "" and 1 from "1". A date is shown to the tick, an XML
        node as its markup, and anything else as its type name and its text:
        ConvertTo-Json would write every property of such an object, and an
        assembly or a process takes seconds and as much memory as a library.
        Text longer than 240 characters is cut there and ends in "...", so a
        large object cannot fill the screen.
    .PARAMETER Value
        The value to render.
    .OUTPUTS
        The text, as a string.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [AllowEmptyCollection()]
        $Value
    )

    $Value = Get-BaseValue $Value
    if ($null -eq $Value) {
        return 'null'
    }

    $type = $Value.GetType()
    $isJson = $Value -is [string] -or $Value -is [bool] -or (Test-NumberType -Value $Value) -or
    $Value -is [IEnumerable] -or $Value -is [PSCustomObject]
    if ($Value -is [DateTime] -or $Value -is [DateTimeOffset]) {
        $text = "[$($type.Name)] $($Value.ToString('o', [CultureInfo]::InvariantCulture))"
    }
    elseif ($Value -is [XmlNode]) {
        $text = "[$($type.Name)] $($Value.OuterXml)"
    }
    elseif ($isJson) {
        try {
            $text = ConvertTo-Json -InputObject $Value -Compress -Depth 3 -WarningAction SilentlyContinue
        }
        catch {
            $text = "[$($type.Name)] $Value"
        }
    }
    else {
        $text = "[$($type.Name)] $Value"
    }

    if ($text.Length -gt 240) {
        return $text.Substring(0, 240) + '...'
    }

    return $text
}
