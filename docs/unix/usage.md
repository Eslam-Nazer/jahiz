# Linux and macOS (`jahiz.sh`)

One file does everything: dev tools, fonts, terminal, editors, databases, then the extensions and settings of
VS Code / Cursor. It is the Linux and macOS counterpart of `jahiz.ps1`; the Windows scripts are not used.

```bash
bash -c "$(curl -fsSL https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.sh)"
```

Or download `jahiz.sh` and run `bash jahiz.sh`. Do not use `sudo`: it asks for your password itself, once, when it is needed.

## How a run goes

1. It looks at what is on the computer. Installed tools are not offered again.
2. It asks everything up front. Enter takes the default; optional tools default to "none".
3. It shows the list, asks *Start now?* and installs without asking again. On macOS some apps and Laravel Herd still need you (see below).
4. It ends with what was installed, what failed, and what is left for you.

Run it again any time: what is there is skipped, and what failed is tried again.

## Supported systems

| System | How it installs |
|---|---|
| macOS | [Homebrew](https://brew.sh), installed first when it is missing |
| Debian, Ubuntu and relatives (Mint, Pop!_OS...) | `apt` |
| Fedora and relatives | `dnf` |
| Arch and relatives | `pacman`. It updates the whole system first, because Arch does not support partial upgrades |
| Other Linux, and image-based ones (Silverblue...) | Only what goes into your home folder: PHP, Composer, Node.js, NestJS CLI, fonts |
| WSL | Command line tools and databases. Editors, fonts and apps belong on the Windows side: use `jahiz.bat` there |

## What it can install

| | Linux | macOS |
|---|---|---|
| PHP | [php.new](https://php.new) (Laravel's build, this user only, with Composer) or the distribution's PHP | Laravel Herd or Homebrew's PHP |
| Composer | with php.new, else the official installer (signature checked) | with Herd, else Homebrew |
| Node.js | an LTS version with [nvm](https://github.com/nvm-sh/nvm) | the same; Herd brings its own |
| NestJS CLI | npm | npm |
| Docker | Docker Engine and Compose from the distribution; starts on first use | Docker Desktop |
| Fonts | JetBrains Mono, JetBrainsMono Nerd Font (checksum verified, this user only) | the same |
| Terminal | zsh with suggestions, colors and a Tab menu, with or without Oh My Posh | the same |
| Editors | VS Code, Cursor (now called Grok Build), PhpStorm. On Arch only PhpStorm: the other two are in the AUR | all three |
| Databases | PostgreSQL, MySQL (not on Debian and Arch), MariaDB, Redis (Valkey on Fedora and Arch) | PostgreSQL, MySQL, MariaDB, Redis, MongoDB |
| Database apps | DBeaver | DBeaver, pgAdmin, MySQL Workbench, MongoDB Compass, Redis Insight |

Good to know:

- **Herd** opens its own window and asks for your Mac password there. jahiz does it first and waits up to 15 minutes.
  With `--yes` nobody is there to click, so Homebrew's PHP is installed instead.
- **Homebrew** may ask for your password again for a few apps.
- **Docker on Linux** adds you to the `docker` group. That gives the same power over the computer as an administrator.
- **Databases** run after installing, but start with the computer only if you say so.
- **The terminal setup on Linux** makes zsh your default shell.
- `php.new`, Homebrew, Oh My Posh, DBeaver and the npm registry are trusted through HTTPS; there is no separate checksum for them.

## Options

| Option | What it does |
|---|---|
| `--yes` | Accept every default and ask nothing. Optional tools are skipped |
| `--only git,node,fonts` | Install just these: `php`, `composer`, `git`, `node`, `nest`, `docker`, `fonts`, `terminal` |
| `--terminal suggestions\|ohmyposh\|none` | Answer the terminal question |
| `--target cursor\|code\|both` | Which editor to set up |
| `--source phpstorm\|vscode\|recommended\|author` | Where the editor settings come from |
| `--skip-env` / `--skip-editor` | Only the editor, or only the tools |
| `--check-only` | Show what is installed; change nothing |
| `--dry-run` | Check that every package and extension still exists; change nothing |
| `--restore` | Put back editor settings from a backup |
| `--version`, `--help` | |

With the one-line command, options go after a name for the script:

```bash
bash -c "$(curl -fsSL https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.sh)" jahiz --only fonts,terminal
```

Exit code: `0` fine, `1` something failed or is missing. With `--dry-run`: `2` something is not available any more,
`3` some lookups could not be checked.

## What it changes, and how to undo it

- `~/.bashrc`, `~/.zshrc` (on macOS `~/.bash_profile` when you use bash): blocks between `# >>> jahiz: ... >>>` and
  `# <<< jahiz: ... <<<`. Delete a block to undo it. A backup (`.jahiz-bak-<date>`) is made before each change; the 5 newest are kept.
- `settings.json` and `keybindings.json` of the editor: backed up as `.bak-<date>` first; `--restore` puts one back.
  Comments in these files are lost when they are changed (they stay in the backup). A file that cannot be read is left alone.
- Logs: `~/.local/state/jahiz` (Linux), `~/Library/Logs/jahiz` (macOS). The 10 newest are kept.

## Changing the script

The lists are at the top of `jahiz.sh`. It has to run on bash 3.2 (the version macOS has), so no `mapfile`, `${x,,}` or
associative arrays. JSON and XML are handled by the small Python program inside the file.
`.github/workflows/ci-unix.yml` runs it for real on clean Ubuntu, Debian, Fedora and Arch systems and on macOS;
`build/test/answer.py` answers the questions there. Fonts, extensions and settings are shared with the Windows scripts:
change both.
