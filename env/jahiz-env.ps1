<#
  jahiz-env.ps1  (jahiz / env)
  Checks the development tools a Laravel + NestJS machine needs and installs
  the missing ones you pick with winget.

  Checked, in this order:
    PHP environment  Laravel Herd, Laragon, or official PHP from php.net (pick ONE)
    PHP versions     with Herd: install more versions (herd php:install) and set the global one (herd use)
    PHP              comes with Herd / Laragon
    Composer         comes with Herd / Laragon; installed separately only if PHP exists but Composer doesn't
    Git
    Node.js          with Herd: herd node:install (Herd ships nvm); otherwise the official Node.js LTS (winget)

  Herd's own commands are used only when Herd is installed or chosen.
  Otherwise every tool comes from its official publisher through winget.
    NestJS CLI       npm install -g @nestjs/cli
    Docker Desktop   optional
    PowerShell 7     optional (installs next to the built-in Windows PowerShell; run it with 'pwsh')
    Fonts            optional, pick any: JetBrains Mono, JetBrainsMono Nerd Font (this Windows user only, no admin)
    Terminal         optional, pick one for PowerShell 7: suggestions + autocomplete, the same plus Oh My Posh,
                     or leave it as it is
    Editors          optional, pick any: PhpStorm, VS Code, Cursor (checked first; only missing ones are offered)
    Databases        optional, pick any: PostgreSQL, MySQL, MariaDB, Redis (Memurai), MongoDB
                     native official installers (their own setup window asks for the admin password);
                     services can be switched to Manual start so they do not use RAM at boot
    DB GUI clients   optional, pick any: DBeaver, HeidiSQL, pgAdmin, MySQL Workbench, Compass, Redis Insight

  All questions come first; then it installs everything without asking again. The latest version is
  installed unless you use -ChooseVersions.

  Run:  powershell -NoProfile -ExecutionPolicy Bypass -File .\jahiz-env.ps1
  Options:
    -CheckOnly   report what is installed / missing, install nothing
    -DryRun      check that every package id in the catalogue still exists (winget, or the winget-pkgs
                 repository when winget is not available) and the npm packages; installs nothing.
                 Exit code 0 = all available, 2 = something is missing, 3 = some lookups could not be checked
    -Only        check / install just these and nothing else, e.g. -Only git,powershell,fonts
                 (composer, git, node, nest, docker, powershell, fonts, terminal). With -Yes it installs them without asking.
    -Terminal    answer the terminal question: suggestions | ohmyposh | none (none = leave it as it is)
    -Yes         accept every default (installs everything missing except optional tools: Docker, PowerShell 7, fonts, terminal, editors, databases, GUI clients; Herd for PHP)
    -ChooseVersions  ask for the version of each install (while installing), and offer more PHP versions with Herd
    -MaxRetries  retries per network step (default 4)
    -Version     print the version and exit

  Exit code: 0 when PHP and Node.js are available at the end and nothing you chose failed, 1 otherwise.
             With -Only: 0 when everything chosen is installed, 1 otherwise.
  Other tools (e.g. editor/jahiz-editor.ps1) call this script and read the exit code.
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [switch]$Yes,
    [int]$MaxRetries = 4,
    [switch]$DryRun,
    [string[]]$Only,
    [ValidateSet('', 'suggestions', 'ohmyposh', 'none')][string]$Terminal = '',
    [switch]$ChooseVersions,
    [switch]$PlanOnly,      # used by jahiz.ps1: ask everything, install nothing, return the answers
    [hashtable]$Plan,       # used by jahiz.ps1: install from those answers without asking
    [switch]$Version
)

# Bumped by build/bump-version.ps1; must match the git tag (vX.Y.Z) on release.
$ScriptVersion = '0.5.3'
if ($Version) { Write-Output "jahiz-env $ScriptVersion"; return }

$ErrorActionPreference = 'Continue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$LogDir  = Join-Path $env:LOCALAPPDATA 'jahiz'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$LogFile = Join-Path $LogDir ("env-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
# Keep the log folder small: this run + the 9 newest older logs of this tool
Get-ChildItem $LogDir -Filter 'env-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip 9 | Remove-Item -Force -ErrorAction SilentlyContinue

function Log([string]$msg, [string]$color = 'Gray') {
    Write-Host $msg -ForegroundColor $color
    Add-Content -Path $LogFile -Value ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $msg)
}
function Step($m) { Log "`n==> $m" 'Cyan' }
function Ok($m)   { Log "  [OK]   $m" 'Green' }
function Info($m) { Log "  [..]   $m" 'Gray' }
function Warn($m) { Log "  [WARN] $m" 'Yellow' }
function Attention($m) { Log "  [YOU]  $m" 'Magenta' }   # something only the user can do
function Err($m)  { Log "  [FAIL] $m" 'Red' }

Log "jahiz / env  v$ScriptVersion" 'Cyan'

# ---------------------------------------------------------------------------
# Questions (same helpers as the other jahiz tools; each tool is self-contained)
# ---------------------------------------------------------------------------
function Ask-YesNo([string]$Question, [bool]$Default = $true) {
    if ($Yes) { return $Default }
    $hint = if ($Default) { '[Y/n]' } else { '[y/N]' }
    while ($true) {
        $a = Read-Host "$Question $hint"
        if ($null -eq $a) { return $Default }   # no console input (piped / closed)
        $a = $a.Trim().ToLower()
        if (-not $a) { return $Default }
        if ($a -in 'y', 'yes', '1') { return $true }
        if ($a -in 'n', 'no', '0')  { return $false }
    }
}
function Ask-Choice([string]$Question, [string[]]$Options, [int]$Default = 1) {
    if ($Yes) { return $Default }
    Write-Host ''
    Write-Host $Question -ForegroundColor Cyan
    for ($i = 0; $i -lt $Options.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $Options[$i]) }
    while ($true) {
        $a = Read-Host "Choose 1-$($Options.Count) [default $Default]"
        if ($null -eq $a) { return $Default }
        $a = $a.Trim()
        if (-not $a) { return $Default }
        $n = 0
        if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $Options.Count) { return $n }
    }
}

function Ask-MultiChoice([string]$Question, [string[]]$Options, [int[]]$Default = @()) {
    # Returns the 0-based indexes picked. Enter (or -Yes) picks $Default.
    if ($Yes) { return $Default }
    Write-Host ''
    Write-Host $Question -ForegroundColor Cyan
    for ($i = 0; $i -lt $Options.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $Options[$i]) }
    $hint = if ($Default.Count) { "Enter for $(@($Default | ForEach-Object { $_ + 1 }) -join ','), 0 for none" } else { 'Enter for none' }
    while ($true) {
        $a = Read-Host "Numbers separated by commas (e.g. 1,3), $hint"
        if ($null -eq $a) { return $Default }   # no console input (piped / closed)
        $a = $a.Trim()
        if (-not $a) { return $Default }
        if ($a -eq '0') { return @() }
        $res = @(); $valid = $true
        foreach ($n in ($a -split '[,\s]+' | Where-Object { $_ })) {
            $k = 0
            if ([int]::TryParse($n, [ref]$k) -and $k -ge 1 -and $k -le $Options.Count) { if ($res -notcontains ($k - 1)) { $res += ($k - 1) } }
            else { $valid = $false }
        }
        if ($valid) { return $res }
        Write-Host '  Please use numbers from the list.' -ForegroundColor Yellow
    }
}

# ---------------------------------------------------------------------------
# Network resilience
# ---------------------------------------------------------------------------
function Test-Internet([string]$HostName) {
    try {
        $null = Invoke-WebRequest -Uri "https://$HostName" -Method Head -TimeoutSec 8 -UseBasicParsing -ErrorAction Stop
        return $true
    } catch {
        if ($_.Exception.Response) { return $true }
        return $false
    }
}
function Wait-ForInternet([string]$HostName) {
    if (Test-Internet $HostName) { return }
    Warn "No connection to $HostName. Waiting for the internet to come back (Ctrl+C to abort)..."
    $waited = 0
    while (-not (Test-Internet $HostName)) {
        Start-Sleep -Seconds 10
        $waited += 10
        Write-Host ("`r  still offline... {0}s" -f $waited) -NoNewline -ForegroundColor DarkYellow
    }
    Write-Host ''
    Ok "Back online after ${waited}s"
}
# winget refused the file: its checksum is not the one in the package. Usually the download link always gives
# the newest version and winget does not know that version yet. The file is never installed in that case.
$HashMismatch = 'the downloaded file is not the version winget knows, so winget did not install it'

function Invoke-WithRetry([scriptblock]$Action, [string]$What, [string]$HostName) {
    for ($i = 1; $i -le $MaxRetries; $i++) {
        try { return & $Action }
        catch {
            if ("$($_.Exception.Message)" -in 'NOTFOUND', $HashMismatch) { throw }   # a definite answer: trying again cannot change it
            $delay = [Math]::Min(60, [Math]::Pow(2, $i))
            Warn ("{0} failed (attempt {1}/{2}): {3}" -f $What, $i, $MaxRetries, ($_.Exception.Message -split "`n")[0])
            Wait-ForInternet $HostName
            if ($i -lt $MaxRetries) { Start-Sleep -Seconds $delay }
        }
    }
    throw "$What failed after $MaxRetries attempts"
}

# ---------------------------------------------------------------------------
# Detection
# ---------------------------------------------------------------------------
function Update-SessionPath {
    # Pick up PATH changes made by installers without opening a new terminal. Herd's own folder is added even
    # when it is not in the saved PATH yet.
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
    $script:Programs = $null
    foreach ($n in 'NVM_HOME', 'NVM_SYMLINK') {   # set by Herd's nvm; PATH refers to them
        $v = [Environment]::GetEnvironmentVariable($n, 'User'); if (-not $v) { $v = [Environment]::GetEnvironmentVariable($n, 'Machine') }
        if ($v) { [Environment]::SetEnvironmentVariable($n, $v); $env:Path = $env:Path.Replace("%$n%", $v) }
    }
    $herd = Join-Path $env:USERPROFILE '.config\herd\bin'
    if ((Test-Path $herd) -and ($env:Path -split ';' | ForEach-Object { $_.TrimEnd('\') }) -notcontains $herd) { $env:Path = "$herd;$env:Path" }
}

function Open-App([string]$Path) {
    # Through Explorer: an app started from here directly would print its own log into this window
    Start-Process -FilePath explorer.exe -ArgumentList "`"$Path`""
}

function Get-CmdVersion([string]$Cmd, [string[]]$CmdArgs = @('--version')) {
    $c = Get-Command $Cmd -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $c) { return $null }
    $out = ''
    try { $out = (& $c.Source @CmdArgs 2>&1 | Out-String).Trim() } catch {}
    $v = if ($out -match '(\d+\.\d+(\.\d+)?)') { $Matches[1] } else { '?' }
    return [pscustomobject]@{ Version = $v; Path = $c.Source }
}

function Find-Herd {
    $bin = Join-Path $env:USERPROFILE '.config\herd\bin'
    $exe = @("$env:ProgramFiles\Herd\Herd.exe", "$env:LOCALAPPDATA\Programs\Herd\Herd.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $exe -and -not (Test-Path $bin)) { return $null }
    $v = '?'
    if ($exe) { try { $v = (Get-Item $exe).VersionInfo.ProductVersion } catch {} }
    return [pscustomobject]@{ Version = $v; Path = $(if ($exe) { $exe } else { $bin }); PhpBin = $bin }
}

function Find-Laragon {
    $root = @('C:\laragon', 'D:\laragon', "$env:USERPROFILE\laragon") |
            Where-Object { $_ -and (Test-Path -LiteralPath ([IO.Path]::Combine($_, 'laragon.exe')) -ErrorAction SilentlyContinue) } |
            Select-Object -First 1
    if (-not $root) { return $null }
    $exe = Join-Path $root 'laragon.exe'
    $v = '?'
    try { $v = (Get-Item $exe).VersionInfo.ProductVersion } catch {}
    $php = Get-ChildItem (Join-Path $root 'bin\php') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
    return [pscustomobject]@{ Version = $v; Path = $exe; PhpBin = $(if ($php) { $php.FullName } else { $null }) }
}

function Find-Pwsh {
    # PowerShell 7. A fresh install is not on this session's PATH yet, so look in its usual folders too.
    $c = Get-Command pwsh -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    return @("$env:ProgramFiles\PowerShell\7\pwsh.exe", "$env:LOCALAPPDATA\Microsoft\WindowsApps\pwsh.exe") |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}

# ---------------------------------------------------------------------------
# Catalogue. Edit here to add a tool (see docs/env/usage.md).
#   Detect   scriptblock returning an object with Version/Path, or $null
#   Winget   winget package ids, tried in order (the first that exists is used)
#   Npm      global npm package (instead of winget)
#   Needs    key of a tool that must be present first
#   Direct   official installer URL + silent args, for tools that have no (working) winget package
#            (downloaded to TEMP, Authenticode signature must be valid before it runs;
#            Signer: the signature must also belong to this organization)
#   Url      manual download page, shown when it cannot be installed
#   Todo     what the user still has to do after installing; listed at the end
#   Optional heavy or not always needed: not picked by default
#   About    shown next to the name in the question (size, licence, requirements)
# ---------------------------------------------------------------------------
$PhpEnvs = @(
    @{ Key = 'herd';    Name = 'Laravel Herd'; Detect = { Find-Herd };    Url = 'https://herd.laravel.com/windows'
       # Not from winget: its package points at this same always-newest link, so its checksum is out of date after
       # every Herd release and winget refuses the file. The publisher's signature is checked instead.
       Direct = @{ Url = 'https://herd.laravel.com/download/windows'; Args = '/S'; Signer = 'Beyond Code GmbH'; Ask = 'The Herd installer asks one question in its own window, even in silent mode: add a Windows Defender exclusion for its folder? Yes makes PHP faster, No keeps the scanning. It waits for your answer.'; Size = ' (about 400 MB, this can take a few minutes)' } }
    @{ Key = 'laragon'; Name = 'Laragon';      Detect = { Find-Laragon }; Winget = @('LeNgocKhoa.Laragon');            Url = 'https://laragon.org/download/' }
)
$Tools = @(
    @{ Key = 'php';      Name = 'PHP';                Detect = { Get-CmdVersion php };      Bundled = $true }
    @{ Key = 'composer'; Name = 'Composer';           Detect = { Get-CmdVersion composer }; Needs = 'php'; Url = 'https://getcomposer.org/download/'
       # Composer has no winget package; its official Windows installer is used (signature checked before running)
       Direct = @{ Url = 'https://getcomposer.org/Composer-Setup.exe'; Args = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' } }
    @{ Key = 'git';      Name = 'Git';                Detect = { Get-CmdVersion git };      Winget = @('Git.Git'); Url = 'https://git-scm.com/download/win' }
    @{ Key = 'node';     Name = 'Node.js LTS (+npm)'; Detect = { Get-CmdVersion node };     Winget = @('OpenJS.NodeJS.LTS'); Url = 'https://nodejs.org/' }
    @{ Key = 'nest';     Name = 'NestJS CLI';         Detect = { Get-CmdVersion nest };     Npm = '@nestjs/cli'; Needs = 'node' }
    @{ Key = 'docker';   Name = 'Docker Desktop';     Detect = { Get-CmdVersion docker };   Winget = @('Docker.DockerDesktop'); Url = 'https://www.docker.com/products/docker-desktop/'
       Optional = $true
       About = '~1 GB, needs WSL 2, uses RAM while running; paid for larger companies'
       Todo = 'restart Windows, then open Docker Desktop once (it needs WSL 2 / virtualization)' }
    @{ Key = 'powershell'; Name = 'PowerShell 7';     Detect = { $p = Find-Pwsh; if ($p) { Get-CmdVersion $p } }; Winget = @('Microsoft.PowerShell'); Url = 'https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows'
       Optional = $true
       About = "installs next to the built-in Windows PowerShell; run it with 'pwsh'" }
)

# -Only git,powershell,fonts ("powershell -File" passes the list as one string, so split it here)
$OnlyKeys = @()
if ($PSBoundParameters.ContainsKey('Only')) {
    $valid = @($Tools | Where-Object { -not $_.Bundled } | ForEach-Object { $_.Key }) + 'fonts', 'terminal'
    $OnlyKeys = @($Only | ForEach-Object { "$_" -split '[,\s]+' } | Where-Object { $_ } | ForEach-Object { $_.ToLower() } | Select-Object -Unique)
    $unknown = @($OnlyKeys | Where-Object { $_ -notin $valid })
    if ($unknown.Count -or -not $OnlyKeys.Count) {
        Err "-Only: unknown name '$($unknown -join ', ')'. Use one or more of: $($valid -join ', ')"
        exit 1
    }
}
function Test-Wanted([string]$Key) { return (-not $OnlyKeys.Count -or $Key -in $OnlyKeys) }

# ---------------------------------------------------------------------------
# winget
# ---------------------------------------------------------------------------
$WingetHost = 'cdn.winget.microsoft.com'
$HasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)

function Resolve-WingetId([string[]]$Ids) {
    foreach ($id in $Ids) {
        $found = Invoke-WithRetry {
            $out = winget show --id $id --exact --accept-source-agreements 2>&1 | Out-String
            if ($LASTEXITCODE -eq 0) { return $true }
            if ($out -match '(?i)no package found|No package matched') { return $false }
            throw ($out.Trim() -split "`n")[-1]
        } "winget lookup $id" $WingetHost
        if ($found) { return $id }
        Warn "winget has no package '$id'"
    }
    return $null
}

function Install-WingetPackage([string]$Id, [string]$PkgVersion, [switch]$Interactive) {
    $verArgs = @()
    if ($PkgVersion) { $verArgs = @('--version', $PkgVersion) }
    # Interactive = the product's own setup window (used for databases so YOU type the admin password)
    $mode = if ($Interactive) { '--interactive' } else { '--silent' }
    Invoke-WithRetry {
        winget install --id $Id --exact @verArgs $mode --accept-package-agreements --accept-source-agreements | Out-Host
        $code = $LASTEXITCODE
        # 0 = ok, 0x8A150061 = already installed, 0x8A15002B = no newer version, 0x8A150109 = ok, restart needed
        if ($code -in 0, -1978335135, -1978335189, -1978334967) { return }
        if ($code -eq -1978335215) { throw $HashMismatch }   # 0x8A150011
        throw "winget exit code $code"
    } "winget install $Id" $WingetHost
}

# ---------------------------------------------------------------------------
# Version choice (-ChooseVersions): "latest?" -> yes, or pick from the list. Without it: the latest.
# ---------------------------------------------------------------------------
function Select-Version([string]$Name, [string[]]$Versions) {
    if (-not $ChooseVersions) { return $(if ($Versions) { $Versions[0] } else { $null }) }
    if (-not $Versions -or $Versions.Count -eq 0) { return $null }   # unknown list -> install the default
    if (Ask-YesNo "Install the latest $Name ($($Versions[0]))?" $true) { return $Versions[0] }
    $list = @($Versions | Select-Object -First 15)
    $i = Ask-Choice "Which $Name version? (newest first)" $list 1
    return $list[$i - 1]
}

function Get-WingetVersions([string]$Id) {
    try {
        $out = Invoke-WithRetry {
            $o = winget show --id $Id --exact --versions --accept-source-agreements 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) { throw ($o.Trim() -split "`n")[-1] }
            $o
        } "winget versions $Id" $WingetHost
    } catch { return @() }
    $lines = @($out -split "`r?`n")
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*-{3,}') { $start = $i; break } }
    if ($start -lt 0) { return @() }
    return @($lines[($start + 1)..($lines.Count - 1)] | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+(\.\d+)+' })
}

function Get-NpmVersions([string]$Package) {
    try {
        $json = Invoke-WithRetry {
            $o = & npm view $Package versions --json 2>$null | Out-String
            if ($LASTEXITCODE -ne 0) { throw 'npm view failed' }
            $o
        } "npm view $Package" 'registry.npmjs.org'
        $parsed = $json | ConvertFrom-Json
        $all = @($parsed | ForEach-Object { $_ } | Where-Object { $_ -notmatch '-' })   # stable only
        [array]::Reverse($all)
        return $all
    } catch { return @() }
}

function Get-NodeLtsVersions {
    # Newest release of each LTS line, newest first (e.g. 24.x, 22.x, 20.x)
    try {
        $idx = Invoke-WithRetry { Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json' -TimeoutSec 30 -ErrorAction Stop } 'Node.js version list' 'nodejs.org'
        $seen = @{}; $out = @()
        foreach ($r in $idx) {
            if (-not $r.lts) { continue }
            $v = $r.version.TrimStart('v'); $major = $v.Split('.')[0]
            if (-not $seen[$major]) { $seen[$major] = $true; $out += $v }
        }
        return $out
    } catch { return @() }
}

function Install-Direct($tool) {
    # Official installer for tools without a (working) winget package. The file must carry a valid Authenticode signature.
    $file = Join-Path $env:TEMP "jahiz-$($tool.Key)-setup.exe"
    $ProgressPreference = 'SilentlyContinue'   # the progress bar makes big downloads very slow in PowerShell 5.1
    Info "Downloading the official $($tool.Name) installer$($tool.Direct.Size): $($tool.Direct.Url)"
    Invoke-WithRetry { Invoke-WebRequest -Uri $tool.Direct.Url -OutFile $file -UseBasicParsing -TimeoutSec 1800 -ErrorAction Stop } "Download $($tool.Name)" ([uri]$tool.Direct.Url).Host
    $sig = Get-AuthenticodeSignature -FilePath $file
    if ($sig.Status -ne 'Valid') {
        Err "The $($tool.Name) installer signature is '$($sig.Status)'; not running it. Install it from $($tool.Url)"
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        return $false
    }
    if ($tool.Direct.Signer -and $sig.SignerCertificate.Subject -notmatch "(^|, )O=`"?$([regex]::Escape($tool.Direct.Signer))`"?(,|$)") {
        Err "The $($tool.Name) installer is signed by someone else ($($sig.SignerCertificate.Subject)); not running it."
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        return $false
    }
    Info "Signature OK ($($sig.SignerCertificate.Subject)). Running the installer..."
    if ($tool.Direct.Ask) { Attention $tool.Direct.Ask }
    $p = Start-Process -FilePath $file -ArgumentList $tool.Direct.Args -PassThru
    # Not -Wait: that also waits for an app the installer opens at the end. Reading Handle keeps ExitCode available.
    $null = $p.Handle
    $waited = 0
    while (-not $p.WaitForExit(60000)) {
        $waited++
        if ($waited % 2 -eq 0) { Info "Still installing ($waited min).$(if ($tool.Direct.Ask) { " If its window is open, answer it (look in the taskbar)." })" }
    }
    Remove-Item $file -Force -ErrorAction SilentlyContinue
    if ($p.ExitCode -ne 0) { Err "$($tool.Name) installer exit code $($p.ExitCode)"; return $false }
    return $true
}

function Install-Tool($tool) {
    if ($tool.Direct -and -not $tool.Winget) { return (Install-Direct $tool) }
    if ($tool.Npm) {
        $v = if ($ChooseVersions) { Select-Version $tool.Name (Get-NpmVersions $tool.Npm) }
        $spec = if ($v) { "$($tool.Npm)@$v" } else { $tool.Npm }
        Invoke-WithRetry {
            & npm install -g $spec 2>&1 | Out-Host
            if ($LASTEXITCODE -ne 0) { throw "npm exit code $LASTEXITCODE" }
        } "npm install -g $spec" 'registry.npmjs.org'
        return $true
    }
    if (-not $HasWinget) { Warn "winget is not available. Install $($tool.Name) from $($tool.Url)"; return $false }
    $id = Resolve-WingetId $tool.Winget
    if (-not $id) { Err "No winget package for $($tool.Name). Download it from $($tool.Url)"; return $false }
    $v = if ($ChooseVersions) { Select-Version $tool.Name (Get-WingetVersions $id) }
    Info ("Installing {0} ({1}{2})..." -f $tool.Name, $id, $(if ($v) { " $v" } else { '' }))
    Install-WingetPackage $id $v
    return $true
}

# ---------------------------------------------------------------------------
# Official PHP (windows.php.net builds, published on winget as PHP.PHP.<major.minor>)
# ---------------------------------------------------------------------------
$OfficialPhpLines = @('8.5', '8.4', '8.3', '8.2')   # newest first; add new lines here

function Install-OfficialPhp {
    if (-not $HasWinget) { Warn 'winget is not available. Download PHP from https://windows.php.net/download/'; return $false }
    $lines = @()
    foreach ($l in $OfficialPhpLines) {
        if (Resolve-WingetId @("PHP.PHP.$l")) { $lines += $l; if (-not $ChooseVersions) { break } }
    }
    if (-not $lines.Count) { Err 'No official PHP package found on winget. Download it from https://windows.php.net/download/'; return $false }
    $l = Select-Version 'PHP' $lines
    if (-not $l) { $l = $lines[0] }
    Info "Installing PHP $l (PHP.PHP.$l)..."
    Install-WingetPackage "PHP.PHP.$l" $null
    return $true
}

# ---------------------------------------------------------------------------
# Herd helpers: PHP versions and Node.js through Herd's own CLI
# ---------------------------------------------------------------------------
function Test-HerdCli { return [bool](Get-Command herd -ErrorAction SilentlyContinue) }

function Get-HerdPhpInstalled {
    $bin = Join-Path $env:USERPROFILE '.config\herd\bin'
    $out = @()
    foreach ($d in (Get-ChildItem $bin -Directory -Filter 'php*' -ErrorAction SilentlyContinue)) {
        if ($d.Name -match '^php(\d)(\d+)$' -and (Test-Path (Join-Path $d.FullName 'php.exe'))) { $out += "$($Matches[1]).$($Matches[2])" }
    }
    return @($out | Sort-Object { [version]$_ } -Descending)
}

function Get-HerdPhpAvailable {
    $out = (& herd php:list 2>&1 | Out-String)
    return @([regex]::Matches($out, '\b(\d\.\d{1,2})\b') | ForEach-Object { $_.Groups[1].Value } |
             Where-Object { [version]$_ -ge [version]'7.0' } | Select-Object -Unique | Sort-Object { [version]$_ } -Descending)
}

function Invoke-Herd([string[]]$HerdArgs, [string]$What) {
    Invoke-WithRetry {
        & herd @HerdArgs 2>&1 | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "herd exit code $LASTEXITCODE (is the Herd app running?)" }
    } $What 'herd.laravel.com'
}

$HerdWaitSeconds = 600   # how long to wait for Herd's first-run setup
$script:HerdWaited = $false

function Test-EnterPressed {
    # True if the user pressed Enter (only in a real console; piped input -> False)
    try { while ([Console]::KeyAvailable) { if ([Console]::ReadKey($true).Key -eq 'Enter') { return $true } } } catch {}
    return $false
}

function Wait-HerdReady {
    # Herd's installer only installs the app; PHP is downloaded the first time Herd is opened.
    if ((Get-HerdPhpInstalled).Count) { return $true }
    if ($script:HerdWaited) { return $false }   # wait once per run; the PHP versions step must not start over
    $script:HerdWaited = $true
    $h = Find-Herd
    if ($h -and $h.Path -like '*.exe') {
        Attention 'Opening Herd: finish its first-run setup there (it downloads PHP and adds it to PATH).'
        try { Open-App $h.Path } catch { Warn "Could not open Herd: $($_.Exception.Message)" }
    } else {
        Info 'Open Herd and finish its first-run setup (it downloads PHP and adds it to PATH).'
    }
    Info ("Waiting for Herd's PHP (up to {0} min). Press Enter to stop waiting and continue." -f [int]($HerdWaitSeconds / 60))
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $HerdWaitSeconds) {
        $php = Get-HerdPhpInstalled
        if ($php.Count) {
            # PHP is unpacked, but Herd adds the 'php' and 'composer' commands a little later (its Node.js step comes
            # in between and asks for admin rights)
            $readyAt = 0
            Info 'PHP is downloaded; waiting for Herd to finish its setup...'
            while ($sw.Elapsed.TotalSeconds -lt $HerdWaitSeconds) {
                Update-SessionPath
                if ((Get-Command php -ErrorAction SilentlyContinue) -and (Get-Command composer -ErrorAction SilentlyContinue)) {
                    # Herd downloads Node.js next; give it a moment so that Node.js is not installed twice
                    if (-not $readyAt) { $readyAt = $sw.Elapsed.TotalSeconds }
                    if ((Get-Command node -ErrorAction SilentlyContinue) -or $sw.Elapsed.TotalSeconds - $readyAt -gt 90) { break }
                }
                if (Test-EnterPressed) { break }
                Start-Sleep -Seconds 2
            }
            Ok ("Herd is ready (PHP {0})" -f ($php -join ', '))
            return $true
        }
        if (Test-EnterPressed) { Info 'Stopped waiting for Herd.'; return $false }
        Start-Sleep -Seconds 3
    }
    Warn 'Herd is not ready yet. Finish its setup in the Herd window, then run this script again.'
    return $false
}

function Wait-LaragonReady([string]$LaragonExe) {
    # Laragon ships PHP, but only adds it to PATH when you ask it to.
    if ($LaragonExe -and (Test-Path $LaragonExe)) { try { Open-App $LaragonExe } catch {} }
    Attention 'In Laragon: Menu > Tools > Path > Add Laragon to Path.'
    if (-not $Yes) { $null = Read-Host 'Press Enter when done' }
    Update-SessionPath
}

function Set-HerdPhpVersions {
    Step 'PHP versions (via Herd)'
    if (-not $CheckOnly -and -not (Get-HerdPhpInstalled).Count) { $null = Wait-HerdReady; Update-SessionPath }
    $installed = @(Get-HerdPhpInstalled)
    if ($installed.Count) { Ok ("Installed PHP versions: {0}" -f ($installed -join ', ')) } else { Info 'No PHP version installed in Herd yet.' }
    if ($CheckOnly -or -not (Test-HerdCli)) { return }
    if ($installed.Count -and -not $ChooseVersions) { Info 'More versions: Herd app > PHP, or run this script with -ChooseVersions.'; return }

    $available = Get-HerdPhpAvailable
    while ($true) {
        $missing = @($available | Where-Object { $_ -notin $installed })
        if (-not $missing.Count) { break }
        $default = -not $installed.Count     # nothing installed -> default to yes
        if ($ChooseVersions -and -not (Ask-YesNo ("Install {0}PHP version with Herd? (available: {1})" -f $(if ($installed.Count) { 'another ' } else { 'a ' }), ($missing -join ', ')) $default)) { break }
        $i = if ($ChooseVersions) { Ask-Choice 'Which PHP version? (newest first)' $missing 1 } else { 1 }
        $v = $missing[$i - 1]
        try {
            Invoke-Herd @('php:install', $v) "herd php:install $v"
            Ok "PHP $v installed"
            Add-Result "PHP $v (Herd)" 'installed' ''
        } catch { Err "PHP ${v}: $($_.Exception.Message)"; Add-Result "PHP $v (Herd)" 'FAILED' 'install it from the Herd app > PHP' }
        $installed = @(Get-HerdPhpInstalled)
        if ($Yes -or -not $ChooseVersions) { break }
    }
    if (-not $available.Count -and -not $installed.Count) {
        Warn "Could not read 'herd php:list'. Install a PHP version from the Herd app > PHP tab."
    }

    if ($ChooseVersions -and $installed.Count -gt 1) {
        $current = Get-CmdVersion php
        $now = if ($current) { $current.Version } else { 'none' }
        if (Ask-YesNo "Change the global PHP version (now $now)?" $false) {
            $i = Ask-Choice 'Global PHP version' $installed 1
            try { Invoke-Herd @('use', $installed[$i - 1]) "herd use $($installed[$i - 1])"; Ok "Global PHP is now $($installed[$i - 1])" }
            catch { Err $_.Exception.Message }
        }
    }
    Update-SessionPath
}

function Install-NodeWithHerd {
    $v = if ($ChooseVersions) { Select-Version 'Node.js (LTS)' (Get-NodeLtsVersions) }
    $target = if ($v) { $v } else { 'lts' }
    try {
        Invoke-Herd @('node:install', $target) "herd node:install $target"
    } catch {
        Warn "herd node:install failed ($($_.Exception.Message)); trying nvm directly."
        Invoke-WithRetry {
            & nvm install $target 2>&1 | Out-Host
            if ($LASTEXITCODE -ne 0) { throw "nvm exit code $LASTEXITCODE" }
        } "nvm install $target" 'nodejs.org'
        & nvm use $target 2>&1 | Out-Host
    }
    return $true
}

# ---------------------------------------------------------------------------
# Editors. Detected by their usual install folders first, then the list of installed programs (Program = its name there).
# Edit here to add one.
# ---------------------------------------------------------------------------
$EditorApps = @(
    @{ Key = 'phpstorm'; Name = 'PhpStorm'; Winget = @('JetBrains.PhpStorm'); Url = 'https://www.jetbrains.com/phpstorm/download/'; Program = '^PhpStorm '
       Paths = @("$env:ProgramFiles\JetBrains\PhpStorm*\bin\phpstorm64.exe", "$env:LOCALAPPDATA\Programs\PhpStorm*\bin\phpstorm64.exe", "$env:LOCALAPPDATA\JetBrains\Toolbox\apps\PhpStorm\*\*\bin\phpstorm64.exe", "$env:LOCALAPPDATA\Programs\PhpStorm\bin\phpstorm64.exe")
       About = 'paid: 30-day free trial, free for students and open-source projects' }
    @{ Key = 'code'; Name = 'VS Code';  Winget = @('Microsoft.VisualStudioCode'); Url = 'https://code.visualstudio.com/'; Program = '^Microsoft Visual Studio Code( \(User\))?$'; Cmd = 'code'
       Paths = @("$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe", "$env:ProgramFiles\Microsoft VS Code\Code.exe") }
    @{ Key = 'cursor'; Name = 'Cursor';   Winget = @('Anysphere.Cursor'); Url = 'https://cursor.com/download'; Program = '^Cursor( \(User\))?$'; Cmd = 'cursor'
       Paths = @("$env:LOCALAPPDATA\Programs\cursor\Cursor.exe", "$env:ProgramFiles\Cursor\Cursor.exe")
       About = 'free; AI features have usage limits on the free plan' }
)

function Find-EditorApp($app) {
    foreach ($p in $app.Paths) {
        $hit = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($hit) {
            $v = '?'; try { $v = $hit.VersionInfo.ProductVersion } catch {}
            return [pscustomobject]@{ Version = $v; Path = $hit.FullName }
        }
    }
    if ($app.Cmd) { $c = Get-CmdVersion $app.Cmd; if ($c) { return $c } }
    if ($app.Program) { $x = Find-Program $app.Program; if ($x) { return [pscustomobject]@{ Version = $x.Version; Path = $x.Name } } }
    return $null
}

function Invoke-EditorInstall([string[]]$Keys) {
    if (-not $Keys.Count) { return }
    Step 'Editors'
    foreach ($app in $EditorApps | Where-Object { $_.Key -in $Keys }) {
        try {
            if (Install-Tool $app) {
                Update-SessionPath
                $r = Find-EditorApp $app
                if ($r) { Ok "$($app.Name) installed"; Add-Result $app.Name 'installed' $r.Version }
                else { Info "$($app.Name) installed (open a new terminal to use it)."; Add-Result $app.Name 'installed (new terminal)' '' }
            } else { Add-Result $app.Name 'FAILED' $app.Url }
        } catch { Err "$($app.Name): $($_.Exception.Message)"; Add-Result $app.Name 'FAILED' $app.Url }
    }
}


# ---------------------------------------------------------------------------
# Fonts. Installed for this Windows user only (no admin, no winget). Edit here to add one.
#   Url + Sha256  official zip; the checksum must match (change both together)
#   Files         which files in the zip to install; <style> after the last '-' names the variant
#   Family        name used in the Windows font list, and the name to use in settings
#   Default       installed by -Only fonts -Yes
# ---------------------------------------------------------------------------
$Fonts = @(
    @{ Key = 'jetbrains-mono'; Name = 'JetBrains Mono 2.304'; Family = 'JetBrains Mono'; Default = $true
       About  = 'for the editor'
       Url    = 'https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip'
       Sha256 = '6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf'
       Files  = 'fonts/ttf/JetBrainsMono-*.ttf' }
    @{ Key = 'jetbrains-nerd'; Name = 'JetBrainsMono Nerd Font 3.5.1'; Family = 'JetBrainsMono Nerd Font'
       About  = 'with icons, for Oh My Posh; 128 MB download'
       Url    = 'https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/JetBrainsMono.zip'
       Sha256 = 'fab782a66f7d3019da64f6572db9fc5d3a4bcb19f9fa13e2d8a62e3693d6396e'
       Files  = 'JetBrainsMonoNerdFont-*.ttf' }
)

function Find-Font($font) {
    # Installed for this user or for everyone, and the file is still there. Returns the file path or $null.
    # Other installers register Nerd Fonts under the short family name ("JetBrainsMono NF").
    $family = [regex]::Escape($font.Family) -replace 'Nerd\\ Font$', '(Nerd\ Font|NF)'
    foreach ($hive in 'HKCU:', 'HKLM:') {
        $key = Get-ItemProperty -Path "$hive\Software\Microsoft\Windows NT\CurrentVersion\Fonts" -ErrorAction SilentlyContinue
        if (-not $key) { continue }
        foreach ($p in $key.PSObject.Properties) {
            if ($p.Name -notmatch "^$family( Regular)?( \(TrueType\))?$") { continue }
            $file = [string]$p.Value
            if (-not [IO.Path]::IsPathRooted($file)) { $file = [IO.Path]::Combine($env:windir, 'Fonts', $file) }
            if (Test-Path -LiteralPath $file) { return $file }
        }
    }
    return $null
}

function Install-Font($font) {
    $zip = Join-Path $env:TEMP "jahiz-$($font.Key).zip"
    Info "Downloading $($font.Name): $($font.Url)"
    $ProgressPreference = 'SilentlyContinue'   # the progress bar makes big downloads very slow in PowerShell 5.1
    Invoke-WithRetry { Invoke-WebRequest -Uri $font.Url -OutFile $zip -UseBasicParsing -TimeoutSec 1800 -ErrorAction Stop } "Download $($font.Name)" 'github.com'
    try {
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256 -ErrorAction Stop).Hash -ne $font.Sha256) {
            Err "The $($font.Name) download does not match its expected checksum; not installing it."
            return $false
        }
        $dir = [IO.Path]::Combine($env:LOCALAPPDATA, 'Microsoft', 'Windows', 'Fonts')
        $reg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
        New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null
        if (-not (Test-Path $reg)) { New-Item -Path $reg -Force -ErrorAction Stop | Out-Null }
        $files = @()
        Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            # Regular goes last: it is what detection looks for, so a run that stops halfway is repeated next time
            $entries = @($archive.Entries | Where-Object { $_.FullName -like $font.Files } | Sort-Object { $_.Name -like '*-Regular.ttf' })
            if (-not $entries.Count) { throw 'no font files in the download' }
            foreach ($e in $entries) {
                $dest = Join-Path $dir $e.Name
                # Same file already there (maybe in use by an open app): keep it
                if (-not ((Test-Path -LiteralPath $dest) -and (Get-Item -LiteralPath $dest).Length -eq $e.Length)) {
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
                }
                $style = ($e.Name -replace '^.*-|\.ttf$', '') -creplace '(?<=[a-z])(?=[A-Z])', ' '
                New-ItemProperty -Path $reg -Name "$($font.Family) $style (TrueType)" -Value $dest -PropertyType String -Force -ErrorAction Stop | Out-Null
                $files += $dest
            }
        } finally { $archive.Dispose() }
        Info "$($files.Count) font styles installed for this user"
        # Make the font usable now; without this it appears after the next sign-in
        try {
            if (-not ('Jahiz.Fonts' -as [type])) {
                Add-Type -Namespace Jahiz -Name Fonts -ErrorAction Stop -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceW(string file);
[DllImport("user32.dll")] public static extern IntPtr SendMessageTimeoutW(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam, uint flags, uint timeout, out IntPtr result);
'@
            }
            foreach ($f in $files) { $null = [Jahiz.Fonts]::AddFontResourceW($f) }
            $r = [IntPtr]::Zero
            # HWND_BROADCAST, WM_FONTCHANGE, SMTO_ABORTIFHUNG
            $null = [Jahiz.Fonts]::SendMessageTimeoutW([IntPtr]0xffff, 0x1D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)
        } catch { Warn 'The font will appear after you sign out and in again.' }
        return $true
    } finally { Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue }
}

function Add-Font($font) {
    # Install one font and report it. Returns $true when it is installed.
    try {
        if ((Install-Font $font) -and (Find-Font $font)) {
            Ok "$($font.Name) installed"
            Add-Result $font.Name 'installed' 'this user'
            Info "To use it: VS Code / Cursor setting editor.fontFamily = '$($font.Family)'; PhpStorm: Settings > Editor > Font. Restart open apps first."
            return $true
        }
    } catch { Err "$($font.Name): $($_.Exception.Message)" }
    Add-Result $font.Name 'FAILED' $font.Url
    return $false
}

function Invoke-FontInstall([string[]]$Keys) {
    if (-not $Keys.Count) { return }
    Step 'Fonts'
    foreach ($f in $Fonts | Where-Object { $_.Key -in $Keys }) { $null = Add-Font $f }
}


# ---------------------------------------------------------------------------
# Terminal: suggestions + autocomplete for PowerShell 7, with or without the Oh My Posh prompt.
# Everything goes in one marked block in the PowerShell 7 profile; the rest of the profile is kept.
# PowerShell 7 also becomes what Windows Terminal opens.
# ---------------------------------------------------------------------------
$OhMyPosh = @{ Name = 'Oh My Posh'; Winget = @('JanDeDobbeleer.OhMyPosh'); Url = 'https://ohmyposh.dev/docs/installation/windows' }
# From the PowerShell Gallery. PSReadLine itself comes with PowerShell 7.
$TerminalModules = @('CompletionPredictor', 'posh-git')

$TerminalBlock = @'
# >>> jahiz: terminal (__MODE__) >>>
# Written by jahiz. Changes inside this block are replaced on the next run; delete the block to undo it.
if ($Host.Name -in 'ConsoleHost', 'Visual Studio Code Host' -and -not [Console]::IsOutputRedirected) {
    # Suggestions while typing (F2 switches between the list and inline text)
    try {
        Import-Module CompletionPredictor -ErrorAction SilentlyContinue
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin -PredictionViewStyle ListView
    } catch { }   # a terminal without support for suggestions
    Set-PSReadLineOption -HistoryNoDuplicates -BellStyle None -HistorySearchCursorMovesToEnd
    # Tab opens a menu; up / down search the history for what is already typed
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    # Git: branch in the prompt, Tab completes branches and commands
    if (Get-Command git -ErrorAction SilentlyContinue) {
        Import-Module posh-git -ErrorAction SilentlyContinue
        if (Get-Module posh-git) { $GitPromptSettings.DefaultPromptAbbreviateHomeDirectory = $true }
    }
__PROMPT__}
# <<< jahiz: terminal <<<
'@
$OhMyPoshLines = @'
    # Oh My Posh draws the prompt. Other themes: oh-my-posh init pwsh --config <theme name>
    if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { oh-my-posh init pwsh | Invoke-Expression }

'@
# This tool's block, or the one written by the older setup-psreadline.ps1 (replaced, so nothing loads twice)
$TerminalBlockPattern = '(?s)# >>> jahiz: terminal \((?<mode>\w+)\) >>>.*?# <<< jahiz: terminal <<<|# >>> dev-setup: psreadline >>>.*?# <<< dev-setup: psreadline <<<'

function Invoke-Pwsh([string]$Script) {
    # -EncodedCommand: Windows PowerShell 5.1 drops quotes when it passes a script as an argument
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("`$ProgressPreference = 'SilentlyContinue'; if (`$PSStyle) { `$PSStyle.OutputRendering = 'PlainText' }`n$Script"))
    $out = & (Find-Pwsh) -NoProfile -NonInteractive -OutputFormat Text -ExecutionPolicy Bypass -EncodedCommand $enc 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw (@($out) -join ' ') }
    return $out
}

function Read-TextFile([string]$Path) {
    if (Test-Path -LiteralPath $Path) { return [IO.File]::ReadAllText($Path) }
    return ''
}

function Get-TerminalMode([string]$ProfilePath) {
    if ((Read-TextFile $ProfilePath) -match $TerminalBlockPattern) { if ($Matches['mode']) { return $Matches['mode'] } else { return 'suggestions' } }
    return $null
}

function Set-TerminalProfile([string]$ProfilePath, [string]$Mode) {
    $prompt = if ($Mode -eq 'ohmyposh') { $OhMyPoshLines } else { '' }
    $block = $TerminalBlock.Replace('__MODE__', $Mode).Replace('__PROMPT__', $prompt) -replace "`r?`n", "`r`n"
    $old = Read-TextFile $ProfilePath
    if ($old -match $TerminalBlockPattern) {
        $new = [regex]::Replace($old, $TerminalBlockPattern, [Text.RegularExpressions.MatchEvaluator]{ param($m) $block })
    } else {
        $new = $(if ($old.Trim()) { $old.TrimEnd() + "`r`n`r`n" } else { '' }) + $block + "`r`n"
    }
    if ($new -ceq $old) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path $ProfilePath) -ErrorAction Stop | Out-Null
    if ($old) {
        $backup = "$ProfilePath.bak-{0:yyyyMMdd-HHmmss}" -f (Get-Date)
        Copy-Item -LiteralPath $ProfilePath -Destination $backup -Force -ErrorAction Stop
        Info "Backup of your profile: $backup"
        Get-ChildItem (Split-Path $ProfilePath) -Filter "$(Split-Path $ProfilePath -Leaf).bak-*" | Sort-Object Name -Descending |
            Select-Object -Skip 5 | Remove-Item -Force -ErrorAction SilentlyContinue
    }
    [IO.File]::WriteAllText($ProfilePath, $new, (New-Object Text.UTF8Encoding $false))
}

function Install-TerminalSetup([string]$Mode) {
    # Returns $true when the terminal is set up. The profile is written last, only if everything it needs is there.
    if (-not (Find-Pwsh)) {
        Info 'This needs PowerShell 7, which is not installed.'
        if (-not (Install-Tool ($Tools | Where-Object { $_.Key -eq 'powershell' }))) { return $false }
        Update-SessionPath
        if (-not (Find-Pwsh)) { Warn 'PowerShell 7 is installed but not visible yet. Open a new terminal and run this again.'; return $false }
        Ok 'PowerShell 7 installed'; Add-Result 'PowerShell 7' 'installed' ''
    }
    if ($Mode -eq 'ohmyposh') {
        if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { Ok 'Oh My Posh is already installed' }
        else {
            if (-not (Install-Tool $OhMyPosh)) { return $false }
            Update-SessionPath
            Ok 'Oh My Posh installed'
        }
    }
    # Each module adds something on its own, so one that cannot be installed does not stop the rest
    $script:TerminalMissing = @()
    foreach ($m in $TerminalModules) {
        Info "PowerShell module: $m"
        try {
            Invoke-WithRetry {
                # -Repository: PowerShell 7.6+ asks Microsoft's own registry (MAR) first, and its "Not Found" would end
                # the install before the PowerShell Gallery is asked
                $null = Invoke-Pwsh @"
`$ErrorActionPreference = 'Stop'
if (Get-Module -ListAvailable $m) { exit 0 }
if (Get-Command Install-PSResource -ErrorAction SilentlyContinue) { Install-PSResource $m -Repository PSGallery -Scope CurrentUser -TrustRepository -Quiet }
else { Install-Module $m -Repository PSGallery -Scope CurrentUser -Force -AllowClobber }
if (-not (Get-Module -ListAvailable $m)) { throw 'not found after installing' }
"@
            } "Install $m" 'www.powershellgallery.com'
        } catch { Warn "$m is missing: $($_.Exception.Message). Run this again later to add it."; $script:TerminalMissing += $m }
    }
    # Policies that would stop the profile from loading (this process runs with Bypass, so skip that scope)
    $policy = @(Invoke-Pwsh "foreach (`$s in 'MachinePolicy','UserPolicy','CurrentUser','LocalMachine') { `$p = Get-ExecutionPolicy -Scope `$s; if (`$p -ne 'Undefined') { `"`$p`"; break } }")[-1]
    Set-TerminalProfile (Get-PwshProfile) $Mode
    if ($policy -in 'Restricted', 'AllSigned') {
        Warn "The execution policy of PowerShell 7 is $policy, so the profile will not load."
        Add-Todo 'Terminal: allow the profile to load; run in pwsh: Set-ExecutionPolicy RemoteSigned -Scope CurrentUser'
    }
    if ($Mode -eq 'ohmyposh') {
        $nerd = $Fonts | Where-Object { $_.Key -eq 'jetbrains-nerd' }
        if (-not (Find-Font $nerd)) { $null = Add-Font $nerd }   # the icons of the prompt need it
        Add-Todo "Terminal: set the font to '$($nerd.Family)', or the icons show as boxes. Windows Terminal: Settings > Defaults > Appearance > Font face. VS Code / Cursor: terminal.integrated.fontFamily"
    }
    return $true
}

# --- Windows Terminal opens the old Windows PowerShell until its default profile is changed ---
# The id Windows Terminal gives the newest PowerShell 7 it finds. It does not always list it, so jahiz writes the
# profile itself; with the same id there is still only one when Windows Terminal finds PowerShell 7 later.
$PwshProfileId = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'

function Get-WindowsTerminalSettings {
    # settings.json of each Windows Terminal on this PC (Store, preview, unpackaged); the file itself may not exist yet
    foreach ($n in 'Microsoft.WindowsTerminal_8wekyb3d8bbwe', 'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe') {
        $d = Join-Path $env:LOCALAPPDATA "Packages\$n"
        if (Test-Path -LiteralPath $d) { Join-Path $d 'LocalState\settings.json' }
    }
    $d = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal'
    if (Test-Path -LiteralPath (Join-Path $d 'settings.json')) { Join-Path $d 'settings.json' }
}

function ConvertFrom-JsonWithComments([string]$Text) {
    # Windows PowerShell 5.1 reads neither comments nor trailing commas
    $keepStrings = [Text.RegularExpressions.MatchEvaluator]{ param($m) if ($m.Value[0] -eq '"') { $m.Value } elseif ($m.Value[0] -eq ',') { '' } else { ' ' } }
    $Text = [regex]::Replace($Text, '(?s)"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/', $keepStrings)
    $Text = [regex]::Replace($Text, '(?s)"(?:\\.|[^"\\])*"|,(?=\s*[\]}])', $keepStrings)
    return ConvertFrom-Json $Text -ErrorAction Stop
}

function Get-TerminalProfiles($Settings) {
    # "profiles" is { "list": [...] }, or the list itself in old files
    if ($Settings.profiles -is [array]) { $Settings.profiles } else { $Settings.profiles.list }
}

function Test-PwshIsDefault([string]$Path) {
    try { $j = ConvertFrom-JsonWithComments (Read-TextFile $Path) } catch { return $false }
    if (-not $j.defaultProfile) { return $false }
    $prof = Get-TerminalProfiles $j | Where-Object { $_ -and $j.defaultProfile -in $_.guid, $_.name } | Select-Object -First 1
    return [bool]($prof -and -not $prof.hidden -and
        ($prof.guid -eq $PwshProfileId -or $prof.source -eq 'Windows.Terminal.PowershellCore' -or $prof.commandline -match 'pwsh'))
}

function Edit-TerminalSettings([string]$Text) {
    # Returns the settings with PowerShell 7 as a profile and as the default. Works on the text, so comments and
    # everything else stay as they are.
    if (-not $Text.Trim()) { $Text = "{`r`n    ""`$schema"": ""https://aka.ms/terminal-profiles-schema""`r`n}`r`n" }
    $before = ConvertFrom-JsonWithComments $Text
    $exe = Find-Pwsh
    if ($exe -match '\\WindowsApps\\') { $exe = '%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe' }   # Store / msix: this path survives updates
    $command = '"commandline": ' + (ConvertTo-Json "`"$exe`"" -Compress)
    $insert = {   # after the "{" or "[" that ends at $At
        param([string]$T, [int]$At, [string]$What, [string]$Indent)
        $comma = if ((($T.Substring($At) -replace '(?s)\A(?:\s|//[^\n]*(?:\n|\z)|/\*.*?\*/)*', '') + ' ')[0] -in [char[]]'}]') { "`r`n" } else { ',' }
        $T.Insert($At, "`r`n$Indent$What$comma")
    }
    $id = [regex]::Escape($PwshProfileId)

    # 1. The profile
    $inObject = '(?:[^{}"]|"(?:\\.|[^"\\])*")*'   # anything on the same level; the braces of an id are inside its string
    $entry = [regex]::Match($Text, "(?i)\{$inObject""guid""\s*:\s*""$id""$inObject\}")
    if ($entry.Success) {
        $e = $entry.Value -replace '"hidden"\s*:\s*true', '"hidden": false'
        if ($e -notmatch '"commandline"\s*:') { $e = $e -replace '"source"\s*:\s*"[^"]*"', $command.Replace('$', '$$') }   # a profile with a source is dropped when Windows Terminal cannot find the app
        if ($e -notmatch '"commandline"\s*:') { $e = & $insert $e 1 $command '                ' }
        $Text = $Text.Remove($entry.Index, $entry.Length).Insert($entry.Index, $e)
    } elseif (@(Get-TerminalProfiles $before | Where-Object { $_.guid -eq $PwshProfileId }).Count) { throw 'its PowerShell profile could not be read' }
    else {
        $e = "{ ""guid"": ""$PwshProfileId"", ""name"": ""PowerShell"", $command, ""hidden"": false }"
        $list = [regex]::Match($Text, '(?s)"profiles"\s*:\s*(?:\[|\{.*?"list"\s*:\s*\[)')
        $profiles = [regex]::Match($Text, '"profiles"\s*:\s*\{')
        if ($list.Success) { $Text = & $insert $Text ($list.Index + $list.Length) $e '            ' }
        elseif ($profiles.Success) { $Text = & $insert $Text ($profiles.Index + $profiles.Length) """list"": [ $e ]" '        ' }
        else { $Text = & $insert $Text ([regex]::Match($Text, '(?s)\A(?:\s|//[^\n]*\n|/\*.*?\*/)*\{').Length) """profiles"": { ""list"": [ $e ] }" '    ' }
    }

    # 2. The default
    $value = """defaultProfile"": ""$PwshProfileId"""
    $pattern = [regex]'(?m)(?<=^[ \t]*|[{,][ \t]*)"defaultProfile"\s*:\s*"[^"]*"'
    if ($pattern.IsMatch($Text)) { $Text = $pattern.Replace($Text, $value, 1) }
    else { $Text = & $insert $Text ([regex]::Match($Text, '(?s)\A(?:\s|//[^\n]*\n|/\*.*?\*/)*\{').Length) $value '    ' }

    # 3. Never hand back something Windows Terminal cannot read
    $after = ConvertFrom-JsonWithComments $Text
    $mine = @(Get-TerminalProfiles $after | Where-Object { $_.guid -eq $PwshProfileId })
    if ($after.defaultProfile -ne $PwshProfileId -or $mine.Count -ne 1 -or -not $mine[0].commandline) { throw 'the file is not in the expected format' }
    $others = { param($x) @(Get-TerminalProfiles $x | Where-Object { $_ -and $_.guid -ne $PwshProfileId }) }
    if ((ConvertTo-Json @(& $others $before) -Depth 20 -Compress) -ne (ConvertTo-Json @(& $others $after) -Depth 20 -Compress)) { throw 'the other profiles would change' }
    return $Text
}

function Set-PwshAsDefault {
    foreach ($path in @(Get-WindowsTerminalSettings)) {
        if (Test-PwshIsDefault $path) { Ok 'Windows Terminal already opens PowerShell 7'; continue }
        try {
            $old = Read-TextFile $path
            $new = Edit-TerminalSettings $old
            New-Item -ItemType Directory -Force -Path (Split-Path $path) -ErrorAction Stop | Out-Null
            if ($old) {
                $backup = "$path.bak-{0:yyyyMMdd-HHmmss}" -f (Get-Date)
                Copy-Item -LiteralPath $path -Destination $backup -Force -ErrorAction Stop
                Info "Backup of the Windows Terminal settings: $backup"
                Get-ChildItem (Split-Path $path) -Filter 'settings.json.bak-*' | Sort-Object Name -Descending |
                    Select-Object -Skip 5 | Remove-Item -Force -ErrorAction SilentlyContinue
            }
            [IO.File]::WriteAllText($path, $new, (New-Object Text.UTF8Encoding $false))
            Ok 'Windows Terminal now opens PowerShell 7'
        } catch {
            Warn "The Windows Terminal settings were not changed: $($_.Exception.Message)"
            Add-Todo 'Terminal: make PowerShell 7 the default in Windows Terminal: Settings > Startup > Default profile > PowerShell'
        }
    }
    $script:Hint = "PowerShell 7 is the one called$(if (@(Get-WindowsTerminalSettings).Count) { " 'Terminal' or" }) 'PowerShell 7' in the Start menu. 'Windows PowerShell' there is still the old one."
}

# $PROFILE.CurrentUserAllHosts of PowerShell 7, without starting it
function Get-PwshProfile { return Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\profile.ps1' }

$script:Hint = ''   # which terminal to open, said at the very end
$TerminalNames = @{ suggestions = 'suggestions + autocomplete'; ohmyposh = 'suggestions + autocomplete + Oh My Posh' }

function Find-TerminalMode {
    if (-not (Find-Pwsh)) { return $null }
    try { return Get-TerminalMode (Get-PwshProfile) } catch { Warn "Could not read the PowerShell 7 profile: $($_.Exception.Message)"; return $null }
}

function Invoke-TerminalInstall([string]$Mode) {
    if (-not $Mode -or $Mode -eq 'none') { return }
    Step 'Terminal'
    try {
        if (Install-TerminalSetup $Mode) {
            Ok "Terminal set up with $($TerminalNames[$Mode])"
            if ($script:TerminalMissing.Count) { Add-Result 'Terminal' 'partly installed' "missing: $($script:TerminalMissing -join ', '); run this again to add it" }
            else { Add-Result 'Terminal' 'installed' $TerminalNames[$Mode] }
            Set-PwshAsDefault
            return
        }
    } catch { Err "Terminal: $($_.Exception.Message)" }
    Add-Result 'Terminal' 'FAILED' 'the profile was not changed; run this again'
}


# ---------------------------------------------------------------------------
# Databases (native, official installers). Edit here to add one.
#   Lines + IdFormat  one winget package per major version (like PostgreSQL.PostgreSQL.17)
#   Winget            package ids, tried in order
#   Service           Windows service name pattern (to detect it and to set Manual start)
# ---------------------------------------------------------------------------
$Databases = @(
    @{ Name = 'PostgreSQL';                 Lines = @('18', '17', '16', '15'); IdFormat = 'PostgreSQL.PostgreSQL.{0}'; Service = 'postgresql*'; Url = 'https://www.postgresql.org/download/windows/' }
    @{ Name = 'MySQL Community Server';     Winget = @('Oracle.MySQL');          Service = 'MySQL*';    Url = 'https://dev.mysql.com/downloads/mysql/' }
    @{ Name = 'MariaDB Server';             Winget = @('MariaDB.Server');        Service = 'MariaDB*';  Url = 'https://mariadb.org/download/' }
    @{ Name = 'Redis (Memurai Developer)';  Winget = @('Memurai.MemuraiDeveloper'); Service = 'Memurai*'; Url = 'https://www.memurai.com/get-memurai'
       About = 'Redis has no official Windows build; Memurai is compatible, free for development' }
    @{ Name = 'MongoDB Community Server';   Winget = @('MongoDB.Server');        Service = 'MongoDB*';  Url = 'https://www.mongodb.com/try/download/community' }
)
$DbClients = @(
    @{ Name = 'DBeaver Community  (all databases)';               Winget = @('DBeaver.DBeaver.Community', 'dbeaver.dbeaver'); Url = 'https://dbeaver.io/download/'; Program = '^DBeaver ' }
    @{ Name = 'HeidiSQL           (MySQL, MariaDB, PostgreSQL)';  Winget = @('HeidiSQL.HeidiSQL');        Url = 'https://www.heidisql.com/download.php'; Program = '^HeidiSQL' }
    @{ Name = 'pgAdmin 4          (PostgreSQL)';                  Winget = @('PostgreSQL.pgAdmin');       Url = 'https://www.pgadmin.org/download/'; Program = '^pgAdmin 4' }
    @{ Name = 'MySQL Workbench    (MySQL)';                       Winget = @('Oracle.MySQLWorkbench');    Url = 'https://dev.mysql.com/downloads/workbench/'; Program = '^MySQL Workbench' }
    @{ Name = 'MongoDB Compass    (MongoDB)';                     Winget = @('MongoDB.Compass.Full', 'MongoDB.Compass.Community'); Url = 'https://www.mongodb.com/try/download/compass'; Program = '^MongoDB ?Compass' }
    @{ Name = 'Redis Insight      (Redis)';                       Winget = @('RedisInsight.RedisInsight', 'Redis.RedisInsight'); Url = 'https://redis.io/insight/'; Program = '^Redis ?Insight' }
)

# Programs already on this PC, from the list behind Windows' "Installed apps". Read once; asking winget takes more
# than a second for each program.
$script:Programs = $null
function Find-Program([string]$Pattern) {
    if ($null -eq $script:Programs) {
        $script:Programs = @(foreach ($root in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') {
            foreach ($k in Get-ChildItem "$root\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue) {
                $n = $k.GetValue('DisplayName')
                if ($n) { [pscustomobject]@{ Name = $n; Version = "$($k.GetValue('DisplayVersion'))" } }
            }
        })
    }
    return $script:Programs | Where-Object { $_.Name -match $Pattern } | Select-Object -First 1
}

function Find-DbService([string]$Pattern) {
    try { return Get-Service -Name $Pattern -ErrorAction Stop | Select-Object -First 1 } catch { return $null }
}

function Install-Database($db) {
    if (-not $HasWinget) { Warn "winget is not available. Download $($db.Name) from $($db.Url)"; return $false }
    if ($db.Lines) {
        $lines = @()
        foreach ($l in $db.Lines) {
            if (Resolve-WingetId @($db.IdFormat -f $l)) { $lines += $l; if (-not $ChooseVersions) { break } }
        }
        if (-not $lines.Count) { Err "No winget package for $($db.Name). Download it from $($db.Url)"; return $false }
        $l = Select-Version $db.Name $lines
        if (-not $l) { $l = $lines[0] }
        $id = $db.IdFormat -f $l; $v = $null
    } else {
        $id = Resolve-WingetId $db.Winget
        if (-not $id) { Err "No winget package for $($db.Name). Download it from $($db.Url)"; return $false }
        $v = if ($ChooseVersions) { Select-Version $db.Name (Get-WingetVersions $id) }
    }
    Attention "Opening the $($db.Name) installer ($id). Choose the admin password there; this script never sees it."
    Install-WingetPackage $id $v -Interactive
    return $true
}

function Set-ServicesManual([string[]]$Names) {
    $isAdmin = $false
    try { $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) } catch {}
    if ($isAdmin) {
        foreach ($n in $Names) { & sc.exe config $n start= demand | Out-Null }
    } else {
        # One UAC prompt for all services
        $cmd = ($Names | ForEach-Object { "sc.exe config '$_' start= demand" }) -join '; '
        Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList @('-NoProfile', '-Command', $cmd)
    }
}

function Invoke-DatabaseInstall([string[]]$Names, [bool]$Manual) {
    if ($Names.Count) {
        Step 'Databases'
        foreach ($db in $Databases | Where-Object { $_.Name -in $Names }) {
            try {
                if (Install-Database $db) {
                    $svc = Find-DbService $db.Service
                    if ($svc) { Ok "$($db.Name) installed (service '$($svc.Name)')"; Add-Result $db.Name 'installed' $svc.Name }
                    else { Warn "$($db.Name) installer finished, but no service was found (cancelled, or it needs a restart)."; Add-Result $db.Name 'not detected' 'installer cancelled, or restart Windows' }
                } else { Add-Result $db.Name 'FAILED' $db.Url }
            } catch { Err "$($db.Name): $($_.Exception.Message)"; Add-Result $db.Name 'FAILED' $db.Url }
        }
    }
    if (-not $Manual) { return }
    # Save RAM/CPU: database services should not start with Windows unless you want them to
    $auto = @(Get-AutoDbServices)
    if (-not $auto.Count) { return }
    try {
        Set-ServicesManual $auto
        $still = @($auto | Where-Object { "$((Find-DbService $_).StartType)" -eq 'Automatic' })
        if ($still.Count) { Warn "Still starting with Windows (admin rights declined?): $($still -join ', ')" }
        else { Ok "$($auto -join ', '): no longer start with Windows. Start one when needed (admin terminal): net start <service>   Stop: net stop <service>" }
    } catch { Warn "Could not change the services: $($_.Exception.Message)" }
}

function Get-AutoDbServices {
    return @($Databases | ForEach-Object { Find-DbService $_.Service } | Where-Object { $_ -and "$($_.StartType)" -eq 'Automatic' } | ForEach-Object { $_.Name })
}

function Get-ShortName([string]$Label) { return ($Label -split '\s{2,}')[0] }

function Invoke-ClientInstall([string[]]$Names) {
    if (-not $Names.Count) { return }
    Step 'Database GUI clients'
    foreach ($c in $DbClients | Where-Object { (Get-ShortName $_.Name) -in $Names }) {
        $name = Get-ShortName $c.Name
        try {
            if (Install-Tool @{ Name = $name; Winget = $c.Winget; Url = $c.Url }) { Ok "$name installed"; Add-Result $name 'installed' '' }
            else { Add-Result $name 'FAILED' $c.Url }
        } catch { Err "${name}: $($_.Exception.Message)"; Add-Result $name 'FAILED' $c.Url }
    }
}


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
$summary = @()
$todo = @()      # what the user still has to do, shown at the very end
function Add-Result($name, $status, $detail) { $script:summary += [pscustomobject]@{ Tool = $name; Status = $status; Detail = $detail } }
function Add-Todo([string]$Text) { if ($script:todo -notcontains $Text) { $script:todo += $Text } }

# ---------------------------------------------------------------------------
# -DryRun: is every package id in the catalogue still available? Installs nothing.
# ---------------------------------------------------------------------------
$script:DryUnknown = 0
function Test-WingetIdExists([string]$Id) {
    # $true = exists, $false = definitely missing, $null = could not check (network / rate limit / blocked)
    if ($HasWinget) { try { return [bool](Resolve-WingetId @($Id)) } catch { $script:DryUnknown++; return $null } }
    # No winget (e.g. CI): look the manifest folder up in github.com/microsoft/winget-pkgs
    $parts = $Id.Split('.')
    $path = "manifests/$($parts[0].Substring(0,1).ToLower())/$($parts -join '/')"
    $headers = @{ 'User-Agent' = 'jahiz' }
    if ($env:GITHUB_TOKEN) { $headers.Authorization = "Bearer $env:GITHUB_TOKEN" }
    try {
        $null = Invoke-WithRetry {
            try { Invoke-RestMethod -Uri "https://api.github.com/repos/microsoft/winget-pkgs/contents/$path" -Headers $headers -TimeoutSec 30 -ErrorAction Stop }
            catch { if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { throw 'NOTFOUND' } ; throw }
        } "winget-pkgs lookup $Id" 'api.github.com'
        return $true
    } catch {
        if ("$($_.Exception.Message)" -eq 'NOTFOUND') { return $false }
        $script:DryUnknown++
        Warn "Could not check $Id ($(($_.Exception.Message -split "`n")[0]))"
        return $null
    }
}

function Invoke-DryRun {
    Step ("Dry run: package ids ({0})" -f $(if ($HasWinget) { 'winget' } else { 'winget-pkgs repository' }))
    $bad = 0
    $slots = @()
    $dryTools = @($Tools | Where-Object { -not $OnlyKeys.Count -or $_.Key -in $OnlyKeys })
    foreach ($t in $dryTools)    { if ($t.Winget) { $slots += @{ Name = $t.Name; Ids = $t.Winget } } }
    if (Test-Wanted 'terminal')  { $slots += @{ Name = $OhMyPosh.Name; Ids = $OhMyPosh.Winget } }
    if (-not $OnlyKeys.Count) {
        foreach ($e in $PhpEnvs)     { if ($e.Winget) { $slots += @{ Name = $e.Name; Ids = $e.Winget } } }
        foreach ($a in $EditorApps)  { $slots += @{ Name = $a.Name; Ids = $a.Winget } }
        foreach ($d in $Databases)   { if ($d.Winget) { $slots += @{ Name = $d.Name; Ids = $d.Winget } } }
        foreach ($c in $DbClients)   { $slots += @{ Name = ($c.Name -split '\s{2,}')[0]; Ids = $c.Winget } }
        $slots += @{ Name = 'Official PHP'; Ids = @($OfficialPhpLines | ForEach-Object { "PHP.PHP.$_" }); AllLines = $true }
        foreach ($d in $Databases)   { if ($d.Lines) { $slots += @{ Name = $d.Name; Ids = @($d.Lines | ForEach-Object { $d.IdFormat -f $_ }); AllLines = $true } } }
    }

    foreach ($slot in $slots) {
        if ($slot.AllLines) {
            # one package per version line: report each, fail only if none exists
            $res = @{}; foreach ($id in $slot.Ids) { $res[$id] = Test-WingetIdExists $id }
            $found   = @($slot.Ids | Where-Object { $res[$_] -eq $true })
            $gone    = @($slot.Ids | Where-Object { $res[$_] -eq $false })
            $unknown = @($slot.Ids | Where-Object { $null -eq $res[$_] })
            if ($found.Count) { Ok ("{0,-28} {1}" -f $slot.Name, ($found -join ', ')) }
            elseif (-not $unknown.Count) { Err ("{0,-28} none of: {1}" -f $slot.Name, ($slot.Ids -join ', ')); $bad++ }
            if ($gone.Count) { Warn ("{0,-28} not available (yet): {1}" -f $slot.Name, ($gone -join ', ')) }
            continue
        }
        $hit = $null; $allMissing = $true
        foreach ($id in $slot.Ids) {
            $x = Test-WingetIdExists $id
            if ($x -eq $true) { $hit = $id; break }
            if ($null -eq $x) { $allMissing = $false }
        }
        if ($hit) {
            $note = if ($hit -ne $slot.Ids[0]) { "  (fallback for $($slot.Ids[0]))" } else { '' }
            Ok ("{0,-28} {1}{2}" -f $slot.Name, $hit, $note)
        } elseif ($allMissing) { Err ("{0,-28} none of: {1}" -f $slot.Name, ($slot.Ids -join ', ')); $bad++ }
        else { Warn ("{0,-28} could not be checked" -f $slot.Name) }
    }

    Step 'Dry run: downloads (no winget package)'
    $urls = @(@($PhpEnvs | Where-Object { -not $OnlyKeys.Count }) + $dryTools | Where-Object { $_.Direct } | ForEach-Object { @{ Name = $_.Name; Url = $_.Direct.Url } })
    if (Test-Wanted 'fonts') { $urls += @($Fonts | ForEach-Object { @{ Name = $_.Name; Url = $_.Url } }) }
    foreach ($t in $urls) {
        $url = $t.Url
        try {
            $null = Invoke-WithRetry { Invoke-WebRequest -Uri $url -Method Head -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop } "Check $url" ([uri]$url).Host
            Ok ("{0,-28} {1}" -f $t.Name, $url)
        } catch { Err ("{0,-28} {1} not reachable" -f $t.Name, $url); $bad++ }
    }

    if (Test-Wanted 'terminal') {
        Step 'Dry run: PowerShell Gallery modules'
        foreach ($m in $TerminalModules) {
            try {
                # The feed is empty when the module does not exist
                $feed = @(Invoke-WithRetry { Invoke-RestMethod -Uri "https://www.powershellgallery.com/api/v2/FindPackagesById()?id='$m'" -TimeoutSec 30 -ErrorAction Stop } "PowerShell Gallery lookup $m" 'www.powershellgallery.com')
                if (@($feed | Where-Object { $_ }).Count) { Ok ("{0,-28} PowerShell Gallery" -f $m) }
                else { Err ("{0,-28} not found on the PowerShell Gallery" -f $m); $bad++ }
            } catch { $script:DryUnknown++; Warn ("{0,-28} could not be checked" -f $m) }
        }
    }

    Step 'Dry run: npm packages'
    foreach ($t in $dryTools | Where-Object { $_.Npm }) {
        try {
            $info = Invoke-WithRetry { Invoke-RestMethod -Uri ("https://registry.npmjs.org/{0}/latest" -f ($t.Npm -replace '/', '%2f')) -TimeoutSec 30 -ErrorAction Stop } "npm lookup $($t.Npm)" 'registry.npmjs.org'
            if ($info.deprecated) { Err ("{0,-28} {1} is DEPRECATED: {2}" -f $t.Name, $t.Npm, $info.deprecated); $bad++ }
            else { Ok ("{0,-28} {1} v{2}" -f $t.Name, $t.Npm, $info.version) }
        } catch { Err ("{0,-28} {1} not found" -f $t.Name, $t.Npm); $bad++ }
    }

    Step 'Dry run summary'
    if ($bad) { Err "$bad item(s) are not available. Nothing was installed."; exit 2 }
    if ($script:DryUnknown) { Warn "$($script:DryUnknown) lookup(s) could not be checked (network or rate limit). Nothing was installed."; exit 3 }
    Ok 'Every package is available. Nothing was installed.'
    exit 0
}

if ($DryRun) { Invoke-DryRun }

# Without winget only report, unless everything picked with -Only installs some other way
$needWinget = -not $OnlyKeys.Count -or @($Tools | Where-Object { $_.Key -in $OnlyKeys -and $_.Winget }).Count
if (-not $HasWinget -and -not $CheckOnly -and $needWinget) {
    Warn 'winget was not found. Install "App Installer" from the Microsoft Store to let this script install tools.'
    Warn 'Continuing in report-only mode.'
    $CheckOnly = $true
}

# --- 1. What is already here ------------------------------------------------
function Get-Installed {
    # Looks at everything once. Nothing here is a problem yet, so there are no warnings about missing tools.
    Step 'What is already on this PC'
    $have = @{ PhpEnvs = @{}; Tools = @{}; Fonts = @(); Editors = @{}; Databases = @{}; Clients = @(); Terminal = $null }
    $missing = @()
    foreach ($e in $PhpEnvs) {
        $r = & $e.Detect
        if ($r) { $have.PhpEnvs[$e.Key] = $r; Ok "$($e.Name) $($r.Version)  ($($r.Path))" }
    }
    if ($OnlyKeys.Count) { Info "Only: $($OnlyKeys -join ', ')" }   # Herd / Laragon are detected (Node.js goes through Herd) but not offered
    elseif (-not $have.PhpEnvs.Count) { $missing += 'Laravel Herd / Laragon' }
    foreach ($t in $Tools) {
        # With -Only, also look at what the chosen tools need
        $needed = @($Tools | Where-Object { $_.Key -in $OnlyKeys -and $_.Needs -eq $t.Key }).Count
        if ($OnlyKeys.Count -and $t.Key -notin $OnlyKeys -and -not $needed) { continue }
        $r = & $t.Detect
        if ($r) { $have.Tools[$t.Key] = $r; Ok "$($t.Name) $($r.Version)  ($($r.Path))" } else { $missing += $t.Name }
    }
    if (Test-Wanted 'fonts') {
        foreach ($f in $Fonts) { if (Find-Font $f) { $have.Fonts += $f.Key; Ok $f.Name } else { $missing += $f.Name } }
    }
    if (Test-Wanted 'terminal') {
        $have.Terminal = Find-TerminalMode
        if ($have.Terminal) { Ok "Terminal: $($TerminalNames[$have.Terminal])" } else { $missing += 'Terminal setup' }
    }
    if (-not $OnlyKeys.Count) {
        foreach ($a in $EditorApps) {
            $r = Find-EditorApp $a
            if ($r) { $have.Editors[$a.Key] = $r; Ok "$($a.Name) $($r.Version)" } else { $missing += $a.Name }
        }
        foreach ($d in $Databases) {
            $svc = Find-DbService $d.Service
            if ($svc) { $have.Databases[$d.Name] = "$($svc.Name), $($svc.StartType)"; Ok "$($d.Name)  (service $($svc.Name), $($svc.StartType))" } else { $missing += $d.Name }
        }
        foreach ($c in $DbClients) {
            $name = Get-ShortName $c.Name
            if (Find-Program $c.Program) { $have.Clients += $name; Ok $name } else { $missing += $name }
        }
    }
    if ($missing.Count) { Info "Not installed: $($missing -join ', ')" }
    if ($have.PhpEnvs.Count -gt 1) {
        Warn 'Both Herd and Laragon are installed. They can fight over which PHP is first in PATH.'
        if ($have.Tools.php) { Warn "PHP that runs now: $($have.Tools.php.Path)" }
    }
    return $have
}

# --- 2. All the questions ---------------------------------------------------
function Select-Items([string]$Question, $Items, [scriptblock]$Label, [scriptblock]$IsDefault = { $false }) {
    # One list question about the items that are not installed yet. Returns the picked items.
    $Items = @($Items)
    if (-not $Items.Count) { return }
    $labels = @($Items | ForEach-Object { & $Label $_ })
    $default = @(for ($i = 0; $i -lt $Items.Count; $i++) { if (& $IsDefault $Items[$i]) { $i } })
    foreach ($i in @(Ask-MultiChoice $Question $labels $default)) { $Items[$i] }
}
$AboutLabel = { param($x) if ($x.About) { "$($x.Name)  ($($x.About))" } else { $x.Name } }

function Get-Plan($Have) {
    $p = @{ Have = $Have; PhpEnv = ''; Tools = @(); Fonts = @(); Terminal = 'none'; PwshDefault = $false; Hint = ''; Editors = @(); Databases = @(); Clients = @(); Manual = $false; Todo = @() }
    $hasPhp = [bool]$Have.Tools.php

    if (-not $OnlyKeys.Count -and -not $Have.PhpEnvs.Count) {
        $c = Ask-Choice 'Install a PHP environment? (pick one)' @(
            'Laravel Herd   (recommended for Laravel: PHP, Composer, Laravel installer, Node via nvm)',
            'Laragon        (PHP, Apache/Nginx, MySQL in one place)',
            'Official PHP   (php.net build via winget, with Composer from getcomposer.org)',
            $(if ($hasPhp) { "Keep the PHP that is here ($($Have.Tools.php.Version))" } else { 'None' })) $(if ($hasPhp) { 4 } else { 1 })
        $p.PhpEnv = @('herd', 'laragon', 'official', '')[$c - 1]
    }
    $bundled = $Have.PhpEnvs.Count -or $p.PhpEnv -in 'herd', 'laragon'   # these bring Composer

    # Tools
    if ($OnlyKeys.Count) {
        $p.Tools = @($Tools | Where-Object { $_.Key -in $OnlyKeys -and -not $Have.Tools[$_.Key] } | ForEach-Object { $_.Key })   # naming a tool is asking for it
    } else {
        $offer = @($Tools | Where-Object {
            -not $_.Bundled -and -not $Have.Tools[$_.Key] -and ($_.Key -ne 'composer' -or (-not $bundled -and $hasPhp -and $p.PhpEnv -ne 'official'))
        })
        $p.Tools = @(Select-Items 'Install tools?' $offer $AboutLabel { param($x) -not $x.Optional } | ForEach-Object { $_.Key })
        if ($p.PhpEnv -eq 'official' -and -not $Have.Tools.composer) { $p.Tools = @('composer') + $p.Tools }
        foreach ($t in $Tools | Where-Object { $_.Key -in $p.Tools -and $_.Needs -and $_.Key -ne 'composer' }) {
            if (-not $Have.Tools[$t.Needs] -and $t.Needs -notin $p.Tools) {
                $n = $Tools | Where-Object { $_.Key -eq $t.Needs }
                Info "$($t.Name) needs $($n.Name), so it is added."
                $p.Tools += $n.Key
            }
        }
    }

    # Fonts
    if (Test-Wanted 'fonts') {
        $fontDefault = { param($x) $OnlyKeys.Count -and $x.Default }   # optional, unless asked for with -Only
        $offer = @($Fonts | Where-Object { $_.Key -notin $Have.Fonts })
        $p.Fonts = @(Select-Items 'Install fonts?' $offer $AboutLabel $fontDefault | ForEach-Object { $_.Key })
    }

    # Terminal: asked when it is not set up yet, or when it was asked for by name
    if ($Terminal) { $p.Terminal = $Terminal }
    elseif ((Test-Wanted 'terminal') -and ($OnlyKeys.Count -or -not $Have.Terminal)) {
        # Changes the profile, so the default is to leave it alone (unless the terminal was asked for with -Only)
        $default = if ($OnlyKeys.Count -and -not $Have.Terminal) { 1 } else { 3 }
        $plus = if ((Find-Pwsh) -or 'powershell' -in $p.Tools) { '' } else { '; also installs PowerShell 7' }
        $c = Ask-Choice "Set up the terminal (PowerShell 7)?$(if (@(Get-WindowsTerminalSettings).Count) { ' Windows Terminal will then open PowerShell 7 instead of the old one.' })" @(
            "Suggestions + autocomplete   (suggestions while typing, Tab menu, git branch in the prompt$plus)",
            'The same + Oh My Posh        (styled prompt; also installs a font with icons, 128 MB)',
            'Leave it as it is') $default
        $p.Terminal = @('suggestions', 'ohmyposh', 'none')[$c - 1]
    }
    # Set up earlier, but Windows Terminal still opens the old one
    if ($Have.Terminal -and $p.Terminal -eq 'none' -and -not $Terminal -and ($OnlyKeys.Count -or -not $Yes) -and
        @(Get-WindowsTerminalSettings | Where-Object { -not (Test-PwshIsDefault $_) }).Count) {
        $p.PwshDefault = Ask-YesNo 'Windows Terminal still opens the old Windows PowerShell. Make it open PowerShell 7?' $true
    }
    if ($p.Terminal -eq 'ohmyposh' -and 'jetbrains-nerd' -notin $Have.Fonts) { $p.Fonts = @($p.Fonts | Where-Object { $_ -ne 'jetbrains-nerd' }) }   # installed with the terminal

    if (-not $OnlyKeys.Count) {
        $p.Editors = @(Select-Items 'Install editors?' @($EditorApps | Where-Object { -not $Have.Editors[$_.Key] }) $AboutLabel | ForEach-Object { $_.Key })
        $p.Databases = @(Select-Items 'Install database servers? (native, official installers)' @($Databases | Where-Object { -not $Have.Databases[$_.Name] }) $AboutLabel | ForEach-Object { $_.Name })
        $p.Clients = @(Select-Items 'Install database GUI clients?' @($DbClients | Where-Object { (Get-ShortName $_.Name) -notin $Have.Clients }) { param($x) $x.Name } | ForEach-Object { Get-ShortName $_.Name })
        if ($p.Databases.Count -or @(Get-AutoDbServices).Count) {
            $p.Manual = Ask-YesNo 'Database services start with Windows and use memory all the time. Start them only when you work instead?' $true
        }
    }
    return $p
}

function Get-PlanNames($Plan) {
    # Names of everything the plan installs, in the order it happens
    if ($Plan.PhpEnv -eq 'official') { 'PHP (official)' } elseif ($Plan.PhpEnv) { ($PhpEnvs | Where-Object { $_.Key -eq $Plan.PhpEnv }).Name }
    $Plan.Databases
    ($Tools | Where-Object { $_.Key -in $Plan.Tools }).Name
    ($Fonts | Where-Object { $_.Key -in $Plan.Fonts }).Name
    if ($Plan.Terminal -notin '', 'none') { "Terminal ($($TerminalNames[$Plan.Terminal]))" }
    if ($Plan.PwshDefault) { 'PowerShell 7 as the default in Windows Terminal' }
    ($EditorApps | Where-Object { $_.Key -in $Plan.Editors }).Name
    $Plan.Clients
}

function Show-Plan($Plan) {
    $names = @(Get-PlanNames $Plan | Where-Object { $_ })
    if (-not $names.Count) { Info 'Nothing to install.'; return }
    Step 'Ready to install'
    Info ($names -join ', ')
    if ($Plan.PhpEnv -eq 'herd')    { Attention "Herd: answer the Windows Defender question of its installer, then finish the setup in Herd's own window." }
    if ($Plan.PhpEnv -eq 'laragon') { Attention 'Laragon: add it to PATH from its menu when this script asks.' }
    if ($Plan.Databases.Count)      { Attention "$($Plan.Databases -join ', '): choose the admin password in the setup window of each one." }
    if ($Plan.PhpEnv -in 'herd', 'laragon' -or $Plan.Databases.Count) { Info 'These come first. After them, only Windows itself may ask for permission (UAC) for some installers.' }
    else { Info 'Nothing will be asked after this; only Windows itself may ask for permission (UAC) for some installers.' }
}

# --- 3. Installing ----------------------------------------------------------
function Invoke-PhpEnvInstall([string]$Key) {
    if (-not $Key) { return }
    Step 'PHP environment'
    if ($Key -eq 'official') {
        try {
            if (Install-OfficialPhp) {
                Update-SessionPath
                $r = Get-CmdVersion php
                if ($r) { Ok "PHP $($r.Version) installed"; Add-Result 'PHP (official)' 'installed' $r.Version }
                else { Info 'PHP installed (open a new terminal to use it).'; Add-Result 'PHP (official)' 'installed (new terminal)' '' }
            } else { Add-Result 'PHP (official)' 'FAILED' 'https://windows.php.net/download/' }
        } catch { Err "PHP: $($_.Exception.Message)"; Add-Result 'PHP (official)' 'FAILED' 'https://windows.php.net/download/' }
        return
    }
    $e = $PhpEnvs | Where-Object { $_.Key -eq $Key }
    try {
        if (-not (Install-Tool $e)) { Add-Result $e.Name 'FAILED' $e.Url; return }
        Update-SessionPath
        $r = & $e.Detect
        if (-not $r) { Warn "$($e.Name) installed but not detected yet."; Add-Result $e.Name 'installed (open it once)' ''; return }
        Ok "$($e.Name) installed"
        $Plan.Have.PhpEnvs[$e.Key] = $r
        Add-Result $e.Name 'installed' $r.Path
        # The installer is done. Now wait for the app's own first-run setup.
        if ($e.Key -eq 'herd')    { $null = Wait-HerdReady }
        if ($e.Key -eq 'laragon') { Wait-LaragonReady $r.Path }
    } catch { Err "$($e.Name): $($_.Exception.Message)"; Add-Result $e.Name 'FAILED' $e.Url }
}

function Invoke-ToolInstall($Plan) {
    $useHerd = [bool]$Plan.Have.PhpEnvs.herd
    if ($Plan.Tools.Count) { Step 'Tools' }
    foreach ($t in $Tools | Where-Object { $_.Key -in $Plan.Tools }) {
        # It may have arrived with something installed a moment ago (Herd brings Node.js)
        $r = & $t.Detect
        if ($r) { Ok "$($t.Name) $($r.Version)  ($($r.Path))"; Add-Result $t.Name 'installed' $r.Version; continue }
        if ($t.Needs) {
            $n = $Tools | Where-Object { $_.Key -eq $t.Needs }
            if (-not (& $n.Detect)) { Warn "$($t.Name) not installed: it needs $($n.Name) first."; Add-Result $t.Name 'MISSING' "install $($n.Name) first, then run this again"; continue }
        }
        try {
            # Herd ships nvm: install Node through Herd instead of a separate Node.js
            $ok = if ($t.Key -eq 'node' -and $useHerd -and (Test-HerdCli)) { Install-NodeWithHerd } else { Install-Tool $t }
            if (-not $ok) { Add-Result $t.Name 'FAILED' $t.Url; continue }
            Update-SessionPath
            $r = & $t.Detect
            if ($r) { Ok "$($t.Name) $($r.Version) installed and verified"; Add-Result $t.Name 'installed' $r.Version }
            else { Info "$($t.Name) installed (open a new terminal to use it)."; Add-Result $t.Name 'installed (new terminal)' '' }
            if ($t.Todo) { Add-Todo "$($t.Name): $($t.Todo)" }
        } catch { Err "$($t.Name): $($_.Exception.Message)"; Add-Result $t.Name 'FAILED' $t.Url }
    }
}

function Add-PresentResults($Plan) {
    # Summary lines for what was here before, and for PHP / Composer, which come with the PHP environment
    $have = $Plan.Have
    foreach ($e in $PhpEnvs) { if ($have.PhpEnvs[$e.Key] -and -not ($summary | Where-Object { $_.Tool -eq $e.Name })) { Add-Result $e.Name 'present' $have.PhpEnvs[$e.Key].Version } }
    foreach ($t in $Tools) {
        if ($have.Tools[$t.Key]) { Add-Result $t.Name 'present' $have.Tools[$t.Key].Version; continue }
        if ($OnlyKeys.Count -or $t.Key -notin 'php', 'composer' -or ($summary | Where-Object { $_.Tool -in $t.Name, "$($t.Name) (official)" })) { continue }
        $r = & $t.Detect
        $app = if ($have.PhpEnvs.herd) { 'Herd' } elseif ($have.PhpEnvs.laragon) { 'Laragon' } else { '' }
        if ($r) { Add-Result $t.Name 'installed' "$($r.Version)$(if ($app) { ", with $app" })" }
        elseif ($app) { Add-Result $t.Name 'MISSING' "open $app and finish its setup, then open a new terminal" }
        elseif ($CheckOnly) { Add-Result $t.Name 'MISSING' $(if ($t.Url) { $t.Url } else { 'comes with Herd / Laragon / official PHP' }) }
        else { Add-Result $t.Name 'skipped' 'no PHP environment chosen' }
    }
    foreach ($f in $Fonts) { if ($f.Key -in $have.Fonts) { Add-Result $f.Name 'present' '' } }
    if ($have.Terminal -and -not ($summary | Where-Object { $_.Tool -eq 'Terminal' })) { Add-Result 'Terminal' 'present' $TerminalNames[$have.Terminal] }
    foreach ($a in $EditorApps) { if ($have.Editors[$a.Key]) { Add-Result $a.Name 'present' $have.Editors[$a.Key].Version } }
    foreach ($d in $Databases)  { if ($have.Databases[$d.Name]) { Add-Result $d.Name 'present' $have.Databases[$d.Name] } }
    foreach ($c in $have.Clients) { Add-Result $c 'present' '' }
}

function Add-MissingResults($Have) {
    # -CheckOnly: also list what is not installed
    foreach ($t in $Tools) {
        if ($Have.Tools[$t.Key] -or ($summary | Where-Object { $_.Tool -eq $t.Name }) -or ($OnlyKeys.Count -and $t.Key -notin $OnlyKeys)) { continue }
        Add-Result $t.Name $(if ($t.Optional -and -not $OnlyKeys.Count) { 'not installed' } else { 'MISSING' }) $(if ($t.Url) { $t.Url } else { "npm i -g $($t.Npm)" })
    }
    # A font that is just another choice is not something missing
    if ('fonts' -in $OnlyKeys) { foreach ($f in $Fonts) { if ($f.Key -notin $Have.Fonts) { Add-Result $f.Name $(if ($f.Default) { 'MISSING' } else { 'not installed' }) $f.Url } } }
    if ('terminal' -in $OnlyKeys -and -not $Have.Terminal) { Add-Result 'Terminal' 'MISSING' 'run with -Only terminal' }
}

# --- Main flow --------------------------------------------------------------
if (-not $Plan) {
    $have = Get-Installed
    if ($CheckOnly) { $Plan = @{ Have = $have; Todo = @() } }
    else {
        $Plan = Get-Plan $have
        Show-Plan $Plan
        if ($PlanOnly) { return $Plan }
        if (@(Get-PlanNames $Plan | Where-Object { $_ }).Count -and -not (Ask-YesNo 'Start now?' $true)) { Info 'Nothing was installed.'; exit 0 }
    }
}
if ($PlanOnly) { return $Plan }

if (-not $CheckOnly) {
    # What needs the user comes first; the rest runs by itself
    Invoke-PhpEnvInstall $Plan.PhpEnv
    if (-not $OnlyKeys.Count -and $Plan.Have.PhpEnvs.herd) { Set-HerdPhpVersions }
    Invoke-DatabaseInstall $Plan.Databases $Plan.Manual
    Invoke-ToolInstall $Plan
    Invoke-FontInstall $Plan.Fonts
    Invoke-TerminalInstall $Plan.Terminal
    if ($Plan.PwshDefault) { Step 'Terminal'; Set-PwshAsDefault }
    Invoke-EditorInstall $Plan.Editors
    Invoke-ClientInstall $Plan.Clients
    Update-SessionPath
}
Add-PresentResults $Plan
if ($CheckOnly) { Add-MissingResults $Plan.Have }

# --- Summary ---------------------------------------------------------------
Step 'Summary'
$summary | Format-Table -AutoSize | Out-String -Width 200 | ForEach-Object { Log $_.TrimEnd() 'White' }
$problems = @($summary | Where-Object { $_.Status -cmatch '^(FAILED|MISSING|partly|not detected)|open it once' })
foreach ($x in $problems) {
    $what = switch -Regex ($x.Status) { '^FAILED' { "did not install. Run this again, or get it here: $($x.Detail)" } '^MISSING' { "missing: $($x.Detail)" } 'open it once' { 'open it once, then run this again' } default { "$($x.Status): $($x.Detail)" } }
    Add-Todo "$($x.Tool) $what"
}
$Plan.Hint = $script:Hint
$Plan.Todo = @($todo)   # jahiz.ps1 shows these again at the very end
if ($PSBoundParameters.ContainsKey('Plan')) { }   # jahiz.ps1 shows them, together with the ones of the editor tool
elseif ($todo.Count) {
    Log "`nStill to do:" 'Yellow'
    foreach ($t in $todo) { Log "  - $t" 'Yellow' }
} elseif (-not $CheckOnly) { Log "`nEverything you chose is ready." 'Green' }
Log "`nLog file: $LogFile" 'DarkGray'
if (-not $CheckOnly -and -not $PSBoundParameters.ContainsKey('Plan')) { Log ("Open a new terminal so every new tool is on PATH. $script:Hint".Trim()) 'Cyan' }

if ($problems.Count -and ($OnlyKeys.Count -or -not $CheckOnly)) { exit 1 }
if ($OnlyKeys.Count -or -not $CheckOnly) { exit 0 }   # what was not chosen is not a problem
$ready = [bool](Get-Command php -ErrorAction SilentlyContinue) -and [bool](Get-Command node -ErrorAction SilentlyContinue)
if ($ready) { exit 0 } else { exit 1 }
