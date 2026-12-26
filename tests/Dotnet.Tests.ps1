BeforeDiscovery {
    $hasDotnet = [bool](Get-Command dotnet -CommandType Application -ErrorAction SilentlyContinue)
}

BeforeAll {
    $root = Split-Path $PSScriptRoot
    if (-not $env:TEMP) { $env:TEMP = [IO.Path]::GetTempPath() }
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { function dotnet { } }
    . "$root/pwsh/modules/dotnet.ps1"

    function New-Case {
        $dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory $dir | Out-Null
        $dir
    }
}

AfterAll { Remove-Variable SFDotnetArgs -Scope Global -ErrorAction SilentlyContinue }

Describe 'dotnet shortcuts' {
    BeforeEach {
        $global:SFDotnetArgs = $null
        Mock dotnet { $global:SFDotnetArgs = @($args) }
    }

    It "<Command> runs 'dotnet <Expected>'" -ForEach @(
        @{ Command = 'dr'; Expected = 'run' }
        @{ Command = 'dw'; Expected = 'watch run' }
        @{ Command = 'dt'; Expected = 'test' }
        @{ Command = 'db'; Expected = 'build' }
    ) {
        & $Command
        ($global:SFDotnetArgs -join ' ') | Should -Be $Expected
    }

    It '<Command> forwards extra arguments' -ForEach @(
        @{ Command = 'dr' }, @{ Command = 'dw' }, @{ Command = 'dt' }, @{ Command = 'db' }
    ) {
        & $Command --configuration Release
        ($global:SFDotnetArgs -join ' ') | Should -Match '--configuration Release$'
    }
}

Describe 'sln' {
    BeforeEach {
        Mock Start-Process { }
        $case = New-Case
        Push-Location $case
    }
    AfterEach { Pop-Location }

    It 'opens a .sln file' {
        New-Item Demo.sln -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like '*Demo.sln' }
    }

    It 'opens a .slnx file' {
        New-Item Demo.slnx -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like '*Demo.slnx' }
    }

    It 'tells the user when there is no solution' {
        New-Item App.csproj -ItemType File | Out-Null
        (sln 6>&1 | Out-String) | Should -Match '\.sln'
        Should -Invoke Start-Process -Times 0 -Exactly
    }

    It 'picks the first solution alphabetically when there are several' {
        New-Item B.sln, A.sln -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like '*A.sln' }
    }

    It 'prefers a root solution over a nested one' {
        New-Item -ItemType Directory 'sub' -Force | Out-Null
        New-Item 'sub/A.sln' -ItemType File | Out-Null
        New-Item 'Z.sln' -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like '*Z.sln' }
    }

    It 'ignores bin, obj, node_modules, and .git folders' {
        New-Item -ItemType Directory 'bin', 'obj', 'node_modules', '.git' -Force | Out-Null
        New-Item 'bin/Fake.sln', 'obj/Fake.sln', 'node_modules/Fake.sln', '.git/Fake.sln' -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 0 -Exactly
    }

    It 'finds a solution two folders down' {
        New-Item -ItemType Directory 'one/two' -Force | Out-Null
        New-Item 'one/two/Deep.sln' -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like '*Deep.sln' }
    }

    It 'does not search deeper than two folders' {
        New-Item -ItemType Directory 'one/two/three' -Force | Out-Null
        New-Item 'one/two/three/TooDeep.sln' -ItemType File | Out-Null
        sln 6>&1 | Out-Null
        Should -Invoke Start-Process -Times 0 -Exactly
    }
}

Describe 'scratch guard' {
    It 'aborts without creating a solution in cwd if dotnet new console fails' {
        $case = New-Case
        Push-Location $case
        try {
            $script:calls = @()
            Mock dotnet {
                $script:calls += ($args -join ' ')
                $global:LASTEXITCODE = 1
            }
            scratch 2>&1 | Out-Null
            $script:calls | Should -HaveCount 1
            $script:calls[0] | Should -Match '^new console'
        }
        finally { Pop-Location }
    }
}

Describe 'scratch' -Skip:(-not ($hasDotnet -and $IsWindows)) {
    BeforeAll {
        $oldTemp = $env:TEMP
        $env:TEMP = Join-Path $TestDrive 'tmp'
        New-Item -ItemType Directory $env:TEMP | Out-Null
    }
    AfterAll { $env:TEMP = $oldTemp }

    It 'creates a console project with a solution and opens it' {
        Mock Start-Process { }
        Push-Location $TestDrive
        try { scratch 6>&1 | Out-Null }
        finally { Pop-Location }
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -match 'Scratch\.slnx?$' }
    }

    It 'can be run repeatedly without clashing' {
        Mock Start-Process { }
        $before = @(Get-ChildItem $env:TEMP -Directory -Filter 'csharp-scratch-*').Count
        Push-Location $TestDrive
        try { scratch 6>&1 | Out-Null; scratch 6>&1 | Out-Null }
        finally { Pop-Location }
        @(Get-ChildItem $env:TEMP -Directory -Filter 'csharp-scratch-*').Count | Should -Be ($before + 2)
    }
}