# Jahiz

[![Release](https://img.shields.io/github/v/release/Eslam-Nazer/jahiz?sort=semver)](https://github.com/Eslam-Nazer/jahiz/releases/latest)
[![CI](https://github.com/Eslam-Nazer/jahiz/actions/workflows/ci.yml/badge.svg)](https://github.com/Eslam-Nazer/jahiz/actions/workflows/ci.yml)
[![Catalog check](https://github.com/Eslam-Nazer/jahiz/actions/workflows/catalog-check.yml/badge.svg)](https://github.com/Eslam-Nazer/jahiz/actions/workflows/catalog-check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Your Windows dev machine, ready.** *Jahiz* (جاهز) means "ready" in Arabic.

Scripts to set up a Windows dev machine for **Laravel + NestJS** (PHP / TypeScript): dev tools, editors,
databases, editor extensions and settings. It checks what you already have, asks everything once at the start,
then installs what you chose, and stays light on your machine.

![Example run of jahiz.ps1 (illustrative, shortened)](docs/images/example-run.svg)

| Tool | What it does |
|---|---|
| [`jahiz.ps1`](jahiz.ps1) | **One command**: runs `env`, then `editor` |
| [`env/`](env/) | Checks and installs dev tools: Herd / Laragon / official PHP, Composer, Git, Node.js, NestJS CLI, Docker, PowerShell 7, fonts, terminal setup, editors (PhpStorm, VS Code, Cursor), databases (PostgreSQL, MySQL, MariaDB, Redis, MongoDB) and DB GUI clients |
| [`editor/`](editor/) | Cursor / VS Code extensions and settings for Laravel + NestJS, with an optional PhpStorm feel |

## Quick start

**Download one file and double-click it:**

- **Windows 10/11:** [`jahiz.bat`](https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.bat)
- **Linux and macOS:** one command in a terminal, see [below](#linux-and-macos)

`jahiz.bat` fetches the rest itself. Answer the questions (Enter accepts each default); when you say *Start now* it installs
everything without asking again. Only installers with a window of their own still need you (Herd's first run,
database passwords, Windows permission prompts), and Jahiz tells you about them before it starts.

Or from PowerShell:

```powershell
irm https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.ps1 -OutFile jahiz.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\jahiz.ps1
```

`jahiz.ps1` downloads the two tools from the same release and **verifies them against `SHA256SUMS.txt`**
before running them.

Try it without changing anything first:

```powershell
.\jahiz.ps1 -DryRun -Target both     # are all packages and extensions available? installs nothing
```

Need only a few tools? Name them and everything else is skipped:

```powershell
.\jahiz.ps1 -Only git,powershell,fonts     # Git, PowerShell 7 and JetBrains Mono
.\jahiz.ps1 -Only terminal                 # suggestions + autocomplete, with or without Oh My Posh
```

Other ways:

- **Clone:** `git clone https://github.com/Eslam-Nazer/jahiz` then double-click `jahiz.bat`.
- **One tool only:** `releases/latest/download/jahiz-env.ps1` or `.../jahiz-editor.ps1`.

Check a download yourself:

```powershell
(Get-FileHash .\jahiz.ps1 -Algorithm SHA256).Hash   # compare with SHA256SUMS.txt in the release
```

| Option (`jahiz.ps1`) | Meaning |
|---|---|
| `-DryRun` | Only check availability; install and change nothing |
| `-Yes` | Accept every default (optional heavy things like Docker, editors and databases stay off) |
| `-ChooseVersions` | Ask which version of each tool to install (default: the latest) |
| `-Only <tools>` | Install just these and skip the rest: `composer`, `git`, `node`, `nest`, `docker`, `powershell`, `fonts`, `terminal` |
| `-Terminal suggestions\|ohmyposh\|none` | Answer the terminal question (`none` leaves it as it is) |
| `-Target cursor\|code\|both` | Which editor to configure |
| `-Source phpstorm\|vscode\|recommended\|author` | Where editor settings come from |
| `-SkipEnv` / `-SkipEditor` | Run only one of the tools |
| `-Version` | Print the version |

Docs: [How this repo is organized](docs/architecture.md) | [Env usage](docs/env/usage.md) | [Editor usage](docs/editor/usage.md) | [Testing](docs/testing.md) | [Contributing](CONTRIBUTING.md) | [Security](SECURITY.md)

---

## Linux and macOS

One file, [`jahiz.sh`](jahiz.sh), with the same questions and the same result as on Windows:

```bash
bash -c "$(curl -fsSL https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.sh)"
```

Ubuntu, Debian, Fedora, Arch (and systems based on them) and macOS. Or download that one file and run `bash jahiz.sh`;
`bash jahiz.sh --dry-run` only checks that everything is available.
Full details: [docs/unix/usage.md](docs/unix/usage.md).

---

## Env tool (`env/`)

Checks Herd / Laragon / PHP, Composer, Git, Node.js, NestJS CLI, Docker Desktop, PowerShell 7, fonts and the terminal setup, and installs what is missing
(with winget). It asks everything first, then installs.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\env\jahiz-env.ps1
```

Use `-CheckOnly` to only report, `-DryRun` to check that every package id is still available.
Full details: [docs/env/usage.md](docs/env/usage.md).

---

## Editor setup (`editor/`)

### Quick start (from a clone)

1. Clone this repo on Windows.
2. Double-click `editor\jahiz-editor.bat`.
3. Answer the questions (press Enter for the default).
4. Restart the editor.

Or from PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\editor\jahiz-editor.ps1
```

### What it asks

1. Which editor to set up (only the ones that are installed are offered)
2. Where to take settings from: PhpStorm on this PC, VS Code on this PC, **recommended defaults** (neutral: keeps your
   theme and layout) or the **author's preset** (applied as a whole: poimandres theme, compact tabs, smooth caret, shortcuts, icons)
3. Which parts to apply, in one list: theme, PHP, performance, editor settings, shortcuts, icons
   (not asked for the author's preset)
4. Which database extension to add, if any

### Features

- Checks each extension exists (Open VSX for Cursor, Marketplace for VS Code)
- Skips deprecated extensions, follows the official replacement, falls back to alternatives
- Survives internet drops (waits and retries) and is resumable (skips what is installed)
- Verifies every install
- Copies keymap, custom shortcuts, theme, compact UI, smooth caret and PHP interpreter from the chosen source
- Double Shift = search, Alt+Home = breadcrumbs nav bar, Ctrl+Alt+N = new file at any path
- JetBrains-style file icons, Claude Code extension
- Backs up `settings.json` and `keybindings.json` before changing them; `-Restore` puts a backup back
- `-DryRun` checks every extension (exists, not deprecated) without installing anything

### Docs

- [Usage and options](docs/editor/usage.md)
- [Customizing the script](docs/editor/customize.md)
- [Extensions installed](docs/editor/extensions.md)

### Requirements

- Windows 10/11, PowerShell 5.1+
- Cursor and/or VS Code with its CLI in PATH (`cursor` / `code`).
  If missing: open the editor → `Ctrl+Shift+P` → *Install 'cursor' command in PATH*.

---

## Versions and releases

- [Changelog](CHANGELOG.md)
- [Testing](docs/testing.md): automatic checks on real Windows (every push + weekly), and a Windows Sandbox kit for manual tests
- [How versions and releases work](docs/releasing.md): `.\build\bump-version.ps1 -Version X.Y.Z -Commit` then `git push` (the workflow tags and releases)

---

## Lightweight by design

Light on the machine first, then on the wallet.

- **The scripts themselves**: installs are verified by checking the extension folder, not by starting the editor again
  (each editor CLI call costs ~150 MB RAM); waits for the internet with one small request every 10 s.
- **The editor afterwards**: `vendor`, `node_modules`, `storage`, `bootstrap/cache`, `dist` are not watched or searched
  (the biggest CPU/disk saver in Laravel / NestJS projects); Jest runs tests on demand, not on every save;
  GitLens code lens is off; the Docker extension is installed only when Docker is on the PC.
  Your own `files.watcherExclude` / `search.exclude` entries are kept.
- Everything it installs is free. Herd is used in its free edition; no paid feature is required.
- Database services can be switched to **Manual start**, so they don't use memory until you start them.
- Heavy or optional tools (Docker Desktop: ~1 GB, needs WSL 2, paid for larger companies; databases; GUI clients) are **opt-in**:
  they are never preselected and `-Yes` skips them.
- Nothing is downloaded before you agree; checks use small API calls.
- Already-installed tools and extensions are skipped, so re-runs are quick.
- Housekeeping: only the 10 newest logs per tool (in `%LOCALAPPDATA%\jahiz`) and the 5 newest `settings.json` / `keybindings.json` backups are kept.

## Contributing and security

Bug reports and ideas are welcome: use the issue templates. See [CONTRIBUTING.md](CONTRIBUTING.md).
Security problems: see [SECURITY.md](SECURITY.md).

## License

MIT, see [LICENSE](LICENSE).
