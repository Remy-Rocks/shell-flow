# Shared internal helpers for install.ps1, profile.ps1, and modules.
# Pure helpers only: no prompts, no startup side effects.

function Get-ShellFlowTempRoot {
    if ($env:TEMP) { return $env:TEMP }
    [System.IO.Path]::GetTempPath()
}

function Get-ShellFlowPaths {
    param(
        [string]$HomeDir = $HOME,
        [string]$ProfilePath = $PROFILE
    )

    $configDir = [System.IO.Path]::Combine($HomeDir, '.config', 'shell-flow')
    $themeDir = [System.IO.Path]::Combine($HomeDir, '.poshthemes')
    $themeFile = 'shell-flow.omp.json'
    $contractsDir = Join-Path $configDir 'contracts'

    [pscustomobject]@{
        ConfigDir             = $configDir
        ConfigPath            = Join-Path $configDir 'config.json'
        LibDir                = Join-Path $configDir 'lib'
        ModulesDir            = Join-Path $configDir 'modules'
        ContractsDir          = $contractsDir
        GitDir                = Join-Path $configDir 'git'
        ShadersDir            = Join-Path $configDir 'shaders'
        FastfetchDir          = [System.IO.Path]::Combine($HomeDir, '.config', 'fastfetch')
        ThemeDir              = $themeDir
        ThemeFile             = $themeFile
        ThemePath             = Join-Path $themeDir $themeFile
        ProfilePath           = $ProfilePath
        TemplatesRegistryPath = Join-Path $configDir 'templates.json'
        TemplateSchemaPath    = Join-Path $contractsDir 'template.schema.json'
        PresetSchemaPath      = Join-Path $contractsDir 'preset.schema.json'
    }
}

function Set-ShellFlowFileAtomic {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content,
        [System.Text.Encoding]$Encoding = [System.Text.UTF8Encoding]::new($false)
    )

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $dir = [System.IO.Path]::GetDirectoryName($fullPath)
    if ($dir) {
        New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null
    }

    $tmp = Join-Path $dir (".$([System.IO.Path]::GetFileName($fullPath)).$([Guid]::NewGuid()).tmp")
    try {
        [System.IO.File]::WriteAllText($tmp, $Content, $Encoding)
        [System.IO.File]::Move($tmp, $fullPath, $true)
    }
    catch {
        if (Test-Path -LiteralPath $tmp) {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        }
        throw
    }
}

function Backup-ShellFlowFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }

    $backupPath = "$Path.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $Path -Destination $backupPath -Force -ErrorAction Stop
    $backupPath
}

function Test-ShellFlowFileSyntax {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "File not found for validation: '$Path'."
    }

    switch ([System.IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        '.ps1' {
            $raw = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
            if ($raw -match '^\s*<(!doctype|html|head|body|script|\?xml)\b') {
                throw "PowerShell syntax check failed for '$Path': content looks like HTML/XML, not a script."
            }

            $tokens = $null
            $errors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors) | Out-Null
            if ($errors -and $errors.Count -gt 0) {
                $details = ($errors | ForEach-Object { "Line $($_.Extent.StartLineNumber): $($_.Message)" }) -join '; '
                throw "PowerShell syntax check failed for '$Path': $details"
            }
        }
        '.json' {
            $raw = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
            if ([string]::IsNullOrWhiteSpace($raw)) {
                throw "JSON file is empty: '$Path'."
            }
            $raw | ConvertFrom-Json -ErrorAction Stop | Out-Null
        }
    }
}

function Read-ShellFlowValidatedJson {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$SchemaPath,
        [string]$Label = 'JSON',
        [switch]$AsHashtable
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "$Label not found: $Path"
    }
    if (-not (Test-Path -LiteralPath $SchemaPath -PathType Leaf)) {
        throw "Schema not found: $SchemaPath"
    }

    $json = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
    $problems = $null
    if (-not (Test-Json -Json $json -SchemaFile $SchemaPath -ErrorVariable problems -ErrorAction SilentlyContinue)) {
        $details = ($problems | ForEach-Object { $_.Exception.Message }) -join "`n  "
        throw "$Label is not valid:`n  $details"
    }

    if ($AsHashtable) {
        return $json | ConvertFrom-Json -AsHashtable
    }
    $json | ConvertFrom-Json
}

function Resolve-ShellFlowSafeChildPath {
    param(
        [Parameter(Mandatory)][string]$RootPath,
        [Parameter(Mandatory)][string]$RelativePath
    )

    if ([string]::IsNullOrWhiteSpace($RelativePath) -or $RelativePath -match '[\r\n]') {
        throw "Invalid relative path: '$RelativePath'."
    }
    if ([System.IO.Path]::IsPathRooted($RelativePath) -or $RelativePath -match '^[A-Za-z]:' -or $RelativePath.Contains('\')) {
        throw "Path must be relative with forward slashes: '$RelativePath'."
    }

    $fullRoot = [System.IO.Path]::GetFullPath($RootPath)
    if (-not $fullRoot.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $fullRoot += [System.IO.Path]::DirectorySeparatorChar
    }

    $fullTarget = [System.IO.Path]::GetFullPath((Join-Path $fullRoot $RelativePath.Replace('/', [System.IO.Path]::DirectorySeparatorChar)))
    $comparison = if ($IsWindows) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }

    if (-not $fullTarget.StartsWith($fullRoot, $comparison)) {
        throw "Path escapes root directory: '$RelativePath'."
    }

    # Check every existing segment (including dangling symlinks/junctions)
    $cursor = $fullRoot
    foreach ($seg in ($RelativePath -split '/')) {
        $cursor = Join-Path $cursor $seg
        $entry = Get-Item -LiteralPath $cursor -Force -ErrorAction SilentlyContinue
        if ($entry -and $entry.LinkType) {
            throw "Refusing to follow symlink or junction: '$RelativePath'."
        }
    }

    $fullTarget
}

function Resolve-ShellFlowManifestDest {
    param(
        [Parameter(Mandatory)][string]$Spec,
        [Parameter(Mandatory)]$Paths
    )

    if ($Spec -eq 'profile') { return $Paths.ProfilePath }

    $parts = $Spec -split ':', 2
    if ($parts.Count -ne 2 -or -not $parts[1]) {
        throw "Invalid manifest destination: '$Spec'."
    }

    $root = switch ($parts[0]) {
        'configDir' { $Paths.ConfigDir }
        'modules' { $Paths.ModulesDir }
        'poshthemes' { $Paths.ThemeDir }
        'fastfetch' { $Paths.FastfetchDir }
        default { throw "Unknown manifest root '$($parts[0])' in '$Spec'." }
    }

    Resolve-ShellFlowSafeChildPath -RootPath $root -RelativePath $parts[1]
}

function Read-ShellFlowManifest {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Manifest not found: '$Path'."
    }

    $raw = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace($raw)) {
        throw "Manifest is empty: '$Path'."
    }

    $manifest = $raw | ConvertFrom-Json -ErrorAction Stop
    if (-not $manifest.schemaVersion -or $manifest.schemaVersion -notmatch '^1\.\d+\.\d+$') {
        throw "Unsupported manifest schemaVersion: '$($manifest.schemaVersion)'."
    }
    if (-not $manifest.version -or $manifest.version -notmatch '^\d+\.\d+\.\d+$') {
        throw "Invalid manifest version: '$($manifest.version)'."
    }
    if (-not $manifest.files -or @($manifest.files).Count -eq 0) {
        throw "Manifest must list at least one file."
    }

    $srcPattern = '^(?!.*(?:^|/)\.\.?(?:/|$))[A-Za-z0-9._-]+(?:/[A-Za-z0-9._-]+)*$'
    $seenDests = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($entry in $manifest.files) {
        if (-not $entry.src -or $entry.src -match '[\r\n]' -or $entry.src -notmatch $srcPattern) {
            throw "Invalid manifest source path: '$($entry.src)'."
        }
        if (-not $entry.dest -or $entry.dest -match '[\r\n]') {
            throw "Invalid manifest destination: '$($entry.dest)'."
        }
        if (-not $seenDests.Add([string]$entry.dest)) {
            throw "Duplicate manifest destination: '$($entry.dest)'."
        }
    }

    $manifest
}

function Copy-ShellFlowFilesTransactional {
    param(
        [Parameter(Mandatory)][object[]]$Items
    )

    if ($Items.Count -eq 0) { return @() }

    # 1. Fail fast if any source is missing
    foreach ($item in $Items) {
        if (-not (Test-Path -LiteralPath $item.Source -PathType Leaf)) {
            throw "Missing source file: '$($item.Source)'."
        }
    }

    $rollbackDir = Join-Path (Get-ShellFlowTempRoot) "shell-flow-tx-$([Guid]::NewGuid())"
    $backedUp = [System.Collections.Generic.List[hashtable]]::new()
    $createdNew = [System.Collections.Generic.List[string]]::new()
    $permanentBackups = [System.Collections.Generic.List[string]]::new()
    $copyStarted = $false

    try {
        New-Item -ItemType Directory -Force -Path $rollbackDir -ErrorAction Stop | Out-Null

        # 2. Ensure all unique parent directories exist before touching any file
        $targetDirs = @(
            $Items |
            ForEach-Object { [System.IO.Path]::GetDirectoryName([System.IO.Path]::GetFullPath($_.Dest)) } |
            Where-Object { $_ } |
            Select-Object -Unique
        )
        foreach ($dir in $targetDirs) {
            New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null
        }

        # 3. Take temp rollback snapshots and optional permanent backups
        $comparer = if ($IsWindows) { [System.StringComparer]::OrdinalIgnoreCase } else { [System.StringComparer]::Ordinal }
        $seenNew = [System.Collections.Generic.HashSet[string]]::new($comparer)
        for ($i = 0; $i -lt $Items.Count; $i++) {
            $dest = [System.IO.Path]::GetFullPath($Items[$i].Dest)
            if (Test-Path -LiteralPath $dest -PathType Leaf) {
                $snap = Join-Path $rollbackDir "$i.bak"
                Copy-Item -LiteralPath $dest -Destination $snap -Force -ErrorAction Stop
                $backedUp.Add(@{ Dest = $dest; Snap = $snap })

                if ($Items[$i].Backup) {
                    $bak = Backup-ShellFlowFile -Path $dest
                    if ($bak) { $permanentBackups.Add($bak) }
                }
            }
            elseif ($seenNew.Add($dest)) {
                $createdNew.Add($dest)
            }
        }

        # 4. Copy all files into place
        $copyStarted = $true
        foreach ($item in $Items) {
            Copy-Item -LiteralPath $item.Source -Destination $item.Dest -Force -ErrorAction Stop
            if ($IsWindows -and $item.Unblock -ne $false) {
                Unblock-File -LiteralPath $item.Dest -ErrorAction SilentlyContinue
            }
        }

        return @($permanentBackups)
    }
    catch {
        if ($copyStarted) {
            foreach ($entry in $backedUp) {
                try {
                    Copy-Item -LiteralPath $entry.Snap -Destination $entry.Dest -Force -ErrorAction Stop
                }
                catch {
                    Write-Warning "Rollback failed for '$($entry.Dest)': $($_.Exception.Message)"
                }
            }
            foreach ($newFile in $createdNew) {
                if (Test-Path -LiteralPath $newFile) {
                    Remove-Item -LiteralPath $newFile -Force -ErrorAction SilentlyContinue
                }
            }
        }
        foreach ($bak in $permanentBackups) {
            if (Test-Path -LiteralPath $bak) {
                Remove-Item -LiteralPath $bak -Force -ErrorAction SilentlyContinue
            }
        }
        throw
    }
    finally {
        if (Test-Path -LiteralPath $rollbackDir) {
            Remove-Item -LiteralPath $rollbackDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}