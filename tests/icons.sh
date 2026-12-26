#!/bin/bash
# Optional macOS integration test with installed Windows apps and disposable shortcuts.
set -euo pipefail
cd "$(dirname "$0")/.."
base="$HOME/.battlenet-macos"
apps=("$base"/shieldbattery-bottle/drive_c/users/*/AppData/Local/Programs/shieldbattery-app/ShieldBattery.exe
      "$base/bottle/drive_c/Program Files (x86)/Battle.net/Battle.net.exe")
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
sed -n '/^set_shortcut_icon() (/,/^offer_shortcut() {/p' install-shieldbattery-macos.sh | sed '$d' > "$root/helpers"
source "$root/helpers"
export HOME="$root"
mkdir "$HOME/Desktop" "$HOME/Applications"
for exe in "${apps[@]}"; do
    [ -s "$exe" ] || { echo "Missing $exe" >&2; exit 1; }
    name="$(basename "$exe" .exe)"
    file="$HOME/Desktop/$name.command"
    create_shortcut "$name" "$HOME/bin/test" "$exe"
    /usr/bin/xattr "$file" | grep -qx com.apple.ResourceFork
    /usr/bin/xattr -p com.apple.ResourceFork "$file" > "$root/original"
    [[ "$(stat -f %Sf "$file")" != *hidden* ]]
    chflags hidden "$file"
    # A matching shortcut with a custom icon must keep it on rerun.
    create_shortcut "$name" "$HOME/bin/test" "${apps[0]}"
    [[ "$(stat -f %Sf "$file")" != *hidden* ]]
    mv "$file" "$HOME/Applications/"
    moved="$HOME/Applications/$name.command"
    [ -x "$moved" ]
    /usr/bin/xattr -p com.apple.ResourceFork "$moved" | cmp "$root/original" -
    echo "$name icon passed"
done
