#!/bin/bash
# Interactive installer for ShieldBattery on Apple Silicon macOS.
# Based on the working Soju 1.14.72 / launcher-support-v4 / ShieldBattery 12.5.5
# configuration verified on an M5 Pro, macOS 27.3.1 (2026-12-25).
# Homebrew and Apple prerequisites may prompt for administrator access.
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
  6. Creating ~/bin/shieldbattery, ~/bin/battlenet and optional Desktop shortcuts

Offers to install Homebrew from https://brew.sh/ if needed.
Download the Windows ShieldBattery installer from https://shieldbattery.net/.
The newest numerically versioned ShieldBattery-setup-*.exe in Downloads or
the current directory is selected automatically (case-insensitive).
Use --installer to select a specific installer or another location.
Choose RetinaMode on (192 DPI), off (96 DPI), or Return to keep current settings.
Existing bottles and launchers are preserved.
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
            [ -n "$2" ] || fail "Expected a nonempty installer path."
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
unset ENGINE SOJU_PLATFORMS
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

runtime_ready() {
    local arch dll
    [ -s "$ENGINE/.soju-launcher-engine" ] &&
        [ -x "$ENGINE/bin/wine" ] && [ -x "$ENGINE/bin/wineserver" ] &&
        [ -s "$ENGINE/lib/wine/x86_64-unix/winemac.so" ] &&
        [ -s "$ENGINE/lib/wine/x86_64-unix/winemetal.so" ] || return 1
    for arch in x86_64 i386; do
        for dll in d3d10core d3d11 dxgi winemetal; do
            [ -s "$ENGINE/lib/wine/$arch-windows/$dll.dll" ] || return 1
        done
    done
}

game_ready() {
    [ -s "$1/system.reg" ] && [ -s "$1/$GAME_REL" ] && [ -s "$1/$DB_REL" ] &&
        [ ! -L "$1/drive_c" ] && [ "$(readlink "$1/dosdevices/c:")" = ../drive_c ]
}

gptk_ready() {
    local f
    [ -s "$CX_ENGINE/lib/external/libd3dshared.dylib" ] || return 1
    for f in d3d11 d3d12 dxgi; do
        grep -q D3DMetalDLLsBase "$CX_ENGINE/lib/wine/x86_64-windows/$f.dll" 2>/dev/null &&
            [ -L "$CX_ENGINE/lib/wine/x86_64-unix/$f.so" ] || return 1
    done
}

prepare_soju() {
    local prefix bootstrap
    if [ -x /opt/homebrew/bin/brew ]; then
        export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
    fi
    if ! command -v brew >/dev/null || [ "$(brew --prefix)" = /usr/local ]; then
        confirm 'Install native Homebrew from brew.sh (may request admin access and Command Line Tools)?' ||
            fail 'Install Apple Silicon Homebrew from https://brew.sh/ and rerun.'
        bootstrap="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || fail 'Homebrew download failed.'
        [ -n "$bootstrap" ] || fail 'Empty Homebrew download.'
        /bin/bash -c "$bootstrap"
        export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
    fi
    prefix="$(brew --prefix)" || fail 'Homebrew unavailable. Follow https://brew.sh/ and rerun.'
    [ "$prefix" != /usr/local ] || fail 'Only Intel Homebrew found. Install native Homebrew.'
    export PATH="$prefix/bin:$prefix/sbin:$PATH"
    if ! xcrun --find clang >/dev/null 2>&1 || ! python3 -V >/dev/null 2>&1; then
        xcode-select --install || true
        fail 'Finish installing Apple Command Line Tools, verify python3 -V and xcrun --find clang, then rerun.'
    fi
    SOJU_PREFIX="$prefix/opt/soju"
    if [ ! -e "$SOJU_PREFIX" ] && [ ! -L "$SOJU_PREFIX" ]; then
        confirm 'Install Soju using Homebrew?' || fail 'Soju is required.'
        brew install BCD1210/soju/soju
    fi
    SOJU="$SOJU_PREFIX/bin/soju"
    HELPER="$SOJU_PREFIX/libexec/scripts/launcher-engine.sh"
    [ -x "$SOJU" ] || fail "Soju executable not found: $SOJU"
    [ -f "$HELPER" ] || fail "Unexpected or incomplete Soju at $SOJU_PREFIX. Check brew info BCD1210/soju/soju."
}

prepare_battlenet() {
    if [ ! -x "$CX_ENGINE/bin/wine" ] || [ ! -f "$ORIGINAL/$BN_REL" ] ||
       ! gptk_ready || ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
        printf 'Battle.net is preselected in Soju\047s installer. Follow its Rosetta/GPTK prompts.\n'
        confirm 'Run the Soju installer now?' || fail 'Complete Soju setup first.'
        SOJU_PLATFORMS=battlenet "$SOJU" install
    fi
    [ -x "$CX_ENGINE/bin/wine" ] || fail 'Soju Wine engine is missing. Run soju doctor.'
    [ -f "$ORIGINAL/$BN_REL" ] || fail 'Windows Battle.net is missing. Run soju install and select Battle.net.'
    gptk_ready || fail 'Apple GPTK is missing. Complete Soju setup and run soju doctor.'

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

    game_ready "$ORIGINAL" || fail 'Check the original registry, game files and C: mapping before cloning.'
}

reuse=no
if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
    [ ! -L "$TARGET" ] && game_ready "$TARGET" || fail "Existing bottle is incomplete or linked. Back it up and move it aside before retrying: $TARGET"
    confirm "Reuse the existing ShieldBattery bottle at $TARGET?" || fail 'Existing bottle preserved.'
    reuse=yes
fi
[ ! -L "$ENGINE" ] || fail "Unexpected runtime link: $ENGINE"
if [ "$reuse" = yes ] && ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
    confirm 'Install Rosetta using Apple softwareupdate?' || fail 'Rosetta is required.'
    /usr/sbin/softwareupdate --install-rosetta
fi
if [ "$reuse" = no ] || ! runtime_ready; then
    step '1/6 — Prepare Homebrew and Soju'
    prepare_soju
    unset SOJU_NONINTERACTIVE
    if [ "$reuse" = yes ]; then
        confirm 'Run Soju engine setup to restore runtime prerequisites?' || fail 'Runtime setup canceled.'
        SOJU_PLATFORMS=engine "$SOJU" install
    else
        prepare_battlenet
    fi
fi

step '3/6 — Prepare the patched Wine/DXMT launcher runtime'
if runtime_ready; then
    printf 'Reusing the existing patched runtime. See the guide for updates.\n'
else
    if [ -e "$ENGINE.new" ] || [ -L "$ENGINE.new" ] ||
       { [ -e "$ENGINE" ] && [ ! -s "$ENGINE/.soju-launcher-engine" ]; }; then
        fail "Unexpected runtime files. Inspect $ENGINE and $ENGINE.new before retrying."
    fi
    confirm 'Quit all Soju launchers first. Prepare the patched runtime now?' || fail 'The patched runtime is required.'
    /bin/bash "$HELPER"
    runtime_ready || fail "Incomplete patched runtime. Back up and move aside $ENGINE then rerun."
fi

step '4/6 — Create a separate ShieldBattery bottle'
if [ "$reuse" = no ]; then
    printf 'Cloning the working Battle.net bottle via APFS copy-on-write (where supported).\n'
    printf 'This can retain your Battle.net sign-in state; never share the cloned bottle.\n'
    # Stage the copy under a unique directory so an interrupted copy does not
    # masquerade as a complete ShieldBattery bottle on a subsequent run.
    STAGE="$(mktemp -d "$BASE/.shieldbattery-clone.XXXXXX")"
    trap 'if [ -n "${STAGE:-}" ]; then printf "Incomplete clone preserved at %s\n" "$STAGE" >&2; fi' EXIT
    if ! cp -Rc "$ORIGINAL" "$STAGE/bottle"; then
        confirm 'Clone failed. Try a full copy (requires space for the whole bottle)?' || fail 'Copy canceled.'
        printf 'First incomplete copy preserved at %s\n' "$STAGE"
        STAGE="$(mktemp -d "$BASE/.shieldbattery-copy.XXXXXX")"
        cp -R "$ORIGINAL" "$STAGE/bottle"
    fi
    game_ready "$STAGE/bottle" || fail 'Cloned bottle is incomplete.'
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
        if [ -f "$candidate" ] && [ -s "$candidate" ]; then result="$candidate"; count=$((count + 1)); fi
    done
    [ "$count" -le 1 ] || return 2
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

configure_display() {
    local choice retina dpi
    printf 'Quit ShieldBattery and StarCraft before changing display settings.\n'
    while true; do
        printf 'ShieldBattery RetinaMode [on = 192 DPI, off = 96 DPI, Return = keep current]: '
        IFS= read -r choice || fail 'No input received. Rerun in Terminal.'
        case "$choice" in
            [oO][nN]) retina=y; dpi=192; break ;;
            [oO][fF][fF]) retina=n; dpi=96; break ;;
            '') return 0 ;;
            *) printf 'Type on or off, or press Return.\n' ;;
        esac
    done

    # Wine reads the desktop DPI first and falls back to the hardware profile.
    local key
    for key in 'HKCU\Control Panel\Desktop' 'HKCC\Software\Fonts'; do
        "$ENGINE/bin/wine" reg add "$key" /v LogPixels /t REG_DWORD /d "$dpi" /f ||
            fail "Could not set DPI in $key. Settings may be incomplete. Rerun setup."
    done
    "$ENGINE/bin/wine" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /t REG_SZ /d "$retina" /f ||
        fail 'DPI changed but RetinaMode failed. Rerun setup.'
    printf 'ShieldBattery RetinaMode %s (%s DPI). Restart ShieldBattery to apply.\n' "$choice" "$dpi"
    if [ "$1" = installed ] && ! confirm 'Continue to launcher and shortcut setup?'; then
        exit 0
    fi
}

step '5/6 — Update the prefix and install ShieldBattery'
if APP_EXE="$(find_shieldbattery)"; then
    printf 'Existing ShieldBattery executable found: %s\n' "$APP_EXE"
    printf 'Skipping wineboot and the installer to preserve the existing setup.\n'
    configure_display installed
else
    [ "$?" -ne 2 ] || fail "Multiple ShieldBattery installations found under $TARGET/drive_c/users. Resolve before retrying."
    "$ENGINE/bin/wine" wineboot -u
    configure_display fresh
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
    [ -f "$INSTALLER" ] && [ -s "$INSTALLER" ] || fail "Installer not found: $INSTALLER"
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

step '6/6 — Create reusable launchers'
mkdir -p "$HOME/bin"
install_launcher() (
    local LAUNCHER="$1" path TEMP_LAUNCHER
    TEMP_LAUNCHER="$(mktemp "$HOME/bin/.shieldbattery.XXXXXX")" || exit 1
    trap 'unlink "$TEMP_LAUNCHER"' EXIT
    cat > "$TEMP_LAUNCHER" || exit 1
    /bin/bash -n "$TEMP_LAUNCHER" || exit 1
    chmod 755 "$TEMP_LAUNCHER" || exit 1
    for path in "$LAUNCHER" "$LAUNCHER-soju" "$LAUNCHER-soju-2"; do
        if [ -f "$path" ] && [ ! -L "$path" ] && [ -x "$path" ] && cmp -s "$TEMP_LAUNCHER" "$path"; then
            break
        fi
        if [ ! -e "$path" ] && [ ! -L "$path" ]; then
            ln -h "$TEMP_LAUNCHER" "$path" || fail "Cannot create $path"
            break
        fi
        printf 'Preserving existing path: %s\n' "$path" >&2
        path=""
    done
    [ -n "$path" ] || fail 'Launcher names are in use. Move one aside and rerun.'
    printf '%s\n' "$path"
)

# Keep the installer standalone. Read PE resources without running the Windows app.
set_shortcut_icon() (
    local exe="$1" shortcut="$2" dir
    dir="$(mktemp -d)" || return 1
    trap 'rm -f "$dir/app.ico"; rmdir "$dir"' EXIT
    /usr/bin/python3 - "$exe" "$dir/app.ico" <<'PYICON' || return 1
import mmap
import struct
import sys

def read(fmt, offset):
    return struct.unpack_from("<" + fmt, data, offset)

def offset_for(rva):
    for start, size, raw in sections:
        if start <= rva < start + size:
            return raw + rva - start
    raise ValueError("unmapped resource")

def entries(relative):
    pos = base + relative
    count = sum(read("HH", pos + 12))
    return dict(read("II", pos + 16 + i * 8) for i in range(count))

def children(link):
    if not link & 0x80000000:
        raise ValueError("expected resource directory")
    return entries(link & 0x7fffffff)

def resource(link):
    # Use the first available language for this icon.
    leaf = next(iter(children(link).values()))
    rva, size = read("II", base + leaf)
    start = offset_for(rva)
    if not 0 < size <= 4194304 or start + size > len(data):
        raise ValueError("invalid icon size")
    return data[start:start + size]

with open(sys.argv[1], "rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as data:
    pe, = read("I", 60)
    if data[pe:pe+4] != b"PE\0\0":
        raise ValueError("missing PE signature")
    count, = read("H", pe + 6)
    optional_size, = read("H", pe + 20)
    optional = pe + 24
    magic, = read("H", optional)
    directories = optional + {0x10b: 96, 0x20b: 112}[magic]
    sections = [read("III", optional + optional_size + i * 40 + 12) for i in range(count)]
    base = offset_for(read("I", directories + 16)[0])
    root = entries(0)
    icons = children(root[3])  # RT_ICON
    group = resource(next(iter(children(root[14]).values())))  # RT_GROUP_ICON
    reserved, kind, count = struct.unpack_from("<HHH", group)
    if reserved or kind != 1 or not 1 <= count <= 128:
        raise ValueError("invalid icon group")
    # ICO directory entries replace resource IDs with file offsets.
    with open(sys.argv[2], "wb") as output:
        output.write(group[:6])
        cursor = 6 + count * 16
        for i in range(count):
            pos = 6 + i * 14
            ident, = struct.unpack_from("<H", group, pos + 12)
            image = resource(icons[ident])
            output.seek(6 + i * 16)
            output.write(group[pos:pos+8] + struct.pack("<II", len(image), cursor))
            output.seek(cursor)
            output.write(image)
            cursor += len(image)
PYICON
    /usr/bin/osascript -l JavaScript - "$dir/app.ico" "$shortcut" <<'JXA'
ObjC.import('AppKit')
function run(args) {
    const image = $.NSImage.alloc.initWithContentsOfFile(args[0])
    if (!image.isValid || !$.NSWorkspace.sharedWorkspace.setIconForFileOptions(image, args[1], 0))
        throw Error('Cannot set Finder icon')
}
JXA
)

create_shortcut() (
    local shortcut="$HOME/Desktop/$1.command" path="$2" temp
    temp="$(mktemp "$HOME/Desktop/.shieldbattery.XXXXXX")" || return 1
    trap 'unlink "$temp"' EXIT
    printf '#!/bin/bash\nexec "$HOME/bin/%s" "$@"\n' "${path##*/}" > "$temp" || return 1
    chmod 700 "$temp" || return 1
    if [ -e "$shortcut" ] || [ -L "$shortcut" ]; then
        [ -f "$shortcut" ] && [ ! -L "$shortcut" ] && [ -x "$shortcut" ] &&
            cmp -s "$temp" "$shortcut" || return 1
    else
        ln -h "$temp" "$shortcut" || return 1
    fi
    # Remove the hidden staging name before Finder attaches icon metadata.
    unlink "$temp" || return 1
    trap - EXIT
    # A resource fork can hold a user-assigned Finder icon.
    if ! /usr/bin/xattr "$shortcut" | grep -qx com.apple.ResourceFork &&
       ! set_shortcut_icon "$3" "$shortcut" 2>/dev/null; then
        printf 'Could not apply the %s icon. The shortcut still works.\n' "$1" >&2
    fi
    chflags nohidden "$shortcut" || return 1
)

offer_shortcut() {
    if confirm "Create a double-clickable $1.command shortcut on the Desktop?"; then
        if create_shortcut "$1" "$2" "$3"; then
            printf 'Double-click %s.command to launch via Terminal.\n' "$1"
        else
            printf 'Shortcut unavailable. Check Desktop permissions or an existing %s.command. Existing files were preserved.\n' "$1" >&2
        fi
    fi
}

APP_REL="${APP_EXE#"$TARGET/"}"
path="$(install_launcher "$LAUNCHER" < <(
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
))"
offer_shortcut ShieldBattery "$path" "$APP_EXE"

# The normal Soju launcher selects the original bottle and its game settings.
battle_path=""
if [ -s "$ORIGINAL/$BN_REL" ] && [ -x "$CX_ENGINE/bin/wine" ]; then
    if [ -z "${SOJU:-}" ]; then
        SOJU=/opt/homebrew/opt/soju/bin/soju
        if [ ! -x "$SOJU" ] && command -v brew >/dev/null; then
            SOJU="$(brew --prefix)/opt/soju/bin/soju"
        fi
    fi
    if [ -x "$SOJU" ] && [ -f "${SOJU%/bin/soju}/libexec/scripts/launcher-engine.sh" ]; then
        if battle_path="$(install_launcher "$HOME/bin/battlenet" < <(
            printf '#!/bin/bash\nset -e\nSOJU=%q\n' "$SOJU"
            cat <<'BATTLE'
export SOJU_BASE="$HOME/.battlenet-macos"
export PATH="${SOJU%/opt/soju/bin/soju}/bin:$PATH"
unset ENGINE WINEPREFIX SOJU_CX_ENGINE SOJU_PLATFORMS DYLD_FALLBACK_LIBRARY_PATH
unset CX_ACTIVE_GRAPHICS_BACKEND CX_GRAPHICS_BACKEND WINEDLLOVERRIDES
[ -x "$SOJU" ] || { echo "Soju is missing. Rerun setup." >&2; exit 1; }
[ -s "$SOJU_BASE/bottle/drive_c/Program Files (x86)/Battle.net/Battle.net.exe" ] ||
    { echo "Original Battle.net bottle missing. Run soju install." >&2; exit 1; }
exec "$SOJU" battlenet
BATTLE
        ))"; then
            offer_shortcut Battle.net "$battle_path" "$ORIGINAL/$BN_REL"
        fi
    fi
fi
if [ -z "$battle_path" ]; then
    printf 'Battle.net launcher skipped. Check Soju, the original bottle and launcher names.\n' >&2
else
    printf 'Launch regular Battle.net with: %q\n' "$battle_path"
fi

printf '\nSetup complete. No multiplayer test was performed by this script.\n'
printf 'Launch ShieldBattery with: %q\n' "$path"
printf 'Sign in, verify StarCraft is detected, and complete a test match.\n'
printf 'If asked for StarCraft\047s location, use C:\\Program Files (x86)\\StarCraft.\n'
printf 'For troubleshooting, see README-ShieldBattery-macOS.md.\n'
