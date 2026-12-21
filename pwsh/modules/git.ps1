# Git Functions

if (Get-Command git -ErrorAction SilentlyContinue) {
    function gs { git status @args }
    
    function ga {
        if ($args) { git add @args }
        else { git add . }
    }
    
    function commit {
        if (-not $args) {
            Write-Host "Add a message when committing" -ForegroundColor Yellow
            return
        }
        git commit -m "$args"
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

        git @gitArgs @rest
    }

    # Shared helper with closure for branch and tag completion
    $gitRefs = {
        param($word)
        git for-each-ref --format="%(refname:short)" refs/heads refs/remotes refs/tags 2>$null |
        Where-Object { $_ -like "$word*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }.GetNewClosure()

    # Functions without a param block behave like native commands
    Register-ArgumentCompleter -Native -CommandName check, push, pull -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        & $gitRefs $wordToComplete
    }.GetNewClosure()

    # Function with an explicit param block uses -ParameterName
    Register-ArgumentCompleter -CommandName glog -ParameterName rest -ScriptBlock {
        param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
        & $gitRefs $wordToComplete
    }.GetNewClosure()
}
