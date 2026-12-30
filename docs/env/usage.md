# Env tool: usage

`env/jahiz-env.ps1` checks the dev tools a Laravel + NestJS machine needs and installs the missing ones.
It asks all its questions first, shows what it is going to do, and installs after you say *Start now*.

## Run

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\env\jahiz-env.ps1 [options]
```

Or double-click the `.bat` launcher in `env\`.

| Option | Values | Meaning |
|---|---|---|
| `-CheckOnly` | switch | Report what is installed or missing; install nothing. |
| `-DryRun` | switch | Check that every package id / installer / npm package is still available; install nothing (see [Dry run](#dry-run)). |
| `-Only` | `composer`, `git`, `node`, `nest`, `docker`, `powershell`, `fonts`, `terminal` (comma-separated) | Check / install just these; everything else is skipped (see [Only some tools](#only-some-tools)). |
| `-ChooseVersions` | switch | Ask which version of each tool to install. Without it the latest is installed. |
| `-Terminal` | `suggestions`, `ohmyposh`, `none` | Answer the terminal question (see [Terminal](#terminal)). |
| `-Yes` | switch | Accept every default: installs everything missing except optional tools (Docker, PowerShell 7, fonts, terminal, editors, databases, GUI clients), Herd for PHP, latest versions. |
| `-MaxRetries` | number (default 4) | Retries per network step. |
| `-Version` | switch | Print the version and exit. |

Examples:

```powershell
# See what is missing, change nothing
.\env\jahiz-env.ps1 -CheckOnly

# Install everything missing with defaults, no questions
.\env\jahiz-env.ps1 -Yes

# Only Git, PowerShell 7 and JetBrains Mono
.\env\jahiz-env.ps1 -Only git,powershell,fonts

# Is the catalogue still valid? (installs nothing)
.\env\jahiz-env.ps1 -DryRun
```

## How a run goes

1. **Check:** one list of what is already on this PC. Those things are not offered again.
2. **Questions:** PHP environment, tools, fonts, terminal, editors, databases, GUI clients. One question per list;
   the needed tools are preselected (Enter takes them, `0` takes none).
3. **Plan:** what will be installed, and lines marked `[YOU]` for the steps where a window will need you.
4. **Install:** nothing more is asked. What needs you (Herd's first run, database passwords) comes first.
5. **Summary:** the result of each item, then **Still to do** with what is missing and how to fix it.

`[WARN]` means something needs your attention; everything else is `[..]`.

## What it checks

| # | Tool | How it is detected | How it is installed | Notes |
|---|---|---|---|---|
| 1 | PHP environment | Herd (`Herd.exe` or `~\.config\herd\bin`), Laragon (`laragon.exe` in `C:\laragon`, `D:\laragon`, `~\laragon`) | Herd: official installer from herd.laravel.com, signature checked; Laragon: winget `LeNgocKhoa.Laragon`; or official PHP | You pick **one** (see below). Warns if both are installed. |
| 2 | PHP versions | Herd's `php*` folders | `herd php:install <ver>` | Only with `-ChooseVersions`, when Herd is installed. Otherwise the version Herd comes with is used. |
| 3 | PHP | `php --version` | Comes with Herd / Laragon / official PHP | Not installed on its own. |
| 4 | Composer | `composer --version` | Official `Composer-Setup.exe` from getcomposer.org (no winget package exists); its Authenticode signature must be valid before it runs | Comes with Herd / Laragon. Needs PHP first. |
| 5 | Git | `git --version` | winget `Git.Git` | |
| 6 | Node.js (+npm) | `node --version` | `herd node:install` with Herd, otherwise winget `OpenJS.NodeJS.LTS` | |
| 7 | NestJS CLI | `nest --version` | `npm install -g @nestjs/cli` | Needs Node.js first. |
| 8 | Docker Desktop | `docker --version` | winget `Docker.DockerDesktop` | **Optional** (not preselected, `-Yes` skips it): ~1 GB, needs WSL 2, free for personal use and small companies only. Restart Windows afterwards. |
| 9 | PowerShell 7 | `pwsh --version` | winget `Microsoft.PowerShell` | **Optional**. Installs next to the built-in Windows PowerShell; start it with `pwsh`. |
| 10 | Fonts | Windows font list (this user or all users) | Official zip from GitHub, SHA-256 checked | **Optional**, pick any (see [Fonts](#fonts)). |
| 11 | Terminal | Marked block in the PowerShell 7 profile | PowerShell Gallery modules, winget `JanDeDobbeleer.OhMyPosh` | **Optional**, pick one (see [Terminal](#terminal)). |
| 12 | Editors | usual install folders (incl. JetBrains Toolbox for PhpStorm), then the `code` / `cursor` command, then Windows' list of installed programs | winget `JetBrains.PhpStorm`, `Microsoft.VisualStudioCode`, `Anysphere.Cursor` | **Optional**, pick any (see [Editors](#editors)). |
| 13 | Databases | Windows service (`postgresql*`, `MySQL*`, `MariaDB*`, `Memurai*`, `MongoDB*`) | official installer via winget, **interactive** | **Optional**, pick any (see [Databases](#databases)). |
| 14 | DB GUI clients | Windows' list of installed programs | winget | **Optional**, pick any. |

## Choosing the PHP environment

If neither Herd nor Laragon is found, it asks:

1. **Laravel Herd** (recommended): PHP, Composer, Laravel installer, Node via nvm
2. **Laragon**: PHP, Apache/Nginx, MySQL in one place
3. **Official PHP**: the php.net build via winget (`PHP.PHP.<major.minor>`, for example `PHP.PHP.8.4`); Composer is installed next
4. **Skip**, or keep the PHP that is already here (then this is the default)

Choose only one. Herd and Laragon both put their own PHP first in PATH, so having both makes it unclear which `php` runs.

## Only some tools

`-Only` limits the run to the tools you name. The PHP environment, editors and databases are not offered.

```powershell
.\env\jahiz-env.ps1 -Only git,powershell,fonts        # asks which of these to install
.\env\jahiz-env.ps1 -Only git,powershell,fonts -Yes   # no questions
```

It also works with `-CheckOnly` and `-DryRun`, and through `jahiz.ps1` (which then skips the editor tool).

## Fonts

Pick any from a list, or none. Fonts are installed for your Windows user only, so they need no admin rights and no winget.
Each download is checked against a fixed SHA-256.

| Font | Source | Notes |
|---|---|---|
| JetBrains Mono | [JetBrains' GitHub](https://github.com/JetBrains/JetBrainsMono/releases) | For the editor. The one `-Only fonts -Yes` installs. |
| JetBrainsMono Nerd Font | [nerd-fonts](https://github.com/ryanoasis/nerd-fonts/releases) | The same font with icons, needed by Oh My Posh. 128 MB download. |

A font does not switch on by itself:

- **VS Code / Cursor:** `editor.fontFamily`, and `terminal.integrated.fontFamily` for the terminal
- **PhpStorm:** Settings > Editor > Font
- **Windows Terminal:** Settings > Defaults > Appearance > Font face

To add a font, edit `$Fonts` (`Key`, `Name`, `Family`, `About`, `Url`, `Sha256`, `Files`, optional `Default`).

## Terminal

Sets up PowerShell 7 (installed first if it is missing). You pick one:

1. **Suggestions + autocomplete:** suggestions while typing (from your history and from completion), a menu on Tab,
   up / down search the history for what you typed, git branch in the prompt and Tab for git
2. **The same + Oh My Posh:** Oh My Posh draws the prompt; also installs the Nerd Font its icons need
3. **Leave it as it is** (default, also with `-Yes`)

Skip the question with `-Terminal`:

```powershell
.\env\jahiz-env.ps1 -Only terminal -Terminal suggestions
.\env\jahiz-env.ps1 -Only terminal -Terminal ohmyposh
```

- The settings are one marked block (`# >>> jahiz: terminal`) in your PowerShell 7 profile (`$PROFILE.CurrentUserAllHosts`).
  The rest of the profile is kept, and it is backed up first (the 5 newest backups stay).
- Run it again to switch between 1 and 2. To undo it, delete the block.
- Modules from the PowerShell Gallery: `CompletionPredictor` and `posh-git`. PSReadLine comes with PowerShell 7.
- **Windows Terminal then opens PowerShell 7** instead of the old Windows PowerShell. In its `settings.json` only the
  *PowerShell* profile (added when Windows Terminal does not list it) and `defaultProfile` are changed, after a backup next to it. If the terminal was set up earlier and Windows Terminal still opens
  the old one, the script offers to change just that.
- Windows PowerShell 5.1 is not changed. *Windows PowerShell* in the Start menu is still the old one; open *Terminal* or *PowerShell 7*.
- The execution policy is never changed. You get a warning if it would stop the profile from loading.

## Dry run

`-DryRun` checks the whole catalogue without installing anything: every winget id (with `winget` when it is
installed, otherwise in the [winget-pkgs](https://github.com/microsoft/winget-pkgs) repository), the official
download URLs (Herd, Composer, fonts, PowerShell modules), and the npm packages (also flagged when deprecated).
Exit code `0` = all available, `2` = something is missing, `3` = some lookups could not be checked.
CI runs it on real Windows on every push and every Monday (see [Testing](../testing.md)).

## Editors

The tool checks for **PhpStorm**, **VS Code** and **Cursor** before downloading anything and offers the ones that are not installed.
Pick any number (`1,2`), or press Enter for none. `-Yes` installs none (editors are large).

| Editor | winget package | Detected at | Cost |
|---|---|---|---|
| PhpStorm | `JetBrains.PhpStorm` | `Program Files\JetBrains\PhpStorm*`, `%LOCALAPPDATA%\Programs\PhpStorm*`, JetBrains Toolbox apps | Paid: 30-day trial, free for students and open-source projects |
| VS Code | `Microsoft.VisualStudioCode` | `%LOCALAPPDATA%\Programs\Microsoft VS Code`, `Program Files\Microsoft VS Code`, `code` | Free |
| Cursor | `Anysphere.Cursor` | `%LOCALAPPDATA%\Programs\cursor`, `cursor` | Free to install; AI features have free-plan limits |

`jahiz.ps1` then sets up the VS Code / Cursor it just installed. On its own, run the editor tool afterwards.
Edit the list in `$EditorApps` (`Name`, `Winget`, `Paths`, optional `Cmd`, `About`, `Url`, `Program`).

## Databases

Everything is checked **before** anything is downloaded: a database counts as installed when its Windows service exists,
and a GUI client when it is in Windows' list of installed programs. Installed ones are not offered.

You pick any number from a list (`1,3`), or press Enter for none. `-Yes` installs none (databases are heavy).

| Database | winget package | Service | Notes |
|---|---|---|---|
| PostgreSQL | `PostgreSQL.PostgreSQL.<major>` (newest of 18, 17, 16, 15 that winget has) | `postgresql-x64-<major>` | `-ChooseVersions` lets you pick the major version |
| MySQL Community Server | `Oracle.MySQL` | `MySQL<nn>` | Version from the winget list |
| MariaDB Server | `MariaDB.Server` | `MariaDB` | Version from the winget list |
| Redis | `Memurai.MemuraiDeveloper` | `Memurai` | Redis has no official Windows build; Memurai Developer is a free Redis-compatible server for development (check its licence) |
| MongoDB Community Server | `MongoDB.Server` | `MongoDB` | Version from the winget list |

- **Installers run interactively** (`winget --interactive`): the product's own setup window opens, so **you** choose the
  admin / root password there. The script never sees or stores it.
- **Lighter on the machine:** database services normally start with Windows and keep using memory. If you agree
  in the questions, the script switches them to **Manual** after installing (one UAC prompt).
  Start one when you need it, from an admin terminal: `net start <service>`; stop it with `net stop <service>`
  (or use `services.msc`).

GUI clients you can pick (any or none):

| Client | winget package | Works with |
|---|---|---|
| DBeaver Community | `DBeaver.DBeaver.Community` (fallback `dbeaver.dbeaver`) | all of the above |
| HeidiSQL | `HeidiSQL.HeidiSQL` | MySQL, MariaDB, PostgreSQL |
| pgAdmin 4 | `PostgreSQL.pgAdmin` | PostgreSQL |
| MySQL Workbench | `Oracle.MySQLWorkbench` | MySQL |
| MongoDB Compass | `MongoDB.Compass.Full` (fallback `MongoDB.Compass.Community`) | MongoDB |
| Redis Insight | `RedisInsight.RedisInsight` | Redis / Memurai |

For a database extension inside the editor instead of (or as well as) a separate app, see the editor tool.

## Waiting for installers and first-run setup

- **Installers:** `winget` waits until the installer has finished before the script continues, both for silent
  installs and for interactive ones (where you click Next → Finish, e.g. databases). If an installer closes early and
  keeps working in the background, the check after the install reports it as "not detected yet" instead of "installed".
- **Herd:** its installer asks one question in its own window, even in silent mode and with `-Yes`: whether to add a
  Windows Defender exclusion for Herd's folder. The script waits for your answer. The installer only installs the app; PHP is downloaded the first time Herd is opened. After installing Herd
  (or when Herd is installed but has no PHP yet), the script opens Herd and **waits** until the `php` and `composer` commands work (up to 10 minutes,
  `$HerdWaitSeconds`), then continues. Go through Herd's first-run window (Continue > Grant Access > Continue). Press Enter to stop waiting.
- **Laragon:** the script opens Laragon and waits for you to choose *Menu > Tools > Path > Add Laragon to Path*, then press Enter.

## Herd path

Used **only** when Herd is installed or you chose it:

| Task | Command |
|---|---|
| List available PHP versions | `herd php:list` |
| Install a PHP version | `herd php:install <version>` |
| Set the global PHP version | `herd use <version>` |
| Install Node.js | `herd node:install <version or lts>` (Herd ships nvm; falls back to `nvm install` if it fails) |

Without Herd, every tool comes from its official publisher through winget
(`OpenJS.NodeJS.LTS`, `Git.Git`, `Docker.DockerDesktop`), and Composer from its official installer.

## Version choice

The latest version is installed without asking. With `-ChooseVersions` you pick each one from a list (newest first, up to 15):

| Tool | Where the list comes from |
|---|---|
| winget tools | `winget show --id <id> --versions` |
| npm tools (NestJS CLI) | `npm view <package> versions` (stable only) |
| Node.js with Herd | LTS lines from nodejs.org (newest release of each line) |
| Official PHP | Lines in `$OfficialPhpLines` that exist on winget |

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Everything you chose is installed (also when you answer no to *Start now*) |
| 1 | Something you chose failed or is missing; see *Still to do* |

With `-CheckOnly`: `0` when PHP and Node.js are both there, `1` otherwise.
With `-Only`: `0` when everything chosen is installed, `1` when something is missing or failed, or the name is unknown.

Other tools read this code.

## Logs

`%LOCALAPPDATA%\jahiz\env-YYYYMMDD-HHMMSS.log`. A summary table is printed at the end.

## Troubleshooting

| Problem | Fix |
|---|---|
| `winget` not found | Install **App Installer** from the Microsoft Store. Until then the script runs in report-only mode. |
| Tool installed but not found | Open a new terminal. For Herd, open the Herd app once so it finishes setup and adds PHP to PATH. |
| Laragon: `php` not found | Open Laragon, then **Menu > Tools > Path > Add Laragon to Path**. |
| `the downloaded file is not the version winget knows` | winget's package is out of date and it refused the file. Try again in a few days, or install the tool from its own site. |
| Docker does not start | Docker Desktop needs WSL 2 / virtualization. Restart Windows, then open Docker Desktop once. |
| `herd` command fails | Make sure the Herd app is running. |
| Network drops | The script waits for the internet and retries; raise `-MaxRetries` if needed. |

## Customizing

- Databases: `$Databases` (`Name`, `Winget` or `Lines` + `IdFormat`, `Service` pattern, `Url`, optional `About`).
  Add a new PostgreSQL major to its `Lines` when it ships.
- GUI clients: `$DbClients` (`Name`, `Winget`, `Url`, `Program`: a pattern for its name in Windows' installed programs).


All the data is at the top of `jahiz-env.ps1`.

**`$PhpEnvs`**: the choices for step 1 (Herd, Laragon). Fields: `Key`, `Name`, `Detect`, `Winget`, `Url`.

**`$Tools`**: the catalogue for steps 3 to 9. Fields:

| Field | Meaning |
|---|---|
| `Key` | Short id used by `Needs` |
| `Name` | Display name |
| `Detect` | Script block returning an object with `Version` and `Path`, or `$null` |
| `Winget` | winget package ids, tried in order; the first that exists is used |
| `Npm` | Global npm package (used instead of winget) |
| `Needs` | `Key` of a tool that must be present first |
| `Url` | Manual download page, shown when it cannot be installed |
| `About` | Short text next to the name in the question |
| `Todo` | What the user still has to do after installing, shown at the very end |

**`$OfficialPhpLines`**: PHP lines offered for the official build, newest first (for example `'8.5', '8.4', '8.3', '8.2'`).
Add a new line here when PHP releases one and winget has `PHP.PHP.<line>`.
