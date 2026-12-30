# Testing

Two layers: automatic checks on every push, and a manual run on a clean Windows before a big release.

## Automatic (GitHub Actions, real Windows)

| When | Workflow | What it checks |
|---|---|---|
| Every push / PR | `ci.yml` → `check` | Every `.ps1` parses in PowerShell 7 **and** Windows PowerShell 5.1; PSScriptAnalyzer (errors); `-Version` works |
| Every push / PR | `ci.yml` → `smoke` | On `windows-latest`: `env -CheckOnly` runs without crashing; `env -DryRun` finds every winget / npm package; `editor -DryRun` finds every extension in Open VSX **and** the VS Code Marketplace, none deprecated; `jahiz.ps1 -Version`; questions-only runs of `jahiz.ps1`; `-Only fonts` and `-Only terminal` really run on the throw-away CI machine |
| Mondays | `catalog-check.yml` | The same dry runs; opens (or comments on) an issue when a package or extension is missing or deprecated |
| Tag / new version on main | `release.yml` | Versions match the tag, CHANGELOG has the section, lint, then packages and publishes |

Apart from the font and the terminal setup, nothing is installed on the CI machines: `-CheckOnly` and `-DryRun` only look things up.

## Dry runs on your own PC

Safe to run any time; they install and change nothing:

```powershell
.\env\jahiz-env.ps1 -CheckOnly          # what is installed / missing here
.\jahiz.ps1 -DryRun -Target both            # are all packages and extensions still available?
```

`env -DryRun` exit codes: `0` all available, `2` something missing, `3` some lookups could not be checked (network).

## Manual test on a clean Windows (Windows Sandbox)

[Windows Sandbox](https://learn.microsoft.com/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-overview)
is a throw-away Windows built into Windows 10/11 Pro, Enterprise and Education.
It starts in seconds, is wiped when you close it, and does not touch your own setup.
It uses RAM only while it is open (the script caps it at 4 GB; change with `-MemoryMB`).

1. Enable it once (admin PowerShell, then restart Windows):
   `Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All`
2. From the repo: `.\build\sandbox\start-sandbox.ps1`
   - Maps the repo **read-only** at `C:\jahiz`
   - Installs winget inside the sandbox (it has none) the official way: `Microsoft.WinGet.Client` → `Repair-WinGetPackageManager`
3. Run the checklist below inside the sandbox, then copy `%LOCALAPPDATA%\jahiz\*.log` out before closing.

### Checklist

| # | Run | Expect |
|---|---|---|
| 1 | `C:\jahiz\env\jahiz-env.ps1 -CheckOnly` | Lists what is missing; installs nothing; exit code 1 (no PHP/Node yet) |
| 2 | `C:\jahiz\jahiz.ps1 -DryRun -Target both` | All `[OK]`; exit code 0 |
| 3 | `C:\jahiz\jahiz.ps1` → PHP environment: **Herd** | All questions come before the first install; Herd opens (nothing of its log shows in our window) and the script **waits** until `php` and `composer` work; both are `present` in the summary |
| 4 | `C:\jahiz\env\jahiz-env.ps1 -ChooseVersions`: install another PHP | `herd php:install` runs; new version listed |
| 5 | Node.js | Comes with Herd; not installed twice |
| 6 | Git, NestJS CLI | Preselected; latest version, no version question |
| 7 | Docker | Offered, not preselected |
| 8 | `C:\jahiz\jahiz.ps1 -Only git,powershell,fonts` | Only these are offered; no PHP, editor or database questions; JetBrains Mono shows up in the editor font list |
| 9 | `C:\jahiz\jahiz.ps1 -Only terminal`, once with each choice | A new `pwsh` window shows suggestions while typing and a menu on Tab; with Oh My Posh the prompt is styled; the profile has one jahiz block; Windows Terminal opens PowerShell 7, its other settings unchanged |
| 10 | Editors: pick VS Code | Installed, then set up by the editor tool; already-present editors are not offered |
| 11 | Databases: pick PostgreSQL | Official installer window opens; you set the password; script waits for Finish; services go to **Manual** if you agreed (one UAC prompt) |
| 12 | GUI clients: pick DBeaver | Installed; installed ones are not offered |
| 13 | Editor tool (VS Code), source **Recommended** | Theme and layout unchanged; one list for the parts. Source **Author's preset**: no further settings questions |
| 14 | Database extension: pick Database Client | Installed |
| 15 | Run `jahiz.ps1` again | Everything listed as already on this PC and not offered; ends with *Done* |
| 16 | `C:\jahiz\editor\jahiz-editor.ps1 -Restore -Target code` | Lists backups; restores the chosen one |
| 17 | Laragon path (new sandbox) | Laragon opens; script waits until you add it to PATH |
| 18 | Official PHP path (new sandbox) | PHP from php.net via winget, then Composer |

Report problems with the bug report template and attach the log.
