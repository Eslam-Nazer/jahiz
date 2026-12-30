<#
  jahiz.ps1  (jahiz)
  One command for a new Windows dev machine: runs the env tool (dev tools, editors,
  databases), then the editor tool (extensions + settings).
  All questions of both tools come first; after that it installs everything without asking again.

  Where the tools come from:
    1. a clone of the repo:    env\jahiz-env.ps1 and editor\jahiz-editor.ps1 next to this file
    2. the same folder:        jahiz-env.ps1 and jahiz-editor.ps1 next to this file
    3. otherwise it downloads them from the GitHub release with THIS script's version
       and checks each file against that release's SHA256SUMS.txt before running it.

  Run:  powershell -NoProfile -ExecutionPolicy Bypass -File .\jahiz.ps1
  Options:
    -Yes          accept every default in both tools
    -DryRun       only check that every package / extension is still available; install nothing
    -Only         install just these and skip the rest (and the editor tool), e.g. -Only git,powershell,fonts
                  (composer, git, node, nest, docker, powershell, fonts, terminal)
    -ChooseVersions  ask which version of each tool to install (default: the latest)
    -Terminal     suggestions | ohmyposh | none   (answers the terminal question of the env tool)
    -Target       cursor | code | both   (passed to the editor tool)
    -Source       phpstorm | vscode | recommended | author   (passed to the editor tool)
    -SkipEnv      run only the editor tool
    -SkipEditor   run only the env tool
    -Version      print the version and exit
#>
[CmdletBinding()]
param(
    [switch]$Yes,
    [switch]$DryRun,
    [string[]]$Only,
    [ValidateSet('', 'suggestions', 'ohmyposh', 'none')][string]$Terminal = '',
    [ValidateSet('', 'cursor', 'code', 'both')][string]$Target = '',
    [ValidateSet('', 'phpstorm', 'vscode', 'recommended', 'author')][string]$Source = '',
    [switch]$ChooseVersions,
    [switch]$SkipEnv,
    [switch]$SkipEditor,
    [switch]$Version
)

# Bumped by build/bump-version.ps1; must match the git tag (vX.Y.Z) on release.
$ScriptVersion = '0.6.0'
if ($Version) { Write-Output "jahiz $ScriptVersion"; return }

$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$Repo = 'Eslam-Nazer/jahiz'

function Say([string]$m, [string]$c = 'Gray') { Write-Host $m -ForegroundColor $c }
Say "jahiz  v$ScriptVersion" 'Cyan'

function Get-Tools {
    if ($PSScriptRoot) {
        $clone = @{ Env = Join-Path $PSScriptRoot 'env\jahiz-env.ps1'; Editor = Join-Path $PSScriptRoot 'editor\jahiz-editor.ps1' }
        if ((Test-Path $clone.Env) -and (Test-Path $clone.Editor)) { Say 'Using the tools from this folder (repo clone).'; return $clone }
        $flat = @{ Env = Join-Path $PSScriptRoot 'jahiz-env.ps1'; Editor = Join-Path $PSScriptRoot 'jahiz-editor.ps1' }
        if ((Test-Path $flat.Env) -and (Test-Path $flat.Editor)) { Say 'Using the tools next to this script.'; return $flat }
    }

    # Download the matching release and verify checksums
    $tag  = "v$ScriptVersion"
    $base = "https://github.com/$Repo/releases/download/$tag"
    $dir  = Join-Path $env:TEMP "jahiz-$tag"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Say "Downloading the tools from release $tag ..."
    $ProgressPreference = 'SilentlyContinue'   # the progress bar slows downloads down in PowerShell 5.1
    $files = @('SHA256SUMS.txt', 'jahiz-env.ps1', 'jahiz-editor.ps1')
    foreach ($f in $files) {
        $ok = $false
        for ($i = 1; $i -le 4 -and -not $ok; $i++) {
            try { Invoke-WebRequest -Uri "$base/$f" -OutFile (Join-Path $dir $f) -UseBasicParsing -TimeoutSec 60; $ok = $true }
            catch { Say "  download of $f failed (attempt $i/4): $($_.Exception.Message)" 'Yellow'; Start-Sleep -Seconds ([Math]::Pow(2, $i)) }
        }
        if (-not $ok) { throw "Could not download $base/$f" }
    }

    $sums = @{}
    foreach ($line in Get-Content (Join-Path $dir 'SHA256SUMS.txt')) {
        if ($line -match '^([0-9a-fA-F]{64})\s+\*?(.+)$') { $sums[$Matches[2].Trim()] = $Matches[1].ToLower() }
    }
    foreach ($f in 'jahiz-env.ps1', 'jahiz-editor.ps1') {
        $actual = (Get-FileHash -Algorithm SHA256 (Join-Path $dir $f)).Hash.ToLower()
        if (-not $sums.ContainsKey($f)) { throw "SHA256SUMS.txt has no entry for $f; not running it." }
        if ($sums[$f] -ne $actual) { throw "Checksum mismatch for $f (expected $($sums[$f]), got $actual). Not running it." }
        Say "  $f  checksum OK" 'Green'
    }
    return @{ Env = Join-Path $dir 'jahiz-env.ps1'; Editor = Join-Path $dir 'jahiz-editor.ps1' }
}

$useOnly = $PSBoundParameters.ContainsKey('Only')
if ($useOnly) {
    if ($SkipEnv) { throw '-Only picks tools from the env tool, so it cannot be used with -SkipEnv.' }
    $SkipEditor = $true
}

$tools = Get-Tools
$codes = [ordered]@{}
$todo = @()

$envArgs = @{}
if ($Yes)     { $envArgs.Yes = $true }
if ($useOnly) { $envArgs.Only = $Only }
if ($ChooseVersions) { $envArgs.ChooseVersions = $true }
if ($Terminal) { $envArgs.Terminal = $Terminal }
$edArgs = @{ SkipEnvCheck = $true }
if ($Yes)    { $edArgs.Yes = $true }
if ($Target) { $edArgs.Target = $Target }
if ($Source) { $edArgs.Source = $Source }

if ($DryRun) {
    if (-not $SkipEnv)    { & $tools.Env @envArgs -DryRun; $codes.env = $LASTEXITCODE }
    if (-not $SkipEditor) { & $tools.Editor @edArgs -DryRun; $codes.editor = $LASTEXITCODE }
    foreach ($k in $codes.Keys) { Say ("  {0,-7} exit code {1}" -f $k, $codes[$k]) }
    exit [int]($codes.Values | Measure-Object -Maximum).Maximum
}

function Get-ToolPlan([scriptblock]$Ask) {
    # The tool asks its questions and returns the answers. No answers = it stopped with an error.
    $plan = & $Ask | Where-Object { $_ -is [hashtable] } | Select-Object -Last 1
    if (-not $plan) { exit 1 }
    return $plan
}

# --- 1. Questions -----------------------------------------------------------
Say "`n=== 1/2  Questions ===" 'Cyan'
$envPlan = $null; $edPlan = $null
if (-not $SkipEnv) { $envPlan = Get-ToolPlan { & $tools.Env @envArgs -PlanOnly } }
if (-not $SkipEditor) {
    $planned = @(if ($envPlan) { $envPlan.Editors | Where-Object { $_ -in 'cursor', 'code' } })
    $edPlan = Get-ToolPlan { & $tools.Editor @edArgs -Planned $planned -PlanOnly }
    if (-not $edPlan.Targets.Count) { $edPlan = $null; if ($Target) { $codes.editor = 1; $todo += "The editor ($Target) was not set up because it was not found" } }
}
if (-not $Yes) {
    Say ''
    $a = Read-Host 'That was the last question. Start now? [Y/n]'
    if ("$a".Trim() -in 'n', 'no', '0') { Say 'Nothing was installed or changed.'; exit 0 }
}

# --- 2. Installing ----------------------------------------------------------
Say "`n=== 2/2  Installing ===" 'Cyan'
if ($envPlan) {
    & $tools.Env @envArgs -Plan $envPlan
    $codes.env = $LASTEXITCODE
    $todo += @($envPlan.Todo)
    # pick up PATH changes made by installers
    $env:Path = (@([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User')) | Where-Object { $_ }) -join ';'
}
if ($edPlan) {
    & $tools.Editor @edArgs -Plan $edPlan
    $codes.editor = $LASTEXITCODE
    $todo += @($edPlan.Todo)
}

# --- 3. The end -------------------------------------------------------------
$todo = @($todo | Where-Object { $_ })
if ($todo.Count) {
    Say "`n=== Finished, but $($todo.Count) thing(s) still need you ===" 'Yellow'
    $n = 0
    foreach ($t in $todo) { $n++; Say "  $n. $t" 'Yellow' }
} else { Say "`n=== Done. Everything you chose is ready ===" 'Green' }
Say 'Open a new terminal (and restart the editor) so every change is picked up.' 'Cyan'
if ($envPlan.Hint) { Say $envPlan.Hint 'Cyan' }
exit [int]($codes.Values | Measure-Object -Maximum).Maximum
