# How this repo is organized

## Tools, not one big script

The repo is a set of **independent tools**. Each top-level folder that contains a `.ps1` script is one tool.
Docs for a tool live in `docs/<tool>/`.

| Tool | Folder | Job | Docs |
|---|---|---|---|
| env | `env/` | Check and install dev tools (PHP environment, Composer, Git, Node.js, NestJS CLI, Docker, PowerShell 7, fonts, terminal) | [docs/env/usage.md](env/usage.md) |
| editor | `editor/` | Set up Cursor / VS Code extensions and settings | [docs/editor/usage.md](editor/usage.md) |

Why separate tools instead of one big script:

- **One job each.** Smaller scripts are easier to change and test.
- **Run only what you need.** If the machine already has Herd, run `editor` only.

## One entry point: `jahiz.ps1`

`jahiz.ps1` at the repo root runs the tools in order (`env`, then `editor` with `-SkipEnvCheck`) and passes
`-Yes`, `-DryRun`, `-Only` (env only, skips the editor tool), `-Terminal`, `-Target`, `-Source` through. It is not a tool itself, just the front door:

- **All questions first.** It runs each tool with `-PlanOnly` (asks everything, changes nothing, returns the answers),
  asks *Start now?*, then runs each tool with `-Plan <answers>`, which asks nothing. `-Planned` tells the editor tool
  which editors env is about to install. Each tool leaves what the user still has to do in the plan's `Todo`,
  and `jahiz.ps1` shows it all in one list at the end.

- In a clone it uses `env\` and `editor\` next to it.
- Downloaded alone, it fetches `jahiz-env.ps1` and `jahiz-editor.ps1` from the release **with its own
  version** and checks them against that release's `SHA256SUMS.txt` before running them.

When you add a tool that should run on a new machine, add one step to `jahiz.ps1`.

## Linux and macOS: `jahiz.sh`

One bash file next to the Windows scripts, not a wrapper around them: it covers both tools (`env` and `editor`), so there is
one thing to download. It has the same questions, defaults and option names (`--only` for `-Only`), and shares the fonts,
extensions and editor settings with the Windows scripts by hand: when you change one of those, change it in both.
Its docs are in [docs/unix/usage.md](unix/usage.md); its CI is `.github/workflows/ci-unix.yml`.

## Each script is self-contained

Every script works when downloaded alone as a single file (for example with the `irm ... -OutFile` one-liner).
So a script cannot import a shared module. The small helpers are **duplicated on purpose** in each script:

`Log`, `Ask-YesNo`, `Ask-Choice`, `Ask-MultiChoice`, `Invoke-WithRetry`, `Wait-ForInternet`

If you fix a bug in one of them, apply the same fix in every tool.

## How tools call each other

Tools stay independent, but `editor` can start `env` when it needs it.

```mermaid
flowchart LR
    E[editor: Dev tools check] -->|php and node found| C[continue editor setup]
    E -->|missing: ask to run env| F{Find env script}
    F -->|1. ../env/jahiz-env.ps1| R[run env]
    F -->|2. same folder| R
    F -->|3. download releases/latest/download/jahiz-env.ps1| R
    R -->|exit code 0 or 1| P[editor refreshes PATH]
    P --> C
```

- `editor` checks for `php` and `node`. If one is missing it asks: "Run the dev tools setup (env) first?"
- It looks for env in this order: `../env/jahiz-env.ps1` (clone), the same folder, then a download from the latest release.
- `env` exits with **0** when everything chosen is installed, **1** when something failed or is missing.
- `editor` refreshes PATH and continues either way (it warns if something is still missing).
- `-SkipEnvCheck` turns the whole check off.

## Conventions every tool follows

| Convention | Detail |
|---|---|
| Dry run | `-DryRun` checks availability (packages, extensions) and changes nothing; exit `0` ok, `2` missing (`3` = could not check, env). |
| Version | A `$ScriptVersion = 'X.Y.Z'` line near the top, and a `-Version` flag that prints it. Same value in every tool; `build/bump-version.ps1` updates them. |
| `-Yes` | Accept every default and ask nothing. |
| Questions | Every question has a default; press Enter to accept it. |
| Logs | `%LOCALAPPDATA%\jahiz\` (`env-*.log`, `install-*.log`). |
| Network | Steps are retried (`-MaxRetries`) and the script waits for the internet to come back. |
| Consent | Never install anything without asking first (unless `-Yes`). Ask everything before the first install, one question per thing, and say up front which steps will need the user. |
| Check first | Detect what is already on the PC **before** downloading anything. |
| Pick-any lists | `Ask-MultiChoice`: pick several with `1,3`, Enter for the defaults, `0` for none. What is already installed is not listed. |
| Warnings | `Warn` only for what needs the user's attention; the rest is `Info`. |
| The end | A *Still to do* list with what is missing and how to fix it; exit `1` when there is one. |
| Light on the machine | Optional heavy tools are not preselected; verify cheaply (files/services, not extra processes); keep only recent logs and backups. |
| Logs housekeeping | Only the 10 newest logs per tool and the 5 newest settings backups are kept. |

## New machine, start to finish

```mermaid
flowchart TD
    A[New Windows machine] --> B[Run env]
    B --> C{PHP environment}
    C -->|recommended| H[Laravel Herd]
    C --> L[Laragon]
    C --> O[Official PHP via winget]
    H --> T[Tools: Composer, Git, Node.js, NestJS CLI, Docker]
    L --> T
    O --> T
    T --> D[Run editor]
    D --> X[Extensions + settings]
```

Skipping the first step is fine: `editor` offers to run `env` automatically when PHP or Node.js is missing.

## Adding a new tool

1. Create a folder `<tool>/` with `setup-<name>.ps1` and a `.bat` launcher next to it.
2. Set `$ScriptVersion` to the same value as the other tools.
3. Support `-Version` and `-Yes`; give every question a default.
4. Copy the shared helpers (`Log`, `Ask-YesNo`, `Ask-Choice`, `Invoke-WithRetry`, `Wait-ForInternet`) so the script stays self-contained.
5. Write `docs/<tool>/usage.md`.
6. Add a row to the Tools table in `README.md`.
7. Add a line under `## [Unreleased]` in `CHANGELOG.md`.
8. The release picks up the `.ps1` of the new folder automatically.
9. If `jahiz.ps1` should run it, support `-PlanOnly` / `-Plan` too.
