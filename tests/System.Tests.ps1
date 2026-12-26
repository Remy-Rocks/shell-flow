BeforeAll {
    $root = Split-Path $PSScriptRoot
    if (-not $env:TEMP) { $env:TEMP = [IO.Path]::GetTempPath() }
    if (-not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) { function Get-NetTCPConnection { } }

    . "$root/pwsh/lib/common.ps1"

    $RepoBase = 'https://example.test/raw'
    $ShellFlowDir = Join-Path $TestDrive 'shell-flow'
    $ConfigPath = Join-Path $ShellFlowDir 'config.json'
    $ModulesDir = Join-Path $ShellFlowDir 'modules'
    $ThemeFile = 'shell-flow.omp.json'
    $ThemeFolder = Join-Path $TestDrive 'poshthemes'
    $ThemePath = Join-Path $ThemeFolder $ThemeFile
    $PROFILE = Join-Path $TestDrive 'pwsh/profile.ps1'
    $EnableEnrichment = $false

    . "$root/pwsh/modules/system.ps1"
}

Describe 'port' {
    It 'says so when the port is free' {
        Mock Get-NetTCPConnection { $null }
        (port 5000 6>&1 | Out-String) | Should -Match 'free'
    }

    It 'shows the port, state and owning process' {
        Mock Get-NetTCPConnection {
            [pscustomobject]@{ LocalPort = 5000; State = 'Listen'; OwningProcess = $PID }
        }
        $result = port 5000
        $result.LocalPort | Should -Be 5000
        $result.State | Should -Be 'Listen'
        $result.Process | Should -Not -BeNullOrEmpty
    }

    It 'rejects text instead of a port number' {
        { port abc } | Should -Throw
    }
}

Describe 'shellup' {
    BeforeEach {
        $global:SFUris = @()
        $env:TEMP = Join-Path $TestDrive "tmp-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory $env:TEMP | Out-Null
        Remove-Item (Split-Path $PROFILE), $ShellFlowDir, $ThemeFolder -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory (Split-Path $PROFILE), $ModulesDir | Out-Null
        Set-Content $PROFILE 'old profile'
        Set-Content "$ModulesDir/git.ps1" 'old module'
        Set-Content $ConfigPath '{"version":"0.4.0","sourceUrl":"https://example.test/raw","features":{"enrichment":false}}'
    }
    AfterAll { Remove-Variable SFUris -Scope Global -ErrorAction SilentlyContinue }

    Context 'when every download works' {
        BeforeEach {
            Mock Invoke-WebRequest {
                $global:SFUris += "$Uri"
                $rel = "$Uri".Substring("$RepoBase/".Length)
                Copy-Item -LiteralPath (Join-Path $root $rel) -Destination $OutFile -Force -ErrorAction Stop
            }
        }

        It 'deploys manifest files and updates config.json version while keeping features' {
            $manifest = Read-ShellFlowManifest -Path "$root/manifest.json"
            (shellup *>&1 | Out-String) | Should -Match 'Update complete'
            Test-Path "$ShellFlowDir/lib/common.ps1" | Should -BeTrue
            Test-Path "$ModulesDir/git.ps1" | Should -BeTrue
            Test-Path "$ModulesDir/dotnet.ps1" | Should -BeTrue
            Test-Path "$ModulesDir/system.ps1" | Should -BeTrue
            Test-Path "$ModulesDir/templates.ps1" | Should -BeTrue
            Test-Path "$ShellFlowDir/contracts/template.schema.json" | Should -BeTrue
            Test-Path $ThemePath | Should -BeTrue

            $cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
            $cfg.version | Should -Be $manifest.version
            $cfg.features.enrichment | Should -BeFalse
        }

        It 'keeps a backup of the old profile' {
            shellup *>&1 | Out-Null
            $backup = Get-ChildItem "$PROFILE.bak-*"
            $backup | Should -HaveCount 1
            Get-Content $backup -Raw | Should -Match 'old profile'
        }

        It 'requests manifest.json plus every file listed in it' {
            $manifest = Read-ShellFlowManifest -Path "$root/manifest.json"
            shellup *>&1 | Out-Null
            $global:SFUris | Should -HaveCount ($manifest.files.Count + 1)
            $global:SFUris[0] | Should -Be "$RepoBase/manifest.json"
            $missing = $global:SFUris | Where-Object {
                -not (Test-Path (Join-Path $root $_.Substring("$RepoBase/".Length)))
            }
            $missing | Should -BeNullOrEmpty
        }

        It 'cleans up its temporary folders' {
            shellup *>&1 | Out-Null
            Get-ChildItem $env:TEMP -Filter 'shell-flow-*' | Should -BeNullOrEmpty
        }
    }

    Context 'when a download fails' {
        BeforeEach {
            Mock Invoke-WebRequest {
                $rel = "$Uri".Substring("$RepoBase/".Length)
                Copy-Item -LiteralPath (Join-Path $root $rel) -Destination $OutFile -Force -ErrorAction Stop
            }
            Mock Invoke-WebRequest { throw '404 Not Found' } -ParameterFilter { $Uri -like '*profile.ps1' }
        }

        It 'aborts cleanly and leaves existing files and backups untouched' {
            (shellup *>&1 | Out-String) | Should -Match 'aborted'
            Get-Content $PROFILE -Raw | Should -Match 'old profile'
            Get-Content "$ModulesDir/git.ps1" -Raw | Should -Match 'old module'
            Get-ChildItem "$PROFILE.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
            Get-ChildItem $env:TEMP -Filter 'shell-flow-*' | Should -BeNullOrEmpty
        }
    }

    Context 'when a downloaded script contains HTML instead of PowerShell' {
        BeforeEach {
            Mock Invoke-WebRequest {
                $rel = "$Uri".Substring("$RepoBase/".Length)
                Copy-Item -LiteralPath (Join-Path $root $rel) -Destination $OutFile -Force -ErrorAction Stop
            }
            Mock Invoke-WebRequest {
                Set-Content -LiteralPath $OutFile -Value '<html><body>Login required</body></html>'
            } -ParameterFilter { $Uri -like '*git.ps1' }
        }

        It 'rejects the file before overwriting anything' {
            (shellup *>&1 | Out-String) | Should -Match 'aborted'
            Get-Content "$ModulesDir/git.ps1" -Raw | Should -Match 'old module'
            Get-ChildItem "$PROFILE.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        }
    }
}

Describe 'bonfire' {
    It 'does not exist when enrichment is off' {
        $pwsh = (Get-Command pwsh).Source
        $out = & $pwsh -NoProfile -Command "`$EnableEnrichment = `$false; . '$root/pwsh/modules/system.ps1'; [bool](Get-Command bonfire -CommandType Function -ErrorAction SilentlyContinue)"
        $out | Should -Be 'False'
    }

    It 'runs without errors when enrichment is on' {
        Mock Clear-Host { }
        $EnableEnrichment = $true
        . "$root/pwsh/modules/system.ps1"
        $out = bonfire 6>&1 | Out-String
        $out | Should -Match 'BONFIRE LIT'
    }
}