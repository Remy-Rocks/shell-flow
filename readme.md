# 🌊 Shell-Flow

Een modulaire en snelle Windows Terminal & PowerShell setup met een **Tokyo Night** kleurenpalet, een custom shader en handige shortcuts voor .NET en Git.

## ✨ Features

- **Prompt & styling:** [Oh My Posh](https://ohmyposh.dev) met een eigen thema en `CaskaydiaCove Nerd Font`.
- **Windows Terminal:** eigen settings en een _Dark Souls_ geïnspireerde shader (`irithyll_snow.hlsl`).
- **Modulair profiel:** `profile.ps1` met aparte modules voor Git, .NET en systeemtaken.
- **Moderne CLI-tools:** `zoxide` (`z`), `eza` (`ls`), `bat` (`cat`), `fzf` + `PSFzf` en `fastfetch`.

## 🚀 Installatie

Open **PowerShell** (de versie die standaard op Windows staat volstaat) en voer uit:

```powershell
irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1 | iex
```

Het script installeert zo nodig eerst PowerShell 7 en gaat daarin verder.

**Liever zonder commando's?** Download de repo via **Code → Download ZIP**, pak hem uit en dubbelklik `setup.cmd`.

### Na de installatie

Sluit alle terminalvensters, open **Windows Terminal** en kies het profiel **PowerShell** (niet _Windows PowerShell_).

### Profielen

| Flag       | Wat je krijgt                                                                   |
| :--------- | :------------------------------------------------------------------------------ |
| `-Full`    | Alle tools, Nerd Font, enrichment, Terminal-settings en Git-config (standaard). |
| `-Minimal` | Core CLI-tools, profiel, thema en modules. Geen extra configs.                  |
| `-Custom`  | Je kiest zelf per pakket en per onderdeel.                                      |

Zonder flag krijg je een keuzemenu. Met een flag:

```powershell
.\setup.cmd -Minimal
# of rechtstreeks van GitHub
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/remy-rocks/shell-flow/main/install.ps1))) -Minimal
```

### Vereisten

- Windows 10 of 11 met `winget` (App Installer)
- Internetverbinding, en mogelijk beheerdersrechten voor sommige pakketten
- .NET SDK, enkel voor de .NET-shortcuts

### 🩹 Problemen oplossen

| Probleem                         | Oplossing                                                                |
| :------------------------------- | :----------------------------------------------------------------------- |
| `winget` niet gevonden           | Werk "App Installer" bij in de Microsoft Store en meld je opnieuw aan.   |
| "Running scripts is disabled"    | Gebruik `setup.cmd` of het `irm`-commando in plaats van `.\install.ps1`. |
| PowerShell 7 niet gevonden       | Open een nieuw venster en start de installatie opnieuw.                  |
| Terminal-settings overgeslagen   | Start Windows Terminal één keer en voer de installer opnieuw uit.        |
| Vierkantjes in plaats van iconen | Kies `CaskaydiaCove NF` als lettertype in Windows Terminal.              |

## 🛡️ Wat wordt er aangepast?

| Onderdeel        | Locatie                             | Bestaand bestand                      |
| :--------------- | :---------------------------------- | :------------------------------------ |
| Profiel          | `$PROFILE`                          | Backup, daarna overschreven           |
| Terminal         | `settings.json` (Stable en Preview) | Backup, daarna overschreven           |
| Fastfetch        | `~/.config/fastfetch/`              | Backup van `config.jsonc`             |
| Git              | `~/.config/shell-flow/git/config`   | Jouw config krijgt een `include.path` |
| Thema            | `~/.poshthemes/`                    | Overschreven                          |
| Modules & config | `~/.config/shell-flow/`             | Overschreven                          |

Backups heten `<bestand>.bak-<jaarmaanddag-uurminsec>` en staan naast het origineel. Git vraagt enkel om je naam en e-mail als die nog niet ingesteld zijn.

### Terugdraaien

1. Zet de backups van je profiel, Terminal-settings en fastfetch-config terug.
2. Ontkoppel de Git-config:

   ```powershell
   git config --global --unset-all include.path shell-flow
   ```

3. Verwijder `~/.config/shell-flow` en `~/.poshthemes/shell-flow.omp.json`.

De via `winget` geïnstalleerde tools blijven staan.

## ⌨️ Shortcuts & aliases

### System

| Commando        | Beschrijving                                                         |
| :-------------- | :------------------------------------------------------------------- |
| `shellup`       | Werkt thema, profiel en modules bij vanaf GitHub. Herstart daarna.   |
| `port <nummer>` | Toont welk proces een TCP-poort gebruikt.                            |
| `ff`            | `fastfetch`                                                          |
| `bonfire`       | Maakt het scherm leeg en toont _Bonfire Lit_ (enkel met enrichment). |
| `Ctrl+T`        | Zoek bestanden met `fzf`.                                            |
| `Ctrl+R`        | Zoek in je geschiedenis.                                             |

### .NET

| Commando    | Beschrijving                                                   |
| :---------- | :------------------------------------------------------------- |
| `dr` / `dw` | `dotnet run` / `dotnet watch run`                              |
| `dt` / `db` | `dotnet test` / `dotnet build`                                 |
| `sln`       | Opent de eerste `.sln` of `.slnx` (tot 2 mappen diep).         |
| `scratch`   | Maakt een tijdelijk console-project met solution en opent het. |

### Git

| Commando           | Beschrijving                                   |
| :----------------- | :--------------------------------------------- |
| `gs`               | `git status`                                   |
| `ga [pad]`         | `git add`, zonder argument `git add .`         |
| `commit <bericht>` | `git commit -m "<bericht>"`                    |
| `push` / `pull`    | `git push` / `git pull`                        |
| `check <branch>`   | `git checkout`                                 |
| `glog [-s]`        | Commit-graph. Met `-s` enkel branches en tags. |

`push`, `pull`, `check` en `glog` vullen branches en tags aan met `Tab`.

## ⚙️ Configuratie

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

Zet `enrichment` op `false` om `fastfetch` bij het opstarten en `bonfire` uit te schakelen. Opnieuw installeren overschrijft dit bestand.

## 📂 Structuur

```text
.
├── install.ps1
├── schema.json
├── config/
│   ├── .poshthemes/      # Oh My Posh thema en shaders/
│   ├── fastfetch/        # Configuratie en logo's
│   ├── git/              # Git-configuratie
│   └── terminal/         # Windows Terminal settings
└── pwsh/
    ├── profile.ps1
    └── modules/          # dotnet.ps1, git.ps1, system.ps1
```
