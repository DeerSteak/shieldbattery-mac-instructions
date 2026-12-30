#!/bin/bash
# macOS integration smoke test. Replace external installers in a disposable home.
set -eu
cd "$(dirname "$0")/.."
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export HOME="$root/Test Home" PATH="$root/mock:/usr/bin:/bin:/usr/sbin:/sbin"
export testbrew="$root/brew" ENGINE=unexpected SOJU_PLATFORMS=steam
mkdir -p "$HOME/Downloads" "$HOME/bin" "$root/mock"
sed 's|/opt/homebrew|$testbrew|g; s|/usr/bin/arch|/usr/bin/true|g; s|/usr/sbin/softwareupdate|/usr/bin/false|g' install-shieldbattery-macos.sh > "$root/install"
cd "$root"
cat > mock/curl <<'END'
#!/bin/bash
echo 'mkdir -p "$testbrew/bin"; cp mock/homebrew "$testbrew/bin/brew"'
END
cat > mock/homebrew <<'END'
#!/bin/bash
set -eu
case "$1" in
    --prefix) echo "$testbrew" ;;
    install)
        mkdir -p "$testbrew/opt/soju/bin" "$testbrew/opt/soju/libexec/scripts"
        cp mock/soju "$testbrew/opt/soju/bin/"
        cp mock/helper "$testbrew/opt/soju/libexec/scripts/launcher-engine.sh" ;;
    *) exit 1 ;;
esac
END
cat > mock/soju <<'END'
#!/bin/bash
set -eu
[ -z "${ENGINE:-}" ]
b="$SOJU_BASE/bottle"
c="${SOJU_CX_ENGINE:-$SOJU_BASE/cx26-engine}"
case "$1" in
    install)
        [ "$SOJU_PLATFORMS" = battlenet ]
        mkdir -p "$c/bin" "$c/lib/external" "$c/lib/wine"/x86_64-{unix,windows}
        cp mock/wine "$c/bin/wine"
        cp mock/wine "$c/bin/wineserver"
        echo gptk > "$c/lib/external/libd3dshared.dylib"
        for f in d3d11 d3d12 dxgi; do
            echo D3DMetalDLLsBase > "$c/lib/wine/x86_64-windows/$f.dll"
            ln -s ../../external/libd3dshared.dylib "$c/lib/wine/x86_64-unix/$f.so"
        done
        mkdir -p "$b/dosdevices" "$b/drive_c/Program Files (x86)/Battle.net"
        ln -s ../drive_c "$b/dosdevices/c:"
        echo reg > "$b/system.reg"
        echo bn > "$b/drive_c/Program Files (x86)/Battle.net/Battle.net.exe" ;;
    battlenet)
        [ -z "${WINEPREFIX:-}" ]
        echo "$b" >> "$HOME/battle-log"
        game="$b/drive_c/Program Files (x86)/StarCraft/x86_64"
        db="$b/drive_c/ProgramData/Battle.net/Agent"
        mkdir -p "$game" "$db"
        echo game > "$game/StarCraft.exe"
        echo db > "$db/product.db" ;;
    *) exit 1 ;;
esac
END
cat > mock/helper <<'END'
set -eu
e="$SOJU_LAUNCHER_ENGINE"
cp -R "$SOJU_CX_ENGINE" "$e"
echo support > "$e/.soju-launcher-engine"
mkdir -p "$e/lib/wine/i386-windows"
for file in "$e/lib/wine"/{i386,x86_64}-windows/{d3d10core,d3d11,dxgi,winemetal}.dll "$e/lib/wine"/x86_64-unix/{winemac,winemetal}.so; do
    echo patched > "$file"
done
END
cat > mock/wine <<'END'
#!/bin/bash
set -eu
if [ "$1" = reg ]; then
    [ "$WINEPREFIX" = "$HOME/.battlenet-macos/shieldbattery-bottle" ] || exit 1
    echo "$*" >> "$HOME/registry"
    exit 0
fi
echo "$1" >> "$HOME/log"
if [[ "$1" = *12.10.0* ]]; then
    app="$WINEPREFIX/drive_c/users/Test User/AppData/Local/Programs/shieldbattery-app"
    mkdir -p "$app"
    echo app > "$app/ShieldBattery.exe"
fi
END
for tool in xcrun python3 xcode-select; do ln -s /usr/bin/true "mock/$tool"; done
chmod +x mock/{curl,homebrew,soju,wine}
mkdir "$HOME/Desktop"
echo keep > "$HOME/bin/shieldbattery"
echo exe > "$HOME/Downloads/ShieldBattery-setup-12.9.0.exe"
echo exe > 'ShieldBattery-setup-12.10.0 (1).EXE'
printf 'y\ny\ny\ny\ny\n\ny\nn\ny\non\ny\n\ny\ny\n' | /bin/bash install
grep -qx keep "$HOME/bin/shieldbattery"
base="$HOME/.battlenet-macos"
target="$base/shieldbattery-bottle"
# Both shortcuts must remain visible even when the mock EXEs lack icons.
for file in "$HOME/Desktop/"{ShieldBattery,Battle.net}.command; do
    [ -x "$file" ]
    [[ "$(stat -f %Sf "$file")" != *hidden* ]]
done
mkdir "$HOME/Applications"
mv "$HOME/Desktop/"*.command "$HOME/Applications/"
WINEPREFIX="$target" "$HOME/Applications/Battle.net.command"
[ "$(grep -Fxc "$base/bottle" "$HOME/battle-log")" -eq 2 ]
"$HOME/Applications/ShieldBattery.command"
mv "$base/bottle" "$base/saved"
mv "$testbrew" "$root/saved-brew"
printf 'y\ny\n\ny\n' | /bin/bash install
[ "$(wc -l < "$HOME/registry")" -eq 3 ]
printf 'y\ny\ninvalid\noff\nn\n' | /bin/bash install
cat > expected <<'END'
reg add HKCU\Control Panel\Desktop /v LogPixels /t REG_DWORD /d 192 /f
reg add HKCC\Software\Fonts /v LogPixels /t REG_DWORD /d 192 /f
reg add HKCU\Software\Wine\Mac Driver /v RetinaMode /t REG_SZ /d y /f
reg add HKCU\Control Panel\Desktop /v LogPixels /t REG_DWORD /d 96 /f
reg add HKCC\Software\Fonts /v LogPixels /t REG_DWORD /d 96 /f
reg add HKCU\Software\Wine\Mac Driver /v RetinaMode /t REG_SZ /d n /f
END
diff -u expected "$HOME/registry"
[ ! -e "$HOME/bin/shieldbattery-soju-2" ]
[ "$(wc -l < "$HOME/log")" -eq 3 ]
shortcut="$HOME/Desktop/ShieldBattery.command"
"$shortcut"
echo keep > "$shortcut"
printf 'y\ny\n\ny\n' | /bin/bash install
grep -qx keep "$shortcut"
grep -q 'Test User/.*ShieldBattery.exe' "$HOME/log"
cp -R "$target/drive_c/users/Test User" "$target/drive_c/users/Other"
if printf 'y\ny\n' | /bin/bash install >error 2>&1; then exit 1; fi
grep -q 'Multiple ShieldBattery' error
mv "$target" "$base/saved-target"
ln -s "$base/saved" "$target"
if printf 'y\ny\n' | /bin/bash install >error 2>&1; then exit 1; fi
grep -q 'incomplete or linked' error
mv "$target" "$base/link"
mkdir "$target"
echo keep > "$target/data"
if printf "y\ny\n" | /bin/bash install >error 2>&1; then exit 1; fi
grep -q "incomplete or linked" error
grep -qx keep "$target/data"
echo 'Installer smoke tests passed'
