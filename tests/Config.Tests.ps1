BeforeAll {
    $root = Split-Path $PSScriptRoot
    $schema = "$root/schema.json"
    . "$root/pwsh/lib/common.ps1"

    # Load only the helper functions of install.ps1, without running the installer
    $ast = [System.Management.Automation.Language.Parser]::ParseFile("$root/install.ps1", [ref]$null, [ref]$null)
    foreach ($function in $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    # Runs the real profile with a fake home folder (without lib/common.ps1) and reports what it decided
    function Get-ProfileSettings([string]$ConfigJson) {
        $home2 = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory "$home2/.config/shell-flow" -Force | Out-Null
        if ($null -ne $ConfigJson) { Set-Content "$home2/.config/shell-flow/config.json" $ConfigJson }

        $old = @{ HOME = $env:HOME; USERPROFILE = $env:USERPROFILE }
        try {
            $env:HOME = $env:USERPROFILE = $home2
            $command = ". '$root/pwsh/profile.ps1'; 'RESULT:' + ([pscustomobject]@{ e = [bool]`$EnableEnrichment; r = `$RepoBase } | ConvertTo-Json -Compress)"
            $output = & (Get-Command pwsh).Source -NoProfile -NonInteractive -Command $command *>&1 | Out-String
        }
        finally { $env:HOME = $old.HOME; $env:USERPROFILE = $old.USERPROFILE }

        [pscustomobject]@{
            Output   = $output
            Settings = ($output -split "`r?`n" | Where-Object { $_ -like 'RESULT:*' } | Select-Object -Last 1) -replace '^RESULT:' | ConvertFrom-Json
        }
    }
}

Describe 'schema.json' {
    It 'accepts a complete config' {
        $json = '{"$schema":"https://example.test/schema.json","version":"1.0.0","sourceUrl":"https://example.test/raw","features":{"enrichment":false}}'
        Test-Json -Json $json -SchemaFile $schema | Should -BeTrue
    }

    It 'rejects <Name>' -ForEach @(
        @{ Name = 'a missing features block'; Json = '{"version":"1.0.0","sourceUrl":"https://x.test"}' }
        @{ Name = 'a missing sourceUrl'; Json = '{"version":"1.0.0","features":{"enrichment":true}}' }
        @{ Name = 'enrichment as text'; Json = '{"version":"1.0.0","sourceUrl":"https://x.test","features":{"enrichment":"yes"}}' }
        @{ Name = 'an incomplete version'; Json = '{"version":"1.0","sourceUrl":"https://x.test","features":{"enrichment":true}}' }
        @{ Name = 'an unknown property'; Json = '{"version":"1.0.0","sourceUrl":"https://x.test","features":{"enrichment":true},"extra":1}' }
        @{ Name = 'an unknown feature'; Json = '{"version":"1.0.0","sourceUrl":"https://x.test","features":{"enrichment":true,"turbo":true}}' }
    ) {
        Test-Json -Json $Json -SchemaFile $schema -ErrorAction SilentlyContinue | Should -BeFalse
    }
}

Describe 'profile configuration' {
    BeforeAll { $defaultRepo = 'https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main' }

    It 'uses defaults without a config.json' {
        $result = Get-ProfileSettings $null
        $result.Settings.e | Should -BeTrue
        $result.Settings.r | Should -Be $defaultRepo
    }

    It 'reads enrichment = false' {
        (Get-ProfileSettings '{"version":"1.0.0","sourceUrl":"https://x.test/raw","features":{"enrichment":false}}').Settings.e | Should -BeFalse
    }

    It 'reads a custom sourceUrl' {
        (Get-ProfileSettings '{"version":"1.0.0","sourceUrl":"https://x.test/fork","features":{"enrichment":true}}').Settings.r | Should -Be 'https://x.test/fork'
    }

    It 'falls back to defaults and warns when the file is corrupt' {
        $result = Get-ProfileSettings '{ broken'
        $result.Settings.e | Should -BeTrue
        $result.Settings.r | Should -Be $defaultRepo
        $result.Output | Should -Match 'Invalid config'
    }

    It 'falls back to defaults for an empty object' {
        $result = Get-ProfileSettings '{}'
        $result.Settings.e | Should -BeTrue
        $result.Settings.r | Should -Be $defaultRepo
    }
}

Describe 'Read-YesNo' {
    It "answers '<Answer>' with <Expected>" -ForEach @(
        @{ Answer = ''; Expected = $true }
        @{ Answer = 'y'; Expected = $true }
        @{ Answer = 'Y'; Expected = $true }
        @{ Answer = 'yes'; Expected = $true }
        @{ Answer = 'n'; Expected = $false }
        @{ Answer = 'N'; Expected = $false }
        @{ Answer = 'no'; Expected = $false }
        @{ Answer = 'maybe'; Expected = $false }
    ) {
        Mock Read-Host { $Answer }
        Read-YesNo 'Continue?' | Should -Be $Expected
    }
}

Describe 'version number' {
    BeforeAll {
        $manifest = Read-ShellFlowManifest -Path "$root/manifest.json"
        $version = $manifest.version
    }

    It 'manifest.json declares a SemVer version' {
        $version | Should -Match '^\d+\.\d+\.\d+$'
    }

    It 'is the default in schema.json' {
        (Get-Content "$root/schema.json" -Raw | ConvertFrom-Json).properties.version.default | Should -Be $version
    }

    It 'is the version in the README example' {
        $readme = Get-ChildItem $root -File | Where-Object Name -ieq 'README.md' | Select-Object -First 1
        (Get-Content $readme.FullName -Raw) | Should -Match ('"version":\s*"' + [regex]::Escape($version) + '"')
    }

    It 'has a section in CHANGELOG.md' {
        (Get-Content "$root/CHANGELOG.md" -Raw) | Should -Match ('(?m)^## \[' + [regex]::Escape($version) + '\]')
    }
}