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

    # PowerShell Function Completer (5 parameters vereist voor functies, zonder -Native)
    Register-ArgumentCompleter -CommandName glog, check, push, pull -ScriptBlock {
        param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
        
        git for-each-ref --format="%(refname:short)" refs/heads refs/remotes refs/tags 2>$null |
        Where-Object { $_ -like "$wordToComplete*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }
}
