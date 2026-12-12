using namespace System.Diagnostics.CodeAnalysis

function Rename-Token {
    <#
    .SYNOPSIS
        Replaces a placeholder token in file content, file names, and folder
        names.
    .DESCRIPTION
        Two passes, in this order: file contents, then names, longest path
        first. Contents come first because the list of items is taken up
        front, and a rename would stale the path of any file not yet read.
        Names go longest path first for the same reason: renaming a parent
        would stale every path beneath it.

        Neither pass stops at its first failure. The token has already been
        replaced elsewhere by then, and a tree that is half one name and half
        the other is easier to reason about with every gap named at once. So
        each pass collects what it could not do, and this throws at the end if
        anything is on that list: a caller must never land a commit on a tree
        that still says both names. The exception is an approval prompt that
        cannot be answered, such as -Confirm in a session that cannot prompt:
        it stops the run at the first item.

        The match is literal and case-sensitive throughout, so a token that
        differs from its replacement only in case is still a rename. A file is
        read once and written back in the encoding it had, with its line
        endings untouched. A file that has the token but is not valid in its
        encoding, Windows-1252 text for one, is a failure and is not
        rewritten, because doing so would replace each such character for
        good. A file without the token is never looked at that closely.

        Content with a NUL in it is binary, or UTF-16 or UTF-32 text without a
        byte order mark, which looks the same. It is left alone, and a file
        that holds the token in such content is named in Warning. A NUL in the
        first 8 KB that no UTF-16 or UTF-32 byte order mark accounts for
        settles it without the file being decoded: its bytes are searched for
        the token instead.

        Symbolic links and junctions are never followed or read. A link's own
        name is renamed, but the walk does not enter a linked folder, and a
        linked file's content is left to whatever it points at. A link's
        target is never rewritten either, so a link whose target path
        contains the token, such as one pointing at a folder of the tree that
        is being renamed, is named in Warning, to be re-pointed by hand. A
        hard link is an ordinary file with a second name, and is edited like
        any other. A folder that cannot be listed is named in Warning, so a
        partial run is not mistaken for a full one.

        Hidden files and folders are included.

        Before anything is changed, every new name is checked. On Windows one
        that would be unusable (see -To) stops the run before the content
        pass, so an unusable name cannot leave a tree whose contents are
        renamed and whose paths are not.

        -WhatIf and -Confirm name each file whose content holds the token and
        each item whose name does, one at a time. With -Confirm an item that is
        declined is left as it was and not counted. With -WhatIf nothing is
        changed and nothing is returned.

        With -Verbose, names each file as it is written and each item as it is
        renamed.
    .PARAMETER Path
        The folder to search, which must be a folder on the file system. A
        relative path is relative to PowerShell's current location. Only what
        is inside it is renamed: the folder's own name is left as it is, even
        when it holds the token.
    .PARAMETER From
        The token to replace. -WhatIf, -Confirm, -Verbose, the warnings, and
        the error messages show this text, so a secret should not be given
        where that output is kept. It must hold a character that is not white
        space.
    .PARAMETER To
        What to replace it with. It must hold a character that is not white
        space, so unlike Update-FileToken this cannot remove a token. The
        names it makes are judged by the file system this runs on, which is
        the one that will hold the tree. On Windows that refuses a name older
        Windows and many Windows tools treat as a device (CON, NUL, COM1, and
        the like) and one ending in a dot or space; everywhere it must not
        hold a character no file name can hold. -WhatIf, -Confirm, -Verbose,
        and the error messages show the names it makes, so a secret should
        not be given here either.
    .PARAMETER SkipExtension
        Extensions, each with its dot, of files whose content is not worth
        reading, compared without regard to case. Such a file is still
        renamed. Content that turns out to be binary anyway is detected and
        left alone, so this list is a shortcut rather than the safeguard. A
        list given replaces the default one.
    .PARAMETER Exclude
        File and folder names to skip entirely, wherever they sit in the tree.
        An excluded folder is not entered at all. Empty excludes nothing. Each
        name is compared with the whole of an item's name, without regard to
        case and literally: wildcards are not supported, so '*.log' excludes
        only an item named exactly that. A list given replaces the default
        one, so it must name every folder to skip.
    .PARAMETER Force
        Goes ahead when -To contains -From, such as 'Foo' to 'FooBar'. That is
        refused by default because running it again would rename the result
        once more; with -Force the caller is taking that on. No other refusal
        is overridden.
    .PARAMETER WhatIf
        Shows what would happen if the command runs. The command is not run.
    .PARAMETER Confirm
        Prompts for confirmation before the command runs.
    .INPUTS
        None. Nothing can be piped in.
    .OUTPUTS
        System.Management.Automation.PSCustomObject. FilesEdited and
        PathsRenamed are counts. Warning is an array of lines, one for each
        file skipped as binary, folder that could not be listed, and link
        whose target path contains the token; it is empty when there is
        nothing to report. Nothing under -WhatIf.
    .EXAMPLE
        Rename-Token -Path ./MyProject -From 'Placeholder' -To 'MyProject'

        Replaces Placeholder in every file, file name, and folder name under
        MyProject, and throws at the end, naming each item, if any of it could
        not be done.
    .EXAMPLE
        Rename-Token -Path . -From 'Placeholder' -To 'MyProject' `
            -Exclude '.git', 'packages' -WhatIf

        Shows each file and name that would change, entering neither a
        packages folder nor a .git one, and changes nothing. A bin,
        node_modules, or obj folder is entered, because -Exclude replaced the
        default list.
    .LINK
        https://github.com/TaffarelJr/powershell-modules/blob/main/src/TaffarelJr.FileText/README.md
    .LINK
        Update-FileToken
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [SuppressMessageAttribute(
        'PSShouldProcess',
        '',
        Justification = 'The helpers it hands $PSCmdlet to ask its ShouldProcess.')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidatePattern('\S')]
        [string]$From,

        [Parameter(Mandatory)]
        [ValidatePattern('\S')]
        [string]$To,

        [ValidatePattern(
            '^\.',
            ErrorMessage = "an extension starts with a dot, such as '.png' - not '{0}'")]
        [string[]]$SkipExtension = @(
            '.dll'
            '.exe'
            '.gif'
            '.ico'
            '.jpeg'
            '.jpg'
            '.pdf'
            '.png'
            '.snk'
            '.zip'
        ),

        [string[]]$Exclude = @(
            '.git'
            'bin'
            'node_modules'
            'obj'
        ),

        [switch]$Force
    )

    $ErrorActionPreference = 'Stop'

    if (-not $PSBoundParameters.ContainsKey('WhatIf')) {
        $WhatIfPreference = $PSCmdlet.GetVariableValue('WhatIfPreference')
    }

    if (-not $PSBoundParameters.ContainsKey('Confirm')) {
        $ConfirmPreference = $PSCmdlet.GetVariableValue('ConfirmPreference')
    }

    if (-not $PSBoundParameters.ContainsKey('Verbose')) {
        $VerbosePreference = $PSCmdlet.GetVariableValue('VerbosePreference')
    }

    $root = Resolve-TreeRoot -Path $Path
    if ([string]::Equals($From, $To, 'Ordinal')) {
        if ($WhatIfPreference) {
            return
        }

        return [PSCustomObject]@{
            FilesEdited  = 0
            PathsRenamed = 0
            Warning      = @()
        }
    }

    Assert-TokenPair -From $From -To $To -Force:$Force
    $candidates = Get-TokenCandidate -Path $root -Exclude $Exclude
    if ($IsWindows) {
        $unusable = @(Find-UnusableName -Item $candidates.Item -From $From -To $To)
        if ($unusable) {
            $count = $unusable.Count
            $lines = $unusable -join "`n  "
            throw "Cannot rename '$From' to '$To': $count of the new names" +
            " would be unusable on Windows, so nothing was changed:`n  $lines"
        }
    }

    $links = @(Get-LinkWarning -Item $candidates.Item -From $From)
    $content = Edit-ContentToken -Item $candidates.Item -From $From -To $To `
        -SkipExtension $SkipExtension -Cmdlet $PSCmdlet
    $names = Rename-NameToken -Item $candidates.Item -From $From -To $To `
        -Cmdlet $PSCmdlet

    $failed = @($content.Failed) + @($names.Failed)
    if ($failed) {
        $lines = $failed -join "`n  "
        throw "Could not rename '$From' -> '$To' in $($failed.Count) item(s):`n  $lines"
    }

    if ($WhatIfPreference) {
        return
    }

    return [PSCustomObject]@{
        FilesEdited  = $content.Edited
        PathsRenamed = $names.Renamed
        Warning      = @($candidates.Warning) + $links + @($content.Warning)
    }
}
