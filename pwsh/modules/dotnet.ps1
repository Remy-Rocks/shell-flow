# PowerShell Module for .NET CLI Enhancements

if (Get-Command dotnet -ErrorAction SilentlyContinue) {
    Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        dotnet complete --position $cursorPosition "$commandAst" |
        Where-Object { $_ } |
        ForEach-Object {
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
        $tempRoot = if ($env:TEMP) { $env:TEMP } else { [System.IO.Path]::GetTempPath() }
        $dir = Join-Path $tempRoot "csharp-scratch-$([Guid]::NewGuid())"

        dotnet new console -o $dir | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dir -PathType Container)) {
            Write-Error 'Failed to create scratch project.' -ErrorAction Continue
            return
        }

        Set-Location -LiteralPath $dir
        dotnet new sln -n Scratch | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Failed to create Scratch solution in '$dir'." -ErrorAction Continue
            return
        }

        $csproj = Get-ChildItem -LiteralPath $dir -Filter '*.csproj' | Select-Object -First 1
        if ($csproj) {
            dotnet sln add $csproj.FullName | Out-Null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Created project in '$dir', but could not add '$($csproj.Name)' to the solution."
            }
        }
        sln
    }
}

# Solution Opener (ignores build/dependency folders, prefers shallower matches, then alphabetical)
function sln {
    $rootPath = (Get-Location).Path
    $ignoredSegments = @('bin', 'obj', 'node_modules', '.git')

    $solution = Get-ChildItem -LiteralPath $rootPath -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
    Where-Object {
        if ($_.Extension -notin '.sln', '.slnx') { return $false }
        $rel = [System.IO.Path]::GetRelativePath($rootPath, $_.FullName).Replace('\', '/')
        $parts = $rel -split '/'
        $dirs = if ($parts.Count -gt 1) { $parts[0..($parts.Count - 2)] } else { @() }
        -not ($dirs | Where-Object { $_ -in $ignoredSegments })
    } |
    Sort-Object {
        ([System.IO.Path]::GetRelativePath($rootPath, $_.FullName).Replace('\', '/') -split '/').Count
    }, Name |
    Select-Object -First 1

    if ($solution) {
        Write-Host "Opening $($solution.Name)..." -ForegroundColor Cyan
        Start-Process -FilePath $solution.FullName
    }
    else {
        Write-Host 'No .sln or .slnx file found in this folder.' -ForegroundColor Yellow
    }
}