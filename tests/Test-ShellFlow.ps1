# tests/Test-ShellFlow.ps1 - end-to-end test. OVERWRITES your profile and configs!
param([switch]$Force)

if (-not $env:CI -and -not $Force) {
    Write-Host 'Run this only in CI or on a throwaway account (use -Force).' -ForegroundColor Yellow
    exit 1
}

$root = Split-Path $PSScriptRoot
$failed = 0
$shellDir = "$HOME\.config\shell-flow"

function Assert-Check([string]$Name, [scriptblock]$Test) {
    $ErrorActionPreference = 'Stop'
    try {
        if (-not (& $Test)) { throw 'condition was false' }
        Write-Host "[PASS] $Name" -ForegroundColor Green
    }
    catch {
        Write-Host "[FAIL] $Name - $($_.Exception.Message)" -ForegroundColor Red
        $script:failed++
    }
}

# A winget that does nothing, for tests that start a new process
function New-FakeWinget {
    $dir = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "sf-fake-$(Get-Random)")
    if ($IsWindows) { Set-Content "$dir\winget.cmd" '@exit /b 0' }
    else { Set-Content "$dir/winget" "#!/bin/sh`nexit 0"; chmod +x "$dir/winget" }
    $dir.FullName
}

# Feeds answers to install.ps1 -Custom in a separate process
function Invoke-Custom([string[]]$Answers) {
    $fake = New-FakeWinget
    $oldPath = $env:PATH
    try {
        $env:PATH = "$fake$([IO.Path]::PathSeparator)$env:PATH"
        $out = $Answers | & (Get-Command pwsh).Source -NoProfile -File "$root\install.ps1" -Custom *>&1 | Out-String
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = $out }
    }
    finally {
        $env:PATH = $oldPath
        Remove-Item $fake -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# Fake winget and an isolated git config: nothing gets installed, nothing prompts
$global:WingetCalls = @()
function winget { $global:WingetCalls += , @($args); $global:LASTEXITCODE = 0 }
$env:GIT_CONFIG_GLOBAL = Join-Path ([IO.Path]::GetTempPath()) "sf-gitconfig-$(Get-Random)"
git config --global user.name 'Test'
git config --global user.email 'test@example.com'

Write-Host "`n== Repository" -ForegroundColor Cyan
foreach ($file in 'install.ps1', 'setup.cmd', 'schema.json', 'manifest.json', 'LICENSE',
    'pwsh\lib\common.ps1', 'pwsh\profile.ps1', 'pwsh\modules\templates.ps1',
    'contracts\preset.schema.json', 'contracts\template.schema.json',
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
foreach ($json in Get-ChildItem "$root\config", "$root\schema.json", "$root\manifest.json", "$root\contracts\template.schema.json", "$root\contracts\preset.schema.json" -Recurse -Include *.json, *.jsonc) {
    Assert-Check "valid JSON: $($json.Name)" { $null = Get-Content $json -Raw | ConvertFrom-Json; $true }
}
Assert-Check 'exists: README.md (any capitalisation)' {
    [bool](Get-ChildItem $root -File | Where-Object Name -ieq 'README.md')
}
Assert-Check 'no placeholders left' {
    -not (Get-ChildItem $root -Recurse -Include *.ps1, *.json, *.md -Exclude Test-ShellFlow.ps1 |
        Select-String -SimpleMatch '<YOUR_')
}
Assert-Check 'no hardcoded user paths in config' {
    -not (Get-ChildItem "$root\config" -Recurse -File | Select-String -Pattern 'C:[\\/]+Users')
}
Assert-Check 'no identity in shared git config' {
    -not (Select-String "$root\config\git\config" -Pattern '^\s*\[user\]')
}

Write-Host "`n== Installer" -ForegroundColor Cyan
if (Get-Command powershell.exe -ErrorAction SilentlyContinue) {
    Assert-Check 'Windows PowerShell 5.1 gets a clear message' {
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
Assert-Check 'conflicting flags are rejected' {
    $ErrorActionPreference = 'Continue'
    pwsh -NoProfile -File "$root\install.ps1" -Full -Minimal *> $null
    $LASTEXITCODE -ne 0
}

# Pretend Windows Terminal is installed
$wtState = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_test\LocalState"
New-Item -ItemType Directory -Force -Path $wtState | Out-Null

Assert-Check '-Minimal installs profile, helper, theme, schemas, and modules' {
    & "$root\install.ps1" -Minimal | Out-Null
    $expected = @(Get-ChildItem "$root\pwsh\modules" -Filter *.ps1).Count
    (Test-Path $PROFILE) -and (Test-Path "$HOME\.poshthemes\shell-flow.omp.json") -and
    (Test-Path "$shellDir\lib\common.ps1") -and
    (Test-Path "$shellDir\contracts\template.schema.json") -and
    (Test-Path "$shellDir\contracts\preset.schema.json") -and
    @(Get-ChildItem "$shellDir\modules" -Filter *.ps1).Count -eq $expected
}
Assert-Check '-Minimal leaves Terminal and git alone' {
    -not (Test-Path "$wtState\settings.json") -and -not (git config --global --get-all include.path)
}
# Custom asks 7 package questions, then font, enrichment, Terminal and Git
Assert-Check "-Custom, every answer 'n': only the basics" {
    $result = Invoke-Custom (1..11 | ForEach-Object { 'n' })
    $config = Get-Content "$shellDir\config.json" -Raw | ConvertFrom-Json
    ($result.Code -eq 0) -and ($config.features.enrichment -eq $false) -and
    -not (Test-Path "$wtState\settings.json") -and -not (git config --global --get-all include.path)
}
Assert-Check "-Custom, enrichment 'y': config.json follows the answer" {
    $result = Invoke-Custom ((1..7 | ForEach-Object { 'n' }) + 'n', 'y', 'n', 'n')
    $config = Get-Content "$shellDir\config.json" -Raw | ConvertFrom-Json
    ($result.Code -eq 0) -and ($config.features.enrichment -eq $true)
}
if ($IsWindows) {
    Assert-Check 'setup.cmd runs the installer' {
        $fake = New-FakeWinget
        $oldPath = $env:PATH
        try {
            $env:PATH = "$fake;$env:PATH"
            $out = $null | & "$root\setup.cmd" -Minimal *>&1 | Out-String
            ($LASTEXITCODE -eq 0) -and ($out -match 'Setup complete')
        }
        finally { $env:PATH = $oldPath; Remove-Item $fake -Recurse -Force -ErrorAction SilentlyContinue }
    }
    Assert-Check 'setup.cmd stops clearly when winget is missing' {
        $oldPath = $env:PATH
        try {
            $env:PATH = "$env:SystemRoot\System32"
            $out = $null | & "$root\setup.cmd" -Minimal *>&1 | Out-String
            ($LASTEXITCODE -eq 1) -and ($out -match 'winget')
        }
        finally { $env:PATH = $oldPath }
    }
}

# Presets: validated first, then applied exactly as written
function Get-RequestedIds { $global:WingetCalls | ForEach-Object { $_[[array]::IndexOf($_, '--id') + 1] } }
$presets = "$root\contracts\examples"

Assert-Check '-Preset installs exactly the tools of the preset' {
    $global:WingetCalls = @()
    & "$root\install.ps1" -Preset "$presets\valid\school-dotnet.json" | Out-Null
    $expected = (Get-Content "$presets\valid\school-dotnet.json" -Raw | ConvertFrom-Json).tools.id
    -not (Compare-Object @(Get-RequestedIds) $expected)
}
Assert-Check '-Preset applies the features of the preset' {
    & "$root\install.ps1" -Preset "$presets\valid\personal-full.json" | Out-Null
    $on = (Get-Content "$shellDir\config.json" -Raw | ConvertFrom-Json).features.enrichment -eq $true
    & "$root\install.ps1" -Preset "$presets\valid\minimal.json" | Out-Null
    $off = (Get-Content "$shellDir\config.json" -Raw | ConvertFrom-Json).features.enrichment -eq $false
    $on -and $off
}
Assert-Check '-Preset with an invalid file stops before installing anything' {
    $global:WingetCalls = @()
    $threw = $false
    try { & "$root\install.ps1" -Preset "$presets\invalid\tool-id-with-arguments.json" *>&1 | Out-Null }
    catch { $threw = $true }
    $threw -and -not $global:WingetCalls
}
Assert-Check '-Preset cannot be combined with -Full' {
    $ErrorActionPreference = 'Continue'
    pwsh -NoProfile -File "$root\install.ps1" -Preset "$presets\valid\minimal.json" -Full *> $null
    $LASTEXITCODE -ne 0
}
if (Get-Command powershell.exe -ErrorAction SilentlyContinue) {
    Assert-Check 'Windows PowerShell 5.1 forwards -Preset, even with spaces in the path' {
        $fake = New-FakeWinget
        $spaced = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "sf preset $(Get-Random)")
        Copy-Item "$presets\valid\minimal.json" "$spaced\my preset.json"
        $oldPath = $env:PATH
        try {
            $env:PATH = "$fake;$env:PATH"
            $out = powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root\install.ps1" -Preset "$spaced\my preset.json" *>&1 | Out-String
            $out -match "Applying preset 'minimal'"
        }
        finally { $env:PATH = $oldPath; Remove-Item $fake, $spaced -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Assert-Check '-Full installs, twice in a row' {
    & "$root\install.ps1" -Full | Out-Null
    Start-Sleep -Seconds 1
    & "$root\install.ps1" -Full | Out-Null
    $true
}
Assert-Check 'git include added exactly once' { @(git config --global --get-all include.path).Count -eq 1 }
Assert-Check 'Terminal settings and shader deployed' {
    (Test-Path "$wtState\settings.json") -and (Test-Path "$shellDir\shaders\irithyll_snow.hlsl")
}
Assert-Check 'profile backup created' { Test-Path "$PROFILE.bak-*" }
Assert-Check 'config.json matches schema' {
    Test-Json -Json (Get-Content "$shellDir\config.json" -Raw) -SchemaFile "$root\schema.json"
}

Assert-Check '-Full without Windows Terminal skips its settings without failing' {
    $oldLocal = $env:LOCALAPPDATA
    $env:LOCALAPPDATA = (New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "sf-empty-$(Get-Random)")).FullName
    try { $out = & "$root\install.ps1" -Full *>&1 | Out-String }
    finally { $env:LOCALAPPDATA = $oldLocal }
    $out -match 'Windows Terminal not found'
}

Write-Host "`n== Profile and modules" -ForegroundColor Cyan
function Test-ProfileLoad {
    pwsh -NoProfile -NonInteractive -Command "`$ErrorActionPreference='Stop'; . '$PROFILE'" *>&1 | Out-Host
    $LASTEXITCODE -eq 0
}
Assert-Check 'profile loads without errors' { Test-ProfileLoad }
Assert-Check 'profile survives a broken config.json' {
    $original = Get-Content "$shellDir\config.json" -Raw
    try {
        Set-Content "$shellDir\config.json" '{ broken'
        Test-ProfileLoad
    }
    finally { Set-Content "$shellDir\config.json" $original }
}

. $PROFILE

foreach ($command in 'gs', 'ga', 'commit', 'push', 'pull', 'check', 'glog', 'dr', 'dw', 'dt', 'db', 'sln', 'scratch', 'port', 'shellup', 'bonfire', 'newproj') {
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

Assert-Check 'sln finds a .slnx file' {
    Set-Content "$work\Demo.slnx" '<Solution />'
    sln
    $script:opened -like '*Demo.slnx'
}
if ($IsWindows -and (Get-Command dotnet -ErrorAction SilentlyContinue)) {
    Assert-Check 'scratch creates and opens a solution' {
        $script:opened = $null
        scratch
        $script:opened -match 'Scratch\.slnx?$'
    }
}
Set-Location $work
if ($IsWindows) {
    Assert-Check 'port reports a listening port' {
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
        $listener.Start()
        try { [bool](port $listener.LocalEndpoint.Port) }
        finally { $listener.Stop() }
    }
}

# Serve "downloads" from the checkout, so wrong manifest/repo paths are caught
function Invoke-WebRequest {
    param($Uri, $OutFile, $TimeoutSec)
    Copy-Item (Join-Path $root $Uri.Replace("$RepoBase/", '')) $OutFile -ErrorAction Stop
}
Assert-Check 'shellup finds every file it downloads' {
    (shellup *>&1 | Out-String) -notmatch 'afgebroken|aborted|failed'
}

Pop-Location
Remove-Item $work, $env:GIT_CONFIG_GLOBAL -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "`n$failed check(s) failed." -ForegroundColor ($failed ? 'Red' : 'Green')
exit [int]($failed -gt 0)