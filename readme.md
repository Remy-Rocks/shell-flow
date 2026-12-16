# shell-flow

A modular, extensible PowerShell 7 environment styled around **Tokyo Night**, built as a lightweight bridge between local developer ergonomics, shared team workflows, and `.NET` / `Git` conventions.

## Quick Install

### Interactive Mode (Choose Full, Minimal, or Custom)

```powershell
irm https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw/install.ps1 | iex
```

### Unattended Flags

```powershell
# Full Basekit (all CLI tools, CaskaydiaCove Nerd Font & enrichment)
& ([scriptblock]::Create((irm https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw/install.ps1))) -Full

# Minimal (Core CLI tools only, no enrichment)
& ([scriptblock]::Create((irm https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw/install.ps1))) -Minimal
```

> **Font Setup:** Set your Windows Terminal font to **CaskaydiaCove Nerd Font** (`Settings > Profiles > Defaults > Appearance > Font face`) so icons in `oh-my-posh` and `eza` render properly.

## Configuration

User preferences are stored locally in `~/.config/shell-flow/config.json` and are **never overwritten** during updates:

```json
{
  "\$schema": "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw/schema.json",
  "version": "0.1.1",
  "sourceUrl": "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw",
  "features": {
    "enrichment": true
  }
}
```

## Shortcuts & Workflows

| Category         | Command / Key                                 | Description                                                               |
| :--------------- | :-------------------------------------------- | :------------------------------------------------------------------------ |
| **Navigation**   | `z <folder>`                                  | Smart directory jumping (`zoxide`)                                        |
| **Files**        | `ls` / `cat`                                  | Modern file listing (`eza`) & syntax-highlighted output (`bat`)           |
| **Fuzzy Finder** | `Ctrl+t` / `Ctrl+r`                           | Fuzzy file finder & command history search (`fzf` + `PSFzf`)              |
| **Git**          | `glog [-s] [-5]`                              | Visual branch graph (`-s` simplifies to branches/tags, `-5` limits count) |
| **Git**          | `gs`, `ga`, `commit`, `check`, `push`, `pull` | Git shortcuts with branch & tag Tab-completion                            |
| **.NET**         | `dr`, `dw`, `dt`, `db`                        | `dotnet run`, `watch run`, `test`, and `build`                            |
| **.NET**         | `sln` / `scratch`                             | Open nearest `.sln` file or spin up a temporary C# console sandbox        |
| **System**       | `port <number>`                               | Inspect which process is occupying a local TCP port                       |
| **Maintenance**  | `shellup`                                     | Pull the latest theme and profile from `sourceUrl`                        |
