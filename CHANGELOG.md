# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and versions follow [Semantic Versioning](https://semver.org/).
Write new entries under **[Unreleased]**; `build/bump-version.ps1` moves them into the next version.

## [Unreleased]

## [0.6.0] - 2026-12-30

### Added
- **Linux and macOS**: `jahiz.sh`, one file with the dev tools, fonts, terminal (zsh), editors, databases and the editor setup. Works with Homebrew, apt, dnf and pacman. See [docs/unix/usage.md](docs/unix/usage.md)

## [0.5.3] - 2026-12-30

### Changed
- Faster start (about 2 seconds instead of 20 on our test machine): programs already on the PC are read from Windows' own list once, instead of asking winget about each one
- Editor extensions are looked up together and installed in one call instead of one by one; one that fails is tried again on its own

## [0.5.2] - 2026-12-30

### Added
- `-ChooseVersions` for `jahiz.ps1` and `env/`: pick the version of each tool. Without it the latest is installed and nothing is asked
- Setting up the terminal also makes PowerShell 7 what Windows Terminal opens (its settings are backed up first; the profile is added when Windows Terminal does not list PowerShell 7). Offered on its own when the terminal was set up earlier

### Changed
- All questions come first, then one *Start now?*, then everything installs without asking. The steps that open a window of their own (Herd's first run, database passwords) are announced before the start and run first
- One question per thing: no more "install X?" followed by "the latest version?"
- What is already installed is listed once and not offered again
- Editor settings: the author's preset is applied as a whole without more questions; for the other sources one list replaces the questions one by one
- The run ends with a numbered list of what still needs you and how to do it, or "Everything you chose is ready", instead of exit codes
- `[WARN]` only marks what needs your attention
- Release page: `jahiz.bat` is the one file to download and is labelled so. The zips and the separate `.bat` files are gone; links used by older downloads keep working

### Fixed
- PHP and Composer were reported missing right after Herd was set up: Herd adds the `php` command a few seconds after it downloads PHP. The script now waits for the commands themselves
- Herd's own log was printed into the Jahiz window
- The editor question offered Cursor as the default when only VS Code was installed, and failed after all the questions. Only editors that are there are offered now
- `editor/` ended with exit code 0 when it had failed

## [0.5.1] - 2026-12-30

### Fixed
- Laravel Herd could not be installed ("Installer hash does not match"): its winget package points at a link that always gives the newest Herd, so the checksum goes out of date. Herd now comes from herd.laravel.com, and only runs when it is signed by Beyond Code GmbH. The installer asks one question of its own (a Windows Defender exclusion), and the script says so while it waits
- A winget checksum mismatch is no longer retried 4 times (it re-downloaded the same file each time)
- Terminal setup failed on new PowerShell versions ("CompletionPredictor ... Not Found"): they ask Microsoft's registry before the PowerShell Gallery. The Gallery is now asked directly
- A module that cannot be installed no longer cancels the whole terminal setup; the rest is set up and the summary says what is missing

## [0.5.0] - 2026-12-30

### Added
- `env/`: PowerShell 7 (`Microsoft.PowerShell`) as an optional tool
- `env/`: fonts section, pick any: JetBrains Mono, JetBrainsMono Nerd Font. Official releases, checksum verified, installed for the current user only without admin
- `env/`: terminal setup for PowerShell 7, pick one: suggestions + autocomplete, the same with Oh My Posh, or leave it as it is (`-Terminal suggestions|ohmyposh|none`)
- `-Only` for `jahiz.ps1` and `env/`: check or install just what you name, e.g. `-Only git,powershell,fonts`

### Fixed
- The `.bat` files work when downloaded on their own or opened from inside a zip: a missing script is downloaded from the latest release and checked against `SHA256SUMS.txt` (before: "The argument ... to the -File parameter does not exist")

## [0.4.0] - 2026-11-24

### Changed
- **The project is now called Jahiz** (جاهز, "ready" in Arabic). The repository moved from `Eslam-Nazer/dev-setup` to `Eslam-Nazer/jahiz` (old links redirect). Files and assets were renamed:

  | Before | Now |
  |---|---|
  | `setup.ps1` / `setup.bat` | `jahiz.ps1` / `jahiz.bat` |
  | `env/setup-dev-env.ps1` | `env/jahiz-env.ps1` |
  | `editor/setup-dev-extensions.ps1` | `editor/jahiz-editor.ps1` |
  | `dev-setup-<tool>-vX.Y.Z.zip` | `jahiz-<tool>-vX.Y.Z.zip` |
  | logs in `%LOCALAPPDATA%\dev-setup` | logs in `%LOCALAPPDATA%\jahiz` |

### Removed
- `README.ar.md`: the docs are English only, so there is a single README to keep up to date

## [0.3.0] - 2026-11-23

### Added
- `setup.ps1` / `setup.bat`: one command that runs `env`, then `editor`. Uses the tools from a clone or the same folder, otherwise downloads them from the release matching its own version and verifies them against `SHA256SUMS.txt` before running
- Releases ship `SHA256SUMS.txt`, `setup.ps1` and `setup.bat`
- `env -DryRun` and `editor -DryRun`: check every winget id, official installer, npm package and extension (existence + deprecation) without installing anything
- `editor -Restore`: put `settings.json` / `keybindings.json` back from one of the script's backups
- `editor`: settings sources are now PhpStorm / VS Code / **recommended defaults** (neutral) / **author's preset** (the previous built-in values, now optional)
- `editor`: performance settings, recommended editor settings, PhpStorm-style shortcuts and JetBrains icons are each asked for instead of applied silently
- CI smoke tests on real Windows (`env -CheckOnly`, both dry runs) on every push; weekly catalog check that opens an issue when something is missing or deprecated
- Windows Sandbox test kit (`build/sandbox/`) and `docs/testing.md` checklist
- `README.ar.md` (Arabic), `CONTRIBUTING.md`, `SECURITY.md`, issue templates, example run image

### Fixed
- Package ids found wrong by the first dry run on real Windows: DBeaver (`DBeaver.DBeaver.Community`), Redis Insight (`RedisInsight.RedisInsight`); Composer has no winget package, so its official installer is used (only with a valid Authenticode signature)
- Cursor (Open VSX): NestJS snippets fall back to `imgildev.vscode-nestjs-snippets-extension`; the Poimandres theme (not on Open VSX) leaves the theme unchanged with a warning instead of failing
- `env -DryRun` no longer counts network / rate-limit errors as "missing"

### Changed
- Logs moved to `%LOCALAPPDATA%\dev-setup` (was `dev-ext-installer`)

## [0.2.2] - 2026-11-19

### Fixed
- `env/`: after installing Herd (or when Herd has no PHP yet) the script opens Herd and waits for its first-run setup to download PHP before continuing (Enter stops waiting); for Laragon it opens the app and waits until you add it to PATH

## [0.2.1] - 2026-11-19

### Changed
- Pick-any lists (editors, databases, GUI clients, editor DB extensions) now show every item; installed ones appear in green as `[installed]` and are skipped if picked

## [0.2.0] - 2026-11-19

### Added
- `env/`: checks and installs dev tools (Herd / Laragon / official PHP, Composer, Git, Node.js, NestJS CLI, Docker) with winget, asking before each install
- `env/`: choose the latest version or pick one from the list of available versions
- `env/`: with Herd, PHP versions are managed with `herd php:install` / `herd use` and Node.js with `herd node:install`; otherwise official publishers via winget
- `editor/`: offers to run `env` first when PHP or Node.js is missing (`-SkipEnvCheck` to turn it off)
- `docs/architecture.md` (how the repo is organized, adding a tool), `docs/env/usage.md`
- `env/`: checks for PhpStorm, VS Code and Cursor and offers to install the missing ones (pick any; PhpStorm licence noted)
- `env/`: optional databases, pick any: PostgreSQL (choose the major), MySQL, MariaDB, Redis (Memurai Developer), MongoDB; official installers run interactively so you set the admin password yourself
- `env/`: offers to switch database services to Manual start so they don't use RAM at boot
- `env/`: optional DB GUI clients, pick any: DBeaver, HeidiSQL, pgAdmin, MySQL Workbench, MongoDB Compass, Redis Insight; installed ones are detected first and not offered
- `editor/`: optional database extensions, pick any: Database Client, SQLTools (+ PostgreSQL/MySQL drivers), MongoDB for VS Code
- MIT license

### Changed
- `editor/`: verifies installs by checking the extension folder instead of calling the editor CLI after each one (much less RAM/CPU)
- `editor/`: lighter editor settings: no file watching / search in vendor, node_modules, storage, bootstrap/cache, dist; Jest on demand; GitLens code lens off; Intelephense skips Laravel cache folders
- `editor/`: the Docker extension is installed only when Docker is installed
- Docker Desktop is optional: its question defaults to No and `-Yes` skips it (shows size, WSL 2 and licence notes first)
- Logs: only the 10 newest per tool are kept; settings backups: only the 5 newest per file

### Fixed
- `editor/`: "already installed" detection failed when 0 or 1 extension was installed before the run
- Questions no longer loop forever when console input is closed; summary table prints in narrow / redirected consoles

## [0.1.0] - 2026-11-19

### Added
- `editor/`: one-click Cursor / VS Code setup for Laravel + NestJS
- Registry existence and deprecation checks, with official replacements and fallbacks
- Offline-tolerant retries, resumable runs, install verification
- Settings source choice: PhpStorm, VS Code, or the values saved in the script
- Questions for the color theme and the PHP interpreter (latest or pick a version)
- Double Shift search, breadcrumbs nav bar, new file at path, JetBrains icons, Claude Code
- `-Version` flag, CI checks, `build/bump-version.ps1`
- Automatic releases: a new `$ScriptVersion` on main creates the tag and the GitHub Release

[Unreleased]: https://github.com/Eslam-Nazer/jahiz/compare/v0.6.0...HEAD
[0.6.0]: https://github.com/Eslam-Nazer/jahiz/compare/v0.5.3...v0.6.0
[0.5.3]: https://github.com/Eslam-Nazer/jahiz/compare/v0.5.2...v0.5.3
[0.5.2]: https://github.com/Eslam-Nazer/jahiz/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/Eslam-Nazer/jahiz/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/Eslam-Nazer/jahiz/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/Eslam-Nazer/jahiz/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/Eslam-Nazer/jahiz/compare/v0.2.2...v0.3.0
[0.2.2]: https://github.com/Eslam-Nazer/jahiz/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/Eslam-Nazer/jahiz/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/Eslam-Nazer/jahiz/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/Eslam-Nazer/jahiz/releases/tag/v0.1.0
