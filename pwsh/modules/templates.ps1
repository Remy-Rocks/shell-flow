# PowerShell Module for Clean Project Scaffolding (newproj)

if (-not (Get-Command Get-ShellFlowPaths -ErrorAction SilentlyContinue)) {
    $sfLib = Join-Path (Split-Path $PSScriptRoot -Parent) 'lib/common.ps1'
    if (-not (Test-Path -LiteralPath $sfLib)) {
        $sfLib = [System.IO.Path]::Combine($HOME, '.config', 'shell-flow', 'lib', 'common.ps1')
    }
    if (Test-Path -LiteralPath $sfLib) { . $sfLib }
}

$script:SfDefaultPaths = Get-ShellFlowPaths
$script:SfTemplatesRegistryPath = $script:SfDefaultPaths.TemplatesRegistryPath
$script:SfTemplateSchemaPath = $script:SfDefaultPaths.TemplateSchemaPath
$script:SfReservedActions = @('list', 'save', 'rm', 'init')

#region Helpers

function ConvertTo-ShellFlowSlug {
    param([Parameter(Mandatory)][string]$Value)
    $slug = $Value -creplace '([a-z0-9])([A-Z])', '$1-$2'
    $slug = ($slug -replace '[^A-Za-z0-9]+', '-').Trim('-').ToLowerInvariant()
    if ($slug) { $slug } else { 'app' }
}

function ConvertTo-ShellFlowNamespace {
    param([Parameter(Mandatory)][string]$ProjectName)
    $segments = $ProjectName -split '\.' | Where-Object { $_ }
    $clean = foreach ($seg in $segments) {
        $words = $seg -split '[^A-Za-z0-9]+' | Where-Object { $_ }
        $id = ($words | ForEach-Object {
                if ($_.Length -eq 1) { $_.ToUpperInvariant() }
                else { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) }
            }) -join ''
        if (-not $id) { continue }
        if ($id[0] -match '[0-9]') { "_$id" } else { $id }
    }
    if ($clean) { $clean -join '.' } else { 'App' }
}

function ConvertTo-ShellFlowGlobRegex {
    param([Parameter(Mandatory)][string]$Pattern)
    $escaped = [System.Text.RegularExpressions.Regex]::Escape($Pattern)
    $regex = $escaped -replace '\\\*\\\*/', '(?:.*/)?' -replace '\\\*\\\*', '.*' -replace '\\\*', '[^/]*' -replace '\\\?', '[^/]'
    "^$regex$"
}

function Test-ShellFlowProjectName {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name -match '[\r\n]') { return $false }
    if ($Name -in @('.', '..')) { return $false }
    if ($Name.EndsWith('.') -or $Name.EndsWith(' ')) { return $false }
    $Name -match '^[A-Za-z0-9][A-Za-z0-9._ -]{0,79}$'
}

function Test-ShellFlowGitHubRepo {
    param([string]$Repo)
    if ($Repo -notmatch '^([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)$') { return $false }
    ($Matches[1] -notin @('.', '..') -and $Matches[2] -notin @('.', '..'))
}

function Resolve-ShellFlowUserPath {
    param([Parameter(Mandatory)][string]$Path)
    if ([System.IO.Path]::IsPathRooted($Path)) {
        return [System.IO.Path]::GetFullPath($Path)
    }
    [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Path))
}

function Read-ShellFlowRegistry {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [ordered]@{ schemaVersion = '1.0.0'; templates = [ordered]@{} }
    }

    $data = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    if (-not $data -or -not $data.ContainsKey('templates') -or $null -eq $data.templates) {
        return [ordered]@{ schemaVersion = '1.0.0'; templates = [ordered]@{} }
    }
    $data
}

function Save-ShellFlowRegistry {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][hashtable]$Registry
    )

    Set-ShellFlowFileAtomic -Path $Path -Content ($Registry | ConvertTo-Json -Depth 5)
}

function Read-ShellFlowTemplate {
    param(
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$SchemaPath
    )

    $manifest = Read-ShellFlowValidatedJson -Path $ManifestPath -SchemaPath $SchemaPath -Label 'template.json' -AsHashtable

    # Semantic checks that JSON Schema cannot express
    if ($manifest.ContainsKey('variants')) {
        $dupes = @($manifest.variants.Keys | Group-Object { $_.ToLowerInvariant() } | Where-Object Count -gt 1)
        if ($dupes) {
            throw "Duplicate variant name (case-insensitive): $($dupes.Name -join ', ')"
        }
        if ($manifest.ContainsKey('defaultVariant') -and -not $manifest.variants.ContainsKey($manifest.defaultVariant)) {
            throw "defaultVariant '$($manifest.defaultVariant)' is not defined in variants."
        }
    }
    elseif ($manifest.ContainsKey('defaultVariant')) {
        throw "defaultVariant '$($manifest.defaultVariant)' is set, but no variants are defined."
    }

    # Guard against trailing newline matching regex '$' in .NET
    foreach ($field in 'cleanup', 'exclude') {
        foreach ($p in @($manifest[$field])) {
            if ($p -and $p -match '[\r\n]') { throw "Invalid newline in ${field}: '$p'." }
        }
    }
    if ($manifest.ContainsKey('variants')) {
        foreach ($vName in $manifest.variants.Keys) {
            $v = $manifest.variants[$vName]
            if ($v.overlayDir -and $v.overlayDir -match '[\r\n]') { throw "Invalid newline in variants.$vName.overlayDir." }
            foreach ($field in 'cleanup', 'exclude') {
                foreach ($p in @($v[$field])) {
                    if ($p -and $p -match '[\r\n]') { throw "Invalid newline in variants.$vName.$field." }
                }
            }
        }
    }

    $manifest
}

function Resolve-ShellFlowTemplateRef {
    param(
        [Parameter(Mandatory)][string]$Spec,
        [Parameter(Mandatory)][hashtable]$Registry,
        [string]$ExplicitVariant,
        [string]$ExplicitBranch
    )

    $result = [ordered]@{
        Alias       = $null
        Kind        = $null
        Location    = $null
        Branch      = if ($ExplicitBranch) { $ExplicitBranch } else { 'main' }
        Variant     = $null
        Description = $null
    }

    if ($Spec.StartsWith('gh:')) {
        $rest = $Spec.Substring(3)
        $parts = $rest -split ':', 2
        $repo = $parts[0]
        if (-not (Test-ShellFlowGitHubRepo $repo)) {
            throw "Invalid GitHub repo reference '$repo'. Expected 'owner/repo'."
        }
        $result.Kind = 'gh'
        $result.Location = $repo
        $result.Variant = if ($ExplicitVariant) { $ExplicitVariant } elseif ($parts.Count -gt 1 -and $parts[1]) { $parts[1] } else { $null }
        return [pscustomobject]$result
    }

    if ($Spec.StartsWith('local:')) {
        $localPath = Resolve-ShellFlowUserPath -Path $Spec.Substring(6)
        if (-not (Test-Path -LiteralPath $localPath -PathType Container)) {
            throw "Local template folder not found: '$localPath'."
        }
        $result.Kind = 'local'
        $result.Location = $localPath
        $result.Variant = $ExplicitVariant
        return [pscustomobject]$result
    }

    $aliasParts = $Spec -split ':', 2
    $aliasName = $aliasParts[0]
    $inlineVariant = if ($aliasParts.Count -gt 1 -and $aliasParts[1]) { $aliasParts[1] } else { $null }

    if (-not $Registry.templates.ContainsKey($aliasName)) {
        throw "Unknown template alias '$aliasName'. Run 'newproj list' or 'newproj save $aliasName <source>'."
    }

    $entry = $Registry.templates[$aliasName]
    $branch = if ($ExplicitBranch) { $ExplicitBranch } elseif ($entry.defaultBranch) { $entry.defaultBranch } else { 'main' }
    $variant = if ($ExplicitVariant) { $ExplicitVariant } elseif ($inlineVariant) { $inlineVariant } else { $entry.defaultVariant }

    $resolved = Resolve-ShellFlowTemplateRef -Spec $entry.source -Registry $Registry -ExplicitVariant $variant -ExplicitBranch $branch
    $resolved.Alias = $aliasName
    $resolved.Description = $entry.description
    $resolved
}

function Select-ShellFlowTemplateAlias {
    param([Parameter(Mandatory)][hashtable]$Registry)

    $keys = @($Registry.templates.Keys | Sort-Object)
    if ($keys.Count -eq 0) {
        throw 'No saved templates yet. Add one with: newproj save <alias> <gh:owner/repo | local:path>'
    }

    $lines = foreach ($k in $keys) {
        $e = $Registry.templates[$k]
        $v = if ($e.defaultVariant) { ":$($e.defaultVariant)" } else { '' }
        $d = if ($e.description) { $e.description } else { $e.source }
        "$k$v`t$d"
    }

    if (Get-Command fzf -ErrorAction SilentlyContinue) {
        $picked = $lines | fzf --prompt='Template > ' --header='Select a template alias'
        if (-not $picked) { return $null }
        return ($picked -split "`t", 2)[0]
    }

    Write-Host "`nAvailable templates:" -ForegroundColor Cyan
    for ($i = 0; $i -lt $keys.Count; $i++) {
        Write-Host ("  [{0}] {1}" -f ($i + 1), ($lines[$i] -replace "`t", '  -  '))
    }
    $choice = Read-Host "Selection [1-$($keys.Count)]"
    $idx = 0
    if ([int]::TryParse($choice, [ref]$idx) -and $idx -ge 1 -and $idx -le $keys.Count) {
        $e = $Registry.templates[$keys[$idx - 1]]
        $v = if ($e.defaultVariant) { ":$($e.defaultVariant)" } else { '' }
        return "$($keys[$idx - 1])$v"
    }
    $null
}

function Test-ShellFlowPathMatchesCleanup {
    param(
        [Parameter(Mandatory)][string]$RelativePosixPath,
        [string[]]$CleanupPaths
    )

    $comparison = if ($IsWindows) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    foreach ($entry in $CleanupPaths) {
        $norm = $entry.TrimEnd('/')
        if ($RelativePosixPath.Equals($norm, $comparison) -or $RelativePosixPath.StartsWith("$norm/", $comparison)) {
            return $true
        }
    }
    $false
}

function Test-ShellFlowPathMatchesAnyGlob {
    param(
        [Parameter(Mandatory)][string]$RelativePosixPath,
        [string[]]$RegexPatterns
    )

    $options = if ($IsWindows) { [System.Text.RegularExpressions.RegexOptions]::IgnoreCase } else { [System.Text.RegularExpressions.RegexOptions]::None }
    foreach ($rx in $RegexPatterns) {
        if ([System.Text.RegularExpressions.Regex]::IsMatch($RelativePosixPath, $rx, $options)) {
            return $true
        }
    }
    $false
}

function Build-ShellFlowProjectPlan {
    param(
        [Parameter(Mandatory)][string]$StagingRoot,
        [Parameter(Mandatory)][string]$ProjectName,
        [hashtable]$Manifest,
        [string]$RequestedVariant
    )

    $selectedVariantName = $null
    $variantCfg = $null

    if ($Manifest -and $Manifest.ContainsKey('variants')) {
        if ($RequestedVariant) {
            if (-not $Manifest.variants.ContainsKey($RequestedVariant)) {
                $avail = ($Manifest.variants.Keys | Sort-Object) -join ', '
                throw "Unknown variant '$RequestedVariant'. Available variants: $avail"
            }
            $selectedVariantName = $RequestedVariant
        }
        elseif ($Manifest.ContainsKey('defaultVariant')) {
            $selectedVariantName = $Manifest.defaultVariant
        }
        elseif ($Manifest.variants.Count -eq 1) {
            $selectedVariantName = @($Manifest.variants.Keys)[0]
        }
        else {
            $avail = ($Manifest.variants.Keys | Sort-Object) -join ', '
            throw "Template defines multiple variants without a default. Pass -Variant <name> or alias:<name>. Available: $avail"
        }
        $variantCfg = $Manifest.variants[$selectedVariantName]
    }
    elseif ($RequestedVariant) {
        Write-Warning "Template does not define variants; ignoring requested variant '$RequestedVariant'."
    }

    $cleanupList = @()
    if ($Manifest -and $Manifest.cleanup) { $cleanupList += @($Manifest.cleanup) }
    if ($variantCfg -and $variantCfg.cleanup) { $cleanupList += @($variantCfg.cleanup) }

    $excludeList = @()
    if ($Manifest -and $Manifest.exclude) { $excludeList += @($Manifest.exclude) }
    if ($variantCfg -and $variantCfg.exclude) { $excludeList += @($variantCfg.exclude) }
    $excludeRegexes = @($excludeList | ForEach-Object { ConvertTo-ShellFlowGlobRegex $_ })

    $placeholders = [ordered]@{}
    if ($Manifest -and $Manifest.placeholders) {
        foreach ($k in $Manifest.placeholders.Keys) { $placeholders[$k] = $Manifest.placeholders[$k] }
    }
    if ($variantCfg -and $variantCfg.placeholders) {
        foreach ($k in $variantCfg.placeholders.Keys) { $placeholders[$k] = $variantCfg.placeholders[$k] }
    }

    $tokenValues = [ordered]@{
        projectName      = $ProjectName
        projectSlug      = ConvertTo-ShellFlowSlug $ProjectName
        projectNamespace = ConvertTo-ShellFlowNamespace $ProjectName
        year             = (Get-Date).Year.ToString()
    }

    $fileMap = [ordered]@{}
    $excludedFiles = [System.Collections.Generic.List[string]]::new()
    $cleanedFiles = [System.Collections.Generic.List[string]]::new()
    $overlaidFiles = [System.Collections.Generic.List[string]]::new()

    $baseFiles = Get-ChildItem -LiteralPath $StagingRoot -File -Recurse -Force
    foreach ($file in $baseFiles) {
        if ($file.LinkType) { throw "Refusing to copy symlink in template: '$($file.FullName)'." }
        $rel = [System.IO.Path]::GetRelativePath($StagingRoot, $file.FullName).Replace('\', '/')

        if ($rel -eq '.git' -or $rel.StartsWith('.git/')) { continue }

        if (Test-ShellFlowPathMatchesCleanup -RelativePosixPath $rel -CleanupPaths $cleanupList) {
            $cleanedFiles.Add($rel)
            continue
        }
        if (Test-ShellFlowPathMatchesAnyGlob -RelativePosixPath $rel -RegexPatterns $excludeRegexes) {
            $excludedFiles.Add($rel)
            continue
        }

        $fileMap[$rel] = [pscustomobject]@{
            SourcePath = $file.FullName
            OriginRel  = $rel
            DestRel    = $rel
            IsOverlay  = $false
        }
    }

    if ($variantCfg -and $variantCfg.overlayDir) {
        $overlayRoot = Resolve-ShellFlowSafeChildPath -RootPath $StagingRoot -RelativePath $variantCfg.overlayDir
        if (-not (Test-Path -LiteralPath $overlayRoot -PathType Container)) {
            throw "Variant '$selectedVariantName' overlayDir '$($variantCfg.overlayDir)' does not exist in template."
        }
        $overlayFiles = Get-ChildItem -LiteralPath $overlayRoot -File -Recurse -Force
        foreach ($file in $overlayFiles) {
            if ($file.LinkType) { throw "Refusing to copy symlink in overlay: '$($file.FullName)'." }
            $rel = [System.IO.Path]::GetRelativePath($overlayRoot, $file.FullName).Replace('\', '/')
            if ($rel -eq '.git' -or $rel.StartsWith('.git/')) { continue }
            if (Test-ShellFlowPathMatchesCleanup -RelativePosixPath $rel -CleanupPaths $cleanupList) {
                $cleanedFiles.Add("$($variantCfg.overlayDir)/$rel")
                continue
            }

            $fileMap[$rel] = [pscustomobject]@{
                SourcePath = $file.FullName
                OriginRel  = "$($variantCfg.overlayDir)/$rel"
                DestRel    = $rel
                IsOverlay  = $true
            }
            $overlaidFiles.Add($rel)
        }
    }

    # Resolve placeholder tokens in destination paths and guard against collisions
    $comparer = if ($IsWindows) { [System.StringComparer]::OrdinalIgnoreCase } else { [System.StringComparer]::Ordinal }
    $seenDests = [System.Collections.Generic.HashSet[string]]::new($comparer)
    $finalFiles = [System.Collections.Generic.List[object]]::new()
    $renamedPaths = 0

    foreach ($item in $fileMap.Values) {
        $destRel = $item.DestRel
        foreach ($token in $placeholders.Keys) {
            $destRel = $destRel.Replace($token, $tokenValues[$placeholders[$token]])
        }
        if (-not $seenDests.Add($destRel)) {
            throw "Destination collision after placeholder expansion: '$destRel'."
        }
        if ($destRel -ne $item.DestRel) { $renamedPaths++ }
        $item.DestRel = $destRel
        $finalFiles.Add($item)
    }

    $preset = if ($variantCfg -and $variantCfg.preset) { $variantCfg.preset }
    elseif ($Manifest -and $Manifest.preset) { $Manifest.preset }
    else { $null }

    [pscustomobject]@{
        Variant      = $selectedVariantName
        Preset       = $preset
        Files        = $finalFiles
        Excluded     = $excludedFiles
        Cleaned      = $cleanedFiles
        Overlaid     = $overlaidFiles
        Placeholders = $placeholders
        TokenValues  = $tokenValues
        RenamedPaths = $renamedPaths
    }
}

#endregion

#region Public Command

function newproj {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)][string]$First,
        [Parameter(Position = 1)][string]$Second,
        [Parameter(Position = 2)][string]$Third,
        [string]$Variant,
        [string]$Branch,
        [string]$Description,
        [string]$Destination = (Get-Location).Path,
        [switch]$DryRun,
        [switch]$NoGit,
        [string]$RegistryPath = $script:SfTemplatesRegistryPath,
        [string]$SchemaPath = $script:SfTemplateSchemaPath
    )

    $registry = Read-ShellFlowRegistry -Path $RegistryPath

    # Subcommand: list
    if ($First -eq 'list') {
        if ($registry.templates.Count -eq 0) {
            Write-Host 'No saved templates yet. Use: newproj save <alias> <gh:owner/repo | local:path>' -ForegroundColor Yellow
            return
        }
        $registry.templates.Keys | Sort-Object | ForEach-Object {
            $e = $registry.templates[$_]
            [pscustomobject]@{
                Alias   = $_
                Variant = $e.defaultVariant
                Branch  = $e.defaultBranch
                Source  = $e.source
                Info    = $e.description
            }
        } | Format-Table -AutoSize
        return
    }

    # Subcommand: save <alias> <source> [-Variant] [-Branch] [-Description]
    if ($First -eq 'save') {
        $alias = $Second
        $rawSource = $Third
        if (-not $alias -or -not $rawSource) {
            Write-Host 'Usage: newproj save <alias> <gh:owner/repo | local:path | .> [-Variant <v>] [-Branch <b>] [-Description <d>]' -ForegroundColor Yellow
            return
        }
        if ($alias -in $script:SfReservedActions -or $alias -notmatch '^[a-z0-9](?:[a-z0-9-]{0,38}[a-z0-9])?$') {
            Write-Error "Invalid alias '$alias'. Use a lowercase slug (not a reserved command)."
            return
        }

        if ($rawSource -eq '.') {
            $rawSource = "local:$((Get-Location).Path)"
        }
        elseif (-not $rawSource.StartsWith('gh:') -and -not $rawSource.StartsWith('local:')) {
            $resolvedDir = Resolve-ShellFlowUserPath -Path $rawSource
            if (Test-Path -LiteralPath $resolvedDir -PathType Container) {
                $rawSource = "local:$resolvedDir"
            }
            else {
                Write-Error "Source must start with 'gh:' or 'local:', or point to an existing folder."
                return
            }
        }

        if ($rawSource.StartsWith('gh:')) {
            $repo = $rawSource.Substring(3)
            if (-not (Test-ShellFlowGitHubRepo $repo)) {
                Write-Error "Invalid GitHub repo '$repo'. Use 'gh:owner/repo' (pass -Variant separately)."
                return
            }
        }
        else {
            $dirPath = Resolve-ShellFlowUserPath -Path $rawSource.Substring(6)
            if (-not (Test-Path -LiteralPath $dirPath -PathType Container)) {
                Write-Error "Local folder not found: '$dirPath'."
                return
            }
            $rawSource = "local:$dirPath"
        }

        $entry = [ordered]@{ source = $rawSource }
        if ($Variant) { $entry['defaultVariant'] = $Variant }
        if ($Branch -and $rawSource.StartsWith('gh:')) { $entry['defaultBranch'] = $Branch }
        if ($Description) { $entry['description'] = $Description }

        $registry.templates[$alias] = $entry
        Save-ShellFlowRegistry -Path $RegistryPath -Registry $registry
        Write-Host "Saved template alias '$alias' -> $rawSource" -ForegroundColor Green
        return
    }

    # Subcommand: rm <alias>
    if ($First -eq 'rm') {
        if (-not $Second) {
            Write-Host 'Usage: newproj rm <alias>' -ForegroundColor Yellow
            return
        }
        if (-not $registry.templates.ContainsKey($Second)) {
            Write-Warning "Alias '$Second' not found."
            return
        }
        $registry.templates.Remove($Second)
        Save-ShellFlowRegistry -Path $RegistryPath -Registry $registry
        Write-Host "Removed alias '$Second'." -ForegroundColor Green
        return
    }

    # Subcommand: init (generate template.json in current directory)
    if ($First -eq 'init') {
        $cwd = (Get-Location).Path
        $manifestOut = Join-Path $cwd 'template.json'
        if (Test-Path -LiteralPath $manifestOut) {
            Write-Warning "template.json already exists in '$cwd'."
            return
        }

        $defaultName = ConvertTo-ShellFlowSlug (Split-Path $cwd -Leaf)
        if ($defaultName.Length -lt 3) { $defaultName = "$defaultName-tpl" }
        $nameInput = Read-Host "Template slug [$defaultName]"
        $tplName = if ($nameInput) { $nameInput } else { $defaultName }
        $tplDesc = Read-Host 'Short description (optional)'
        $tplPreset = Read-Host 'Shell-Flow preset slug (optional, e.g. school-dotnet)'
        $variantsRaw = Read-Host 'Variants, comma-separated (optional, e.g. api,worker,minimal)'

        $manifestObj = [ordered]@{
            schemaVersion = '1.0.0'
            name          = $tplName
            cleanup       = @('template.json')
            placeholders  = [ordered]@{
                '__PROJECT_NAME__'      = 'projectName'
                '__PROJECT_NAMESPACE__' = 'projectNamespace'
            }
        }
        if ($tplDesc) { $manifestObj['description'] = $tplDesc }
        if ($tplPreset) { $manifestObj['preset'] = $tplPreset }

        $vList = @($variantsRaw -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($vList.Count -gt 0) {
            $manifestObj['defaultVariant'] = $vList[0]
            $variantsMap = [ordered]@{}
            foreach ($v in $vList) {
                $variantsMap[$v] = [ordered]@{
                    description = "$v variant"
                    overlayDir  = "variants/$v"
                    exclude     = @('variants/**')
                }
            }
            $manifestObj['variants'] = $variantsMap
        }

        Set-ShellFlowFileAtomic -Path $manifestOut -Content ($manifestObj | ConvertTo-Json -Depth 6)

        if (Test-Path -LiteralPath $SchemaPath -PathType Leaf) {
            try {
                Read-ShellFlowTemplate -ManifestPath $manifestOut -SchemaPath $SchemaPath | Out-Null
                Write-Host "Created and validated $manifestOut" -ForegroundColor Green
            }
            catch {
                Write-Warning "Created $manifestOut, but validation reported: $($_.Exception.Message)"
            }
        }
        else {
            Write-Host "Created $manifestOut (schema not found locally for validation)." -ForegroundColor Yellow
        }
        return
    }

    # Main flow: scaffold a project from a template
    $templateSpec = $null
    $projectName = $null

    if (-not $First) {
        $templateSpec = Select-ShellFlowTemplateAlias -Registry $registry
        if (-not $templateSpec) { return }
        $projectName = Read-Host 'Project name'
    }
    elseif (-not $Second) {
        $projectName = $First
        $templateSpec = Select-ShellFlowTemplateAlias -Registry $registry
        if (-not $templateSpec) { return }
    }
    else {
        $templateSpec = $First
        $projectName = $Second
    }

    if (-not (Test-ShellFlowProjectName $projectName)) {
        Write-Error "Invalid project name '$projectName'."
        return
    }

    $targetDir = Join-Path (Resolve-ShellFlowUserPath -Path $Destination) $projectName
    if (-not $DryRun -and (Test-Path -LiteralPath $targetDir)) {
        Write-Error "Target folder already exists: '$targetDir'."
        return
    }

    $tempDir = $null
    $createdTarget = $false
    $filesCompleted = $false

    try {
        $ref = Resolve-ShellFlowTemplateRef -Spec $templateSpec -Registry $registry -ExplicitVariant $Variant -ExplicitBranch $Branch

        if ($ref.Kind -eq 'gh') {
            $tempDir = Join-Path (Get-ShellFlowTempRoot) "shell-flow-tpl-$([Guid]::NewGuid())"
            $zipPath = Join-Path $tempDir 'template.zip'
            $extractDir = Join-Path $tempDir 'extract'
            New-Item -ItemType Directory -Force -Path $tempDir -ErrorAction Stop | Out-Null

            $zipUrl = "https://github.com/$($ref.Location)/archive/refs/heads/$($ref.Branch).zip"
            Write-Host "Downloading $($ref.Location)@$($ref.Branch)..." -ForegroundColor Cyan
            Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -TimeoutSec 30 -ErrorAction Stop
            Expand-Archive -LiteralPath $zipPath -DestinationPath $extractDir -Force -ErrorAction Stop
            $stagingRoot = (Get-ChildItem -LiteralPath $extractDir -Directory | Select-Object -First 1).FullName
        }
        else {
            $stagingRoot = $ref.Location
            Write-Host "Reading local template $stagingRoot..." -ForegroundColor Cyan
        }

        $manifestPath = Join-Path $stagingRoot 'template.json'
        $manifest = $null
        if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
            $manifest = Read-ShellFlowTemplate -ManifestPath $manifestPath -SchemaPath $SchemaPath
        }

        $plan = Build-ShellFlowProjectPlan -StagingRoot $stagingRoot -ProjectName $projectName -Manifest $manifest -RequestedVariant $ref.Variant

        if ($DryRun) {
            Write-Host "`n[DRY RUN] No files will be written." -ForegroundColor Yellow
            Write-Host "  Source:      $($ref.Kind):$($ref.Location)"
            Write-Host "  Variant:     $(if ($plan.Variant) { $plan.Variant } else { '(none)' })"
            Write-Host "  Target:      $targetDir"
            Write-Host "  Files:       $($plan.Files.Count) to write ($($plan.Overlaid.Count) from overlay, $($plan.RenamedPaths) renamed)"
            Write-Host "  Excluded:    $($plan.Excluded.Count)"
            Write-Host "  Cleaned up:  $($plan.Cleaned.Count)"
            if ($plan.Placeholders.Count -gt 0) {
                $pairs = ($plan.Placeholders.Keys | ForEach-Object { "$_=$($plan.TokenValues[$plan.Placeholders[$_]])" }) -join ', '
                Write-Host "  Tokens:      $pairs"
            }
            if ($plan.Preset) {
                Write-Host "  Preset hint: $($plan.Preset)" -ForegroundColor DarkGray
            }
            Write-Host "  Git init:    $(if ($NoGit) { 'skipped (-NoGit)' } else { 'git init -b main' })"
            return
        }

        # Validate all destination paths and pre-create every parent folder before copying
        $resolvedWrites = foreach ($item in $plan.Files) {
            [pscustomobject]@{
                SourcePath = $item.SourcePath
                DestPath   = Resolve-ShellFlowSafeChildPath -RootPath $targetDir -RelativePath $item.DestRel
            }
        }

        New-Item -ItemType Directory -Force -Path $targetDir -ErrorAction Stop | Out-Null
        $createdTarget = $true

        $parentDirs = @(
            $resolvedWrites |
            ForEach-Object { [System.IO.Path]::GetDirectoryName($_.DestPath) } |
            Where-Object { $_ } |
            Select-Object -Unique
        )
        foreach ($dir in $parentDirs) {
            New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null
        }

        $hasPlaceholders = ($plan.Placeholders.Count -gt 0)
        $contentReplacements = 0

        foreach ($write in $resolvedWrites) {
            $rewritten = $false
            if ($hasPlaceholders) {
                $bytes = [System.IO.File]::ReadAllBytes($write.SourcePath)
                $isCandidate = ($bytes.Length -le 2MB) -and ([System.Array]::IndexOf($bytes, [byte]0) -eq -1)
                if ($isCandidate) {
                    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
                    $utf8Strict = [System.Text.UTF8Encoding]::new($hasBom, $true)
                    try {
                        $offset = if ($hasBom) { 3 } else { 0 }
                        $text = $utf8Strict.GetString($bytes, $offset, $bytes.Length - $offset)
                        $updated = $text
                        foreach ($token in $plan.Placeholders.Keys) {
                            $updated = $updated.Replace($token, $plan.TokenValues[$plan.Placeholders[$token]])
                        }
                        if ($updated -cne $text) {
                            [System.IO.File]::WriteAllText($write.DestPath, $updated, $utf8Strict)
                            $rewritten = $true
                            $contentReplacements++
                        }
                    }
                    catch [System.Text.DecoderFallbackException] {
                        # Non-UTF-8 file: fall back to raw byte copy
                    }
                }
            }

            if (-not $rewritten) {
                Copy-Item -LiteralPath $write.SourcePath -Destination $write.DestPath -Force -ErrorAction Stop
            }
            if ($IsWindows) {
                Unblock-File -LiteralPath $write.DestPath -ErrorAction SilentlyContinue
            }
        }

        $filesCompleted = $true
        Write-Host "Created '$projectName' ($($plan.Files.Count) files, $($plan.Cleaned.Count) template files removed, $contentReplacements files updated)." -ForegroundColor Green
        if ($plan.Preset) {
            Write-Host "Recommended Shell-Flow preset: $($plan.Preset)" -ForegroundColor DarkGray
        }
    }
    catch {
        if ($createdTarget -and -not $filesCompleted -and (Test-Path -LiteralPath $targetDir)) {
            Remove-Item -LiteralPath $targetDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        Write-Error "newproj failed: $($_.Exception.Message)"
        return
    }
    finally {
        if ($tempDir -and (Test-Path -LiteralPath $tempDir)) {
            Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    # Separate Git initialization so a Git failure never wipes the created project
    if (-not $NoGit) {
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
            Write-Warning 'git not found; skipping repository initialization.'
            return
        }

        Push-Location -LiteralPath $targetDir
        try {
            git init -b main | Out-Null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning 'Project created, but git init failed.'
                return
            }

            git add .
            if ($LASTEXITCODE -ne 0) {
                Write-Warning 'Project created and git initialized, but git add failed.'
                return
            }

            $gitName = git config --global --get user.name 2>$null
            $gitEmail = git config --global --get user.email 2>$null
            if ($gitName -and $gitEmail) {
                git commit -m 'Initial commit' | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "Initialized clean Git repository on 'main' with Initial commit." -ForegroundColor Green
                }
                else {
                    Write-Warning 'Repository initialized and files staged, but Initial commit failed.'
                }
            }
            else {
                Write-Host 'Initialized Git repository and staged files. Set global user.name/user.email, then run: commit "Initial commit"' -ForegroundColor Yellow
            }
        }
        finally {
            Pop-Location
        }
    }
}

# Tab completion (matches git.ps1 pattern; strictly local with no network calls)
Register-ArgumentCompleter -CommandName newproj -ParameterName First -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
    $reg = Read-ShellFlowRegistry -Path $script:SfTemplatesRegistryPath

    if ($wordToComplete -match '^([^:]+):(.*)$') {
        $alias = $Matches[1]
        $prefix = $Matches[2]
        if ($reg.templates.ContainsKey($alias)) {
            $entry = $reg.templates[$alias]
            $variants = [System.Collections.Generic.List[string]]::new()
            if ($entry.defaultVariant) { $variants.Add($entry.defaultVariant) }
            if ($entry.source -and $entry.source.StartsWith('local:')) {
                $mp = Join-Path $entry.source.Substring(6) 'template.json'
                if (Test-Path -LiteralPath $mp -PathType Leaf) {
                    try {
                        $m = Get-Content -LiteralPath $mp -Raw | ConvertFrom-Json -AsHashtable
                        if ($m.variants) {
                            foreach ($v in $m.variants.Keys) {
                                if (-not $variants.Contains($v)) { $variants.Add($v) }
                            }
                        }
                    }
                    catch { }
                }
            }
            $variants |
            Where-Object { $_.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) } |
            Sort-Object |
            ForEach-Object {
                [System.Management.Automation.CompletionResult]::new("${alias}:$_", "${alias}:$_", 'ParameterValue', "Variant '$_'")
            }
        }
        return
    }

    $candidates = @($script:SfReservedActions) + @($reg.templates.Keys | Sort-Object)
    $candidates |
    Where-Object { $_.StartsWith($wordToComplete, [System.StringComparison]::OrdinalIgnoreCase) } |
    ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}

Register-ArgumentCompleter -CommandName newproj -ParameterName Second -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
    $elems = $commandAst.CommandElements
    if ($elems.Count -ge 2 -and $elems[1].Extent.Text -eq 'rm') {
        $reg = Read-ShellFlowRegistry -Path $script:SfTemplatesRegistryPath
        $reg.templates.Keys |
        Where-Object { $_.StartsWith($wordToComplete, [System.StringComparison]::OrdinalIgnoreCase) } |
        Sort-Object |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }
}

#endregion