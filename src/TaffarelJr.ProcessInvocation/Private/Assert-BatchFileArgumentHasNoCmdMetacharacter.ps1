function Assert-BatchFileArgumentHasNoCmdMetacharacter {
    <#
    .SYNOPSIS
        Throws when a Windows batch file would be given an argument that cmd.exe
        could act on.
    .DESCRIPTION
        Not exported. cmd.exe parses a batch file's command line again, by rules
        no argument quoting can satisfy: a double quote can end its quoting, '&'
        and '|' run what follows as a command of its own, '<' and '>' redirect,
        '^' escapes, and '%' expands a variable. So an argument holding any of
        " & | < > ^ % is refused, even a single %, because the arguments are
        joined into one command line, where a % in one can pair with a % in the
        next.

        Arguments without them are left alone, and so is every program that is
        not a batch file.
    .PARAMETER Program
        The name or path of the program, which Test-IsBatchFile judges.
    .PARAMETER Arguments
        The arguments it is about to get.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Program,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Arguments = @()
    )

    if (-not (Test-IsBatchFile -Path $Program)) {
        return
    }

    for ($i = 0; $i -lt $Arguments.Count; $i++) {
        if ($Arguments[$i] -match '["&|<>^%]') {
            $shown = Hide-UrlCredential -Text $Program
            throw "Argument $($i + 1) for the batch file '$shown' holds one of "" & | < > ^ %." +
            ' cmd.exe parses a batch file''s arguments again,' +
            ' where those characters would run commands, redirect, or expand variables.' +
            ' Call the program''s real .exe instead,' +
            ' or pass the value through -StdIn, -Environment, or a file.'
        }
    }
}
