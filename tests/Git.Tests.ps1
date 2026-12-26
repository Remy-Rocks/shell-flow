BeforeAll {
    $root = Split-Path $PSScriptRoot
    . "$root/pwsh/modules/git.ps1"
}

AfterAll { Remove-Variable SFGitArgs -Scope Global -ErrorAction SilentlyContinue }

Describe 'git wrappers' {
    BeforeEach {
        $global:SFGitArgs = $null
        Mock git { $global:SFGitArgs = @($args | Where-Object { $null -ne $_ }) }
    }

    It "gs runs 'git status' and passes extra arguments" {
        gs -s
        $global:SFGitArgs | Should -Be @('status', '-s')
    }

    It 'ga without arguments adds everything' {
        ga
        $global:SFGitArgs | Should -Be @('add', '.')
    }

    It 'ga with paths adds only those paths' {
        ga a.txt b.txt
        $global:SFGitArgs | Should -Be @('add', 'a.txt', 'b.txt')
    }

    It 'commit turns all words into one message' {
        commit fix the bug
        $global:SFGitArgs | Should -Be @('commit', '-m', 'fix the bug')
    }

    It 'commit keeps a quoted message intact' {
        commit 'feat: add completer'
        $global:SFGitArgs | Should -Be @('commit', '-m', 'feat: add completer')
    }

    It 'commit without a message does not call git' {
        commit 6>&1 | Out-String | Should -Match 'message'
        $global:SFGitArgs | Should -BeNullOrEmpty
    }

    It '<Command> passes its arguments to git' -ForEach @(
        @{ Command = 'push'; Expected = @('push', 'origin', 'main') }
        @{ Command = 'pull'; Expected = @('pull', 'origin', 'main') }
        @{ Command = 'check'; Expected = @('checkout', 'origin', 'main') }
    ) {
        & $Command origin main
        $global:SFGitArgs | Should -Be $Expected
    }

    It 'glog uses a graph by default' {
        glog
        $global:SFGitArgs | Should -Be @('log', '--decorate', '--graph', '--oneline')
    }

    It 'glog -s only shows branches and tags' {
        glog -s
        $global:SFGitArgs | Should -Contain '--simplify-by-decoration'
    }

    It 'glog forwards extra arguments' {
        glog -n 5
        $global:SFGitArgs | Should -Be @('log', '--decorate', '--graph', '--oneline', '-n', '5')
    }
}

Describe 'branch, remote, and tag completion' {
    BeforeAll {
        $repo = Join-Path $TestDrive 'repo'
        New-Item -ItemType Directory $repo | Out-Null
        Push-Location $repo
        git init -q -b main
        git -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m init
        git remote add origin https://example.test/repo.git
        git update-ref refs/remotes/origin/remote-only HEAD
        git branch feature/ci-testing
        git branch Hotfix-1
        git tag v1.0.0
    }
    AfterAll { Pop-Location }

    It "'<Line>' offers <Expected>" -ForEach @(
        @{ Line = 'check feat'; Expected = 'feature/ci-testing' }
        @{ Line = 'check origin/rem'; Expected = 'origin/remote-only' }
        @{ Line = 'push mai'; Expected = 'main' }
        @{ Line = 'push ori'; Expected = 'origin' }
        @{ Line = 'pull v1'; Expected = 'v1.0.0' }
        @{ Line = 'glog Hot'; Expected = 'Hotfix-1' }
        @{ Line = 'check hot'; Expected = 'Hotfix-1' }
    ) {
        $matches = (TabExpansion2 -inputScript $Line -cursorColumn $Line.Length).CompletionMatches.CompletionText
        $matches | Should -Contain $Expected
    }

    It 'does not offer remote-tracking refs for push' {
        $line = 'push origin/'
        $matches = (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches.CompletionText
        $matches | Should -Not -Contain 'origin/remote-only'
    }

    It 'does not offer unrelated refs' {
        $line = 'check feat'
        $matches = (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches.CompletionText
        $matches | Should -Not -Contain 'main'
    }

    It 'offers nothing for an unknown prefix or wildcard characters' {
        foreach ($line in 'check zzz', 'check [a') {
            (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches | Should -BeNullOrEmpty
        }
    }
}

Describe 'outside a git repository' {
    BeforeAll {
        $empty = Join-Path $TestDrive 'not-a-repo'
        New-Item -ItemType Directory $empty | Out-Null
        Push-Location $empty
    }
    AfterAll { Pop-Location }

    It 'gs reports the problem instead of throwing' {
        { gs *>&1 | Out-Null } | Should -Not -Throw
    }

    It 'completion stays silent' {
        $line = 'check '
        { TabExpansion2 -inputScript $line -cursorColumn $line.Length } | Should -Not -Throw
        (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches | Should -BeNullOrEmpty
    }
}

Describe 'when git is not installed' {
    It 'defines no git shortcuts' {
        $pwsh = (Get-Command pwsh).Source
        $oldPath = $env:PATH
        try {
            $env:PATH = Split-Path $pwsh
            $out = & $pwsh -NoProfile -Command ". '$root/pwsh/modules/git.ps1'; [bool](Get-Command gs -ErrorAction SilentlyContinue)"
        }
        finally { $env:PATH = $oldPath }
        $out | Should -Be 'False'
    }
}