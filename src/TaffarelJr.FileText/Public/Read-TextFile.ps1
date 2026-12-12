using namespace System.Text

function Read-TextFile {
    <#
    .SYNOPSIS
        Reads a text file's content, encoding, and line ending,
        so a rewrite can preserve all three.
    .DESCRIPTION
        The whole file is read once, and decoded strictly. Text that is not
        valid in its encoding - a Windows-1252 file read as UTF-8, say, or a
        UTF-8 one read with -Encoding ASCII - throws, naming the file, rather
        than coming back with replacement characters, which a rewrite would
        then make permanent.

        A file that cannot be read - missing, a folder, not on the file
        system, or not valid in its encoding - is a terminating error, and in
        a pipeline it stops the pipeline.
    .PARAMETER Path
        The file to read. A relative path is relative to PowerShell's current
        location.
    .PARAMETER Encoding
        What to read a file with no byte order mark as, instead of UTF-8. A
        byte order mark still decides. Takes a System.Text.Encoding object,
        such as [Text.Encoding]::GetEncoding(1252) - not a name like 'utf8'
        as Get-Content does. It comes back as the file's Encoding, without a
        mark of its own, so it describes the file as it was read.
    .INPUTS
        System.String. The path of a file; or any object with a FullName,
        PSPath, or Path property, such as the files Get-ChildItem returns
        and the output of Resolve-Path.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. One per file, with
        Content, Encoding, and LineEnding. Content is without the byte order
        mark, so what is read can be put back the way it was read. Encoding
        has the byte order mark the file had, and none for a file with no
        mark.
    .EXAMPLE
        $file = Read-TextFile -Path ./README.md

        Reads README.md; $file.Content is its text, $file.Encoding the encoding
        it is written in, and $file.LineEnding its line ending.
    .EXAMPLE
        $file = Read-TextFile -Path ./legacy.txt `
            -Encoding ([Text.Encoding]::GetEncoding(1252))

        Reads a Windows-1252 file, which has no byte order mark to read, as
        Windows-1252.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.FileText/README.md
    .LINK
        Get-FileEncoding
    .LINK
        Get-LineEnding
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('FullName', 'PSPath')]
        [string]$Path,

        [Encoding]$Encoding
    )

    process {
        $ErrorActionPreference = 'Stop'

        $full = Resolve-TextFilePath -Path $Path -MustExist
        $decoded = Read-DecodedText -Path $full -Encoding $Encoding
        if ($decoded.Problem) {
            throw $decoded.Problem
        }

        return [PSCustomObject]@{
            Content    = $decoded.Content
            Encoding   = $decoded.Encoding
            LineEnding = Get-LineEnding -Content $decoded.Content
        }
    }
}
