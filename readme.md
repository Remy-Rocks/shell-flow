# 🌊 Shell-Flow

Een moderne, modulaire en snelle Windows Terminal & PowerShell setup, vormgegeven met een **Tokyo Night** kleurenpalet, custom shaders en handige shortcuts voor .NET en Git.

---

## ✨ Features

- **Prompt & Styling:** [Oh My Posh](https://ohmyposh.dev) met een custom `shell-flow.omp.json` thema en `CaskaydiaCove Nerd Font`.
- **Windows Terminal:** Inclusief custom settings en een _Dark Souls_ geïnspireerde HLSL shader (`irithyll_snow.hlsl`).
- **Modulaire PowerShell:** Snel ladend profiel (`profile.ps1`) opgesplitst in overzichtelijke modules (`dotnet`, `git`, `system`).
- **Moderne CLI-vervangers:**
  - `zoxide` (`z`) voor slim navigeren tussen mappen.
  - `eza` (`ls`) voor overzichtelijke mappenstructuren met iconen en Git-status.
  - `bat` (`cat`) voor syntax-highlighted bestandweergave.
  - `fzf` + `PSFzf` (`Ctrl+T`, `Ctrl+R`) voor razendsnel zoeken in bestanden en geschiedenis.
  - `fastfetch` (`ff`) voor systeeminformatie bij het opstarten.

---

## 📂 Structuur

```text
.
├── install.ps1                 # Bootstrapper & installer (via winget)
├── schema.json                 # JSON schema voor validatie van config.json
├── .config/
│   ├── .poshthemes/            # Oh My Posh thema & HLSL shaders
│   ├── fastfetch/              # Fastfetch configuratie & custom logo's
│   ├── git/                    # Modulaire Git-configuratie (.personal / .howest)
│   └── terminal/               # Windows Terminal instellingen
└── pwsh/
    ├── profile.ps1             # Hoofdprofiel voor PowerShell
    └── modules/
        ├── dotnet.ps1          # .NET CLI shortcuts & solution opener
        ├── git.ps1             # Git aliases, graph logs & autocomplete
        └── system.ps1          # Poort-checker, updater (shellup) & enrichment
```

---

## 🚀 Installatie

### Optie 1: Vanuit een lokale clone (Aanbevolen)

Clone de repository en voer het installatiescript uit in PowerShell:

```powershell
git clone https://github.com<YOUR_USER>/<YOUR_REPO>.git
cd <YOUR_REPO>
.\install.ps1
```

### Optie 2: Direct via PowerShell (Remote)

```powershell
irm https://githubusercontent.com<YOUR_USER>/<YOUR_REPO>/main/install.ps1 | iex
```

Je kunt tijdens de installatie kiezen uit drie profielen (of direct meegeven als flag: `-Full`, `-Minimal`, `-Custom`):

1. **Full Basekit:** Installeert alle CLI-tools, Nerd Font, Fastfetch en enrichment features.
2. **Minimal:** Installeert enkel de core CLI-tools zonder opstart-animaties of extra's.
3. **Custom:** Kies handmatig welke onderdelen je wilt installeren.

_(Bestaande `profile.ps1` en Windows Terminal `settings.json` bestanden worden automatisch geback-upt met een tijdstempel voordat ze worden overschreven)._

Herstart na de installatie je terminal om alle wijzigingen te laden.

---

## ⌨️ Shortcuts & Aliases

### 🛠️ System & Maintenance

| Commando        | Beschrijving                                                                                             |
| :-------------- | :------------------------------------------------------------------------------------------------------- |
| `shellup`       | Haalt de laatste versie van het thema, profiel en modules op van GitHub (inclusief automatische backup). |
| `port <nummer>` | Toont welk proces een specifieke lokale TCP-poort bezet houdt.                                           |
| `ff`            | Alias voor `fastfetch`.                                                                                  |
| `bonfire`       | Maakt het scherm schoon en toont een _Bonfire Lit_ melding _(enkel actief bij enrichment)_.              |

### 🔷 C# / .NET (`dotnet.ps1`)

| Commando    | Beschrijving                                                                                          |
| :---------- | :---------------------------------------------------------------------------------------------------- |
| `dr` / `dw` | `dotnet run` / `dotnet watch run`                                                                     |
| `dt` / `db` | `dotnet test` / `dotnet build`                                                                        |
| `sln`       | Zoekt het eerste `.sln` of `.slnx`-bestand (tot 2 mappen diep) en opent het in Visual Studio / Rider. |
| `scratch`   | Maakt een tijdelijk C# console-project + solution aan in `%TEMP%` en opent deze direct.               |

### 🌿 Git (`git.ps1`)

| Commando           | Beschrijving                                                                                          |
| :----------------- | :---------------------------------------------------------------------------------------------------- |
| `gs`               | `git status`                                                                                          |
| `ga [pad]`         | `git add` (voegt zonder argumenten alles toe via `git add .`).                                        |
| `commit <bericht>` | `git commit -m "<bericht>"`                                                                           |
| `push` / `pull`    | `git push` / `git pull` _(inclusief branch/tag autocomplete)_                                         |
| `check <branch>`   | `git checkout` _(inclusief branch/tag autocomplete)_                                                  |
| `glog [-s]`        | Overzichtelijke commit-graph (`--oneline --graph --decorate`). Gebruik `-s` voor enkel branches/tags. |

---

## ⚙️ Configuratie

Tijdens de installatie wordt er een configuratiebestand aangemaakt op `~/.config/shell-flow/config.json`. Hiermee kun je opties aan- of uitzetten zonder je profiel te hoeven bewerken:

```json
{
  "\$schema": "https://githubusercontent.com<YOUR_USER>/<YOUR_REPO>/main/schema.json",
  "version": "0.2.0",
  "sourceUrl": "https://githubusercontent.com<YOUR_USER>/<YOUR_REPO>/main",
  "features": {
    "enrichment": true
  }
}
```
