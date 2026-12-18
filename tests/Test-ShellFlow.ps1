# tests/Test-ShellFlow.ps1 - end-to-end test. OVERWRITES your profile and configs!
param([switch]$Force)

if (-not $env:CI -and -not $Force) {
    Write-Host "Run this only in CI or on a throwaway account (use -Force)." -ForegroundColor Yellow
    exit 1
}

$root = Split-Path $PSScriptRoot
$failed = 0
$shellDir = "$HOME\.config\shell-flow"

function Assert-Check([string]$Name, [scriptblock]$Test) {
    $ErrorActionPreference = 'Stop'
    try {
        if (-not (& $Test)) { throw "condition was false" }
        Write-Host "[PASS] $Name" -ForegroundColor Green
    }
    catch {
        Write-Host "[FAIL] $Name - $($_.Exception.Message)" -ForegroundColor Red
        $script:failed++
    }
}

# Fake winget and an isolated git config: nothing gets installed, nothing prompts
function winget { $global:LASTEXITCODE = 0 }
$env:GIT_CONFIG_GLOBAL = Join-Path ([IO.Path]::GetTempPath()) "sf-gitconfig-$(Get-Random)"
git config --global user.name "Test"
git config --global user.email "test@example.com"

Write-Host "`n== Repository" -ForegroundColor Cyan
foreach ($file in 'install.ps1', 'setup.cmd', 'schema.json', 'README.md', 'LICENSE', 'pwsh\profile.ps1',
    'config\.poshthemes\shell-flow.omp.json', 'config\.poshthemes\shaders\irithyll_snow.hlsl',
    'config\terminal\Win.Terminal.Settings.json', 'config\git\config') {
    Assert-Check "exists: $file" { Test-Path "$root\$file" }
}
foreach ($script in Get-ChildItem $root -Recurse -Filter *.ps1) {
    Assert-Check "parses: $($script.Name)" {
        $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$null, [ref]$errors)
        -not $errors
    }
}
foreach ($json in Get-ChildItem "$root\config", "$root\schema.json" -Recurse -Include *.json, *.jsonc) {
    Assert-Check "valid JSON: $($json.Name)" { $null = Get-Content $json -Raw | ConvertFrom-Json; $true }
}
Assert-Check "no placeholders left" {
    -not (Get-ChildItem $root -Recurse -Include *.ps1, *.json, *.md -Exclude Test-ShellFlow.ps1 |
        Select-String -SimpleMatch '<YOUR_')
}
Assert-Check "no hardcoded user paths in config" {
    -not (Get-ChildItem "$root\config" -Recurse -File | Select-String -Pattern 'C:[\\/]+Users')
}
Assert-Check "no identity in shared git config" {
    -not (Select-String "$root\config\git\config" -Pattern '^\s*\[user\]')
}

Write-Host "`n== Installer" -ForegroundColor Cyan
if (Get-Command powershell.exe -ErrorAction SilentlyContinue) {
    Assert-Check "Windows PowerShell 5.1 gets a clear message" {
        $fake = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "sf-fake-$(Get-Random)")
        Set-Content "$fake\winget.cmd" '@exit /b 0'
        $path = $env:Path
        try {
            $env:Path = "$fake;$env:Path"
            $out = powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root\install.ps1" -Minimal *>&1 | Out-String
            if ($out -notmatch '7\.2|Setup complete') { throw "Unexpected output: $out" }
            $true
        }
        finally {
            $env:Path = $path
            Remove-Item $fake -Recurse -Force
        }
    }
}
Assert-Check "conflicting flags are rejected" {
    $ErrorActionPreference = 'Continue'
    pwsh -NoProfile -File "$root\install.ps1" -Full -Minimal *> $null
    $LASTEXITCODE -ne 0
}

# Pretend Windows Terminal is installed
$wtState = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_test\LocalState"
New-Item -ItemType Directory -Force -Path $wtState | Out-Null

Assert-Check "-Minimal installs profile, theme and modules" {
    & "$root\install.ps1" -Minimal | Out-Null
    $expected = @(Get-ChildItem "$root\pwsh\modules" -Filter *.ps1).Count
    (Test-Path $PROFILE) -and (Test-Path "$HOME\.poshthemes\shell-flow.omp.json") -and
    @(Get-ChildItem "$shellDir\modules" -Filter *.ps1).Count -eq $expected
}
Assert-Check "-Minimal leaves Terminal and git alone" {
    -not (Test-Path "$wtState\settings.json") -and -not (git config --global --get-all include.path)
}
Assert-Check "-Full installs, twice in a row" {
    & "$root\install.ps1" -Full | Out-Null
    Start-Sleep -Seconds 1
    & "$root\install.ps1" -Full | Out-Null
    $true
}
Assert-Check "git include added exactly once" { @(git config --global --get-all include.path).Count -eq 1 }
Assert-Check "Terminal settings and shader deployed" {
    (Test-Path "$wtState\settings.json") -and (Test-Path "$shellDir\shaders\irithyll_snow.hlsl")
}
Assert-Check "profile backup created" { Test-Path "$PROFILE.bak-*" }
Assert-Check "config.json matches schema" {
    Test-Json -Json (Get-Content "$shellDir\config.json" -Raw) -SchemaFile "$root\schema.json"
}

Write-Host "`n== Profile and modules" -ForegroundColor Cyan
function Test-ProfileLoad {
    pwsh -NoProfile -NonInteractive -Command "`$ErrorActionPreference='Stop'; . '$PROFILE'" *>&1 | Out-Host
    $LASTEXITCODE -eq 0
}
Assert-Check "profile loads without errors" { Test-ProfileLoad }
Assert-Check "profile survives a broken config.json" {
    $original = Get-Content "$shellDir\config.json" -Raw
    try {
        Set-Content "$shellDir\config.json" '{ broken'
        Test-ProfileLoad
    }
    finally { Set-Content "$shellDir\config.json" $original }
}

. $PROFILE

foreach ($command in 'gs', 'ga', 'commit', 'push', 'pull', 'check', 'glog', 'dr', 'dw', 'dt', 'db', 'sln', 'scratch', 'port', 'shellup', 'bonfire') {
    Assert-Check "command: $command" { [bool](Get-Command $command -CommandType Function) }
}

$work = Join-Path ([IO.Path]::GetTempPath()) "sf-test-$(Get-Random)"
New-Item -ItemType Directory $work | Out-Null
Push-Location $work
git init -q -b test-branch
git commit -q --allow-empty -m init

foreach ($line in 'check test', 'push test', 'glog test') {
    Assert-Check "tab completion: $line" {
        (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches.CompletionText -contains 'test-branch'
    }
}

# Capture instead of opening Visual Studio
function Start-Process { param($FilePath) $script:opened = $FilePath }

Assert-Check "sln finds a .slnx file" {
    Set-Content "$work\Demo.slnx" '<Solution />'
    sln
    $script:opened -like '*Demo.slnx'
}
if (Get-Command dotnet -ErrorAction SilentlyContinue) {
    Assert-Check "scratch creates and opens a solution" {
        $script:opened = $null
        scratch
        $script:opened -match 'Scratch\.slnx?$'
    }
}
Set-Location $work
Assert-Check "port reports a listening port" {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try { [bool](port $listener.LocalEndpoint.Port) }
    finally { $listener.Stop() }
}

# Serve "downloads" from the checkout, so wrong repo paths are caught
function Invoke-WebRequest {
    param($Uri, $OutFile)
    Copy-Item (Join-Path $root $Uri.Replace("$RepoBase/", '')) $OutFile -ErrorAction Stop
}
Assert-Check "shellup finds every file it downloads" {
    (shellup *>&1 | Out-String) -notmatch 'afgebroken|aborted|failed'
}

Pop-Location
Remove-Item $work, $env:GIT_CONFIG_GLOBAL -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "`n$failed check(s) failed." -ForegroundColor ($failed ? 'Red' : 'Green')
exit [int]($failed -gt 0)