#!/usr/bin/env bash
#
# jahiz.sh  (jahiz for Linux and macOS)
# Sets up a dev machine for Laravel + NestJS (PHP / TypeScript): dev tools, fonts, terminal, editors,
# databases, then the extensions and settings of VS Code / Cursor. The Windows version is jahiz.ps1.
#
#   bash -c "$(curl -fsSL https://github.com/Eslam-Nazer/jahiz/releases/latest/download/jahiz.sh)"
#
# How a run goes: it looks at what is installed, asks everything up front, then installs without asking again.
# Installed tools are not offered. It is safe to run again: what is there already is skipped.
#
# Run "bash jahiz.sh --help" for the options.
#
# For maintainers: this has to run on the bash 3.2 that comes with macOS, so no associative arrays, mapfile or ${x,,}.
# Everything is inside functions and "main" is the last line, so a download that is cut off runs nothing.

# Bumped by build/bump-version.ps1; must match the git tag (vX.Y.Z) on release.
JAHIZ_VERSION='0.5.2'

usage() {
    cat <<'EOF'
jahiz: set up a Laravel + NestJS dev machine (Linux and macOS)

Usage: bash jahiz.sh [options]

  --yes              accept every default and ask nothing (optional tools are skipped)
  --only LIST        install just these and skip the rest, e.g. --only git,node,fonts
                     (php, composer, git, node, nest, docker, fonts, terminal)
  --terminal MODE    suggestions | ohmyposh | none
  --target EDITOR    cursor | code | both
  --source SOURCE    phpstorm | vscode | recommended | author   (where the editor settings come from)
  --skip-env         only set up the editor
  --skip-editor      only install the tools
  --check-only       show what is installed and what is missing; change nothing
  --dry-run          check that every package and extension is still available; change nothing
  --restore          put back editor settings from a backup made by jahiz
  --version          print the version
  --help             this text

Exit code: 0 = fine, 1 = something failed or is missing. With --dry-run: 2 = something is not available any more,
3 = some lookups could not be checked.
EOF
}

# ---------------------------------------------------------------------------
# Catalogue. Edit here to change what is installed.
# ---------------------------------------------------------------------------
PHP_NEW_VERSIONS='8.5 8.4'              # from php.new (Linux), newest first
PHP_BREW='php'                          # Homebrew formula (macOS)
NVM_VERSION='v0.42.0'
NVM_SHA256='0c41bdc6d7fb9aa87d07a6e2dbac8584bc0ef76d59a2bfab625a83fe36917b80'   # install.sh of that tag

# Same files and checksums as env/jahiz-env.ps1 (change both together)
FONT_MONO_NAME='JetBrains Mono 2.304'
FONT_MONO_URL='https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip'
FONT_MONO_SHA='6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf'
FONT_NERD_NAME='JetBrainsMono Nerd Font 3.5.1'
FONT_NERD_URL='https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/JetBrainsMono.zip'
FONT_NERD_SHA='fab782a66f7d3019da64f6572db9fc5d3a4bcb19f9fa13e2d8a62e3693d6396e'

# Extensions, one per line:  role | name | ids in order of preference
# role: - (always), docker (only with Docker), keymap / icons / newfile / theme (used by the settings step)
EXTENSIONS='
-|PHP IntelliSense (Intelephense)|bmewburn.vscode-intelephense-client
-|Laravel (official)|laravel.vscode-laravel
-|Laravel Blade|onecentlin.laravel-blade
-|Laravel Pint|open-southeners.laravel-pint
-|PHP Debug (Xdebug)|xdebug.php-debug
-|PHP Namespace Resolver|MehediDracula.php-namespace-resolver
-|PHP DocBlocker|neilbrayfield.php-docblocker
-|PHPUnit runner|calebporzio.better-phpunit recca0120.vscode-phpunit
-|ESLint|dbaeumer.vscode-eslint
-|Prettier|esbenp.prettier-vscode
-|NestJS snippets|ashinzekene.nestjs imgildev.vscode-nestjs-snippets-extension
-|Jest|Orta.vscode-jest
-|Pretty TypeScript Errors|yoavbls.pretty-ts-errors
-|Path IntelliSense|christian-kohler.path-intellisense
-|npm IntelliSense|christian-kohler.npm-intellisense
-|Vue (Volar)|Vue.volar
-|Tailwind CSS IntelliSense|bradlc.vscode-tailwindcss
docker|Docker / Containers|ms-azuretools.vscode-containers ms-azuretools.vscode-docker docker.docker
-|GitLens|eamodio.gitlens
-|DotENV|mikestead.dotenv
-|EditorConfig|EditorConfig.EditorConfig
-|Error Lens|usernamehw.errorlens
-|REST Client|humao.rest-client
keymap|PhpStorm / IntelliJ keymap|k--kato.intellij-idea-keybindings
icons|JetBrains-style file icons|chadalen.vscode-jetbrains-icon-theme PKief.material-icon-theme
newfile|New file at any path|patbenatar.advanced-new-file sleistner.vscode-fileutils
-|Claude Code|anthropic.claude-code
'
DB_EXTENSIONS_1='-|Database Client|cweijan.vscode-database-client2'
DB_EXTENSIONS_2='-|SQLTools|mtxr.sqltools
-|SQLTools PostgreSQL|mtxr.sqltools-driver-pg
-|SQLTools MySQL / MariaDB|mtxr.sqltools-driver-mysql'
DB_EXTENSIONS_3='-|MongoDB for VS Code|mongodb.mongodb-vscode'
THEME_EXTENSIONS='theme|Theme poimandres|pmndrs.pmndrs
theme|Theme darcula|rokoroku.vscode-theme-darcula'

# ---------------------------------------------------------------------------
# Output and log
# ---------------------------------------------------------------------------
setup_output() {
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
        C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_GRAY=$'\033[90m'; C_BOLD=$'\033[1m'; C_OFF=$'\033[0m'
    else
        C_CYAN=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_GRAY=''; C_BOLD=''; C_OFF=''
    fi
}
setup_log() {
    if [ "$OS" = mac ]; then LOG_DIR="$HOME/Library/Logs/jahiz"; else LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/jahiz"; fi
    mkdir -p "$LOG_DIR" || { echo "jahiz: cannot write to $LOG_DIR" >&2; exit 1; }
    LOG_FILE="$LOG_DIR/jahiz-$(date +%Y%m%d-%H%M%S).log"
    : >"$LOG_FILE"
    # keep the 10 newest logs
    ls -1t "$LOG_DIR"/jahiz-*.log 2>/dev/null | tail -n +11 | while IFS= read -r f; do rm -f "$f"; done
}
say()  { printf '%s%s%s\n' "${2:-}" "$1" "$C_OFF"; printf '[%s] %s\n' "$(date +%H:%M:%S)" "$1" >>"$LOG_FILE"; }
step() { say ''; say "==> $1" "$C_CYAN"; }
ok()   { say "  [OK]   $1" "$C_GREEN"; }
info() { say "  [..]   $1" "$C_GRAY"; }
warn() { say "  [WARN] $1" "$C_YELLOW"; }
err()  { say "  [FAIL] $1" "$C_RED"; }
die()  { err "$1"; exit 1; }

# Summary: FAILED and NEXT are shown at the end
RESULTS=(); FAILED=(); NEXT=()
result_ok()   { ok "$1"; RESULTS+=("$1"); }
result_fail() { err "$1"; FAILED+=("$1"); }
next_step()   { NEXT+=("$1"); }

cleanup() {
    stop_ticker
    [ -n "${SUDO_LOOP:-}" ] && kill "$SUDO_LOOP" 2>/dev/null
    [ -n "${TMP:-}" ] && rm -rf "$TMP"
}
on_interrupt() { printf '\n'; warn 'Stopped. Run jahiz again to continue: what is installed already is skipped.'; exit 130; }

# While a long command runs, show that it is still going (only on a real terminal)
start_ticker() {
    TICKER=''
    [ -t 1 ] || return 0
    ( s=0; while sleep 5; do s=$((s + 5)); printf '\r         still working... %ds ' "$s"; done ) &
    TICKER=$!
}
stop_ticker() {
    [ -n "${TICKER:-}" ] || return 0
    kill "$TICKER" 2>/dev/null; wait "$TICKER" 2>/dev/null
    TICKER=''; printf '\r\033[K'
}

# run "What it does" command...   output goes to the log; the last lines are shown when it fails
run() {
    local what=$1 rc start; shift
    info "$what"
    printf '$ %s\n' "$*" >>"$LOG_FILE"
    start=$(wc -l <"$LOG_FILE")
    start_ticker
    "$@" >>"$LOG_FILE" 2>&1 </dev/null; rc=$?
    stop_ticker
    if [ $rc -ne 0 ]; then
        warn "$what: failed (exit code $rc). Last lines:"
        tail -n +"$((start + 1))" "$LOG_FILE" | grep -v '^\[' | tail -n 8 | sed 's/^/         /'
    fi
    return $rc
}

online() { curl -sS -o /dev/null --max-time 8 "https://$1" 2>/dev/null; }
wait_online() {
    online "$1" && return 0
    # Another site answers: this one is down or blocked, and waiting for the internet would never end
    if [ "$1" != github.com ] && online github.com; then return 0; fi
    warn "No connection to $1. Waiting for the internet to come back (Ctrl+C to stop)..."
    while ! online "$1"; do sleep 10; done
    ok 'Back online'
}
# retry HOST command...   3 tries, waiting for the internet in between
retry() {
    local host=$1 i; shift
    for i in 1 2 3; do
        "$@" && return 0
        [ $i -lt 3 ] || break
        wait_online "$host"; sleep $((i * 3))
    done
    return 1
}
download() { curl -fsSL --connect-timeout 20 --retry 3 -o "$2" "$1"; }   # download URL FILE
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
# fetch_checked HOST URL FILE SHA256
fetch_checked() {
    retry "$1" run "Downloading ${2##*/}" download "$2" "$3" || return 1
    [ "$(sha256 "$3")" = "$4" ] && return 0
    warn "${2##*/} does not match its expected checksum; not using it."
    rm -f "$3"; return 1
}

# ---------------------------------------------------------------------------
# Questions. Answers are read from the terminal, also when the script itself comes through a pipe.
# ---------------------------------------------------------------------------
setup_input() {
    [ -n "$YES" ] && return 0
    if [ -t 0 ]; then exec 3<&0
    elif ( : </dev/tty ) 2>/dev/null; then exec 3</dev/tty
    else die 'There is no terminal to ask questions in. Run it in a terminal, or add --yes to accept the defaults.'
    fi
}
read_answer() {
    printf '%s ' "$1"
    IFS= read -r REPLY <&3 || { printf '\n'; die 'Input was closed; nothing was installed.'; }
    REPLY=$(printf '%s' "$REPLY" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
}
# ask_choice DEFAULT "Question" option...   -> CHOICE (1-based)
ask_choice() {
    local def=$1 q=$2 i=0 o; shift 2
    CHOICE=$def
    [ -n "$YES" ] && return 0
    printf '\n%s%s%s\n' "$C_CYAN" "$q" "$C_OFF"
    for o in "$@"; do i=$((i + 1)); printf '  %d) %s\n' "$i" "$o"; done
    while :; do
        read_answer "Choose 1-$# [Enter = $def]:"
        case $REPLY in
            '') return 0 ;;
            *[!0-9]*) continue ;;
        esac
        if [ "${#REPLY}" -le 3 ] && [ "$REPLY" -ge 1 ] && [ "$REPLY" -le $# ]; then CHOICE=$REPLY; return 0; fi
    done
}
# ask_multi all|none "Question" option...   -> PICKED (" 1 3 ", 1-based). Enter = the default, 0 = none
ask_multi() {
    local def=$1 q=$2 i=0 o n bad all=' '; shift 2
    for o in "$@"; do i=$((i + 1)); all="$all$i "; done
    if [ "$def" = all ]; then PICKED=$all; else PICKED=' '; fi
    [ -n "$YES" ] && return 0
    printf '\n%s%s%s\n' "$C_CYAN" "$q" "$C_OFF"
    i=0; for o in "$@"; do i=$((i + 1)); printf '  %d) %s\n' "$i" "$o"; done
    while :; do
        if [ "$def" = all ]; then printf 'Enter = all, 0 = none, or numbers such as 1,3: '; else printf 'Enter = none, or numbers such as 1,3: '; fi
        IFS= read -r REPLY <&3 || { printf '\n'; die 'Input was closed; nothing was installed.'; }
        REPLY=$(printf '%s' "$REPLY" | tr ',\t' '  ')
        case $REPLY in *[!0-9\ ]*) echo '  Please use numbers from the list.'; continue ;; esac
        [ -z "${REPLY// /}" ] && return 0
        [ "${REPLY// /}" = 0 ] && { PICKED=' '; return 0; }
        o=' '; bad=''
        for n in $REPLY; do
            if [ "${#n}" -le 3 ] && [ "$n" -ge 1 ] && [ "$n" -le $# ]; then o="$o$n "; else bad=1; fi
        done
        [ -n "$bad" ] && { echo '  Please use numbers from the list.'; continue; }
        PICKED=$o; return 0
    done
}
is_picked() { case $PICKED in *" $1 "*) return 0 ;; esac; return 1; }

# ---------------------------------------------------------------------------
# The machine
# ---------------------------------------------------------------------------
detect_system() {
    ARCH=$(uname -m); case $ARCH in aarch64) ARCH=arm64 ;; amd64) ARCH=x86_64 ;; esac
    WSL=''; FAMILY=none; DISTRO=''
    case $(uname -s) in
        Darwin) OS=mac; FAMILY=brew; DISTRO="macOS $(sw_vers -productVersion 2>/dev/null)" ;;
        Linux)
            OS=linux
            grep -qi microsoft /proc/version 2>/dev/null && WSL=1
            local id='' like=''
            if [ -r /etc/os-release ]; then
                id=$(. /etc/os-release; echo "${ID:-}"); like=$(. /etc/os-release; echo "${ID_LIKE:-}"); DISTRO=$(. /etc/os-release; echo "${PRETTY_NAME:-Linux}")
            fi
            DISTRO_ID=$id
            # image-based systems (Silverblue, Bazzite...) have dnf but cannot install packages with it
            if [ ! -e /run/ostree-booted ]; then
                case " $id $like " in
                    *' debian '*|*' ubuntu '*) command -v apt-get >/dev/null 2>&1 && FAMILY=apt ;;
                    *' fedora '*) command -v dnf >/dev/null 2>&1 && FAMILY=dnf ;;
                    *' arch '*) command -v pacman >/dev/null 2>&1 && FAMILY=pacman ;;
                esac
            fi ;;
        *) echo 'jahiz.sh is for Linux and macOS. On Windows use jahiz.bat.' >&2; exit 1 ;;
    esac
    if [ "$OS" = mac ]; then HERD_BIN="$HOME/Library/Application Support/Herd/bin"; else HERD_BIN=''; fi
    PHP_NEW_BIN="$HOME/.config/herd-lite/bin"
    if [ "$(id -u)" = 0 ]; then
        [ -n "${SUDO_USER:-}" ] && { echo 'Run jahiz without sudo: it asks for your password itself when it needs it.' >&2; exit 1; }
        [ "$OS" = mac ] && { echo 'Run jahiz as your normal user, not as root.' >&2; exit 1; }
    fi
}

add_path() { case ":$PATH:" in *":$1:"*) ;; *) [ -d "$1" ] && PATH="$1:$PATH" ;; esac; }
# Make tools that were just installed visible to this run
refresh_path() {
    local d
    if [ "$OS" = mac ]; then
        for d in /usr/local/bin /opt/homebrew/sbin /opt/homebrew/bin; do add_path "$d"; done
        add_path "$HERD_BIN"
    fi
    add_path "$PHP_NEW_BIN"; add_path "$HOME/.local/bin"
    [ -d "$PHP_NEW_BIN" ] && export PHP_INI_SCAN_DIR="$PHP_NEW_BIN:${PHP_INI_SCAN_DIR:-}"
    export PATH
    [ -n "${NVM_DIR:-}" ] || { [ "$OS" = mac ] && [ -s "$HOME/Library/Application Support/Herd/config/nvm/nvm.sh" ] && export NVM_DIR="$HOME/Library/Application Support/Herd/config/nvm"; }
    [ -n "${NVM_DIR:-}" ] || export NVM_DIR="$HOME/.nvm"
    if [ -s "$NVM_DIR/nvm.sh" ] && ! has node; then
        . "$NVM_DIR/nvm.sh" --no-use >/dev/null 2>&1
        nvm use default >/dev/null 2>&1 || nvm use node >/dev/null 2>&1
    fi
    hash -r
    return 0
}

# has COMMAND: installed here for real (not a Windows program seen from WSL, not Apple's "install me" stand-in)
has() {
    local p; p=$(command -v "$1" 2>/dev/null) || return 1
    case $p in
        /mnt/[a-z]/*) [ -n "$WSL" ] && return 1 ;;
        /usr/bin/git|/usr/bin/python3) [ "$OS" = mac ] && { xcode-select -p >/dev/null 2>&1 || return 1; } ;;
    esac
    return 0
}
version_of() { "$@" 2>/dev/null </dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1; }
mac_app() { [ -d "/Applications/$1.app" ] || [ -d "$HOME/Applications/$1.app" ]; }
font_there() {
    local d
    for d in "$HOME/Library/Fonts" /Library/Fonts "$HOME/.local/share/fonts" "$HOME/.fonts" /usr/share/fonts /usr/local/share/fonts; do
        [ -d "$d" ] && [ -n "$(find "$d" -name "$1" 2>/dev/null | head -n 1)" ] && return 0
    done
    return 1
}
docker_there() { has docker || { [ "$OS" = mac ] && mac_app Docker; }; }

editor_cli() {   # editor_cli code|cursor  -> path of its command line tool
    local app base c
    [ -n "$WSL" ] && return 1
    if has "$1"; then command -v "$1"; return 0; fi
    [ "$OS" = mac ] || return 1
    for base in /Applications "$HOME/Applications"; do
        for app in 'Visual Studio Code' 'Cursor' 'Grok Build'; do
            case "$1:$app" in code:Cursor|code:Grok*|cursor:Visual*) continue ;; esac
            for c in cursor code; do
                [ "$1:$c" = code:cursor ] && continue
                [ -x "$base/$app.app/Contents/Resources/app/bin/$c" ] && { echo "$base/$app.app/Contents/Resources/app/bin/$c"; return 0; }
            done
        done
    done
    return 1
}
editor_label() { if [ "$1" = code ]; then echo 'VS Code'; else echo 'Cursor (now Grok Build)'; fi; }
editor_user_dir() {
    local n=Code; [ "$1" = cursor ] && n=Cursor
    if [ "$OS" = mac ]; then echo "$HOME/Library/Application Support/$n/User"; else echo "${XDG_CONFIG_HOME:-$HOME/.config}/$n/User"; fi
}
editor_ext_dir() { if [ "$1" = code ]; then echo "$HOME/.vscode/extensions"; else echo "$HOME/.cursor/extensions"; fi; }
phpstorm_dir() {   # newest PhpStorm settings folder
    local root
    if [ "$OS" = mac ]; then root="$HOME/Library/Application Support/JetBrains"; else root="${XDG_CONFIG_HOME:-$HOME/.config}/JetBrains"; fi
    find "$root" -maxdepth 1 -type d -name 'PhpStorm[0-9]*' ! -name '*-backup' 2>/dev/null | sort | tail -n 1
}
phpstorm_there() {
    if [ "$OS" = mac ]; then mac_app PhpStorm; else has phpstorm || [ -x "$HOME/.local/opt/PhpStorm/bin/phpstorm" ] || [ -d "$HOME/.local/share/JetBrains/Toolbox/apps/phpstorm" ]; fi
}

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }
apt_get() { as_root env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=300 "$@"; }

pkg_refresh() {   # once per run
    [ -n "${PKG_FRESH:-}" ] && return 0
    case $FAMILY in
        apt)    run 'Refreshing the package list' apt_get update || warn 'Some package sources did not answer; trying with what is there.' ;;
        # a partial upgrade breaks Arch, so the list is only refreshed together with the system
        pacman) run 'Updating the system (Arch needs this before installing)' as_root pacman -Syu --noconfirm || return 1 ;;
        brew)   run 'Refreshing Homebrew' brew update || true ;;
    esac
    PKG_FRESH=1
}
install_packages() {
    case $FAMILY in
        apt)    apt_get install -y "$@" ;;
        dnf)    as_root dnf install -y "$@" ;;
        pacman) as_root pacman -S --needed --noconfirm "$@" ;;
        *)      echo "jahiz cannot install packages on ${DISTRO:-this system}: $*"; return 1 ;;
    esac
}
# pkg "Name" package...
pkg() {
    local name=$1 host=github.com; shift
    pkg_refresh || return 1
    retry $host run "Installing $name" install_packages "$@"
}
# Homebrew asks for a password itself for a few apps, so its output stays visible
brew_install() {   # brew_install "Name" [--cask] formula
    local name=$1; shift
    pkg_refresh
    info "Installing $name (Homebrew)"
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 retry github.com brew install "$@" 2>&1 | tee -a "$LOG_FILE"
    return "${PIPESTATUS[0]}"
}
ensure_brew() {
    has brew && return 0
    step 'Homebrew'
    info 'Homebrew installs the rest on macOS. With Apple'"'"'s command line tools this can take 10 minutes.'
    retry raw.githubusercontent.com run 'Downloading the Homebrew installer' download https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh "$TMP/brew.sh" &&
        run 'Installing Homebrew' env NONINTERACTIVE=1 /bin/bash "$TMP/brew.sh"
    refresh_path
    has brew || { result_fail 'Homebrew was not installed, so the tools that need it were skipped. See https://brew.sh'; return 1; }
    PKG_FRESH=1
    result_ok 'Homebrew'
}
# Small things the installers below rely on
ensure_basics() {
    local need='' c
    [ "$OS" = linux ] || return 0
    for c in curl unzip tar xz python3; do has $c || need="$need $c"; done
    [ -n "$DO_NODE" ] && libatomic_missing && need="$need libatomic"
    [ -z "$need" ] && return 0
    case $FAMILY in
        apt) need=$(echo "$need" | sed 's/ xz/ xz-utils/; s/libatomic/libatomic1/') ;;
        pacman) need=$(echo "$need" | sed 's/python3/python/; s/libatomic/gcc-libs/') ;;
    esac
    # shellcheck disable=SC2086
    pkg "basics:$need" ca-certificates $need || warn "Could not install:$need"
}
# New Node.js versions need libatomic, which a fresh system may not have
libatomic_missing() { [ "$OS" = linux ] && [ -z "$(find /lib /lib64 /usr/lib /usr/lib64 -name 'libatomic.so.1' 2>/dev/null | head -n 1)" ]; }
has_systemd() { [ -d /run/systemd/system ]; }

# ---------------------------------------------------------------------------
# Shell files: one marked block each, replaced on the next run. The rest of the file is kept.
# ---------------------------------------------------------------------------
write_block() {   # write_block FILE NAME  (content on stdin)
    local file=$1 name=$2 body new backup
    body=$(cat); new="$TMP/block"
    touch "$file" || return 1
    printf '%s\n' "$body" >"$new.body"
    if grep -q "^# >>> jahiz: $name" "$file"; then
        if ! grep -q "^# <<< jahiz: $name <<<" "$file"; then warn "The jahiz block in $file has no end line; the file was not changed."; return 1; fi
        # same place as before
        awk -v s="# >>> jahiz: $name" -v e="# <<< jahiz: $name <<<" -v b="$new.body" '
            index($0, s) == 1 { skip = 1; while ((getline line < b) > 0) print line }
            !skip { print }
            $0 == e { skip = 0 }' "$file" >"$new"
    else
        { [ -s "$file" ] && { cat "$file"; echo; }; cat "$new.body"; } >"$new"
    fi
    [ "$(cat "$new")" = "$(cat "$file")" ] && return 0
    if [ -s "$file" ]; then
        backup="$file.jahiz-bak-$(date +%Y%m%d-%H%M%S)"
        cp "$file" "$backup" && info "Backup: $backup"
        ls -1t "$file".jahiz-bak-* 2>/dev/null | tail -n +6 | while IFS= read -r f; do rm -f "$f"; done
    fi
    cat "$new" >"$file"   # not mv: the file can be a link into a dotfiles folder
}
zshrc() { echo "${ZDOTDIR:-$HOME}/.zshrc"; }

write_path_block() {
    local f files=''
    # Files that exist, plus the one of the shell in use
    [ "$OS" = linux ] && files="$HOME/.bashrc"
    case ${SHELL:-} in */bash) if [ "$OS" = mac ]; then files="$HOME/.bash_profile"; else files="$HOME/.bashrc"; fi ;; esac
    { [ -f "$(zshrc)" ] || [ "$OS" = mac ] || [ "$TERMINAL" = suggestions ] || [ "$TERMINAL" = ohmyposh ]; } && files="$files
$(zshrc)"
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        write_block "$f" path <<'EOF' || result_fail "PATH was not added to $f"
# >>> jahiz: path >>>
# Written by jahiz. Changes inside this block are replaced on the next run; delete the block to undo it.
for _d in /opt/homebrew/sbin /opt/homebrew/bin "$HOME/.config/herd-lite/bin" "$HOME/.local/bin"; do
    if [ -d "$_d" ]; then case ":$PATH:" in *":$_d:"*) ;; *) export PATH="$_d:$PATH" ;; esac; fi
done
unset _d
if [ -d "$HOME/.config/herd-lite/bin" ]; then
    case ":${PHP_INI_SCAN_DIR:-}:" in *":$HOME/.config/herd-lite/bin:"*) ;; *) export PHP_INI_SCAN_DIR="$HOME/.config/herd-lite/bin:${PHP_INI_SCAN_DIR:-}" ;; esac
fi
if [ -z "${NVM_DIR:-}" ] && [ -s "$HOME/.nvm/nvm.sh" ]; then export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh"; fi
# <<< jahiz: path <<<
EOF
    done <<EOF
$files
EOF
    case ${SHELL:-} in */fish) next_step 'You use fish: jahiz set up PATH for bash and zsh only.' ;; esac
}

# ---------------------------------------------------------------------------
# Installers. Each one returns 0 when the tool is there afterwards.
# ---------------------------------------------------------------------------
install_herd() {
    brew_install 'Laravel Herd' --cask herd || return 1
    open -a Herd || return 1
    warn "Herd opened: finish its setup in its own window (it asks for your Mac password). jahiz waits for it."
    local i=0
    while [ ! -x "$HERD_BIN/php" ] && [ ! -L "$HERD_BIN/php" ]; do
        i=$((i + 1)); [ $i -gt 180 ] && { warn 'Herd did not finish its setup in 15 minutes.'; return 1; }
        sleep 5
    done
    refresh_path; has php
}
install_php_new() {
    retry php.new run 'Downloading the php.new installer' download "https://php.new/install/linux/$1" "$TMP/php.sh" || return 1
    # Its script clears the screen first, and stops where "clear" is not installed
    run "Installing PHP $1 and Composer (php.new, for this user)" /bin/bash -c 'clear() { :; }; . "$1"' php.new "$TMP/php.sh" || return 1
    refresh_path; has php
}
install_php_distro() {
    case $FAMILY in
        apt) pkg PHP php-cli php-mbstring php-xml php-curl php-zip php-sqlite3 php-mysql php-pgsql php-bcmath php-intl php-gd php-redis ;;
        dnf) pkg PHP php-cli php-mbstring php-xml php-pdo php-mysqlnd php-pgsql php-bcmath php-intl php-gd php-process php-pecl-zip php-sodium ;;
        pacman)
            pkg PHP php php-gd php-intl php-pgsql php-sqlite || return 1
            printf 'extension=%s\n' bcmath gd iconv intl pdo_mysql pdo_pgsql pdo_sqlite | as_root tee /etc/php/conf.d/jahiz.ini >/dev/null ;;
        *) return 1 ;;
    esac
    has php
}
install_composer() {
    has composer && return 0   # Herd and php.new bring it
    if [ "$OS" = mac ]; then brew_install Composer composer; has composer; return; fi
    local sig
    retry composer.github.io run 'Downloading the Composer signature' download https://composer.github.io/installer.sig "$TMP/composer.sig" || return 1
    sig=$(cat "$TMP/composer.sig")
    retry getcomposer.org run 'Downloading Composer' download https://getcomposer.org/installer "$TMP/composer.php" || return 1
    [ "$(php -r 'echo hash_file("sha384", $argv[1]);' "$TMP/composer.php")" = "$sig" ] || { warn 'The Composer installer does not match its signature; not running it.'; return 1; }
    mkdir -p "$HOME/.local/bin"
    run 'Installing Composer' php "$TMP/composer.php" --quiet --install-dir="$HOME/.local/bin" --filename=composer || return 1
    refresh_path; has composer
}
install_git() { if [ "$OS" = mac ]; then brew_install Git git; else pkg Git git; fi; has git; }
install_node() {   # install_node MAJOR
    if [ ! -s "$NVM_DIR/nvm.sh" ]; then
        fetch_checked raw.githubusercontent.com "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" "$TMP/nvm.sh" "$NVM_SHA256" || return 1
        mkdir -p "$NVM_DIR"
        run "Installing nvm $NVM_VERSION" env PROFILE=/dev/null NVM_DIR="$NVM_DIR" METHOD=script bash "$TMP/nvm.sh" || return 1
    fi
    . "$NVM_DIR/nvm.sh" --no-use
    retry nodejs.org run "Installing Node.js $1" nvm install "$1" || return 1
    nvm alias default "$1" >>"$LOG_FILE" 2>&1
    nvm use default >>"$LOG_FILE" 2>&1
    run 'Checking Node.js' node --version
}
npm_needs_root() { has npm && [ ! -w "$(npm prefix -g 2>/dev/null)/lib/node_modules" ] && [ ! -w "$(npm prefix -g 2>/dev/null)/lib" ]; }
install_nest() {
    if npm_needs_root; then retry registry.npmjs.org run 'Installing NestJS CLI' as_root env PATH="$PATH" npm install -g @nestjs/cli
    else retry registry.npmjs.org run 'Installing NestJS CLI' npm install -g @nestjs/cli; fi
    hash -r; has nest
}
install_docker() {
    case $FAMILY in
        brew) brew_install 'Docker Desktop' --cask docker-desktop || return 1
              next_step 'Docker: open the Docker app once to finish its setup.'; return 0 ;;
        apt) if [ "$DISTRO_ID" = debian ]; then pkg Docker docker.io docker-cli docker-compose docker-buildx || pkg Docker docker.io docker-compose
             else pkg Docker docker.io docker-compose-v2 docker-buildx; fi ;;
        dnf) pkg Docker moby-engine docker-compose docker-buildx ;;
        pacman) pkg Docker docker docker-compose docker-buildx ;;
        *) return 1 ;;
    esac
    has docker || return 1
    # The socket starts Docker on first use, so it takes no memory until then
    has_systemd && run 'Letting Docker start on first use' as_root systemctl enable --now docker.socket
    if [ "$(id -u)" != 0 ]; then
        run 'Adding you to the docker group' as_root usermod -aG docker "$(id -un)"
        next_step 'Docker: sign out and in again, so you can use it without sudo.'
    fi
    return 0
}

install_font() {   # install_font "Name" URL SHA "pattern in the zip" "file that proves it is there"
    local dir="$HOME/.local/share/fonts/jahiz" zip="$TMP/font.zip" x="$TMP/font"
    [ "$OS" = mac ] && dir="$HOME/Library/Fonts"
    fetch_checked github.com "$2" "$zip" "$3" || return 1
    rm -rf "$x"; mkdir -p "$x" "$dir"
    run "Installing the font $1" unzip -oqj "$zip" "$4" -d "$x" || return 1
    cp "$x"/*.ttf "$dir"/ || return 1
    rm -f "$zip"
    command -v fc-cache >/dev/null 2>&1 && fc-cache -f "$dir" >/dev/null 2>&1
    font_there "$5"
}
install_font_mono() { install_font "$FONT_MONO_NAME" "$FONT_MONO_URL" "$FONT_MONO_SHA" 'fonts/ttf/JetBrainsMono-*.ttf' JetBrainsMono-Regular.ttf; }
install_font_nerd() { install_font "$FONT_NERD_NAME" "$FONT_NERD_URL" "$FONT_NERD_SHA" 'JetBrainsMonoNerdFont-*.ttf' JetBrainsMonoNerdFont-Regular.ttf; }

terminal_mode() { sed -n 's/^# >>> jahiz: terminal (\([a-z]*\)) >>>.*/\1/p' "$(zshrc)" 2>/dev/null | head -n 1; }
install_terminal() {
    local prompt
    if [ "$OS" = mac ]; then
        [ -n "$(zsh_plugin zsh-autosuggestions)" ] || brew_install 'zsh suggestions' zsh-autosuggestions || return 1
        [ -n "$(zsh_plugin zsh-syntax-highlighting)" ] || brew_install 'zsh colors' zsh-syntax-highlighting || return 1
        if [ "$TERMINAL" = ohmyposh ] && ! has oh-my-posh; then brew_install 'Oh My Posh' oh-my-posh || return 1; fi
    else
        pkg 'zsh with suggestions' zsh zsh-autosuggestions zsh-syntax-highlighting || return 1
        if [ "$TERMINAL" = ohmyposh ] && ! has oh-my-posh; then
            mkdir -p "$HOME/.local/bin"
            retry ohmyposh.dev run 'Downloading the Oh My Posh installer' download https://ohmyposh.dev/install.sh "$TMP/omp.sh" || return 1
            retry cdn.ohmyposh.dev install_omp || return 1
            refresh_path; has oh-my-posh || return 1
        fi
    fi
    if [ "$TERMINAL" = ohmyposh ]; then
        # shellcheck disable=SC2016
        prompt='    # Oh My Posh draws the prompt. Other themes: oh-my-posh init zsh --config <theme name>
    if (( $+commands[oh-my-posh] )); then eval "$(oh-my-posh init zsh)"; fi'
    else
        # shellcheck disable=SC2016
        prompt='    # Git branch in the prompt, unless a theme draws it already
    if [[ -z "${ZSH_THEME:-}${STARSHIP_SHELL:-}${POSH_THEME:-}" ]]; then
        autoload -Uz vcs_info add-zsh-hook; add-zsh-hook precmd vcs_info; setopt prompt_subst
        zstyle ":vcs_info:git:*" formats " %F{yellow}(%b)%f"
        PROMPT="%F{cyan}%~%f\${vcs_info_msg_0_} %# "
    fi'
    fi
    write_block "$(zshrc)" terminal <<EOF || return 1
# >>> jahiz: terminal ($TERMINAL) >>>
# Written by jahiz. Changes inside this block are replaced on the next run; delete the block to undo it.
if [[ -o interactive ]]; then
    typeset -U path; [[ -d ~/.local/bin ]] && path=(~/.local/bin \$path)
    HISTFILE=\${HISTFILE:-\$HOME/.zsh_history}
    (( \${HISTSIZE:-0} < 10000 )) && HISTSIZE=10000
    (( \${SAVEHIST:-0} < 10000 )) && SAVEHIST=10000
    setopt append_history hist_ignore_all_dups
    # Tab opens a menu, upper / lower case does not matter
    autoload -Uz compinit && compinit -i
    zstyle ':completion:*' menu select
    zstyle ':completion:*' matcher-list '' 'm:{a-zA-Z}={A-Za-z}'
    # Up / down search the history for what is already typed
    autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
    zle -N up-line-or-beginning-search; zle -N down-line-or-beginning-search
    for _k in '^[[A' '^[OA'; do bindkey "\$_k" up-line-or-beginning-search; done
    for _k in '^[[B' '^[OB'; do bindkey "\$_k" down-line-or-beginning-search; done
$prompt
    # Suggestions while typing (right arrow accepts), then colors; colors have to load last
    ZSH_AUTOSUGGEST_STRATEGY=(history completion)
    for _p in zsh-autosuggestions zsh-syntax-highlighting; do
        for _d in /opt/homebrew/share /usr/local/share /usr/share /usr/share/zsh/plugins; do
            if [[ -r \$_d/\$_p/\$_p.zsh ]]; then source \$_d/\$_p/\$_p.zsh; break; fi
        done
    done
    unset _k _p _d
fi
# <<< jahiz: terminal <<<
EOF
    # Make zsh the login shell (it is already on macOS)
    case ${SHELL:-} in */zsh) ;; *)
        if [ "$OS" = mac ]; then set -- chsh -s /bin/zsh; else set -- usermod -s "$(command -v zsh)"; fi
        if run 'Making zsh your default shell' as_root "$@" "$(id -un)"; then next_step 'Terminal: sign out and in again; new terminals then open with zsh. To try it now, run: zsh'
        else next_step 'Terminal: zsh is ready but is not your default shell. Start it with: zsh'; fi ;;
    esac
    [ "$TERMINAL" = ohmyposh ] && next_step "Terminal: choose the font 'JetBrainsMono Nerd Font' in your terminal's settings, or the icons show as boxes."
    return 0
}
# Its installer does not notice a download that was cut off, so what counts is that the program runs
install_omp() {
    local exe="$HOME/.local/bin/oh-my-posh"
    run 'Installing Oh My Posh' bash "$TMP/omp.sh" -d "$HOME/.local/bin"
    "$exe" version >/dev/null 2>&1 && return 0
    rm -f "$exe"; return 1
}
zsh_plugin() { ls "/opt/homebrew/share/$1/$1.zsh" "/usr/local/share/$1/$1.zsh" 2>/dev/null | head -n 1; }

# VS Code and Cursor on Linux come from their publisher's own package repository, so they update with the system.
# The packages would add that same repository a second time; the debconf answer stops that.
add_apt_repo() {   # add_apt_repo NAME KEY_URL REPO_URL
    local arch key="/etc/apt/keyrings/jahiz-$1.asc" list="/etc/apt/sources.list.d/$1.sources"
    arch=$(dpkg --print-architecture)
    retry "$(echo "$2" | cut -d/ -f3)" run "Downloading the $1 signing key" download "$2" "$TMP/$1.asc" || return 1
    as_root install -D -m 644 "$TMP/$1.asc" "$key" || return 1
    printf 'Types: deb\nURIs: %s\nSuites: stable\nComponents: main\nArchitectures: %s\nSigned-By: %s\n' "$3" "$arch" "$key" | as_root tee "$list" >/dev/null || return 1
    if ! run "Reading the $1 repository" apt_get update -o Dir::Etc::sourcelist="$list" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any; then
        as_root rm -f "$list" "$key"; return 1   # a broken repository would break every later "apt update"
    fi
}
add_dnf_repo() {   # add_dnf_repo NAME KEY_URL REPO_URL
    printf '[%s]\nname=%s\nbaseurl=%s\nenabled=1\ngpgcheck=1\ngpgkey=%s\n' "$1" "$1" "$3" "$2" | as_root tee "/etc/yum.repos.d/$4.repo" >/dev/null
}
install_code() {
    case $FAMILY in
        brew) brew_install 'VS Code' --cask visual-studio-code ;;
        apt) echo 'code code/add-microsoft-repo boolean false' | as_root debconf-set-selections
             add_apt_repo vscode https://packages.microsoft.com/keys/microsoft.asc https://packages.microsoft.com/repos/code && pkg 'VS Code' code ;;
        dnf) add_dnf_repo code https://packages.microsoft.com/keys/microsoft.asc https://packages.microsoft.com/yumrepos/vscode vscode && pkg 'VS Code' code
             # It checks extension signatures with OpenSSL 3; Fedora 45 and newer come with OpenSSL 4 only
             [ -n "$(find /usr/lib64 /usr/lib -name 'libssl.so.3' 2>/dev/null | head -n 1)" ] || pkg 'OpenSSL 3 (VS Code needs it)' openssl3-libs ;;
    esac
    [ -n "$(editor_cli code)" ]
}
install_cursor() {
    case $FAMILY in
        brew) brew_install 'Cursor (Grok Build)' --cask grok-build-app ;;
        apt) echo 'cursor cursor/add-cursor-repo boolean false' | as_root debconf-set-selections
             add_apt_repo cursor https://downloads.cursor.com/keys/anysphere.asc https://downloads.cursor.com/aptrepo && pkg Cursor cursor ;;
        dnf) add_dnf_repo cursor https://downloads.cursor.com/keys/anysphere.asc https://downloads.cursor.com/yumrepo cursor && pkg Cursor cursor ;;
    esac
    [ -n "$(editor_cli cursor)" ]
}
install_phpstorm() {
    if [ "$OS" = mac ]; then brew_install PhpStorm --cask phpstorm; phpstorm_there; return; fi
    local out link sum opt="$HOME/.local/opt" d
    retry data.services.jetbrains.com run 'Looking up PhpStorm' download 'https://data.services.jetbrains.com/products/releases?code=PS&latest=true&type=release' "$TMP/ps.json" || return 1
    out=$(py jetbrains "$TMP/ps.json" "$ARCH") || return 1
    link=$(echo "$out" | sed -n 1p); sum=$(echo "$out" | sed -n 2p)
    sum=$(curl -fsSL --retry 3 "$sum" | cut -d' ' -f1); [ -n "$sum" ] || return 1
    fetch_checked download.jetbrains.com "$link" "$TMP/ps.tar.gz" "$sum" || return 1
    mkdir -p "$TMP/ps" "$opt" "$HOME/.local/bin" "$HOME/.local/share/applications"
    run 'Unpacking PhpStorm' tar -xzf "$TMP/ps.tar.gz" -C "$TMP/ps" || return 1
    rm -f "$TMP/ps.tar.gz"
    d=$(ls -1d "$TMP"/ps/PhpStorm* | head -n 1); [ -x "$d/bin/phpstorm" ] || [ -x "$d/bin/phpstorm.sh" ] || return 1
    [ -e "$opt/PhpStorm" ] && return 1
    mv "$d" "$opt/PhpStorm" || return 1
    [ -x "$opt/PhpStorm/bin/phpstorm" ] || ln -s phpstorm.sh "$opt/PhpStorm/bin/phpstorm"
    ln -sf "$opt/PhpStorm/bin/phpstorm" "$HOME/.local/bin/phpstorm"
    printf '[Desktop Entry]\nType=Application\nName=PhpStorm\nExec="%s" %%f\nIcon=%s\nCategories=Development;IDE;\nStartupWMClass=jetbrains-phpstorm\n' \
        "$opt/PhpStorm/bin/phpstorm" "$opt/PhpStorm/bin/phpstorm.svg" >"$HOME/.local/share/applications/jetbrains-phpstorm.desktop"
    phpstorm_there
}

# Databases: "found" check, install, service name
db_label() { case $1 in postgres) echo PostgreSQL ;; mysql) echo MySQL ;; mariadb) echo MariaDB ;; redis) if [ "$FAMILY" = dnf ] || [ "$FAMILY" = pacman ]; then echo 'Redis (Valkey)'; else echo Redis; fi ;; mongodb) echo MongoDB ;; esac; }
db_there() {
    case $1 in
        postgres) has postgres || has pg_ctlcluster || has initdb || ls -d /opt/homebrew/opt/postgresql@* /usr/local/opt/postgresql@* >/dev/null 2>&1 ;;
        mysql)    { has mysqld || [ -x /usr/sbin/mysqld ]; } && ! db_there mariadb ;;
        mariadb)  has mariadbd || [ -x /usr/sbin/mariadbd ] || [ -x /usr/libexec/mariadbd ] ;;
        redis)    has redis-server || has valkey-server ;;
        mongodb)  has mongod ;;
    esac
}
db_offered() {   # what this system can install
    case $1 in
        mysql) [ "$FAMILY" = brew ] || [ "$FAMILY" = dnf ] || { [ "$FAMILY" = apt ] && [ "$DISTRO_ID" != debian ]; } ;;
        mongodb) [ "$FAMILY" = brew ] ;;
        *) [ "$FAMILY" != none ] ;;
    esac
}
db_packages() {
    case $FAMILY:$1 in
        brew:postgres) echo postgresql@18 ;;   brew:mongodb) echo mongodb/brew/mongodb-community ;;   brew:*) echo "$1" ;;
        apt:postgres) echo postgresql ;;       apt:mysql) echo mysql-server ;;        apt:mariadb) echo mariadb-server ;;  apt:redis) echo redis-server ;;
        dnf:postgres) echo postgresql-server ;; dnf:mysql) echo mysql-server ;;       dnf:mariadb) echo mariadb-server ;;  dnf:redis) echo valkey ;;
        pacman:postgres) echo postgresql ;;    pacman:mariadb) echo mariadb ;;        pacman:redis) echo valkey ;;
    esac
}
db_service() {
    case $FAMILY:$1 in
        brew:mongodb) echo mongodb/brew/mongodb-community ;;   brew:*) db_packages "$1" ;;
        *:postgres) echo postgresql ;;   dnf:mysql) echo mysqld ;;   apt:redis) echo redis-server ;;   *:redis) echo valkey ;;   *) echo "$1" ;;
    esac
}
install_db() {
    local p s; p=$(db_packages "$1"); s=$(db_service "$1")
    if [ "$FAMILY" = brew ]; then
        if [ "$1" = mongodb ]; then
            run 'Adding the MongoDB tap' brew tap mongodb/brew || return 1
            brew trust --help >/dev/null 2>&1 && run 'Trusting the MongoDB tap' brew trust mongodb/brew
        fi
        brew_install "$(db_label "$1")" "$p" || return 1
        # "run" starts it now, "start" also at every login
        if [ "$DB_BOOT" = yes ]; then run "Starting $(db_label "$1")" brew services start "$s"; else run "Starting $(db_label "$1")" brew services run "$s"; fi
        return
    fi
    pkg "$(db_label "$1")" "$p" || return 1
    # Fedora and Arch leave creating the data folder to you
    case $FAMILY:$1 in
        dnf:postgres) as_root test -e /var/lib/pgsql/data/PG_VERSION || run 'Preparing PostgreSQL' as_root postgresql-setup --initdb || return 1 ;;
        pacman:postgres) as_root test -e /var/lib/postgres/data/PG_VERSION || run 'Preparing PostgreSQL' as_root runuser -u postgres -- initdb --locale=C.UTF-8 --encoding=UTF8 -D /var/lib/postgres/data || return 1 ;;
        pacman:mariadb) as_root test -d /var/lib/mysql/mysql || run 'Preparing MariaDB' as_root mariadb-install-db --user=mysql --basedir=/usr --datadir=/var/lib/mysql || return 1 ;;
    esac
    if has_systemd; then
        if [ "$DB_BOOT" = yes ]; then run "Starting $s with the computer" as_root systemctl enable "$s"; else run "Not starting $s with the computer" as_root systemctl disable "$s"; fi
        run "Starting $s" as_root systemctl start "$s"
    fi
}

client_label() { case $1 in dbeaver) echo 'DBeaver Community  (all databases)' ;; pgadmin) echo 'pgAdmin 4          (PostgreSQL)' ;; workbench) echo 'MySQL Workbench    (MySQL)' ;; compass) echo 'MongoDB Compass    (MongoDB)' ;; redisinsight) echo 'Redis Insight      (Redis)' ;; esac; }
client_app()   { case $1 in dbeaver) echo DBeaver ;; pgadmin) echo 'pgAdmin 4' ;; workbench) echo 'MySQLWorkbench' ;; compass) echo 'MongoDB Compass' ;; redisinsight) echo 'Redis Insight' ;; esac; }
client_cask()  { case $1 in dbeaver) echo dbeaver-community ;; pgadmin) echo pgadmin4 ;; workbench) echo mysqlworkbench ;; compass) echo mongodb-compass ;; redisinsight) echo redis-insight ;; esac; }
client_there() { if [ "$OS" = mac ]; then mac_app "$(client_app "$1")" || { [ "$1" = workbench ] && mac_app 'MySQL Workbench'; }; else has dbeaver || has dbeaver-ce; fi; }
client_offered() {
    [ "$FAMILY" = brew ] && return 0
    [ "$1" = dbeaver ] && { [ "$FAMILY" = pacman ] || { [ "$FAMILY" != none ] && [ "$ARCH" = x86_64 ]; }; }
}
dbeaver_url() { if [ "$FAMILY" = apt ]; then echo https://dbeaver.io/files/dbeaver-ce_latest_amd64.deb; else echo https://dbeaver.io/files/dbeaver-ce-latest-stable.x86_64.rpm; fi; }
install_client() {
    local f="$TMP/dbeaver.deb"
    case $FAMILY in
        brew) brew_install "$(client_app "$1")" --cask "$(client_cask "$1")" ;;
        pacman) pkg DBeaver dbeaver ;;
        *) [ "$FAMILY" = dnf ] && f="$TMP/dbeaver.rpm"
           retry dbeaver.io run 'Downloading DBeaver' download "$(dbeaver_url)" "$f" && chmod 644 "$f" && chmod 755 "$TMP" && pkg DBeaver "$f" ;;
    esac
}

# ---------------------------------------------------------------------------
# The parts that read and write JSON / XML: a small Python program (python3 comes with Linux and Apple's tools)
# ---------------------------------------------------------------------------
IFS= read -r -d '' PY_HELPER <<'PYTHON' || true
import json, os, re, subprocess, sys, tempfile, glob
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor

MAC = sys.platform == 'darwin'

def read(path):
    with open(path, encoding='utf-8-sig') as f:
        return f.read()

def read_jsonc(path, default):
    """settings.json allows comments and trailing commas. Raises on anything else it cannot read."""
    if not os.path.exists(path) or not read(path).strip():
        return default
    raw = read(path)
    try:
        return json.loads(raw)
    except ValueError:
        pass
    clean = re.sub(r'("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/', lambda m: m.group(1) or '', raw)
    clean = re.sub(r'("(?:\\.|[^"\\])*")|,(?=\s*[}\]])', lambda m: m.group(1) or '', clean)
    return json.loads(clean)

def write_json(path, value):
    path = os.path.realpath(path)   # keep a link into a dotfiles folder
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    with os.fdopen(fd, 'w', encoding='utf-8') as f:
        json.dump(value, f, indent=4, ensure_ascii=False)
        f.write('\n')
    if os.path.exists(path):
        os.chmod(tmp, os.stat(path).st_mode & 0o777)
    else:
        os.chmod(tmp, 0o644)
    os.replace(tmp, path)

# --- extension registries ---------------------------------------------------
class NotChecked(Exception):
    pass

def http(url, body=None):
    """(status, text), with curl so proxies and certificates work as in the rest of the script"""
    cmd = ['curl', '-sSL', '--max-time', '40', '--retry', '4', '-w', '\n%{http_code}', url]
    if body is not None:
        cmd += ['-H', 'Content-Type: application/json', '-H', 'Accept: application/json;api-version=3.0-preview.1', '--data-binary', '@-']
    p = subprocess.run(cmd, input=(body or '').encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    text, _, code = p.stdout.decode('utf-8', 'replace').rpartition('\n')
    if p.returncode or not code.isdigit():
        raise NotChecked(p.stderr.decode('utf-8', 'replace').strip().split('\n')[-1])
    return int(code), text

DEPRECATED = {}
def load_deprecations():
    try:
        code, text = http('https://main.vscode-cdn.net/extensions/marketplace.json')
        for k, v in (json.loads(text).get('deprecated') or {}).items():
            DEPRECATED[k.lower()] = v
    except (NotChecked, ValueError):
        print('#|Could not load the VS Code deprecation list; the deprecation check is limited.')

def lookup(ext, registry):
    """None = not there, else (deprecated, replacement, version)"""
    if registry == 'openvsx':
        code, text = http('https://open-vsx.org/api/' + ext.replace('.', '/', 1))
        if code == 404:
            return None
        if code != 200:
            raise NotChecked('HTTP %d' % code)
        d = json.loads(text)
        if d.get('error'):
            return None
        m = re.search(r'/extension/([^/]+)/([^/?#]+)', (d.get('replacement') or {}).get('url') or '')
        return bool(d.get('deprecated')), m and '%s.%s' % m.groups(), d.get('version')
    body = json.dumps({'filters': [{'criteria': [{'filterType': 7, 'value': ext}], 'pageSize': 1}], 'flags': 0x200})
    code, text = http('https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery', body)
    if code != 200:
        raise NotChecked('HTTP %d' % code)
    found = json.loads(text)['results'][0]['extensions']
    if not found:
        return None
    dep = DEPRECATED.get(ext.lower())
    repl = ((dep.get('extension') or {}).get('id')) if isinstance(dep, dict) else None
    return bool(dep), repl, found[0]['versions'][0]['version']

def resolve_slot(line, registry, installed):
    role, name, ids = line.split('|')
    queue, seen, notes, unchecked = ids.split(), set(), [], False
    for i in queue:
        if i.lower() in installed:
            return 'have|%s|%s|%s||' % (role, name, i)
    while queue:
        ext = queue.pop(0)
        if ext.lower() in seen:
            continue
        seen.add(ext.lower())
        try:
            hit = lookup(ext, registry)
        except (NotChecked, ValueError, KeyError, IndexError) as e:
            notes.append('%s could not be checked (%s)' % (ext, e)); unchecked = True
            continue
        if hit is None:
            notes.append('%s not found' % ext)
        elif hit[0]:
            notes.append('%s is deprecated' % ext)
            if hit[1]:
                queue.insert(0, hit[1])
        else:
            return '%s|%s|%s|%s|%s|%s' % ('have' if ext.lower() in installed else 'get', role, name, ext, hit[2], '; '.join(notes))
    return '%s|%s|%s|%s||%s' % ('unchecked' if unchecked else 'none', role, name, ids, '; '.join(notes).replace('|', '/'))

def cmd_resolve(registry, slots, installed_file):
    installed = set(read(installed_file).lower().split())
    lines = [l for l in slots.split('\n') if l.strip()]
    if registry != 'openvsx':
        load_deprecations()
    with ThreadPoolExecutor(5) as pool:
        for r in pool.map(lambda l: resolve_slot(l, registry, installed), lines):
            print(r)

# --- where settings come from -------------------------------------------------
THEMES = {'poimandres': 'pmndrs.pmndrs', 'darcula': 'rokoroku.vscode-theme-darcula'}
ACTIONS = {   # IntelliJ action -> VS Code command, when
    'SearchEverywhere': ('workbench.action.quickOpen', ''), 'GotoFile': ('workbench.action.quickOpen', ''),
    'GotoClass': ('workbench.action.showAllSymbols', ''), 'GotoSymbol': ('workbench.action.showAllSymbols', ''),
    'FileStructurePopup': ('workbench.action.gotoSymbol', ''), 'FindInPath': ('workbench.action.findInFiles', ''),
    'ReplaceInPath': ('workbench.action.replaceInFiles', ''), 'Find': ('actions.find', ''),
    'Replace': ('editor.action.startFindReplaceAction', ''), 'GotoDeclaration': ('editor.action.revealDefinition', 'editorTextFocus'),
    'GotoImplementation': ('editor.action.goToImplementation', 'editorTextFocus'), 'FindUsages': ('references-view.findReferences', 'editorTextFocus'),
    'RenameElement': ('editor.action.rename', 'editorTextFocus'), 'ReformatCode': ('editor.action.formatDocument', 'editorTextFocus'),
    'OptimizeImports': ('editor.action.organizeImports', 'editorTextFocus'), 'CommentByLineComment': ('editor.action.commentLine', 'editorTextFocus'),
    'CommentByBlockComment': ('editor.action.blockComment', 'editorTextFocus'), 'EditorDuplicate': ('editor.action.copyLinesDownAction', 'editorTextFocus'),
    'EditorDeleteLine': ('editor.action.deleteLines', 'editorTextFocus'), 'MoveLineUp': ('editor.action.moveLinesUpAction', 'editorTextFocus'),
    'MoveLineDown': ('editor.action.moveLinesDownAction', 'editorTextFocus'), 'RecentFiles': ('workbench.action.showAllEditorsByMostRecentlyUsed', ''),
    'ShowIntentionActions': ('editor.action.quickFix', 'editorTextFocus'), 'GotoLine': ('workbench.action.gotoLine', ''),
    'ActivateTerminalToolWindow': ('workbench.action.terminal.toggleTerminal', ''), 'ActivateProjectToolWindow': ('workbench.view.explorer', ''),
    'Terminal.CommandCompletion.Invoke': ('workbench.action.terminal.triggerSuggest', 'terminalFocus'), 'NewElement': ('explorer.newFile', ''),
    'Back': ('workbench.action.navigateBack', ''), 'Forward': ('workbench.action.navigateForward', ''),
    'CloseContent': ('workbench.action.closeActiveEditor', ''), 'SaveAll': ('workbench.action.files.saveAll', ''),
    'QuickJavaDoc': ('editor.action.showHover', 'editorTextFocus'), 'ParameterInfo': ('editor.action.triggerParameterHints', 'editorTextFocus'),
    'ShowNavBar': ('breadcrumbs.focusAndSelect', 'breadcrumbsPossible'),
}
KEYS = {'back_space': 'backspace', 'page_up': 'pageup', 'page_down': 'pagedown', 'open_bracket': '[', 'close_bracket': ']', 'slash': '/',
        'back_slash': '\\', 'minus': '-', 'equals': '=', 'comma': ',', 'period': '.', 'semicolon': ';', 'quote': "'", 'back_quote': '`',
        'control': 'ctrl', 'meta': 'cmd' if MAC else 'meta', 'command': 'cmd'}

def keystroke(ks):
    return '+'.join(KEYS.get(p.lower(), p.lower()) for p in ks.split() if p not in ('pressed', 'released', 'typed'))

def profile(source, folder):
    p = {'base': 'VSCode', 'theme': None, 'theme_ext': None, 'compact': False, 'smooth': False, 'shortcuts': [], 'settings': None, 'keys': []}
    if source == 'author':
        p.update(theme='poimandres', theme_ext='pmndrs.pmndrs', compact=True, smooth=True, shortcuts=[('Terminal.CommandCompletion.Invoke', 'ctrl space', '')])
    elif source == 'vscode':
        p['settings'] = read_jsonc(os.path.join(folder, 'settings.json'), {})
        p['keys'] = read_jsonc(os.path.join(folder, 'keybindings.json'), [])
        p['theme'] = p['settings'].get('workbench.colorTheme')
        if p['theme']:
            for f in glob.glob(os.path.expanduser('~/.vscode/extensions/*/package.json')):
                try:
                    d = json.loads(read(f))
                    if any(p['theme'] in (t.get('id'), t.get('label')) for t in (d.get('contributes') or {}).get('themes') or []):
                        p['theme_ext'] = '%s.%s' % (d['publisher'], d['name'])
                except (ValueError, OSError, KeyError, AttributeError):
                    pass
    elif source == 'phpstorm':
        def xml(*parts):
            try:
                return ET.parse(os.path.join(folder, *parts)).getroot()
            except (OSError, ET.ParseError):
                return None
        name = default = 'Mac OS X 10.5+' if MAC else '$default'
        for x in (xml('options', 'mac' if MAC else 'linux', 'keymap.xml'), xml('options', 'keymap.xml')):
            n = x.find('.//active_keymap') if x is not None else None
            if n is not None:
                name = n.get('name') or default
                break
        custom = {}
        for f in glob.glob(os.path.join(glob.escape(folder), 'keymaps', '*.xml')):
            x = xml('keymaps', os.path.basename(f))
            if x is not None and x.get('name'):
                custom[x.get('name')] = x
        chain = []
        while name in custom and len(chain) < 10:
            chain.append(custom[name]); name = custom[name].get('parent') or default
        p['base'] = name
        acts = {}
        for k in reversed(chain):
            for a in k.findall('action'):
                acts[a.get('id')] = [(s.get('first-keystroke') or '', s.get('second-keystroke') or '') for s in a.findall('keyboard-shortcut')]
        p['shortcuts'] = [(a, f, s) for a, l in acts.items() for f, s in l if f]
        x = xml('options', 'colors.scheme.xml'); n = x.find('.//global_color_scheme') if x is not None else None
        if n is not None and (n.get('name') or '').lower() in THEMES:
            p['theme'] = n.get('name'); p['theme_ext'] = THEMES[p['theme'].lower()]
        def option(x, key, value):
            return x is not None and any(o.get('name') == key and o.get('value') == value for o in x.iter('option'))
        p['compact'] = option(xml('options', 'ui.lnf.xml'), 'UI_DENSITY', 'COMPACT')
        p['smooth'] = option(xml('options', 'editor.xml'), 'IS_SMOOTH_CARET_MOVEMENT', 'true')
    return p

def cmd_slots(source, folder, want_icons, docker, slots):
    """The extension list for this source: no IntelliJ keymap when the source uses VS Code keys, plus its theme"""
    p = profile(source, folder)
    for l in slots.split('\n'):
        role = l.split('|')[0]
        if not l.strip() or (role == 'keymap' and p['base'].startswith('VSCode')) or (role == 'icons' and want_icons != '1') or (role == 'docker' and docker != '1'):
            continue
        print(l)
    if p['theme_ext']:
        print('theme|Color theme (%s)|%s' % (p['theme'], p['theme_ext']))

def package(ext_dir, ext):
    dirs = [d for d in glob.glob(os.path.join(glob.escape(ext_dir), '*')) if os.path.basename(d).lower().startswith(ext.lower() + '-')]
    for d in sorted(dirs, key=os.path.getmtime, reverse=True):
        try:
            return json.loads(read(os.path.join(d, 'package.json'))).get('contributes') or {}
        except (OSError, ValueError):
            pass
    return {}

def cmd_settings(source, folder, user_dir, ext_dir, installed_file, wants, php, roles, term_font):
    p, installed = profile(source, folder), set(read(installed_file).lower().split())
    roles = dict(r.split('=', 1) for r in roles.split() if '=' in r)
    path = os.path.join(user_dir, 'settings.json')
    s = read_jsonc(path, {})
    if not isinstance(s, dict):
        raise ValueError('settings.json is not an object')
    if p['settings'] and os.path.realpath(folder) != os.path.realpath(user_dir):
        s.update(p['settings'])
        print('Copied %d settings from VS Code' % len(p['settings']))
    if 'icons' in roles and 'icons' in wants:
        themes = package(ext_dir, roles['icons']).get('iconThemes') or []
        if themes:
            s['workbench.iconTheme'] = themes[0]['id']
    if p['theme']:
        label = p['theme'] if source == 'vscode' else None
        if 'theme' in roles:
            themes = [t for t in package(ext_dir, roles['theme']).get('themes') or [] if t.get('label')]
            low = p['theme'].lower()
            hit = [t for t in themes if t['label'].lower() == low] or [t for t in themes if low in t['label'].lower()] or themes
            if hit:
                label = hit[0].get('id') or hit[0]['label']
        if label:
            s['workbench.colorTheme'] = label
            print('Color theme: %s' % label)
    if p['smooth']:
        s['editor.cursorSmoothCaretAnimation'] = 'on'; s['editor.cursorBlinking'] = 'smooth'
    if p['compact']:
        s['window.density.editorTabHeight'] = 'compact'
    if term_font:
        s.setdefault('terminal.integrated.fontFamily', term_font)
    if 'prefs' in wants:
        if php:
            s['php.validate.executablePath'] = php; s['php.debug.executablePath'] = php
        s.update({'breadcrumbs.enabled': True, 'breadcrumbs.filePath': 'on', 'breadcrumbs.symbolPath': 'on', 'window.commandCenter': True,
                  'files.autoSave': 'onFocusChange', 'editor.linkedEditing': True, 'php.suggest.basic': False, 'intelephense.format.enable': False})
        def formatter(lang, ext):
            if ext in installed:
                if not isinstance(s.get(lang), dict):
                    s[lang] = {}
                s[lang]['editor.defaultFormatter'] = ext
        formatter('[php]', 'open-southeners.laravel-pint')
        for lang in ('[typescript]', '[javascript]', '[json]', '[vue]'):
            formatter(lang, 'esbenp.prettier-vscode')
        if roles.get('newfile', '').lower() == 'patbenatar.advanced-new-file':
            s['advancedNewFile.showInformationMessages'] = False
    if 'perf' in wants:
        def merge(key, names):
            if not isinstance(s.get(key), dict):
                s[key] = {}
            for n in names:
                s[key].setdefault(n, True)
        merge('files.watcherExclude', ['**/vendor/**', '**/node_modules/**', '**/storage/**', '**/bootstrap/cache/**', '**/dist/**', '**/.git/objects/**'])
        merge('search.exclude', ['**/vendor', '**/node_modules', '**/storage', '**/bootstrap/cache', '**/dist'])
        if 'bmewburn.vscode-intelephense-client' in installed:
            old = s.get('intelephense.files.exclude') or []
            s['intelephense.files.exclude'] = old + [x for x in (
                '**/.git/**', '**/.svn/**', '**/.hg/**', '**/CVS/**', '**/.DS_Store/**', '**/node_modules/**', '**/bower_components/**',
                '**/vendor/**/{Tests,tests}/**', '**/.history/**', '**/vendor/**/vendor/**', '**/storage/**', '**/bootstrap/cache/**') if x not in old]
        if 'orta.vscode-jest' in installed:
            s['jest.runMode'] = 'on-demand'
        if 'eamodio.gitlens' in installed:
            s['gitlens.codeLens.enabled'] = False

    kpath = os.path.join(user_dir, 'keybindings.json')
    keys = read_jsonc(kpath, [])
    if not isinstance(keys, list):
        raise ValueError('keybindings.json is not a list')
    add = []
    if 'keys' in wants:
        add += [{'key': 'shift shift', 'command': 'workbench.action.quickOpen'}, {'key': 'alt+home', 'command': 'breadcrumbs.focusAndSelect', 'when': 'breadcrumbsPossible'}]
        if roles.get('newfile', '').lower() == 'patbenatar.advanced-new-file':
            add.append({'key': 'ctrl+alt+n', 'command': 'extension.advancedNewFile'})
    if os.path.realpath(folder or '/') != os.path.realpath(user_dir):
        add += p['keys']
    skipped = 0
    for action, first, second in p['shortcuts']:
        if action not in ACTIONS:
            skipped += 1
            continue
        command, when = ACTIONS[action]
        e = {'key': ' '.join(keystroke(k) for k in (first, second) if k), 'command': command}
        if when:
            e['when'] = when
        add.append(e)
    if skipped:
        print('%d PhpStorm shortcuts have no VS Code equivalent and were skipped' % skipped)
    have = set((k.get('key'), k.get('command')) for k in keys if isinstance(k, dict))
    keys += [k for k in add if (k.get('key'), k.get('command')) not in have]
    # Both files were read without problems: now write
    write_json(path, s)
    write_json(kpath, keys)

def cmd_jetbrains(path, arch):
    d = json.loads(read(path))['PS'][0]['downloads']['linuxARM64' if arch == 'arm64' else 'linux']
    print(d['link']); print(d['checksumLink'])

def cmd_lts(path):
    seen = []
    for r in json.loads(read(path)):
        major = r['version'].lstrip('v').split('.')[0]
        if r['lts'] and major not in seen:
            seen.append(major)
            print(major, r['version'].lstrip('v'))
            if len(seen) == 2:
                break

try:
    globals()['cmd_' + sys.argv[1]](*sys.argv[2:])
except (ValueError, KeyError, OSError, TypeError, AttributeError) as e:
    print('%s: %s' % (type(e).__name__, e), file=sys.stderr)
    sys.exit(1)
PYTHON
py() { python3 -I -c "$PY_HELPER" "$@"; }

# ---------------------------------------------------------------------------
# What is there now
# ---------------------------------------------------------------------------
ENV_KEYS='php composer git node nest docker'
tool_label() { case $1 in php) echo PHP ;; composer) echo Composer ;; git) echo Git ;; node) echo Node.js ;; nest) echo 'NestJS CLI' ;; docker) echo Docker ;; esac; }
tool_there() { if [ "$1" = docker ]; then docker_there; else has "$1"; fi; }
wanted() { [ -z "$ONLY" ] && return 0; case " $ONLY " in *" $1 "*) return 0 ;; esac; return 1; }

show_installed() {
    local k v missing=0
    step 'What is on this computer'
    for k in $ENV_KEYS; do
        wanted "$k" || continue
        if tool_there "$k"; then v=$(version_of "$k" --version); ok "$(tool_label "$k")${v:+  $v}"
        else info "$(tool_label "$k"): not installed"; [ "$k" != docker ] && missing=1; fi
    done
    if wanted fonts; then
        if font_there JetBrainsMono-Regular.ttf; then ok "$FONT_MONO_NAME"; else info 'JetBrains Mono: not installed'; [ -n "$ONLY" ] && missing=1; fi
        font_there JetBrainsMonoNerdFont-Regular.ttf && ok 'JetBrainsMono Nerd Font'
    fi
    if wanted terminal; then v=$(terminal_mode); if [ -n "$v" ]; then ok "Terminal: zsh with $v"; else info 'Terminal: not set up by jahiz'; [ -n "$ONLY" ] && missing=1; fi; fi
    if [ -z "$ONLY" ]; then
        for k in code cursor; do [ -n "$(editor_cli $k)" ] && ok "$(editor_label $k)"; done
        phpstorm_there && ok PhpStorm
        for k in postgres mysql mariadb redis mongodb; do db_there $k && ok "$(db_label $k)"; done
    fi
    return $missing
}

# ---------------------------------------------------------------------------
# Questions: all of them, before anything is installed
# ---------------------------------------------------------------------------
# What will be done
DO_PHP=''; DO_NODE=''; DO_TOOLS=' '; DO_FONTS=' '; DO_EDITORS=' '; DO_DBS=' '; DO_CLIENTS=' '; DB_BOOT=no; TARGETS=''; SET_WANTS=''; DB_EXT=''; SET_DIR=''
picks() { case $1 in *" $2 "*) return 0 ;; esac; return 1; }

ask_php() {
    has php && return 0
    local labels=() keys=() v
    if [ "$OS" = mac ]; then
        labels+=('Laravel Herd     (an app with PHP, Composer, Node.js and local sites; you finish its setup in its window)'); keys+=(herd)
        labels+=('PHP from Homebrew  (command line only, nothing to click)'); keys+=(brew)
        [ -n "$YES" ] && { DO_PHP=brew; return 0; }   # Herd needs someone to click through its window
    else
        for v in $PHP_NEW_VERSIONS; do labels+=("PHP $v with Composer   (from Laravel's php.new, for your user only)"); keys+=("new:$v"); done
        if [ "$FAMILY" != none ]; then labels+=("PHP from ${DISTRO:-your system}   (updates with the system, more extensions can be added, may be an older version)"); keys+=(distro); fi
    fi
    labels+=('No PHP'); keys+=('')
    ask_choice 1 'Which PHP?' "${labels[@]}"
    DO_PHP=${keys[$((CHOICE - 1))]}
}
ask_node() {
    has node && return 0
    [ "$DO_PHP" = herd ] && return 0   # Herd brings Node.js
    local list='' a b labels=() keys=()
    if curl -fsSL --max-time 20 -o "$TMP/node.json" https://nodejs.org/dist/index.json 2>/dev/null; then
        if has python3; then list=$(py lts "$TMP/node.json" 2>/dev/null)
        else list=$(grep '"lts":"' "$TMP/node.json" | sed 's/.*"version":"v\([0-9]*\)\([0-9.]*\)".*/\1 \1\2/' | awk '!s[$1]++' | head -n 2); fi
    fi
    if [ -z "$list" ]; then DO_NODE='--lts'; labels=('Node.js, the latest LTS'); keys=('--lts')
    else while read -r a b; do labels+=("Node.js $a LTS  ($b)"); keys+=("$a"); done <<<"$list"; fi
    labels+=('No Node.js'); keys+=('')
    ask_choice 1 'Which Node.js?' "${labels[@]}"
    DO_NODE=${keys[$((CHOICE - 1))]}
}
ask_list() {   # ask_list all|none "Question" OUTVAR key... ; labels from LABELS
    local def=$1 q=$2 out=$3 k i=0 res=' '; shift 3
    [ $# -eq 0 ] && return 0
    ask_multi "$def" "$q" "${LABELS[@]}"
    for k in "$@"; do i=$((i + 1)); is_picked $i && res="$res$k "; done
    eval "$out=\$res"
}

ask_env() {
    local keys=() k can='code cursor phpstorm'
    if wanted php; then ask_php; fi
    if wanted node; then ask_node; fi

    # Basics
    LABELS=()
    for k in git composer nest; do
        wanted $k && ! has $k || continue
        case $k in
            git) [ "$FAMILY" = none ] && continue ;;
            composer) case $DO_PHP in herd|new:*) continue ;; '') has php || [ -n "$ONLY" ] || continue ;; esac ;;
            nest) has node || [ -n "$DO_NODE" ] || [ "$DO_PHP" = herd ] || [ -n "$ONLY" ] || continue ;;
        esac
        keys+=("$k"); LABELS+=("$(tool_label $k)")
    done
    if [ -n "$ONLY" ]; then DO_TOOLS=" ${keys[*]} "; else ask_list all 'Install these basics?' DO_TOOLS "${keys[@]}"; fi
    if picks "$DO_TOOLS" composer && ! has php && [ -z "$DO_PHP" ]; then if [ "$OS" = mac ]; then DO_PHP=brew; else DO_PHP="new:${PHP_NEW_VERSIONS%% *}"; fi; fi
    if picks "$DO_TOOLS" nest && ! has node && [ -z "$DO_NODE" ] && [ "$DO_PHP" != herd ]; then DO_NODE='--lts'; fi

    # Docker
    if wanted docker && ! docker_there && [ "$FAMILY" != none ]; then
        if [ -n "$ONLY" ]; then DO_TOOLS="${DO_TOOLS}docker "
        elif [ -z "$WSL" ]; then
            if [ "$OS" = mac ]; then k='Docker Desktop: about 1 GB, uses memory while it runs, paid for larger companies'
            else k='Docker: free, starts on first use; adds you to the "docker" group, which gives full control of this computer'; fi
            ask_choice 1 'Install Docker?' 'No' "Yes  ($k)"
            [ "$CHOICE" = 2 ] && DO_TOOLS="${DO_TOOLS}docker "
        fi
    fi

    # Fonts and terminal. In WSL the window belongs to Windows, so fonts have to be installed there.
    if wanted fonts && [ -z "$WSL" ]; then
        keys=(); LABELS=()
        font_there JetBrainsMono-Regular.ttf || { keys+=(mono); LABELS+=("$FONT_MONO_NAME  (for the editor)"); }
        font_there JetBrainsMonoNerdFont-Regular.ttf || { keys+=(nerd); LABELS+=("$FONT_NERD_NAME  (with icons, for Oh My Posh; 128 MB)"); }
        if [ -n "$YES" ]; then [ -n "$ONLY" ] && picks " ${keys[*]} " mono && DO_FONTS=' mono '
        else ask_list none 'Install fonts?' DO_FONTS "${keys[@]}"; fi
    fi
    if wanted terminal && [ "$FAMILY" != none ]; then
        k=$(terminal_mode)
        if [ -z "$TERMINAL" ] && { [ -z "$k" ] || [ -n "$ONLY" ]; }; then
            local z=''; [ "$OS" = linux ] && case ${SHELL:-} in */zsh) ;; *) z='; makes zsh your shell' ;; esac
            if [ -n "$ONLY" ]; then CHOICE=2; else CHOICE=1; fi
            ask_choice $CHOICE 'Set up the terminal?' 'Leave it as it is' "Suggestions while typing, Tab menu, git branch in the prompt  (zsh$z)" \
                'The same with Oh My Posh, a styled prompt  (also installs its icon font, 128 MB)'
            case $CHOICE in 1) TERMINAL=none ;; 2) TERMINAL=suggestions ;; 3) TERMINAL=ohmyposh ;; esac
        fi
    elif [ -n "$TERMINAL" ] && [ "$TERMINAL" != none ]; then warn "The terminal setup is not available on ${DISTRO:-this system}."; TERMINAL=none; fi
    [ "$TERMINAL" = ohmyposh ] && [ -z "$WSL" ] && ! picks "$DO_FONTS" nerd && ! font_there JetBrainsMonoNerdFont-Regular.ttf && DO_FONTS="${DO_FONTS}nerd "

    [ -n "$ONLY" ] && return 0
    # Apps with a window. In WSL these belong on the Windows side.
    if [ -z "$WSL" ]; then
        case $FAMILY in pacman|none) can='phpstorm' ;; esac
        [ "$FAMILY" = pacman ] && [ -z "$(editor_cli code)$(editor_cli cursor)" ] && info 'On Arch, VS Code and Cursor are only in the AUR. Install one from there, then run jahiz again to set it up.'
        keys=(); LABELS=()
        for k in $can; do
            case $k in
                code)     [ -z "$(editor_cli code)" ] || continue;   LABELS+=('VS Code   (free)') ;;
                cursor)   [ -z "$(editor_cli cursor)" ] || continue; LABELS+=("$(editor_label cursor)   (AI limits on the free plan)") ;;
                phpstorm) ! phpstorm_there || continue;              LABELS+=('PhpStorm  (paid; 30-day trial, free for students and open source; about 1 GB)') ;;
            esac
            keys+=("$k")
        done
        ask_list none 'Install editors?' DO_EDITORS "${keys[@]}"
    fi
    # Databases
    keys=(); LABELS=()
    for k in postgres mysql mariadb redis mongodb; do
        db_offered $k && ! db_there $k || continue
        case $k in mysql) db_there mariadb && continue ;; mariadb) db_there mysql && continue ;; esac
        keys+=("$k"); LABELS+=("$(db_label $k)")
    done
    ask_list none 'Install database servers?' DO_DBS "${keys[@]}"
    if picks "$DO_DBS" mysql && picks "$DO_DBS" mariadb; then
        ask_choice 1 'MySQL and MariaDB cannot be installed side by side. Which one?' MySQL MariaDB
        if [ "$CHOICE" = 1 ]; then DO_DBS=${DO_DBS/ mariadb/}; else DO_DBS=${DO_DBS/ mysql/}; fi
    fi
    if [ "$DO_DBS" != ' ' ]; then
        ask_choice 1 'Start the databases with the computer?' 'No, I start them when I need them  (saves memory)' 'Yes'
        [ "$CHOICE" = 2 ] && DB_BOOT=yes
    fi
    if [ -z "$WSL" ]; then
        keys=(); LABELS=()
        for k in dbeaver pgadmin workbench compass redisinsight; do
            client_offered $k && ! client_there $k || continue
            keys+=("$k"); LABELS+=("$(client_label $k)")
        done
        ask_list none 'Install a database app?' DO_CLIENTS "${keys[@]}"
    fi
}

ask_editor() {
    local k av='' ps vs labels=() keys=()
    if [ -n "$WSL" ]; then info 'Editor setup is skipped in WSL: the editor runs on Windows, so use jahiz.bat there.'; return 0; fi
    for k in code cursor; do { [ -n "$(editor_cli $k)" ] || picks "$DO_EDITORS" $k; } && av="$av $k"; done
    if [ -n "$TARGET" ]; then
        for k in code cursor; do
            { [ "$TARGET" = $k ] || [ "$TARGET" = both ]; } || continue
            if picks "$av " $k; then TARGETS="$TARGETS $k"; else result_fail "$(editor_label $k) is not installed, so it was not set up."; fi
        done
    elif [ "$av" = ' code cursor' ]; then
        ask_choice 1 'Set up which editor for Laravel + NestJS?' Both 'VS Code' "$(editor_label cursor)" 'None'
        case $CHOICE in 1) TARGETS=$av ;; 2) TARGETS=' code' ;; 3) TARGETS=' cursor' ;; esac
    elif [ -n "$av" ]; then
        ask_choice 1 "Set up $(editor_label ${av# }) for Laravel + NestJS (extensions and settings)?" Yes No
        [ "$CHOICE" = 1 ] && TARGETS=$av
    else info 'No VS Code or Cursor here, so there is no editor to set up.'; fi
    [ -z "$TARGETS" ] && return 0

    ps=$(phpstorm_dir); vs=$(editor_user_dir code)
    [ -n "$ps" ] && { labels+=("PhpStorm on this computer   (${ps##*/}: keys, theme, layout)"); keys+=(phpstorm); }
    case $TARGETS in *cursor*) [ -f "$vs/settings.json" ] && { labels+=('VS Code on this computer    (copy its settings and shortcuts to Cursor)'); keys+=(vscode); } ;; esac
    labels+=('Recommended   (keeps your theme, layout and shortcuts)'); keys+=(recommended)
    labels+=("Author's preset   (poimandres theme, compact tabs, smooth caret, and all of the settings; no more questions)"); keys+=(author)
    if [ -n "$SOURCE" ]; then case " ${keys[*]} " in *" $SOURCE "*) ;; *) warn "Settings source '$SOURCE' is not on this computer."; SOURCE='' ;; esac; fi
    [ -z "$SOURCE" ] && { ask_choice 1 'Where should the editor settings come from?' "${labels[@]}"; SOURCE=${keys[$((CHOICE - 1))]}; }
    case $SOURCE in phpstorm) SET_DIR=$ps ;; vscode) SET_DIR=$vs ;; esac

    SET_WANTS='perf prefs keys icons'
    if [ "$SOURCE" != author ]; then
        LABELS=('Lighter on the computer   (vendor, node_modules, storage are not watched or searched)'
                'Editor settings   (Pint for PHP, Prettier for TS / JS / Vue, auto save, navigation bar)'
                'PhpStorm-style shortcuts   (double Shift = search, Ctrl+Alt+N = new file)'
                'JetBrains-style file icons')
        ask_list all 'Apply these settings?' SET_WANTS perf prefs keys icons
    fi
    ask_multi none 'Add a database extension to the editor?' 'Database Client   (MySQL, PostgreSQL, SQLite, Redis, MongoDB in one panel)' 'SQLTools   (with PostgreSQL and MySQL / MariaDB drivers)' 'MongoDB for VS Code'
    is_picked 1 && DB_EXT="$DB_EXT
$DB_EXTENSIONS_1"
    is_picked 2 && DB_EXT="$DB_EXT
$DB_EXTENSIONS_2"
    is_picked 3 && DB_EXT="$DB_EXT
$DB_EXTENSIONS_3"
    return 0
}

# ---------------------------------------------------------------------------
# Doing it
# ---------------------------------------------------------------------------
show_plan() {
    local k list=()
    case $DO_PHP in herd) list+=('Laravel Herd (PHP, Composer, Node.js)') ;; new:*) list+=("PHP ${DO_PHP#new:} and Composer") ;; '') ;; *) list+=(PHP) ;; esac
    [ -n "$DO_NODE" ] && list+=("Node.js ${DO_NODE/--lts/LTS}")
    for k in $DO_TOOLS; do list+=("$(tool_label "$k")"); done
    for k in $DO_FONTS; do case $k in mono) list+=("$FONT_MONO_NAME") ;; nerd) list+=("$FONT_NERD_NAME") ;; esac; done
    case $TERMINAL in suggestions) list+=('Terminal setup') ;; ohmyposh) list+=('Terminal setup with Oh My Posh') ;; esac
    for k in $DO_EDITORS; do case $k in phpstorm) list+=(PhpStorm) ;; *) list+=("$(editor_label "$k")") ;; esac; done
    for k in $DO_DBS; do list+=("$(db_label "$k")"); done
    for k in $DO_CLIENTS; do list+=("$(client_app "$k")"); done
    for k in $TARGETS; do list+=("$(editor_label "$k"): extensions and settings"); done
    HAVE_WORK=''
    [ ${#list[@]} -eq 0 ] && return 0
    HAVE_WORK=1
    step 'Ready to install'
    for k in "${list[@]}"; do say "  - $k"; done
    # What cannot run on its own
    [ "$DO_PHP" = herd ] && say "  [YOU]  Herd: finish its setup in its own window, which opens first. It asks for your Mac password." "$C_YELLOW"
    [ "$OS" = mac ] && [ "$DO_EDITORS$DO_CLIENTS" != '  ' ] && say '  [YOU]  Homebrew may ask for your Mac password again for some apps.' "$C_YELLOW"
    [ -n "$YES" ] && return 0
    while :; do
        read_answer 'That was the last question. Start now? [Y/n]'
        case $REPLY in ''|y|yes) return 0 ;; n|no|0) say 'Nothing was installed or changed.'; exit 0 ;; esac
    done
}

# Ask for the password once, at the start, and keep it valid
get_root() {
    local need=''
    if [ "$OS" = mac ]; then { needs_brew && ! has brew; } && need=1
    else
        [ "$DO_PHP" = distro ] && need=1
        for k in $DO_TOOLS; do case $k in git|docker) need=1 ;; nest) [ -z "$DO_NODE" ] && npm_needs_root && need=1 ;; esac; done
        case $TERMINAL in suggestions|ohmyposh) need=1 ;; esac
        [ "$DO_DBS$DO_CLIENTS" != '  ' ] && need=1
        case $DO_EDITORS in *code*|*cursor*) need=1 ;; esac
        for k in curl unzip tar xz python3; do has $k || need=1; done
        [ -n "$DO_NODE" ] && libatomic_missing && need=1
        [ "$FAMILY" = none ] && need=''
    fi
    [ -z "$need" ] || [ "$(id -u)" = 0 ] && return 0
    has sudo || die 'Installing packages needs sudo, which is not on this computer. Nothing was installed.'
    if ! sudo -n true 2>/dev/null; then
        say ''; say 'Your password is needed once, to install packages:'
        sudo -v </dev/tty || die 'Without the password nothing can be installed. Nothing was changed.'
    fi
    ( while sleep 50; do sudo -n -v 2>/dev/null || exit; done ) &
    SUDO_LOOP=$!
}
needs_brew() {
    [ "$OS" = mac ] || return 1
    [ "$DO_PHP$DO_EDITORS$DO_DBS$DO_CLIENTS" != '   ' ] && return 0
    picks "$DO_TOOLS" git || picks "$DO_TOOLS" docker || picks "$DO_TOOLS" composer && return 0
    [ "$TERMINAL" = suggestions ] || [ "$TERMINAL" = ohmyposh ] || { [ -n "$TARGETS" ] && ! has python3; }
}

# attempt "Name" "what to do when it fails" installer args...
attempt() {
    local name=$1 help=$2; shift 2
    if "$@"; then result_ok "$name installed"; else result_fail "Not installed: $name. $help"; return 1; fi
}
do_env() {
    local k v again='Run jahiz again to retry; the log has the details.'
    if needs_brew && ! ensure_brew; then return 1; fi
    ensure_basics
    # Herd first: its window needs you, and you are still here
    if [ -n "$DO_PHP" ]; then
        step PHP
        case $DO_PHP in
            herd)   attempt 'Laravel Herd' 'Open Herd, finish its setup, then run jahiz again.' install_herd ;;
            brew)   brew_install PHP "$PHP_BREW"; attempt PHP "$again" has php ;;
            new:*)  attempt 'PHP and Composer' "$again" install_php_new "${DO_PHP#new:}" ;;
            distro) attempt PHP "$again" install_php_distro ;;
        esac
        if has php; then v=$(version_of php --version); info "PHP $v"
            case $v in 8.[0-2]|8.[0-2].*|7.*) next_step "PHP $v is older than new Laravel versions need. Run jahiz again after removing it to get a newer one." ;; esac
        fi
        # Herd was chosen for Node.js too, but did not bring it
        [ "$DO_PHP" = herd ] && ! has node && DO_NODE='--lts'
    fi
    if picks "$DO_TOOLS" git; then step Git; attempt Git "$again" install_git; fi
    if [ -n "$DO_NODE" ]; then step Node.js; attempt Node.js "$again" install_node "$DO_NODE"; fi
    if picks "$DO_TOOLS" composer; then step Composer
        if has php; then attempt Composer "$again" install_composer; else result_fail 'Composer was not installed: it needs PHP.'; fi
    fi
    if picks "$DO_TOOLS" nest; then step 'NestJS CLI'
        if has npm; then attempt 'NestJS CLI' "$again" install_nest; else result_fail 'NestJS CLI was not installed: it needs Node.js.'; fi
    fi
    if [ -n "$DO_PHP$DO_NODE" ] || [ "$DO_TOOLS" != ' ' ] || [ "$TERMINAL" = ohmyposh ]; then write_path_block; fi
    if picks "$DO_TOOLS" docker; then step Docker; attempt Docker "$again" install_docker; fi
    if [ "$DO_FONTS" != ' ' ]; then step Fonts
        picks "$DO_FONTS" mono && attempt "$FONT_MONO_NAME" "$again" install_font_mono
        picks "$DO_FONTS" nerd && attempt "$FONT_NERD_NAME" "$again" install_font_nerd
    fi
    case $TERMINAL in suggestions|ohmyposh) step Terminal; attempt 'Terminal setup' "$again" install_terminal ;; esac
    if [ "$DO_EDITORS" != ' ' ]; then step Editors
        for k in $DO_EDITORS; do
            case $k in phpstorm) attempt PhpStorm 'Get it from https://www.jetbrains.com/phpstorm/download/' install_phpstorm ;;
                code) attempt 'VS Code' 'Get it from https://code.visualstudio.com/download' install_code ;;
                cursor) attempt Cursor 'Get it from https://cursor.com/download' install_cursor ;; esac
        done
    fi
    if [ "$DO_DBS" != ' ' ]; then step Databases
        for k in $DO_DBS; do
            attempt "$(db_label $k)" "$again" install_db $k || continue
            [ "$FAMILY" = brew ] && continue
            case $k in postgres) next_step 'PostgreSQL: create your first user with: sudo -u postgres createuser --interactive --pwprompt' ;; mysql|mariadb) next_step "$(db_label $k): open it as admin with: sudo $k" ;; esac
        done
        if [ "$DB_BOOT" = no ]; then
            v=''; for k in $DO_DBS; do v="$v $(db_service $k)"; done
            if [ "$FAMILY" = brew ]; then next_step "Databases run now but not after a restart. Start one with: brew services run <name>  (names:$v)"
            elif has_systemd; then next_step "Databases run now but not after a restart. Start them with: sudo systemctl start$v"; fi
        fi
    fi
    if [ "$DO_CLIENTS" != ' ' ]; then step 'Database apps'
        for k in $DO_CLIENTS; do attempt "$(client_app $k)" "$again" install_client $k; done
    fi
}

backup_file() {
    [ -f "$1" ] || return 0
    cp "$1" "$1.bak-$STAMP" || return 1
    ls -1t "$1".bak-* 2>/dev/null | tail -n +6 | while IFS= read -r f; do rm -f "$f"; done
}
do_editor() {   # do_editor code|cursor
    local ed=$1 label cli reg host udir edir slots line state role name id ver note roles='' ids=() names=() failed='' gone='' icons='' docker='' n=0 php='' font=''
    label=$(editor_label "$ed"); step "$label"
    cli=$(editor_cli "$ed")
    [ -n "$cli" ] || { result_fail "$label was not set up, because it is not installed."; return 1; }
    has python3 || { result_fail "$label was not set up: python3 is missing."; return 1; }
    if [ "$ed" = code ]; then reg=marketplace; host=marketplace.visualstudio.com; else reg=openvsx; host=open-vsx.org; fi
    udir=$(editor_user_dir "$ed"); edir=$(editor_ext_dir "$ed")
    "$cli" --list-extensions 2>/dev/null </dev/null >"$TMP/have" || : >"$TMP/have"
    picks " $SET_WANTS " icons && icons=1
    docker_there && docker=1
    slots=$(py slots "$SOURCE" "$SET_DIR" "$icons" "$docker" "$EXTENSIONS$DB_EXT" 2>>"$LOG_FILE") || { result_fail "$label was not set up: the settings of $SOURCE could not be read."; return 1; }
    wait_online $host
    info 'Checking that the extensions are available'
    py resolve $reg "$slots" "$TMP/have" >"$TMP/slots" 2>>"$LOG_FILE" || { result_fail "$label: the extension list could not be checked."; return 1; }
    cat "$TMP/slots" >>"$LOG_FILE"
    while IFS='|' read -r state role name id ver note; do
        case $state in
            have) n=$((n + 1)); case $role in -|docker) ;; *) roles="$roles $role=$id" ;; esac ;;
            get) ids+=("$id"); names+=("$role") ;;
            '#') info "$role" ;;
            unchecked) failed="$failed, $name" ;;
            *) if [ "$role" = theme ]; then info "The theme is not available for $label; the current one stays."; else gone="$gone, $name"; fi ;;
        esac
    done <"$TMP/slots"
    [ $n -gt 0 ] && ok "Already installed: $n"
    if [ ${#ids[@]} -gt 0 ]; then
        local args=() i
        for id in "${ids[@]}"; do args+=(--install-extension "$id"); done
        # All in one call: starting the editor for each one is slow and heavy
        run "Installing ${#ids[@]} extensions" "$cli" "${args[@]}" --force
        i=0
        for id in "${ids[@]}"; do
            ext_there "$edir" "$id" || { wait_online $host; run "Trying $id again" "$cli" --install-extension "$id" --force; }
            if ext_there "$edir" "$id"; then
                echo "$id" >>"$TMP/have"
                case ${names[$i]} in -|docker) ;; *) roles="$roles ${names[$i]}=$id" ;; esac
            else failed="$failed, $id"; fi
            i=$((i + 1))
        done
    fi
    [ -n "$gone" ] && warn "Not available for $label any more, skipped: ${gone#, }"
    if [ -n "$failed" ]; then result_fail "$label: these extensions were not installed: ${failed#, }. Run jahiz again to retry."; else result_ok "$label: extensions"; fi

    mkdir -p "$udir"; STAMP=$(date +%Y%m%d-%H%M%S)
    has php && php=$(command -v php)
    { [ "$TERMINAL" = ohmyposh ] || [ "$(terminal_mode)" = ohmyposh ]; } && font='JetBrainsMono Nerd Font'
    if backup_file "$udir/settings.json" && backup_file "$udir/keybindings.json" &&
        py settings "$SOURCE" "$SET_DIR" "$udir" "$edir" "$TMP/have" "$SET_WANTS" "$php" "$roles" "$font" >"$TMP/out" 2>&1; then
        while IFS= read -r line; do info "$line"; done <"$TMP/out"
        result_ok "$label: settings"
    else
        cat "$TMP/out" >>"$LOG_FILE"
        result_fail "$label: settings were not changed, because the current ones could not be read ($(tail -n 1 "$TMP/out"))."
    fi
    next_step "Restart $label if it is open."
}
ext_there() {
    local want; want=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
    [ -n "$(ls -1 "$1" 2>/dev/null | tr '[:upper:]' '[:lower:]' | grep -F -- "$want-" | grep "^${want//./\\.}-" | head -n 1)" ]
}

finish() {
    local x n
    step 'Done'
    [ -z "$HAVE_WORK" ] && [ ${#FAILED[@]} -eq 0 ] && ok 'There was nothing to install.'
    for x in "${RESULTS[@]}"; do ok "$x"; done
    if [ ${#FAILED[@]} -gt 0 ]; then say ''; say 'Not finished:' "$C_RED"; for x in "${FAILED[@]}"; do err "$x"; done; fi
    [ -n "$HAVE_WORK" ] && [ -z "$SKIP_ENV" ] && [ ${#RESULTS[@]} -gt 0 ] && NEXT=('Open a new terminal, so it finds the new tools.' "${NEXT[@]}")
    if [ ${#NEXT[@]} -gt 0 ]; then say ''; say 'Still to do:' "$C_YELLOW"; n=0; for x in "${NEXT[@]}"; do n=$((n + 1)); say "  $n. $x"; done
    elif [ ${#FAILED[@]} -eq 0 ] && [ ${#RESULTS[@]} -gt 0 ]; then say ''; say 'Everything you chose is ready.' "$C_GREEN"; fi
    say ''; say "Log: $LOG_FILE" "$C_GRAY"
    [ ${#FAILED[@]} -eq 0 ]
}

# ---------------------------------------------------------------------------
# --dry-run and --restore
# ---------------------------------------------------------------------------
check_url() {   # check_url "Name" URL
    local code; code=$(curl -sSL -o /dev/null -r 0-0 --max-time 40 --retry 3 -w '%{http_code}' "$2" 2>/dev/null)
    case $code in
        2*) ok "$1" ;;
        404|410) err "$1: not there any more ($2)"; BAD=1 ;;
        *) warn "$1: could not be checked (HTTP $code, $2)"; UNSURE=1 ;;
    esac
}
check_pkg() {
    case $FAMILY in
        apt) apt-cache show "$1" 2>/dev/null | grep -q . ;;
        dnf) [ -n "$(dnf -q repoquery "$1" 2>/dev/null)" ] ;;
        pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
    esac && ok "$1" || { err "$1: no such package"; BAD=1; }
}
dry_run() {
    local k v e line state role name id ver note
    BAD=''; UNSURE=''
    if [ -z "$SKIP_ENV" ]; then
        step "Packages for ${DISTRO:-this system}"
        if [ "$OS" = mac ]; then
            for k in $PHP_BREW composer git zsh-autosuggestions zsh-syntax-highlighting oh-my-posh $(for e in postgres mysql mariadb redis; do db_packages $e; done); do check_url "$k" "https://formulae.brew.sh/api/formula/$k.json"; done
            for k in herd docker-desktop visual-studio-code grok-build-app phpstorm $(for e in dbeaver pgadmin workbench compass redisinsight; do client_cask $e; done); do check_url "$k (app)" "https://formulae.brew.sh/api/cask/$k.json"; done
            check_url 'MongoDB tap' https://raw.githubusercontent.com/mongodb/homebrew-brew/HEAD/Formula/mongodb-community.rb
            check_url 'Homebrew installer' https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh
        else
            local pkgs='git curl unzip zsh zsh-autosuggestions zsh-syntax-highlighting php-cli docker.io'
            case $FAMILY in
                apt) if [ "$DISTRO_ID" = debian ]; then pkgs="$pkgs docker-compose"; else pkgs="$pkgs docker-compose-v2 docker-buildx"; fi ;;
                dnf) pkgs="${pkgs/docker.io/moby-engine} docker-compose docker-buildx" ;;
                pacman) pkgs="${pkgs/php-cli docker.io/php php-pgsql} docker docker-compose docker-buildx dbeaver" ;;
                *) pkgs=''; warn 'jahiz cannot install packages on this system; only the tools for your user were checked.' ;;
            esac
            for k in postgres mysql mariadb redis; do db_offered $k && pkgs="$pkgs $(db_packages $k)"; done
            for k in $pkgs; do check_pkg "$k"; done
            for v in $PHP_NEW_VERSIONS; do check_url "PHP $v (php.new)" "https://php.new/install/linux/$v"; done
            check_url 'Composer' https://getcomposer.org/installer
            check_url 'Oh My Posh' https://ohmyposh.dev/install.sh
            check_url 'PhpStorm' 'https://data.services.jetbrains.com/products/releases?code=PS&latest=true&type=release'
            case $FAMILY in
                apt) check_url 'VS Code repository' https://packages.microsoft.com/repos/code/dists/stable/InRelease
                     check_url 'Cursor repository' https://downloads.cursor.com/aptrepo/dists/stable/InRelease; client_offered dbeaver && check_url DBeaver "$(dbeaver_url)" ;;
                dnf) check_url 'VS Code repository' https://packages.microsoft.com/yumrepos/vscode/repodata/repomd.xml
                     check_url 'Cursor repository' https://downloads.cursor.com/yumrepo/repodata/repomd.xml; client_offered dbeaver && check_url DBeaver "$(dbeaver_url)" ;;
            esac
        fi
        check_url "nvm $NVM_VERSION" "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh"
        check_url 'NestJS CLI' https://registry.npmjs.org/@nestjs/cli/latest
        check_url "$FONT_MONO_NAME" "$FONT_MONO_URL"; check_url "$FONT_NERD_NAME" "$FONT_NERD_URL"
    fi
    if [ -z "$SKIP_EDITOR" ] && ! has python3; then warn 'python3 is missing, so the extensions could not be checked.'; UNSURE=1
    elif [ -z "$SKIP_EDITOR" ]; then
        : >"$TMP/have"
        for e in code cursor; do
            [ -z "$TARGET" ] || [ "$TARGET" = both ] || [ "$TARGET" = $e ] || continue
            step "Extensions for $(editor_label $e)"
            v=openvsx; [ $e = code ] && v=marketplace
            py resolve $v "$EXTENSIONS
$DB_EXTENSIONS_1
$DB_EXTENSIONS_2
$DB_EXTENSIONS_3
$THEME_EXTENSIONS" "$TMP/have" >"$TMP/slots" || { err 'The lookup failed.'; UNSURE=1; }
            while IFS='|' read -r state role name id ver note; do
                case $state in
                    '#') warn "$role" ;;
                    get) ok "$name: $id $ver${note:+  ($note)}" ;;
                    unchecked) warn "$name: $note"; UNSURE=1 ;;
                    *) if [ "$role" = theme ]; then warn "$name: $note (optional)"; else err "$name: $note"; BAD=1; fi ;;
                esac
            done <"$TMP/slots"
        done
    fi
    step 'Dry run'
    [ -n "$BAD" ] && { err 'Something is not available any more. Nothing was installed or changed.'; return 2; }
    [ -n "$UNSURE" ] && { warn 'Some things could not be checked. Nothing was installed or changed.'; return 3; }
    ok 'Everything is available. Nothing was installed or changed.'
}
restore() {
    local e dir stamps s labels n f found=''
    for e in code cursor; do
        [ -z "$TARGET" ] || [ "$TARGET" = both ] || [ "$TARGET" = $e ] || continue
        dir=$(editor_user_dir $e)
        stamps=$(ls -1 "$dir" 2>/dev/null | sed -nE 's/^(settings|keybindings)\.json\.bak-([0-9]{8}-[0-9]{6})$/\2/p' | sort -ru)
        [ -n "$stamps" ] || continue
        found=1; labels=()
        for s in $stamps; do
            n=''; for f in settings keybindings; do [ -f "$dir/$f.json.bak-$s" ] && n="$n $f"; done
            labels+=("${s:0:4}-${s:4:2}-${s:6:2} ${s:9:2}:${s:11:2}:${s:13:2}  ($(echo $n | sed 's/ /, /'))")
        done
        ask_choice 1 "Restore which backup of $(editor_label $e)? (newest first)" "${labels[@]}"
        s=$(echo "$stamps" | sed -n "${CHOICE}p")
        for f in settings keybindings; do
            [ -f "$dir/$f.json.bak-$s" ] || continue
            [ -f "$dir/$f.json" ] && cp "$dir/$f.json" "$dir/$f.json.before-restore-$(date +%Y%m%d-%H%M%S)"
            cat "$dir/$f.json.bak-$s" >"$dir/$f.json" && ok "$f.json restored"
        done
    done
    [ -n "$found" ] || { warn 'No backups were found.'; return 1; }
    info 'Extensions were not removed. Restart the editor to load the restored settings.'
}

# ---------------------------------------------------------------------------
bad_option() { echo "jahiz: $1 (see --help)" >&2; exit 1; }
one_of() { local v=$1 k; shift; for k in "$@"; do [ "$v" = "$k" ] && return 0; done; return 1; }
main() {
    YES=''; ONLY=''; TERMINAL=''; TARGET=''; SOURCE=''; SKIP_ENV=''; SKIP_EDITOR=''; HAVE_WORK=''
    local mode=run k rc
    while [ $# -gt 0 ]; do
        case $1 in --*=*) k=${1#*=}; set -- "${1%%=*}" "$k" "${@:2}" ;; esac
        case $1 in
            --only|--terminal|--target|--source) [ $# -ge 2 ] || bad_option "$1 needs a value" ;;
        esac
        case $1 in
            -y|--yes) YES=1 ;;
            --only) ONLY="$ONLY $(printf '%s' "$2" | tr ',[:upper:]' ' [:lower:]')"; shift
                    for k in $ONLY; do one_of "$k" $ENV_KEYS fonts terminal || bad_option "--only: unknown name '$k'"; done
                    [ -n "${ONLY// /}" ] || bad_option '--only needs a list' ;;
            --terminal) TERMINAL=$2; shift; one_of "$TERMINAL" suggestions ohmyposh none || bad_option '--terminal: suggestions, ohmyposh or none' ;;
            --target) TARGET=$2; shift; one_of "$TARGET" cursor code both || bad_option '--target: cursor, code or both' ;;
            --source) SOURCE=$2; shift; one_of "$SOURCE" phpstorm vscode recommended author || bad_option '--source: phpstorm, vscode, recommended or author' ;;
            --skip-env) SKIP_ENV=1 ;;
            --skip-editor) SKIP_EDITOR=1 ;;
            --check-only) mode=check ;;
            --dry-run) mode=dry ;;
            --restore) mode=restore ;;
            --version) echo "jahiz $JAHIZ_VERSION"; return 0 ;;
            -h|--help) usage; return 0 ;;
            *) bad_option "unknown option '$1'" ;;
        esac
        shift
    done
    [ -n "$ONLY" ] && [ -n "$SKIP_ENV" ] && bad_option '--only picks tools, so it cannot be used with --skip-env'
    [ -n "$ONLY" ] && SKIP_EDITOR=1

    case ${TERM:-dumb} in dumb) TERM=xterm ;; esac; export TERM   # some installers stop without it
    detect_system; setup_output; setup_log
    TMP=$(mktemp -d "${TMPDIR:-/tmp}/jahiz.XXXXXX") || exit 1
    trap cleanup EXIT; trap on_interrupt INT TERM
    command -v curl >/dev/null 2>&1 || [ "$OS" = linux ] || die 'curl is missing.'
    say "jahiz  v$JAHIZ_VERSION  ($DISTRO, $ARCH)" "$C_BOLD"
    refresh_path

    case $mode in
        check) show_installed; return ;;
        dry) dry_run; return ;;
        restore) setup_input; restore; return ;;
    esac
    setup_input
    [ -n "$SKIP_ENV" ] || show_installed || true
    [ "$FAMILY" = none ] && [ -z "$SKIP_ENV" ] && warn "jahiz knows the package managers of Debian / Ubuntu, Fedora and Arch. On ${DISTRO:-this system} it can only install what goes into your home folder."
    [ -n "$YES" ] || [ -n "$ONLY" ] || say 'A few questions first; after that it installs on its own. Enter takes the default.' "$C_CYAN"
    if [ -n "$SKIP_ENV" ]; then TERMINAL=''; else ask_env; fi
    [ -n "$SKIP_EDITOR" ] || ask_editor
    show_plan
    if [ -n "$HAVE_WORK" ]; then
        get_root
        do_env
        for k in $TARGETS; do refresh_path; do_editor $k; done
    fi
    finish; rc=$?
    return $rc
}

main "$@"
