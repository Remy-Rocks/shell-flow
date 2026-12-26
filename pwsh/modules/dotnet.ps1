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
        $dir = Join-Path ([System.IO.Path]::GetTempPath()) "csharp-scratch-$([Guid]::NewGuid())"
        dotnet new console -o $dir | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dir)) {
            Write-Error "Failed to create scratch project."
            return
        }

        Set-Location -LiteralPath $dir
        dotnet new sln -n Scratch | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Failed to create Scratch solution in '$dir'."
            return
        }

        $csproj = Get-ChildItem -LiteralPath $dir -Filter *.csproj | Select-Object -First 1
        if ($csproj) {
            dotnet sln add $csproj.FullName | Out-Null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Created project in '$dir', but could not add '$($csproj.Name)' to the solution."
            }
        }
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
