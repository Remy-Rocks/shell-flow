# Git Functions

if (Get-Command git -ErrorAction SilentlyContinue) {
    function gs { git status @args }

    function ga {
        if ($args) { git add @args }
        else { git add . }
    }

    function commit {
        if (-not $args) {
            Write-Host 'Add a message when committing' -ForegroundColor Yellow
            return
        }
        git commit -m ($args -join ' ')
    }

    function push { git push @args }
    function pull { git pull @args }
    function check { git checkout @args }

    function glog {
        param(
            [switch]$s,
            [Parameter(ValueFromRemainingArguments)]
            $rest
        )

        $gitArgs = @('log', '--decorate', '--graph', '--oneline')
        if ($s) { $gitArgs += '--simplify-by-decoration' }
        if ($rest) { $gitArgs += $rest }

        git @gitArgs
    }

    # Shared helpers (OrdinalIgnoreCase avoids treating '[' or '*' as wildcards)
    $gitRefs = {
        param([string]$word)
        git for-each-ref --format='%(refname:short)' refs/heads refs/remotes refs/tags 2>$null |
        Where-Object { $_ -and $_.StartsWith($word, [System.StringComparison]::OrdinalIgnoreCase) } |
        Sort-Object -Unique |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }.GetNewClosure()

    $gitRemoteOrRefs = {
        param([string]$word)
        $candidates = @(
            git remote 2>$null
            git for-each-ref --format='%(refname:short)' refs/heads refs/tags 2>$null
        )
        $candidates |
        Where-Object { $_ -and $_.StartsWith($word, [System.StringComparison]::OrdinalIgnoreCase) } |
        Sort-Object -Unique |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }.GetNewClosure()

    Register-ArgumentCompleter -Native -CommandName check -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        & $gitRefs $wordToComplete
    }.GetNewClosure()

    Register-ArgumentCompleter -Native -CommandName push, pull -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        & $gitRemoteOrRefs $wordToComplete
    }.GetNewClosure()

    Register-ArgumentCompleter -CommandName glog -ParameterName rest -ScriptBlock {
        param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
        & $gitRefs $wordToComplete
    }.GetNewClosure()
}