# Contributing to Shell-Flow

Thanks for helping out. This page explains how to run the tests, what each one covers and how a change gets released.

## Before you start

- Windows 10 or 11 with **PowerShell 7.2+** (`pwsh`) and Git.
- Work on a branch from `dev` (`feature/...`, `refactor/...`, `release/...`) and open a pull request into `dev`. `main` only receives releases.
- The pull request needs a green **`test`** check before it can be merged.

## Running the tests

### 1. Unit tests (safe, run these often)

They never touch your profile, your Git configuration or your Terminal settings.

```powershell
Install-Module Pester -RequiredVersion 6.3.0 -Force -SkipPublisherCheck -Scope CurrentUser   # once
pwsh -NoProfile -Command "Import-Module Pester -RequiredVersion 6.3.0; Invoke-Pester ./tests -Output Detailed"
```

- Windows ships Pester 3, which cannot read these tests. Pester must be **6.3.0**, the version CI uses.
- Run them in a clean process (`pwsh -NoProfile`, as above). In your own terminal the functions from your profile already exist, which can hide or cause failures.
- One file only: `Invoke-Pester ./tests/Git.Tests.ps1 -Output Detailed`.

| File               | Covers                                                                                   |
| :----------------- | :--------------------------------------------------------------------------------------- |
| `Git.Tests.ps1`    | git shortcuts, branch and tag completion, behaviour outside a repository                 |
| `Dotnet.Tests.ps1` | `dr`/`dw`/`dt`/`db`, `sln`, `scratch` (needs the .NET SDK, Windows only)                 |
| `System.Tests.ps1` | `port`, `shellup` (success, backup, failure), `bonfire`                                  |
| `Config.Tests.ps1` | `schema.json`, profile defaults for a missing or broken `config.json`, installer helpers |
| `Preset.Tests.ps1` | preset schema, every example, validation and translation to installer options            |

### 2. Lint

```powershell
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force   # once
Invoke-ScriptAnalyzer -Path . -Recurse -Severity Error
```

No output means no errors.

### 3. End-to-end test (**not on your own computer**)

`tests/Test-ShellFlow.ps1` really runs the installer: it overwrites your PowerShell profile, Windows Terminal settings and global Git configuration. It uses a fake `winget`, so nothing is installed, but your files are replaced.

- **CI runs it for you** on every push and pull request.
- To run it yourself, use a throwaway Windows account or a virtual machine and pass the flag on purpose:

  ```powershell
  ./tests/Test-ShellFlow.ps1 -Force
  ```

Without `-Force` (and without the `CI` variable) it refuses to start.

### 4. Check by hand on a clean machine

CI cannot judge real `winget` installs, the font, the prompt or the shader. Before a release, test on a new Windows account or a VM (VirtualBox works on Windows Home; take a snapshot of a clean install):

- [ ] `irm https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/install.ps1 | iex`
- [ ] A new Windows Terminal tab shows the prompt, icons and no errors
- [ ] `ls`, `z`, `Ctrl+R`, `check <Tab>`, `sln` and `shellup` work
- [ ] `setup.cmd` (double click) and `-Minimal` work
- [ ] `-Preset` with `contracts/examples/valid/minimal.json` works, and a file from `contracts/examples/invalid/` is refused before anything is installed
- [ ] Your backups can be restored (see the README)

## Adding or changing something

- **New behaviour needs a test** in the file that matches it. A bug fix starts with a test that fails.
- **Presets:** a new rule in `contracts/preset.schema.json` needs a valid or an invalid example in `contracts/examples/`, in the same pull request. The examples are picked up by the tests automatically. See [docs/contracts.md](docs/contracts.md).
- **Messages and docs are in English.**
- **Never put personal data** (names, e-mail addresses, keys, tokens) in presets or shared configuration.

## What CI runs

| Job                   | What it does                                                                  |
| :-------------------- | :---------------------------------------------------------------------------- |
| `Lint`                | PSScriptAnalyzer, fails on errors                                             |
| `Unit tests (Pester)` | everything in `tests/*.Tests.ps1` on a Windows runner                         |
| `End-to-end`          | `tests/Test-ShellFlow.ps1`; on `main` also a remote install                   |
| `test`                | summary of the three above. This is the check that branch protection requires |

## Releasing

1. Update the version everywhere it appears: `$VersionNumber` in `install.ps1`, the default in `schema.json` and the example in the README. Add a section for it to `CHANGELOG.md`. The unit tests fail if one of these is out of step.
2. Pull request from `dev` into `main`, wait for a green `test`.
3. Tag and push from `main`:

   ```powershell
   git tag -a 1.0.0 -m "Shell-Flow v1.0.0"
   git push origin 1.0.0
   ```

4. Create a GitHub Release from the tag and use _Generate release notes_.

A published tag does not move. Fixes go into a new version.
