# Git Functions

if (Get-Command git -ErrorAction SilentlyContinue) {
    function gs { git status @args }
    
    function ga {
        if ($args) { git add @args }
        else { git add . }
    }
    
    function commit { git commit -m "$args" }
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

    # Gedeelde helper met closure voor branch- en tag-completion
    $gitRefs = {
        param($word)
        git for-each-ref --format="%(refname:short)" refs/heads refs/remotes refs/tags 2>$null |
        Where-Object { $_ -like "$word*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }.GetNewClosure()

    # Functies zonder param-blok gedragen zich als native commands
    Register-ArgumentCompleter -Native -CommandName check, push, pull -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        & $gitRefs $wordToComplete
    }.GetNewClosure()

    # Functie met expliciet param-blok gebruikt -ParameterName
    Register-ArgumentCompleter -CommandName glog -ParameterName rest -ScriptBlock {
        param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
        & $gitRefs $wordToComplete
    }.GetNewClosure()
}
