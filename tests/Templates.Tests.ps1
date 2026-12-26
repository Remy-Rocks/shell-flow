BeforeDiscovery {
    $contracts = Join-Path (Split-Path $PSScriptRoot) 'contracts'
    $valid = @(Get-ChildItem "$contracts/template-examples/valid" -Filter *.json | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } })
    $invalid = @(Get-ChildItem "$contracts/template-examples/invalid" -Filter *.json | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } })
}

BeforeAll {
    $root = Split-Path $PSScriptRoot
    $schema = "$root/contracts/template.schema.json"
    . "$root/pwsh/lib/common.ps1"
    . "$root/pwsh/modules/templates.ps1"

    function New-TempCase {
        $dir = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $dir
    }

    function New-SampleTemplate {
        $tpl = New-TempCase
        New-Item -ItemType Directory -Path "$tpl/variants/api", "$tpl/variants/worker", "$tpl/docs" -Force | Out-Null
        Set-Content "$tpl/template.json" (Get-Content "$root/contracts/template-examples/valid/dotnet-service.json" -Raw)
        Set-Content "$tpl/README.md" '# __PROJECT_NAME__ (__PROJECT_SLUG__)'
        Set-Content "$tpl/docs/template-guide.md" 'Setup docs only'
        Set-Content "$tpl/__PROJECT_NAMESPACE__.cs" 'namespace __PROJECT_NAMESPACE__;'
        Set-Content "$tpl/variants/api/Program.cs" 'Console.WriteLine("api:__PROJECT_NAME__");'
        Set-Content "$tpl/variants/worker/Program.cs" 'Console.WriteLine("worker:__PROJECT_NAME__");'
        Set-Content "$tpl/docker-compose.yml" 'services: {}'
        [System.IO.File]::WriteAllBytes("$tpl/icon.bin", [byte[]](0x89, 0x50, 0x00, 0x47))
        $tpl
    }
}

Describe 'contracts/template.schema.json' {
    It 'is valid JSON and declares draft-07' {
        (Get-Content $schema -Raw | ConvertFrom-Json).'$schema' | Should -Be 'http://json-schema.org/draft-07/schema#'
    }

    It "accepts valid template example '<Name>'" -ForEach $valid {
        Test-Json -Json (Get-Content $Path -Raw) -SchemaFile $schema | Should -BeTrue
    }

    It "rejects invalid template example '<Name>'" -ForEach $invalid {
        Test-Json -Json (Get-Content $Path -Raw) -SchemaFile $schema -ErrorAction SilentlyContinue | Should -BeFalse
    }

    It 'never allows script execution fields' {
        $text = Get-Content $schema -Raw
        $text | Should -Not -Match '"(postCopyScript|setupScript|command|commands|url)"'
    }
}

Describe 'Read-ShellFlowTemplate' {
    It 'rejects a defaultVariant that does not exist' {
        $path = Join-Path (New-TempCase) 'template.json'
        Set-Content $path '{"schemaVersion":"1.0.0","name":"bad-default","defaultVariant":"ghost","variants":{"api":{}}}'
        { Read-ShellFlowTemplate -ManifestPath $path -SchemaPath $schema } | Should -Throw '*defaultVariant*'
    }

    It 'rejects case-insensitive duplicate variant names' {
        $lax = Join-Path (New-TempCase) 'lax.schema.json'
        Set-Content $lax '{}'
        $path = Join-Path (New-TempCase) 'template.json'
        Set-Content $path '{"schemaVersion":"1.0.0","name":"dup-var","variants":{"api":{},"API":{}}}'
        { Read-ShellFlowTemplate -ManifestPath $path -SchemaPath $schema } | Should -Throw '*not valid*'
        { Read-ShellFlowTemplate -ManifestPath $path -SchemaPath $lax } | Should -Throw '*Duplicate*'
    }
}

Describe 'newproj registry and scaffolding' {
    BeforeEach {
        $case = New-TempCase
        $regPath = Join-Path $case 'templates.json'
        $outDir = Join-Path $case 'out'
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
        $tpl = New-SampleTemplate
    }

    It 'saves, lists, and removes aliases' {
        newproj save dotnet "local:$tpl" -Variant api -Description 'Test tpl' -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null
        $table = newproj list -RegistryPath $regPath -SchemaPath $schema
        $table | Should -Not -BeNullOrEmpty
        $saved = Get-Content $regPath -Raw | ConvertFrom-Json -AsHashtable
        $saved.templates['dotnet'].defaultVariant | Should -Be 'api'

        newproj rm dotnet -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null
        $after = Get-Content $regPath -Raw | ConvertFrom-Json -AsHashtable
        $after.templates.Count | Should -Be 0
    }

    It 'rejects reserved names as aliases' {
        { newproj save save "local:$tpl" -RegistryPath $regPath -SchemaPath $schema -ErrorAction Stop } | Should -Throw '*Invalid alias*'
    }

    It 'supports -DryRun without writing any files' {
        newproj save dotnet "local:$tpl" -Variant api -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null
        $out = newproj dotnet:worker MyWorker -Destination $outDir -DryRun -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-String
        $out | Should -Match 'DRY RUN'
        Test-Path (Join-Path $outDir 'MyWorker') | Should -BeFalse
    }

    It 'scaffolds the requested variant, removes cleanup/excluded files, replaces tokens, preserves binaries, and starts clean git' {
        newproj save dotnet "local:$tpl" -Variant api -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null
        newproj dotnet:worker My.CoolApp -Destination $outDir -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null

        $proj = Join-Path $outDir 'My.CoolApp'
        Test-Path "$proj/template.json" | Should -BeFalse
        Test-Path "$proj/docs/template-guide.md" | Should -BeFalse
        Test-Path "$proj/variants" | Should -BeFalse
        Test-Path "$proj/Program.cs" | Should -BeTrue
        Get-Content "$proj/Program.cs" -Raw | Should -Match 'worker:My\.CoolApp'
        Get-Content "$proj/README.md" -Raw | Should -Match 'My\.CoolApp \(my-cool-app\)'
        Test-Path "$proj/My.CoolApp.cs" | Should -BeTrue
        Get-Content "$proj/My.CoolApp.cs" -Raw | Should -Match 'namespace My\.CoolApp;'
        [System.IO.File]::ReadAllBytes("$proj/icon.bin") | Should -Be ([byte[]](0x89, 0x50, 0x00, 0x47))

        if (Get-Command git -ErrorAction SilentlyContinue) {
            Test-Path "$proj/.git" | Should -BeTrue
        }
    }

    It 'respects minimal variant exclusions and -NoGit' {
        newproj save dotnet "local:$tpl" -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null
        newproj dotnet:minimal PlainApp -Destination $outDir -NoGit -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null

        $proj = Join-Path $outDir 'PlainApp'
        Test-Path "$proj/docker-compose.yml" | Should -BeFalse
        Test-Path "$proj/Program.cs" | Should -BeFalse
        Test-Path "$proj/.git" | Should -BeFalse
    }

    It 'creates no partial folder when an overlayDir is missing' {
        $badTpl = New-TempCase
        Set-Content "$badTpl/template.json" '{"schemaVersion":"1.0.0","name":"missing-overlay","variants":{"api":{"overlayDir":"variants/nope"}}}'
        newproj save broken "local:$badTpl" -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null

        { newproj broken:api BrokenApp -Destination $outDir -RegistryPath $regPath -SchemaPath $schema -ErrorAction Stop } | Should -Throw '*overlayDir*'
        Test-Path (Join-Path $outDir 'BrokenApp') | Should -BeFalse
    }

    It 'completes saved aliases and local variant names' {
        $oldReg = $script:SfTemplatesRegistryPath
        try {
            $script:SfTemplatesRegistryPath = $regPath
            newproj save dotnet "local:$tpl" -Variant api -RegistryPath $regPath -SchemaPath $schema 6>&1 | Out-Null

            $aliases = (TabExpansion2 -inputScript 'newproj dot' -cursorColumn 11).CompletionMatches.CompletionText
            $aliases | Should -Contain 'dotnet'

            $variants = (TabExpansion2 -inputScript 'newproj dotnet:' -cursorColumn 15).CompletionMatches.CompletionText
            $variants | Should -Contain 'dotnet:api'
            $variants | Should -Contain 'dotnet:worker'
            $variants | Should -Contain 'dotnet:minimal'
        }
        finally {
            $script:SfTemplatesRegistryPath = $oldReg
        }
    }
}