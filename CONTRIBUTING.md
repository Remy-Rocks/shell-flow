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

| File                  | Covers                                                                                                                           |
| :-------------------- | :------------------------------------------------------------------------------------------------------------------------------- |
| `Common.Tests.ps1`    | `Backup-ShellFlowFile`, atomic writes, syntax/HTML checks, safe paths, `manifest.json`, transactional copy & rollback            |
| `Config.Tests.ps1`    | `schema.json`, profile defaults for a missing or broken `config.json`, `Read-YesNo`, version sync across files                   |
| `Dotnet.Tests.ps1`    | `dr`/`dw`/`dt`/`db`, `sln` (depth, priority, ignored folders), `scratch` guard and end-to-end sandbox (Windows + .NET SDK)       |
| `Git.Tests.ps1`       | git shortcuts, branch/remote/tag completion, wildcard handling, behaviour outside a repository                                   |
| `Preset.Tests.ps1`    | `preset.schema.json`, every preset example, validation and translation to installer options                                      |
| `System.Tests.ps1`    | `port`, `shellup` (manifest sync, backup, failure, HTML rejection, `config.json` bump), `bonfire`                                |
| `Templates.Tests.ps1` | `template.schema.json`, template examples, semantic checks, `newproj` registry, `-DryRun`, scaffolding, rollback, tab completion |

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
- [ ] `newproj init`, `newproj save`, `newproj <alias> <name> -DryRun`, and actual scaffolding work
- [ ] `setup.cmd` (double click) and `-Minimal` work
- [ ] `-Preset` with `contracts/examples/valid/minimal.json` works, and a file from `contracts/examples/invalid/` is refused before anything is installed
- [ ] Your backups can be restored (see the README)

## Adding or changing something

- **New behaviour needs a test** in the file that matches it. A bug fix starts with a test that fails.
- **Deployed files:** if you add a file under `pwsh/` or `contracts/` that should be installed and updated on user machines, add it to `manifest.json`. Both `install.ps1` and `shellup` read from that single list.
- **Presets:** a new rule in `contracts/preset.schema.json` needs a valid or an invalid example in `contracts/examples/`, in the same pull request. The examples are picked up by `Preset.Tests.ps1` automatically. See [docs/contracts.md](docs/contracts.md).
- **Templates:** a new rule in `contracts/template.schema.json` needs a valid or an invalid example in `contracts/template-examples/` (kept separate from `contracts/examples/` so `Preset.Tests.ps1` only validates presets). See [docs/contracts.md](docs/contracts.md).
- **Shared helpers:** put reusable, side-effect-free helpers in `pwsh/lib/common.ps1` instead of duplicating logic across `install.ps1` and modules. Keep `install.ps1` parseable by Windows PowerShell 5.1 so the bootstrapper can forward flags to `pwsh`.
- **Messages and docs are in English.**
- **Never put personal data** (names, e-mail addresses, keys, tokens) in presets, templates, or shared configuration.

## What CI runs

| Job                   | What it does                                                                  |
| :-------------------- | :---------------------------------------------------------------------------- |
| `Lint`                | PSScriptAnalyzer, fails on errors                                             |
| `Unit tests (Pester)` | everything in `tests/*.Tests.ps1` on a Windows runner                         |
| `End-to-end`          | `tests/Test-ShellFlow.ps1`; on `main` also a remote install                   |
| `test`                | summary of the three above. This is the check that branch protection requires |

## Releasing

1. Update the version everywhere it appears: `version` in `manifest.json`, `properties.version.default` in `schema.json` and the `config.json` example in `README.md`. Add a section for it to `CHANGELOG.md`. `Config.Tests.ps1` fails if any of these are out of step.
2. Pull request from `dev` into `main`, wait for a green `test`.
3. Tag and push from `main`:

   ```powershell
   git tag -a 1.0.0 -m "Shell-Flow 1.0.0"
   git push origin 1.0.0
   ```

4. Create a GitHub Release from the tag and use _Generate release notes_.

A published tag does not move. Fixes go into a new version.
