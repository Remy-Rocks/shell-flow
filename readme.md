# 🌊 Shell-Flow

A modular and fast Windows Terminal & PowerShell setup featuring a Tokyo Night color palette, a custom shader, clean project scaffolding, and handy shortcuts for .NET and Git.

![shell-flow-theme.gif](shell-flow-theme.gif)

## ✨ Features

- **Prompt & styling:** [Oh My Posh](https://ohmyposh.dev) with a custom theme and `CaskaydiaCove Nerd Font`.
- **Modern CLI tools:** `zoxide` (`z`), `eza` (`ls`), `bat` (`cat`), `fzf` + `PSFzf`, and `fastfetch`.
- **PowerShell library & modules:** shared helpers in `pwsh/lib/common.ps1` plus `profile.ps1` with dedicated modules for Git, .NET, system tasks, and project templates (`newproj`).
- **Safe deployment & updates:** driven by a single `manifest.json` with syntax validation, pre-created parent folders, atomic config writes, and transactional rollback on failure.
- **Configs:** Shared Git & Windows Terminal config + `irithyll_snow.hlsl` shader, and Fastfetch config/logos.

## 🚀 Installation

### Option A: Fresh Windows PC (Recommended)

No PowerShell 7 or execution policy setup needed. Download or clone this repository, then double-click **`setup.cmd`** (or run it from a terminal).
It will install PowerShell 7 via `winget` if missing and launch `install.ps1`.

### Option B: One-liner (if you already have PowerShell 7.2+)

```powershell
irm [https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/install.ps1](https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/install.ps1) | iex
```

If needed, the script will install PowerShell 7 first and continue inside it.

**Prefer no commands?** Download the repo via **Code → Download ZIP**, extract it, and double-click `setup.cmd`.

### After installation

Close all terminal windows, open **Windows Terminal**, and select the **PowerShell** profile (not _Windows PowerShell_).

### Modes

| Flag             | What you get                                                                   |
| :--------------- | :----------------------------------------------------------------------------- |
| `-Full`          | All tools, Nerd Font, enrichment, Terminal settings, and Git config (default). |
| `-Minimal`       | Core CLI tools, profile, helper library, theme, schemas, and modules.          |
| `-Custom`        | Manually pick each package and component.                                      |
| `-Preset <path>` | Validate and apply a declarative JSON preset before installing anything.       |

Running without a flag opens an interactive selection menu. With a flag:

```powershell
.\setup.cmd -Minimal
# or directly from GitHub
& ([scriptblock]::Create((irm [https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/install.ps1](https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/install.ps1)))) -Minimal
```

### Requirements

- Windows 10 or 11 with `winget` (App Installer)
- Internet connection, and potentially administrator privileges for certain packages
- .NET SDK (only required for the .NET shortcuts)

### 🩹 Troubleshooting

| Issue                          | Solution                                                         |
| :----------------------------- | :--------------------------------------------------------------- |
| `winget` not found             | Update "App Installer" in the Microsoft Store and sign in again. |
| "Running scripts is disabled"  | Use `setup.cmd` or the `irm` command instead of `.\install.ps1`. |
| PowerShell 7 not found         | Open a new terminal window and restart the installation.         |
| Terminal settings skipped      | Launch Windows Terminal once and run the installer again.        |
| Boxes/squares instead of icons | Set `CaskaydiaCove NF` as the font in Windows Terminal.          |

End-to-end tests live in `tests/Test-ShellFlow.ps1` and run automatically in GitHub Actions (`.github/workflows/test.yml`).
Do not run them locally on your main profile unless you pass `-Force` on a throwaway account, as they overwrite your profile and configs.

## 🛡️ What gets modified?

| Component         | Location                                         | Existing file                                |
| :---------------- | :----------------------------------------------- | :------------------------------------------- |
| Profile           | `$PROFILE`                                       | Backed up, then overwritten                  |
| Terminal          | `settings.json` (Stable & Preview)               | Backed up, then overwritten                  |
| Fastfetch         | `~/.config/fastfetch/`                           | Backed up `config.jsonc`                     |
| Git               | `~/.config/shell-flow/git/config`                | Adds an `include.path` to your config        |
| Theme             | `~/.poshthemes/`                                 | Overwritten                                  |
| Library & modules | `~/.config/shell-flow/lib/`, `modules/`          | Overwritten                                  |
| Schemas & config  | `~/.config/shell-flow/contracts/`, `config.json` | Overwritten (config written atomically last) |
| Template registry | `~/.config/shell-flow/templates.json`            | Created/updated only by `newproj`            |

Backups are named `<filename>.bak-<yyyyMMdd-HHmmss>` and saved next to the original file. Both `install.ps1` and `shellup` create missing parent directories first and roll back copied files (and temporary backups) if a write fails midway through. Git only prompts for your global `user.name` and `user.email` if they are not already configured.

### Updating

Run `shellup` inside PowerShell to pull the latest `manifest.json`, helper library, profile, theme, modules, and schemas from GitHub. Every downloaded `.ps1` and `.json` file is validated before anything is overwritten (protecting against broken files or captive-portal HTML), changes roll back automatically if copying fails, and `version` in `config.json` is updated while keeping your `features` and `sourceUrl`.

> **Upgrading from v0.4.0 or earlier:** older versions of `shellup` used a hardcoded file list and do not know about `manifest.json`, `pwsh/lib/common.ps1`, or `templates.ps1`. Run `setup.cmd` or the `irm` one-liner **once** to move to v0.5.0; after that, `shellup` picks up new files automatically.

### Uninstalling / Reverting

1. Restore the backups of your profile, Terminal settings, and Fastfetch config.
2. Unlink the Git configuration:

   ```powershell
   git config --global --unset-all include.path shell-flow
   ```

3. Delete `~/.config/shell-flow` and `~/.poshthemes/shell-flow.omp.json`.

Tools installed via `winget` will remain on your system.

## 🧩 Presets & Project Templates

### Environment presets (experimental)

A preset is a small JSON file that lists the tools and optional components you want. Share it with a team and everyone ends up with the same setup.

```powershell
.\install.ps1 -Preset .\contracts\examples\valid\school-dotnet.json
```

```json
{
  "schemaVersion": "1.0.0",
  "name": "my-setup",
  "tools": [
    { "id": "Git.Git", "provider": "winget" },
    { "id": "Microsoft.VisualStudioCode", "provider": "winget" }
  ],
  "features": { "enrichment": true, "nerdFont": true }
}
```

The file is validated against [`contracts/preset.schema.json`](contracts/preset.schema.json) **before anything is installed**. Presets contain no personal data and no commands: only `winget` package ids of the form `Publisher.Package` are accepted.

### Project templates (`newproj`)

A template repository (GitHub or local folder) can include a declarative `template.json` manifest validated against [`contracts/template.schema.json`](contracts/template.schema.json). It supports variants, overlay folders, exclusions, cleanup paths, and placeholder tokens (`__PROJECT_NAME__`, `__PROJECT_SLUG__`, `__PROJECT_NAMESPACE__`, `year`) — strictly data only, with no scripts or commands.

Read [docs/contracts.md](docs/contracts.md) for the rules and available fields for both presets and templates.

## ⌨️ Shortcuts & aliases

### System

| Command         | Description                                                                                        |
| :-------------- | :------------------------------------------------------------------------------------------------- |
| `shellup`       | Updates everything in `manifest.json` from GitHub with validation and rollback. Restart afterward. |
| `port <number>` | Displays which process is using a specific TCP port (`pid:<id>` if access is denied).              |
| `ff`            | `fastfetch`                                                                                        |
| `bonfire`       | Clears the screen and displays _Bonfire Lit_ (enrichment mode only).                               |
| `Ctrl+T`        | Search files using `fzf`.                                                                          |
| `Ctrl+R`        | Search command history.                                                                            |

### .NET

| Command     | Description                                                                                                 |
| :---------- | :---------------------------------------------------------------------------------------------------------- |
| `dr` / `dw` | `dotnet run` / `dotnet watch run`                                                                           |
| `dt` / `db` | `dotnet test` / `dotnet build`                                                                              |
| `sln`       | Opens the shallowest `.sln` or `.slnx` (up to 2 levels deep; ignores `bin`, `obj`, `node_modules`, `.git`). |
| `scratch`   | Creates a temporary console project with a solution and opens it (aborts cleanly on failure).               |

### Git

| Command            | Description                                      |
| :----------------- | :----------------------------------------------- |
| `gs`               | `git status`                                     |
| `ga [path]`        | `git add` (defaults to `git add .` with no args) |
| `commit <message>` | `git commit -m "<message>"`                      |
| `push` / `pull`    | `git push` / `git pull`                          |
| `check <branch>`   | `git checkout`                                   |
| `glog [-s]`        | Commit graph. Use `-s` for branches/tags only.   |

`push` and `pull` offer `Tab` completion for remotes, local branches, and tags. `check` and `glog` also include remote-tracking refs.

### Project Templates (`newproj`)

| Command                                                             | Description                                                                              |
| :------------------------------------------------------------------ | :--------------------------------------------------------------------------------------- |
| `newproj [name]`                                                    | Opens an interactive template picker (`fzf` or numbered menu) and scaffolds the project. |
| `newproj <source[:variant]> <name>`                                 | Scaffolds from a saved alias, `gh:owner/repo`, or `local:path`.                          |
| `newproj list`                                                      | Lists saved template aliases from `~/.config/shell-flow/templates.json`.                 |
| `newproj save <alias> <source> [-Variant] [-Branch] [-Description]` | Saves a reusable alias (`source` accepts `gh:owner/repo`, `local:path`, or `.`).         |
| `newproj rm <alias>`                                                | Removes a saved alias.                                                                   |
| `newproj init`                                                      | Interactively creates and validates a `template.json` in the current folder.             |

Useful flags when scaffolding: `-Variant <name>`, `-Branch <name>`, `-Destination <dir>`, `-DryRun` (preview without writing files), and `-NoGit` (skip `git init -b main` and initial commit). `Tab` completion works for actions, saved aliases, `alias:variant` (for local templates), and `newproj rm`.

If a template manifest specifies a `preset` slug, `newproj` prints it as a recommendation without running any installer automatically.

## ⚙️ Configuration

`~/.config/shell-flow/config.json`:

```json
{
  "$schema": "[https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/schema.json](https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main/schema.json)",
  "version": "0.5.0",
  "sourceUrl": "[https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main](https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main)",
  "features": {
    "enrichment": true
  }
}
```

Set `enrichment` to `false` to disable `fastfetch` on startup and the `bonfire` command. `shellup` keeps `version` in sync without overwriting `features` or `sourceUrl`; re-running `install.ps1` regenerates this file.

## 📂 Structure

```text
.
├── install.ps1
├── setup.cmd
├── manifest.json            # single source of truth for version & deployed files
├── schema.json              # schema of config.json
├── contracts/
│   ├── preset.schema.json   # preset contract (draft-07)
│   ├── template.schema.json # project template contract (draft-07)
│   ├── examples/            # preset examples (valid and invalid)
│   └── template-examples/   # template manifest examples (valid and invalid)
├── docs/                    # contract rules, decision records, planning
├── tests/                   # 7 Pester unit test files and Test-ShellFlow.ps1
├── config/
│   ├── .poshthemes/         # Oh My Posh theme and shaders/
│   ├── fastfetch/           # Configuration and logos
│   ├── git/                 # Git configuration
│   └── terminal/            # Windows Terminal settings
└── pwsh/
    ├── profile.ps1
    ├── lib/
    │   └── common.ps1       # shared pure helpers (paths, atomic IO, validation, transactions)
    └── modules/             # dotnet.ps1, git.ps1, system.ps1, templates.ps1
```

## 🤝 Contributing

Want to help? [CONTRIBUTING.md](CONTRIBUTING.md) explains how to run the tests, what each one covers and how releases work. Short version: run the unit tests with `pwsh -NoProfile`, and leave the end-to-end test to CI.

## 🙏 Credits

- **Prompt theme:** `shell-flow.omp.json` is based on the _kushal_ theme that ships with [Oh My Posh](https://ohmyposh.dev) (MIT, © Jan De Dobbeleer).
- **Colours:** inspired by the Tokyo Night palette by [enkia](https://github.com/enkia/tokyo-night-vscode-theme).
- **Tools:** Oh My Posh, zoxide, eza, bat, fzf, PSFzf, fastfetch and Git are installed from their own sources and are not redistributed here. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **Shader:** `irithyll_snow.hlsl` is written for this project, inspired by the falling snow of Irithyll in Dark Souls III.
- **Logos:** AI-generated pixel art made with Google Gemini. No exclusive rights are claimed over them, because AI-generated images may not qualify for copyright and similar images can be generated for others. If a logo resembles an existing character, open an issue and it will be replaced.
- **References:** _Bonfire Lit_, _Ashen One_ and _Irithyll_ refer to the Dark Souls series. Shell-Flow is an unofficial fan project and is not affiliated with FromSoftware or Bandai Namco. Dark Souls is a trademark of its owners.

## License

The code is released under the [MIT License](LICENSE). Third-party material is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
