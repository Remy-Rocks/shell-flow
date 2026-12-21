# PowerShell Module for .NET CLI Enhancements

# Native CLI Autocomplete
if (Get-Command dotnet -ErrorAction SilentlyContinue) {
    Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        dotnet complete --position $cursorPosition "$commandAst" | ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }

    # Shortcuts
    function dr { dotnet run @args }
    function dw { dotnet watch run @args }
    function dt { dotnet test @args }
    function db { dotnet build @args }

    # Temporary C# Sandbox
    function scratch {
        $dir = "$env:TEMP\csharp-scratch-$(Get-Random)"
        dotnet new console -o $dir | Out-Null
        Set-Location $dir
        dotnet new sln -n Scratch | Out-Null
        dotnet sln add (Get-ChildItem *.csproj).FullName | Out-Null
        sln
    }
}

# Solution Opener
function sln {
    $solution = Get-ChildItem -File -Recurse -Depth 2 |
    Where-Object Extension -in '.sln', '.slnx' |
    Select-Object -First 1
    
    if ($solution) {
        Write-Host "Opening $($solution.Name)..." -ForegroundColor Cyan
        Start-Process $solution.FullName
    }
    else {
        Write-Host "No .sln or .slnx file found in this folder." -ForegroundColor Yellow
    }
}
