BeforeDiscovery {
    $contracts = Join-Path (Split-Path $PSScriptRoot) 'contracts'
    $valid = @(Get-ChildItem "$contracts/examples/valid" -Filter *.json | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } })
    $invalid = @(Get-ChildItem "$contracts/examples/invalid" -Filter *.json | ForEach-Object { @{ Name = $_.BaseName; Path = $_.FullName } })
}

BeforeAll {
    $root = Split-Path $PSScriptRoot
    $schema = "$root/contracts/preset.schema.json"
    . "$root/pwsh/lib/common.ps1"

    # Load only the helper functions of install.ps1, without running the installer
    $ast = [System.Management.Automation.Language.Parser]::ParseFile("$root/install.ps1", [ref]$null, [ref]$null)
    foreach ($function in $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        . ([scriptblock]::Create($function.Extent.Text))
    }

    function New-PresetFile([string]$Json) {
        $path = Join-Path $TestDrive "$([guid]::NewGuid().ToString('N')).json"
        Set-Content $path $Json
        $path
    }
}

Describe 'contracts/preset.schema.json' {
    It 'is valid JSON and declares draft-07' {
        (Get-Content $schema -Raw | ConvertFrom-Json).'$schema' | Should -Be 'http://json-schema.org/draft-07/schema#'
    }

    It 'has examples for both outcomes' {
        @(Get-ChildItem "$root/contracts/examples/valid" -Filter *.json).Count | Should -BeGreaterOrEqual 3
        @(Get-ChildItem "$root/contracts/examples/invalid" -Filter *.json).Count | Should -BeGreaterOrEqual 10
    }

    It "accepts the example '<Name>'" -ForEach $valid {
        Test-Json -Json (Get-Content $Path -Raw) -SchemaFile $schema | Should -BeTrue
    }

    It "rejects the example '<Name>'" -ForEach $invalid {
        Test-Json -Json (Get-Content $Path -Raw) -SchemaFile $schema -ErrorAction SilentlyContinue | Should -BeFalse
    }

    It "valid example '<Name>' uses its file name as preset name" -ForEach $valid {
        (Get-Content $Path -Raw | ConvertFrom-Json).name | Should -Be $Name
    }

    It 'never allows personal data in a preset' {
        $text = Get-Content $schema -Raw
        $text | Should -Not -Match '"(userName|userEmail|signingKey|email|token|password)"'
    }
}

Describe 'Read-ShellFlowPreset' {
    It "returns the parsed preset for '<Name>'" -ForEach $valid {
        $preset = Read-ShellFlowPreset -Path $Path -SchemaPath $schema
        $preset.name | Should -Be $Name
        $preset.tools | Should -Not -BeNullOrEmpty
    }

    It "refuses '<Name>' with an explanation" -ForEach $invalid {
        { Read-ShellFlowPreset -Path $Path -SchemaPath $schema } | Should -Throw '*not valid*'
    }

    It 'accepts the real ids of the core tools' -ForEach @(
        @{ Id = 'eza-community.eza' }, @{ Id = 'Fastfetch-cli.Fastfetch' }, @{ Id = 'Microsoft.DotNet.SDK.10' },
        @{ Id = 'JanDeDobbeleer.OhMyPosh' }, @{ Id = 'OpenJS.NodeJS.LTS' }, @{ Id = 'Notepad++.Notepad++' }
    ) {
        $path = New-PresetFile ('{"schemaVersion":"1.0.0","name":"id-check","tools":[{"id":"' + $Id + '","provider":"winget"}]}')
        { Read-ShellFlowPreset -Path $path -SchemaPath $schema } | Should -Not -Throw
    }

    It "refuses ids that could carry arguments: '<Id>'" -ForEach @(
        @{ Id = '-Git.Git' }, @{ Id = '--silent.x' }, @{ Id = 'Git.Git evil' }, @{ Id = 'Git.Git;calc' }, @{ Id = 'Git.Git&x' }, @{ Id = 'a.b|c' }
    ) {
        $path = New-PresetFile ('{"schemaVersion":"1.0.0","name":"id-check","tools":[{"id":"' + $Id + '","provider":"winget"}]}')
        { Read-ShellFlowPreset -Path $path -SchemaPath $schema } | Should -Throw '*not valid*'
    }

    It 'accepts every package id that install.ps1 itself installs' {
        $ids = [regex]::Matches((Get-Content "$root/install.ps1" -Raw), 'Id = "([^"]+)"').Groups |
        Where-Object { $_.Name -eq '1' } | ForEach-Object Value
        $ids.Count | Should -BeGreaterOrEqual 6
        foreach ($id in $ids) {
            $path = New-PresetFile ('{"schemaVersion":"1.0.0","name":"id-check","tools":[{"id":"' + $id + '","provider":"winget"}]}')
            { Read-ShellFlowPreset -Path $path -SchemaPath $schema } | Should -Not -Throw
        }
    }

    It 'names the offending value in the explanation' {
        $path = "$root/contracts/examples/invalid/unknown-provider.json"
        $message = try { Read-ShellFlowPreset -Path $path -SchemaPath $schema } catch { $_.Exception.Message }
        $message.Length | Should -BeGreaterThan 'Preset is not valid:'.Length
    }

    It 'refuses a file that does not exist' {
        { Read-ShellFlowPreset -Path "$TestDrive/nope.json" -SchemaPath $schema } | Should -Throw '*not found*'
    }

    It 'refuses the same tool twice, whatever the capitalisation' {
        $path = New-PresetFile '{"schemaVersion":"1.0.0","name":"duplicates","tools":[{"id":"Git.Git","provider":"winget"},{"id":"git.git","provider":"winget"}]}'
        { Read-ShellFlowPreset -Path $path -SchemaPath $schema } | Should -Throw '*Duplicate*'
    }

    Context 'when the schema is bypassed' {
        BeforeAll {
            $lax = Join-Path $TestDrive 'lax.schema.json'
            Set-Content $lax '{}'
        }

        It 'still refuses a package id with arguments' {
            $path = New-PresetFile '{"tools":[{"id":"Git.Git --override evil","provider":"winget"}]}'
            { Read-ShellFlowPreset -Path $path -SchemaPath $lax } | Should -Throw '*Invalid package id*'
        }

        It 'still refuses another provider' {
            $path = New-PresetFile '{"tools":[{"id":"Git.Git","provider":"scoop"}]}'
            { Read-ShellFlowPreset -Path $path -SchemaPath $lax } | Should -Throw '*provider*'
        }
    }
}

Describe 'ConvertTo-InstallPlan' {
    It 'turns every tool into a package with the same id' {
        $preset = Read-ShellFlowPreset -Path "$root/contracts/examples/valid/school-dotnet.json" -SchemaPath $schema
        $plan = ConvertTo-InstallPlan $preset
        $plan.Packages.Id | Should -Be $preset.tools.id
        $plan.Packages.Id | Should -Contain 'Microsoft.DotNet.SDK.10'
    }

    It 'treats omitted features as off' {
        $preset = Read-ShellFlowPreset -Path "$root/contracts/examples/valid/minimal.json" -SchemaPath $schema
        $options = (ConvertTo-InstallPlan $preset).Options
        $options.Keys | Should -HaveCount 4
        $options.Values | Where-Object { $_ } | Should -BeNullOrEmpty
    }

    It 'maps every feature to the matching installer option' {
        $preset = Read-ShellFlowPreset -Path "$root/contracts/examples/valid/personal-full.json" -SchemaPath $schema
        $options = (ConvertTo-InstallPlan $preset).Options
        $options.Font | Should -BeTrue
        $options.Enrichment | Should -BeTrue
        $options.Terminal | Should -BeTrue
        $options.GitConfig | Should -BeTrue
    }

    It 'marks tools as required unless the preset says otherwise' {
        $preset = '{"tools":[{"id":"A.B","provider":"winget"},{"id":"C.D","provider":"winget","required":false}]}' | ConvertFrom-Json
        $plan = ConvertTo-InstallPlan $preset
        $plan.Packages[0].Required | Should -BeTrue
        $plan.Packages[1].Required | Should -BeFalse
    }

    It 'handles a preset without tools' {
        $plan = ConvertTo-InstallPlan ('{"tools":[]}' | ConvertFrom-Json)
        @($plan.Packages) | Should -HaveCount 0
    }
}