# 🌊 Shell-Flow

A modular and fast Windows Terminal & PowerShell setup featuring a **Tokyo Night** color palette, a custom shader, and handy shortcuts for .NET and Git.

## ✨ Features

- **Prompt & styling:** [Oh My Posh](https://ohmyposh.dev) with a custom theme and `CaskaydiaCove Nerd Font`.
- **Windows Terminal:** Custom settings and a _Dark Souls_-inspired shader (`irithyll_snow.hlsl`).
- **Modular profile:** `profile.ps1` with separate modules for Git, .NET, and system tasks.
- **Modern CLI tools:** `zoxide` (`z`), `eza` (`ls`), `bat` (`cat`), `fzf` + `PSFzf`, and `fastfetch`.

## 📋 Requirements

- Windows 10 or 11
- [PowerShell 7.2+](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows) (`winget install Microsoft.PowerShell`)
- `winget` (App Installer)
- Windows Terminal, launched at least once
- .NET SDK, required only for the .NET shortcuts

## 🚀 Installation

Run all commands in PowerShell 7 (`pwsh`).

### From a clone (recommended)

```powershell
git clone https://github.com/remy-rocks/shell-flow.git
cd shell-flow
.\install.ps1
```

### Directly from GitHub

```powershell
irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1 | iex
```

You can pass a flag like this:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1))) -Minimal
```

Afterwards, reload your profile with `. $PROFILE` or open a new terminal.

### Profiles

| Flag       | What you get                                                                   |
| :--------- | :----------------------------------------------------------------------------- |
| `-Full`    | All tools, Nerd Font, enrichment, Terminal settings, and Git config (default). |
| `-Minimal` | Core CLI tools, profile, theme, and modules. No extra configs.                 |
| `-Custom`  | Choose each package and component manually.                                    |

## 🛡️ What gets modified?

| Component        | Location                           | Existing file                             |
| :--------------- | :--------------------------------- | :---------------------------------------- |
| Profile          | `$PROFILE`                         | Backed up, then overwritten               |
| Terminal         | `settings.json` (Stable & Preview) | Backed up, then overwritten               |
| Fastfetch        | `~/.config/fastfetch/`             | Backed up `config.jsonc`                  |
| Git              | `~/.config/shell-flow/git/config`  | Adds an `include.path` to your Git config |
| Theme            | `~/.poshthemes/`                   | Overwritten                               |
| Modules & config | `~/.config/shell-flow/`            | Overwritten                               |

Backups are named `<filename>.bak-<yyyymmdd-hhmmss>` and are saved alongside the original files. Git will only prompt for your name and email if they are not already configured.

### Reverting changes

1. Restore the backups of your profile, Terminal settings, and fastfetch config.
2. Unlink the Git config:

   ```powershell
   git config --global --unset-all include.path shell-flow
   ```

3. Delete `~/.config/shell-flow` and `~/.poshthemes/shell-flow.omp.json`.

Tools installed via `winget` will remain on your system.

## ⌨️ Shortcuts & aliases

### System

| Command         | Description                                                         |
| :-------------- | :------------------------------------------------------------------ |
| `shellup`       | Updates the theme, profile, and modules from GitHub. Restart after. |
| `port <number>` | Displays which process is using a TCP port.                         |
| `ff`            | `fastfetch`                                                         |
| `bonfire`       | Clears the screen and displays _Bonfire Lit_ (enrichment only).     |
| `Ctrl+T`        | Search files with `fzf`.                                            |
| `Ctrl+R`        | Search command history.                                             |

### .NET

| Command     | Description                                                    |
| :---------- | :------------------------------------------------------------- |
| `dr` / `dw` | `dotnet run` / `dotnet watch run`                              |
| `dt` / `db` | `dotnet test` / `dotnet build`                                 |
| `sln`       | Opens the first `.sln` or `.slnx` (up to 2 folders deep).      |
| `scratch`   | Creates and opens a temporary console project with a solution. |

### Git

| Command            | Description                                      |
| :----------------- | :----------------------------------------------- |
| `gs`               | `git status`                                     |
| `ga [path]`        | `git add`, defaults to `git add .` if omitted    |
| `commit <message>` | `git commit -m "<message>"`                      |
| `push` / `pull`    | `git push` / `git pull`                          |
| `check <branch>`   | `git checkout`                                   |
| `glog [-s]`        | Commit graph. With `-s`, branches and tags only. |

`push`, `pull`, `check`, and `glog` autocomplete branches and tags with `Tab`.

## ⚙️ Configuration

`~/.config/shell-flow/config.json`:

```json
{
  "$schema": "https://raw.githubusercontent.com/remy-rocks/shell-flow/main/schema.json",
  "version": "1.0.0",
  "sourceUrl": "https://raw.githubusercontent.com/remy-rocks/shell-flow/main",
  "features": {
    "enrichment": true
  }
}
```

Set `enrichment` to `false` to disable `fastfetch` on startup and `bonfire`. Re-running the installer overwrites this file.

## 📂 Structure

```text
.
├── install.ps1
├── schema.json
├── config/
│   ├── .poshthemes/      # Oh My Posh theme and shaders/
│   ├── fastfetch/        # Configuration and logos
│   ├── git/              # Git configuration
│   └── terminal/         # Windows Terminal settings
└── pwsh/
    ├── profile.ps1
    └── modules/          # dotnet.ps1, git.ps1, system.ps1
```
