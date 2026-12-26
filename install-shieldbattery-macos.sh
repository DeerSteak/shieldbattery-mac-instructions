#!/bin/bash
# Interactive installer for ShieldBattery on Apple Silicon macOS.
# Based on the working Soju 1.14.72 / launcher-support-v4 / ShieldBattery 12.5.5
# configuration verified on an M5 Pro, macOS 27.3.1 (2026-12-25).
# No sudo, Wine/DXMT compilation, or CrossOver installation is performed here.
# Compatible with the macOS system Bash (3.2+).
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash install-shieldbattery-macos.sh [--installer /path/to/ShieldBattery-setup.exe]

Guides you through:
  1. Soju and Windows Battle.net setup
  2. Installing/testing StarCraft: Remastered
  3. Creating Soju's patched Wine/DXMT runtime
  4. Cloning the working Battle.net bottle
  5. Installing ShieldBattery from its official Windows installer
  6. Creating ~/bin/shieldbattery

Homebrew must be installed first: https://brew.sh/
Download the Windows ShieldBattery installer from https://shieldbattery.net/.
The newest numerically versioned ShieldBattery-setup-*.exe in Downloads or
the current directory is selected automatically (case-insensitive).
Use --installer to select a specific installer or another location.
Existing ShieldBattery bottles and launchers are not overwritten.
HELP
}

fail() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }
confirm() {
    local answer
    printf '%s [y/N] ' "$1"
    if ! IFS= read -r answer; then fail 'No input received; rerun interactively in Terminal.'; fi
    case "$answer" in [yY]|[yY][eE][sS]) return 0 ;; *) return 1 ;; esac
}
pause() {
    printf '%s\nPress Return when ready (Ctrl-C to stop). ' "$1"
    IFS= read -r unused || fail 'No input received; rerun interactively in Terminal.'
}

INSTALLER=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --installer)
            [ "$#" -ge 2 ] || fail '--installer requires a path.'
            INSTALLER="$2"; shift 2 ;;
        *) fail "Unknown argument: $1 (use --help)." ;;
    esac
done

[ "$(uname -s)" = Darwin ] || fail 'This guide is for macOS.'
[ "$(uname -m)" = arm64 ] || fail 'Run this from a native Apple Silicon Terminal (not a Rosetta shell).'
[ -n "${HOME:-}" ] || fail 'HOME is not set.'

BASE="$HOME/.battlenet-macos"
ORIGINAL="$BASE/bottle"
TARGET="$BASE/shieldbattery-bottle"
CX_ENGINE="$BASE/cx26-engine"
ENGINE="$BASE/cx26-engine-launchers"
LAUNCHER="$HOME/bin/shieldbattery"
GAME_REL='drive_c/Program Files (x86)/StarCraft/x86_64/StarCraft.exe'
DB_REL='drive_c/ProgramData/Battle.net/Agent/product.db'
BN_REL='drive_c/Program Files (x86)/Battle.net/Battle.net.exe'

# Use the standard Soju paths, even if an unrelated Wine environment is active.
export SOJU_BASE="$BASE"
export SOJU_CX_ENGINE="$CX_ENGINE"
export SOJU_LAUNCHER_ENGINE="$ENGINE"
unset WINEPREFIX CX_ACTIVE_GRAPHICS_BACKEND CX_GRAPHICS_BACKEND WINEDLLOVERRIDES

printf '\nShieldBattery on Apple Silicon macOS\n'
printf 'This uses Soju\047s prebuilt patched DXMT runtime, not CrossOver.\n'
printf 'Existing Battle.net data is cloned; the original bottle is retained.\n'
printf 'Unofficial setup; tested versions: Soju 1.14.72, ShieldBattery 12.5.5.\n'
confirm 'Continue?' || exit 0

step '1/6 — Prepare Homebrew, Soju and Battle.net'
if ! command -v brew >/dev/null 2>&1 && [ -x /opt/homebrew/bin/brew ]; then
    export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
fi
command -v brew >/dev/null 2>&1 || fail 'Install Homebrew from https://brew.sh/ and rerun this script.'
if [ -z "$(brew list --versions soju 2>/dev/null || true)" ]; then
    confirm 'Install Soju using Homebrew?' || fail 'Soju is required.'
    brew install BCD1210/soju/soju
fi
SOJU_PREFIX="$(brew --prefix soju)"
SOJU="$SOJU_PREFIX/bin/soju"
HELPER="$SOJU_PREFIX/libexec/scripts/launcher-engine.sh"
[ -x "$SOJU" ] || fail "Soju executable not found: $SOJU"
[ -f "$HELPER" ] || fail 'This version of Soju does not provide launcher-engine.sh. See the README for the tested version.'

if [ ! -x "$CX_ENGINE/bin/wine" ] || [ ! -f "$ORIGINAL/$BN_REL" ] ||
   [ ! -f "$CX_ENGINE/lib/external/libd3dshared.dylib" ]; then
    printf 'Select Battle.net in Soju\047s installer. Follow its Rosetta/GPTK prompts.\n'
    confirm 'Run the Soju installer now?' || fail 'Complete Soju setup first.'
    "$SOJU" install
fi
[ -x "$CX_ENGINE/bin/wine" ] || fail 'Soju Wine engine is missing. Run soju doctor.'
[ -f "$ORIGINAL/$BN_REL" ] || fail 'Windows Battle.net is missing. Run soju install and select Battle.net.'
[ -f "$CX_ENGINE/lib/external/libd3dshared.dylib" ] || fail 'Apple GPTK is missing. Complete Soju setup and run soju doctor.'

step '2/6 — Install and test StarCraft: Remastered'
if [ -f "$ORIGINAL/$GAME_REL" ] && [ -s "$ORIGINAL/$DB_REL" ]; then
    printf 'Existing Windows StarCraft installation and Battle.net installation record found.\n'
fi
if [ ! -f "$ORIGINAL/$GAME_REL" ] || [ ! -s "$ORIGINAL/$DB_REL" ] ||
   ! confirm 'Has StarCraft already been tested successfully in this Soju bottle?'; then
    printf 'Launch Battle.net, sign in, install StarCraft: Remastered, and play a test game.\n'
    printf 'Exit StarCraft, then fully quit Battle.net before continuing.\n'
    confirm 'Launch Windows Battle.net now?' || fail 'Complete the game installation and rerun.'
    if ! "$SOJU" battlenet; then
        printf 'Battle.net returned a nonzero status; check that the game works before proceeding.\n' >&2
    fi
    pause 'Finish the installation/test and quit both applications.'
fi
[ -f "$ORIGINAL/$GAME_REL" ] || fail 'The Windows StarCraft executable is missing from the default Soju game location.'
[ -s "$ORIGINAL/$DB_REL" ] || fail 'Battle.net installation record is missing or empty.'
confirm 'StarCraft has been tested and all applications in the original Soju bottle are closed?' || fail 'Close the original bottle before cloning.'
if confirm 'Stop any leftover processes in the original Soju Battle.net bottle before cloning?'; then
    # Soju kill is scoped to the normal Battle.net prefix; confirm before using it.
    "$SOJU" kill
fi

step '3/6 — Prepare the patched Wine/DXMT launcher runtime'
printf 'Fully quit any applications using Soju\047s alternate launcher engine before this step.\n'
confirm 'Prepare or refresh the patched runtime using Soju\047s helper?' || fail 'The patched runtime is required.'
bash "$HELPER"
[ -x "$ENGINE/bin/wine" ] || fail 'Patched Wine executable is missing.'
[ -x "$ENGINE/bin/wineserver" ] || fail 'Patched wineserver is missing.'
[ -f "$ENGINE/lib/wine/x86_64-unix/winemac.so" ] || fail 'Patched Mac driver is missing.'
[ -f "$ENGINE/lib/wine/x86_64-unix/winemetal.so" ] || fail 'DXMT winemetal.so is missing.'

step '4/6 — Create a separate ShieldBattery bottle'
if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
    [ -d "$TARGET/drive_c" ] && [ -f "$TARGET/system.reg" ] || fail "Existing path is not a usable Wine bottle: $TARGET"
    [ -f "$TARGET/$GAME_REL" ] && [ -s "$TARGET/$DB_REL" ] || fail 'Existing ShieldBattery bottle does not contain the game and installation record. Back it up and resolve this manually.'
    confirm 'Reuse the existing ShieldBattery bottle without cloning over it?' || fail 'Existing bottle preserved.'
else
    printf 'Cloning the working Battle.net bottle via APFS copy-on-write (where supported).\n'
    printf 'This can retain your Battle.net sign-in state; never share the cloned bottle.\n'
    # Stage the copy under a unique directory so an interrupted copy does not
    # masquerade as a complete ShieldBattery bottle on a subsequent run.
    STAGE="$(mktemp -d "$BASE/.shieldbattery-clone.XXXXXX")"
    trap 'if [ -n "${STAGE:-}" ]; then printf "Incomplete clone preserved at %s\n" "$STAGE" >&2; fi' EXIT
    cp -Rc "$ORIGINAL" "$STAGE/bottle"
    [ -f "$STAGE/bottle/$GAME_REL" ] && [ -s "$STAGE/bottle/$DB_REL" ] || fail 'Cloned bottle is incomplete.'
    [ ! -e "$TARGET" ] && [ ! -L "$TARGET" ] || fail 'A ShieldBattery bottle appeared during the copy; nothing was overwritten.'
    mv "$STAGE/bottle" "$TARGET"
    rmdir "$STAGE"
    STAGE=""
    trap - EXIT
fi

# Match the known-working launch environment. Do not use the normal CX engine
# or Soju's normal Battle.net launch script in this prefix.
export ENGINE
export WINEPREFIX="$TARGET"
export DYLD_FALLBACK_LIBRARY_PATH="$ENGINE/lib:/usr/lib"
export ROSETTA_ADVERTISE_AVX=1
export WINEMSYNC=1
export WINE_SIMULATE_WRITECOPY=1
export WINEDLLOVERRIDES="winemenubuilder.exe="
export WINEDEBUG=fixme-all

find_shieldbattery() {
    # Locate the default installer layout, regardless of the Wine username.
    local candidate count=0 result=""
    for candidate in "$TARGET"/drive_c/users/*/AppData/Local/Programs/shieldbattery-app/ShieldBattery.exe; do
        if [ -f "$candidate" ]; then result="$candidate"; count=$((count + 1)); fi
    done
    if [ "$count" -eq 1 ]; then printf '%s\n' "$result"; return 0; fi
    return 1
}

# Compare 2–4 numeric version components, treating omitted components as zero.
# The filename parser limits each component to nine digits to avoid overflow.
version_is_newer() {
    local -a left right
    local i a b
    IFS=. read -r -a left <<< "$1"
    IFS=. read -r -a right <<< "$2"
    for i in 0 1 2 3; do
        a=${left[$i]:-0}; b=${right[$i]:-0}
        if (( 10#$a > 10#$b )); then return 0; fi
        if (( 10#$a < 10#$b )); then return 1; fi
    done
    return 1
}

find_latest_installer() (
    # Run in a subshell so case-insensitive matching does not affect other code.
    shopt -s nullglob nocaseglob nocasematch
    local dir candidate filename version best_version="" best_path=""
    local pattern='^shieldbattery-setup-([0-9]{1,9}(\.[0-9]{1,9}){1,3})( \([0-9]+\))?\.exe$'
    for dir in "$HOME/Downloads" "$PWD"; do
        [ -d "$dir" ] || continue
        for candidate in "$dir"/shieldbattery-setup-*.exe; do
            [ -f "$candidate" ] || continue
            filename=${candidate##*/}
            # Exclude partial downloads and non-numeric/prerelease names.
            if [[ "$filename" =~ $pattern ]]; then
                version=${BASH_REMATCH[1]}
                if [ -z "$best_version" ] || version_is_newer "$version" "$best_version"; then
                    best_version="$version"
                    best_path="$candidate"
                fi
            fi
        done
    done
    [ -n "$best_path" ] || return 1
    printf '%s\n' "$best_path"
)

step '5/6 — Update the prefix and install ShieldBattery'
if APP_EXE="$(find_shieldbattery)"; then
    printf 'Existing ShieldBattery executable found: %s\n' "$APP_EXE"
    printf 'Skipping wineboot and the installer to preserve the existing setup.\n'
else
    "$ENGINE/bin/wine" wineboot -u
    if [ -z "$INSTALLER" ]; then
        printf 'Looking for the newest ShieldBattery-setup-*.exe in Downloads and the current directory.\n'
        if INSTALLER="$(find_latest_installer)"; then
            printf 'Selected newest local installer: %s\n' "$INSTALLER"
        else
            printf 'No versioned installer found. Download it from https://shieldbattery.net/.\n'
            if confirm 'Open the official ShieldBattery website in your browser?'; then
                open 'https://shieldbattery.net/' || true
            fi
            pause 'Download the Windows installer to Downloads before continuing.'
            if INSTALLER="$(find_latest_installer)"; then
                printf 'Selected newest local installer: %s\n' "$INSTALLER"
            else
                printf 'Enter the full path to the downloaded .exe (no shell quoting): '
                IFS= read -r INSTALLER || fail 'Installer path was not provided.'
            fi
        fi
    fi
    # Accept a literal ~/ prefix, without eval or shell expansion.
    case "$INSTALLER" in '~/'*) INSTALLER="$HOME/${INSTALLER:2}" ;; esac
    [ -f "$INSTALLER" ] || fail "Installer not found: $INSTALLER"
    case "$INSTALLER" in *.[eE][xX][eE]) ;; *) fail 'Expected a Windows .exe installer.' ;; esac
    # Turn a relative installer path into an absolute path for Wine.
    case "$INSTALLER" in /*) ;; *) INSTALLER="$PWD/$INSTALLER" ;; esac
    printf 'Installer: %s\n' "$INSTALLER"
    confirm 'Run this ShieldBattery installer downloaded from the official website?' || fail 'Installation canceled.'
    printf 'Complete the installer using its default location. You may launch ShieldBattery when offered.\n'
    if ! "$ENGINE/bin/wine" "$INSTALLER"; then
        printf 'Installer returned a nonzero status; checking whether installation completed.\n' >&2
    fi
    pause 'Complete the installer and check whether the ShieldBattery interface renders.'
    APP_EXE="$(find_shieldbattery)" || fail 'ShieldBattery was not found in the default location. Check the installation and rerun.'
fi

step '6/6 — Create the reusable launcher'
mkdir -p "$HOME/bin"
if [ -e "$LAUNCHER" ] || [ -L "$LAUNCHER" ]; then
    printf 'Existing launcher preserved: %s\n' "$LAUNCHER"
    printf 'Review it manually against the README if it targets a different runtime or bottle.\n'
else
    APP_REL="${APP_EXE#"$TARGET/"}"
    # noclobber prevents overwriting a launcher created while this script runs.
    (
        set -o noclobber
        {
            cat <<'LAUNCH'
#!/bin/bash
set -e
export ENGINE="$HOME/.battlenet-macos/cx26-engine-launchers"
export WINEPREFIX="$HOME/.battlenet-macos/shieldbattery-bottle"
export DYLD_FALLBACK_LIBRARY_PATH="$ENGINE/lib:/usr/lib"
export ROSETTA_ADVERTISE_AVX=1
export WINEMSYNC=1
export WINE_SIMULATE_WRITECOPY=1
export WINEDLLOVERRIDES="winemenubuilder.exe="
export WINEDEBUG=fixme-all
unset CX_ACTIVE_GRAPHICS_BACKEND CX_GRAPHICS_BACKEND
LAUNCH
            printf 'APP_REL=%q\n' "$APP_REL"
            cat <<'LAUNCH'
APP_EXE="$WINEPREFIX/$APP_REL"
[ -x "$ENGINE/bin/wine" ] || { echo "Patched Wine runtime not found." >&2; exit 1; }
[ -f "$APP_EXE" ] || { echo "ShieldBattery executable not found: $APP_EXE" >&2; exit 1; }
cd "$(dirname "$APP_EXE")"
exec "$ENGINE/bin/wine" "$APP_EXE" "$@"
LAUNCH
        } > "$LAUNCHER"
    )
    chmod +x "$LAUNCHER"
    bash -n "$LAUNCHER"
    printf 'Created %s\n' "$LAUNCHER"
fi

printf '\nSetup complete. No multiplayer test was performed by this script.\n'
printf 'Launch ShieldBattery with: ~/bin/shieldbattery\n'
printf 'Sign in, verify StarCraft is detected, and complete a test match.\n'
printf 'If asked for StarCraft\047s location, use C:\\Program Files (x86)\\StarCraft.\n'
printf 'For troubleshooting, see README-ShieldBattery-macOS.md.\n'
