BeforeAll {
    $root = Split-Path $PSScriptRoot
    if (-not $env:TEMP) { $env:TEMP = [IO.Path]::GetTempPath() }
    # Stub, so the tests also run where this cmdlet does not exist
    if (-not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) { function Get-NetTCPConnection { } }

    # Variables the profile normally provides to the modules
    $RepoBase = 'https://example.test/raw'
    $ThemeFile = 'shell-flow.omp.json'
    $ThemeFolder = Join-Path $TestDrive 'poshthemes'
    $ThemePath = Join-Path $ThemeFolder $ThemeFile
    $ModulesDir = Join-Path $TestDrive 'modules'
    $PROFILE = Join-Path $TestDrive 'pwsh/profile.ps1'
    $EnableEnrichment = $false

    . "$root/pwsh/modules/system.ps1"
}

Describe "port" {
    It "says so when the port is free" {
        Mock Get-NetTCPConnection { $null }
        (port 5000 6>&1 | Out-String) | Should -Match 'free'
    }

    It "shows the port, state and owning process" {
        Mock Get-NetTCPConnection {
            [pscustomobject]@{ LocalPort = 5000; State = 'Listen'; OwningProcess = $PID }
        }
        $result = port 5000
        $result.LocalPort | Should -Be 5000
        $result.State | Should -Be 'Listen'
        $result.Process | Should -Not -BeNullOrEmpty
    }

    It "rejects text instead of a port number" {
        { port abc } | Should -Throw
    }
}

Describe "shellup" {
    BeforeEach {
        $global:SFUris = @()
        $env:TEMP = Join-Path $TestDrive "tmp-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory $env:TEMP | Out-Null
        Remove-Item (Split-Path $PROFILE), $ModulesDir, $ThemeFolder -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory (Split-Path $PROFILE), $ModulesDir | Out-Null
        Set-Content $PROFILE 'old profile'
        Set-Content "$ModulesDir/git.ps1" 'old module'
    }
    AfterAll { Remove-Variable SFUris -Scope Global -ErrorAction SilentlyContinue }

    Context "when every download works" {
        BeforeEach {
            Mock Invoke-WebRequest {
                $global:SFUris += "$Uri"
                Set-Content $OutFile "new: $Uri"
            }
        }

        It "replaces the profile, theme and modules" {
            (shellup *>&1 | Out-String) | Should -Match 'Update complete'
            Get-Content $PROFILE -Raw | Should -Match 'new: .*/pwsh/profile\.ps1'
            Get-Content "$ModulesDir/git.ps1" -Raw | Should -Match 'new: '
            Test-Path "$ModulesDir/dotnet.ps1" | Should -BeTrue
            Test-Path "$ModulesDir/system.ps1" | Should -BeTrue
            Test-Path $ThemePath | Should -BeTrue
        }

        It "keeps a backup of the old profile" {
            shellup *>&1 | Out-Null
            $backup = Get-ChildItem "$PROFILE.bak-*"
            $backup | Should -HaveCount 1
            Get-Content $backup -Raw | Should -Match 'old profile'
        }

        It "only requests files that exist in this repository" {
            shellup *>&1 | Out-Null
            $global:SFUris | Should -HaveCount 5
            $missing = $global:SFUris | Where-Object {
                -not (Test-Path (Join-Path $root $_.Substring("$RepoBase/".Length)))
            }
            $missing | Should -BeNullOrEmpty
        }

        It "cleans up its temporary folder" {
            shellup *>&1 | Out-Null
            Get-ChildItem $env:TEMP -Filter 'shell-flow-update-*' | Should -BeNullOrEmpty
        }
    }

    Context "when a download fails" {
        BeforeEach {
            Mock Invoke-WebRequest { Set-Content $OutFile 'new' }
            Mock Invoke-WebRequest { throw '404 Not Found' } -ParameterFilter { $Uri -like '*profile.ps1' }
        }

        It "aborts with a message" {
            (shellup *>&1 | Out-String) | Should -Match 'aborted'
        }

        It "leaves existing files untouched" {
            shellup *>&1 | Out-Null
            Get-Content $PROFILE -Raw | Should -Match 'old profile'
            Get-Content "$ModulesDir/git.ps1" -Raw | Should -Match 'old module'
            Get-ChildItem "$PROFILE.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        }

        It "still cleans up its temporary folder" {
            shellup *>&1 | Out-Null
            Get-ChildItem $env:TEMP -Filter 'shell-flow-update-*' | Should -BeNullOrEmpty
        }
    }
}

Describe "bonfire" {
    It "does not exist when enrichment is off" {
        # A separate process, so a bonfire from your own profile cannot interfere
        $pwsh = (Get-Command pwsh).Source
        $out = & $pwsh -NoProfile -Command "`$EnableEnrichment = `$false; . '$root/pwsh/modules/system.ps1'; [bool](Get-Command bonfire -CommandType Function -ErrorAction SilentlyContinue)"
        $out | Should -Be 'False'
    }

    It "runs without errors when enrichment is on" {
        Mock Clear-Host { }
        $EnableEnrichment = $true
        . "$root/pwsh/modules/system.ps1"
        $out = bonfire 6>&1 | Out-String
        $out | Should -Match 'BONFIRE LIT'
    }
}