# 🌊 Shell-Flow

A modular and fast Windows Terminal & PowerShell setup featuring a Tokyo Night color palette, a custom shader, and handy shortcuts for .NET and Git.

![shell-flow-theme.gif](shell-flow-theme.gif)

## ✨ Features

- **Prompt & styling:** [Oh My Posh](https://ohmyposh.dev) with a custom theme and `CaskaydiaCove Nerd Font`.
- **Modern CLI tools:** `zoxide` (`z`), `eza` (`ls`), `bat` (`cat`), `fzf` + `PSFzf`, and `fastfetch`.
- **PowerShell modules:** `profile.ps1` with dedicated modules for Git, .NET, and system tasks.
- **Configs:** Shared Git & Windows Terminal config + `irithyll_snow.hlsl` shader, and Fastfetch config/logos.

## 🚀 Installation

### Option A: Fresh Windows PC (Recommended)

No PowerShell 7 or execution policy setup needed. Download or clone this repository, then double-click **`setup.cmd`** (or run it from a terminal).
It will install PowerShell 7 via `winget` if missing and launch `install.ps1`.

### Option B: One-liner (if you already have PowerShell 7.2+)

```powershell
irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1 | iex
```

If needed, the script will install PowerShell 7 first and continue inside it.

**Prefer no commands?** Download the repo via **Code → Download ZIP**, extract it, and double-click `setup.cmd`.

### After installation

Close all terminal windows, open **Windows Terminal**, and select the **PowerShell** profile (not _Windows PowerShell_).

### Modes

| Flag       | What you get                                                                   |
| :--------- | :----------------------------------------------------------------------------- |
| `-Full`    | All tools, Nerd Font, enrichment, Terminal settings, and Git config (default). |
| `-Minimal` | Core CLI tools, profile, theme, and modules. No extra configs.                 |
| `-Custom`  | Manually pick each package and component.                                      |

Running without a flag opens an interactive selection menu. With a flag:

```powershell
.\setup.cmd -Minimal
# or directly from GitHub
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1))) -Minimal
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

End-to-end tests live in tests/Test-ShellFlow.ps1 and run automatically in GitHub Actions (.github/workflows/test.yml).
Do not run them locally on your main profile unless you pass -Force on a throwaway account, as they overwrite your profile and configs.

## 🛡️ What gets modified?

| Component        | Location                           | Existing file                         |
| :--------------- | :--------------------------------- | :------------------------------------ |
| Profile          | `$PROFILE`                         | Backed up, then overwritten           |
| Terminal         | `settings.json` (Stable & Preview) | Backed up, then overwritten           |
| Fastfetch        | `~/.config/fastfetch/`             | Backed up `config.jsonc`              |
| Git              | `~/.config/shell-flow/git/config`  | Adds an `include.path` to your config |
| Theme            | `~/.poshthemes/`                   | Overwritten                           |
| Modules & config | `~/.config/shell-flow/`            | Overwritten                           |

Backups are named `<filename>.bak-<yyyyMMdd-HHmmss>` and saved next to the original file. Git will only prompt for your name and email if they are not already configured.

### Updating

Run shellup inside PowerShell to pull the latest profile, theme, and modules from GitHub.

### Uninstalling / Reverting

1. Restore the backups of your profile, Terminal settings, and Fastfetch config.
2. Unlink the Git configuration:

   ```powershell
   git config --global --unset-all include.path shell-flow
   ```

3. Delete `~/.config/shell-flow` and `~/.poshthemes/shell-flow.omp.json`.

Tools installed via `winget` will remain on your system.

## 🧩 Presets (experimental)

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

The file is validated against [`contracts/preset.schema.json`](contracts/preset.schema.json) **before anything is installed**. Presets contain no personal data and no commands: only `winget` package ids of the form `Publisher.Package` are accepted. Read [docs/contracts.md](docs/contracts.md) for the rules and the available fields.

## ⌨️ Shortcuts & aliases

### System

| Command         | Description                                                          |
| :-------------- | :------------------------------------------------------------------- |
| `shellup`       | Updates theme, profile, and modules from GitHub. Restart afterward.  |
| `port <number>` | Displays which process is using a specific TCP port.                 |
| `ff`            | `fastfetch`                                                          |
| `bonfire`       | Clears the screen and displays _Bonfire Lit_ (enrichment mode only). |
| `Ctrl+T`        | Search files using `fzf`.                                            |
| `Ctrl+R`        | Search command history.                                              |

### .NET

| Command     | Description                                                       |
| :---------- | :---------------------------------------------------------------- |
| `dr` / `dw` | `dotnet run` / `dotnet watch run`                                 |
| `dt` / `db` | `dotnet test` / `dotnet build`                                    |
| `sln`       | Opens the first `.sln` or `.slnx` found (up to 2 levels deep).    |
| `scratch`   | Creates a temporary console project with a solution and opens it. |

### Git

| Command            | Description                                      |
| :----------------- | :----------------------------------------------- |
| `gs`               | `git status`                                     |
| `ga [path]`        | `git add` (defaults to `git add .` with no args) |
| `commit <message>` | `git commit -m "<message>"`                      |
| `push` / `pull`    | `git push` / `git pull`                          |
| `check <branch>`   | `git checkout`                                   |
| `glog [-s]`        | Commit graph. Use `-s` for branches/tags only.   |

`push`, `pull`, `check`, and `glog` support `Tab` autocompletion for branches and tags.

## ⚙️ Configuration

`~/.config/shell-flow/config.json`:

```json
{
  "$schema": "https://raw.githubusercontent.com/remy-rocks/shell-flow/main/schema.json",
  "version": "0.4.0",
  "sourceUrl": "https://raw.githubusercontent.com/remy-rocks/shell-flow/main",
  "features": {
    "enrichment": true
  }
}
```

Set `enrichment` to `false` to disable `fastfetch` on startup and the `bonfire` command. Re-running the installer will overwrite this file.

## 📂 Structure

```text
.
├── install.ps1
├── schema.json           # schema of config.json
├── contracts/            # preset schema and examples (valid and invalid)
├── docs/                 # contract rules, decision records, planning
├── tests/                # Pester unit tests and the end-to-end test
├── config/
│   ├── .poshthemes/      # Oh My Posh theme and shaders/
│   ├── fastfetch/        # Configuration and logos
│   ├── git/              # Git configuration
│   └── terminal/         # Windows Terminal settings
└── pwsh/
    ├── profile.ps1
    └── modules/          # dotnet.ps1, git.ps1, system.ps1
```

## 🤝 Contributing

Want to help? [CONTRIBUTING.md](CONTRIBUTING.md) explains how to run the tests, what each one covers and how releases work. Short version: run the unit tests with `pwsh -NoProfile`, and leave the end-to-end test to CI.

## 🙏 Credits

+- **Prompt theme:** `shell-flow.omp.json` is based on the _kushal_ theme that ships with [Oh My Posh](https://ohmyposh.dev) (MIT, © Jan De Dobbeleer).
+- **Colours:** inspired by the Tokyo Night palette by [enkia](https://github.com/enkia/tokyo-night-vscode-theme).
+- **Tools:** Oh My Posh, zoxide, eza, bat, fzf, PSFzf, fastfetch and Git are installed from their own sources and are not redistributed here. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
+- **Shader:** `irithyll_snow.hlsl` is written for this project, inspired by the falling snow of Irithyll in Dark Souls III.
+- **Logos:** AI-generated pixel art made with Google Gemini. No exclusive rights are claimed over them, because AI-generated images may not qualify for copyright and similar images can be generated for others. If a logo resembles an existing character, open an issue and it will be replaced.
+- **References:** _Bonfire Lit_, _Ashen One_ and _Irithyll_ refer to the Dark Souls series. Shell-Flow is an unofficial fan project and is not affiliated with FromSoftware or Bandai Namco. Dark Souls is a trademark of its owners.

## License

The code is released under the [MIT License](LICENSE). Third-party material is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
