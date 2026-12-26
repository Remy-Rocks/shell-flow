BeforeAll {
    $root = Split-Path $PSScriptRoot
    . "$root/pwsh/lib/common.ps1"

    function New-TempCase {
        $dir = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $dir
    }
}

Describe 'Backup-ShellFlowFile' {
    It 'copies the file next to the original with a timestamp' {
        $file = Join-Path (New-TempCase) 'settings.json'
        Set-Content -LiteralPath $file -Value 'original'
        $bak = Backup-ShellFlowFile -Path $file
        $bak | Should -Not -BeNullOrEmpty
        $bak | Should -Match '\.bak-\d{8}-\d{6}$'
        Get-Content -LiteralPath $bak -Raw | Should -Match 'original'
        Get-Content -LiteralPath $file -Raw | Should -Match 'original'
    }

    It 'returns null when the file does not exist' {
        $file = Join-Path (New-TempCase) 'missing.json'
        Backup-ShellFlowFile -Path $file | Should -BeNullOrEmpty
        Get-ChildItem "$file.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }
}

Describe 'Set-ShellFlowFileAtomic' {
    It 'creates parent folders, writes content, overwrites, and leaves no temp file' {
        $dir = New-TempCase
        $target = Join-Path $dir 'nested/config.json'
        Set-ShellFlowFileAtomic -Path $target -Content '{"v":1}'
        Get-Content -LiteralPath $target -Raw | Should -Be '{"v":1}'
        Set-ShellFlowFileAtomic -Path $target -Content '{"v":2}'
        Get-Content -LiteralPath $target -Raw | Should -Be '{"v":2}'
        Get-ChildItem -LiteralPath (Split-Path $target -Parent) -Filter '*.tmp' -Force | Should -BeNullOrEmpty
    }
}

Describe 'Test-ShellFlowFileSyntax' {
    It 'accepts valid .ps1 and .json files' {
        $dir = New-TempCase
        $ps = Join-Path $dir 'ok.ps1'
        $js = Join-Path $dir 'ok.json'
        Set-Content -LiteralPath $ps -Value 'function hi { "hello" }'
        Set-Content -LiteralPath $js -Value '{"ok":true}'
        { Test-ShellFlowFileSyntax -Path $ps } | Should -Not -Throw
        { Test-ShellFlowFileSyntax -Path $js } | Should -Not -Throw
    }

    It 'rejects invalid .ps1, invalid .json, and empty .json' {
        $dir = New-TempCase
        $badPs = Join-Path $dir 'bad.ps1'
        $badJs = Join-Path $dir 'bad.json'
        $emptyJs = Join-Path $dir 'empty.json'
        Set-Content -LiteralPath $badPs -Value '<html><body>Captive Portal</body></html>'
        Set-Content -LiteralPath $badJs -Value '{ broken'
        Set-Content -LiteralPath $emptyJs -Value ''
        { Test-ShellFlowFileSyntax -Path $badPs } | Should -Throw '*syntax*'
        { Test-ShellFlowFileSyntax -Path $badJs } | Should -Throw
        { Test-ShellFlowFileSyntax -Path $emptyJs } | Should -Throw '*empty*'
    }
}

Describe 'Resolve-ShellFlowSafeChildPath' {
    It 'allows normal nested relative paths' {
        $dir = New-TempCase
        $resolved = Resolve-ShellFlowSafeChildPath -RootPath $dir -RelativePath 'a/b/file.txt'
        $resolved.StartsWith([System.IO.Path]::GetFullPath($dir)) | Should -BeTrue
    }

    It 'rejects unsafe path <Rel>' -ForEach @(
        @{ Rel = '../escape.txt' }
        @{ Rel = 'a/../../escape.txt' }
        @{ Rel = '/etc/passwd' }
        @{ Rel = 'C:/Windows/win.ini' }
        @{ Rel = 'a\b.txt' }
        @{ Rel = "a.txt`n" }
    ) {
        $dir = New-TempCase
        { Resolve-ShellFlowSafeChildPath -RootPath $dir -RelativePath $Rel } | Should -Throw
    }
}

Describe 'Read-ShellFlowManifest' {
    It 'accepts the repository manifest and every listed source exists' {
        $manifest = Read-ShellFlowManifest -Path "$root/manifest.json"
        $manifest.files.Count | Should -BeGreaterOrEqual 8
        foreach ($entry in $manifest.files) {
            Test-Path -LiteralPath (Resolve-ShellFlowSafeChildPath -RootPath $root -RelativePath $entry.src) | Should -BeTrue
        }
    }

    It 'rejects traversal or duplicate destinations' {
        $dir = New-TempCase
        $m1 = Join-Path $dir 'bad-src.json'
        $m2 = Join-Path $dir 'dup-dest.json'
        Set-Content -LiteralPath $m1 -Value '{"schemaVersion":"1.0.0","version":"1.0.0","files":[{"src":"../x.ps1","dest":"modules:x.ps1"}]}'
        Set-Content -LiteralPath $m2 -Value '{"schemaVersion":"1.0.0","version":"1.0.0","files":[{"src":"a.ps1","dest":"modules:x.ps1"},{"src":"b.ps1","dest":"modules:x.ps1"}]}'
        { Read-ShellFlowManifest -Path $m1 } | Should -Throw '*source*'
        { Read-ShellFlowManifest -Path $m2 } | Should -Throw '*Duplicate*'
    }
}

Describe 'Copy-ShellFlowFilesTransactional' {
    It 'creates missing parent folders and copies all items' {
        $dir = New-TempCase
        $src1 = Join-Path $dir 's1.txt'
        $src2 = Join-Path $dir 's2.txt'
        Set-Content -LiteralPath $src1 -Value 'one'
        Set-Content -LiteralPath $src2 -Value 'two'
        $dest1 = Join-Path $dir 'nested/a/d1.txt'
        $dest2 = Join-Path $dir 'nested/b/d2.txt'

        Copy-ShellFlowFilesTransactional -Items @(
            [pscustomobject]@{ Source = $src1; Dest = $dest1; Backup = $false }
            [pscustomobject]@{ Source = $src2; Dest = $dest2; Backup = $false }
        ) | Out-Null

        Get-Content -LiteralPath $dest1 -Raw | Should -Match 'one'
        Get-Content -LiteralPath $dest2 -Raw | Should -Match 'two'
    }

    It 'fails fast without modifying targets or creating backups when a source is missing' {
        $dir = New-TempCase
        $src1 = Join-Path $dir 's1.txt'
        $dest1 = Join-Path $dir 'd1.txt'
        Set-Content -LiteralPath $src1 -Value 'new'
        Set-Content -LiteralPath $dest1 -Value 'old'

        {
            Copy-ShellFlowFilesTransactional -Items @(
                [pscustomobject]@{ Source = $src1; Dest = $dest1; Backup = $true }
                [pscustomobject]@{ Source = (Join-Path $dir 'missing.txt'); Dest = (Join-Path $dir 'new.txt'); Backup = $false }
            )
        } | Should -Throw '*Missing source*'

        Get-Content -LiteralPath $dest1 -Raw | Should -Match 'old'
        Get-ChildItem "$dest1.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'rolls back overwritten files, new files, and permanent backups if a copy fails mid-transaction' {
        $dir = New-TempCase
        $src1 = Join-Path $dir 's1.txt'
        $src2 = Join-Path $dir 's2.txt'
        $dest1 = Join-Path $dir 'd1.txt'
        $dest2 = Join-Path $dir 'd2.txt'
        $dest3 = Join-Path $dir 'd3.txt'
        Set-Content -LiteralPath $src1 -Value 'new1'
        Set-Content -LiteralPath $src2 -Value 'new2'
        Set-Content -LiteralPath $dest1 -Value 'old1'

        Mock Copy-Item {
            if ($Destination -eq $dest2) { throw 'disk full' }
            $copyParams = @{
                Destination = $Destination
                Force       = [bool]$Force
                ErrorAction = 'Stop'
            }
            if ($LiteralPath) { $copyParams.LiteralPath = $LiteralPath }
            else { $copyParams.Path = $Path }
            Microsoft.PowerShell.Management\Copy-Item @copyParams
        }

        {
            Copy-ShellFlowFilesTransactional -Items @(
                [pscustomobject]@{ Source = $src1; Dest = $dest1; Backup = $true }
                [pscustomobject]@{ Source = $src2; Dest = $dest3; Backup = $false }
                [pscustomobject]@{ Source = $src2; Dest = $dest2; Backup = $false }
            )
        } | Should -Throw '*disk full*'

        Get-Content -LiteralPath $dest1 -Raw | Should -Match 'old1'
        Test-Path -LiteralPath $dest3 | Should -BeFalse
        Get-ChildItem "$dest1.bak-*" -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }
}