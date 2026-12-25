# ShieldBattery on Apple Silicon macOS (Soju + DXMT)

A step-by-step guide to running the Windows ShieldBattery client and StarCraft: Remastered on an Apple Silicon Mac, using Soju's existing patched Wine/DXMT runtime. No custom Wine or DXMT compilation is required.

## Tested configuration

Verified on December 25, 2026:

| Component | Version / result |
| --- | --- |
| Mac | MacBook Pro, Apple M5 Pro |
| macOS | 27.3.1 |
| Soju | 1.14.72 |
| Soju CX engine | engine-v1.12, Apple GPTK |
| Patched launcher runtime | launcher-support-v4 (DXMT) |
| ShieldBattery | 12.5.5 |
| Result | Launcher UI rendered, matchmaking worked, and a multiplayer game was completed. The reusable terminal launcher also worked. |

This is an unofficial community configuration. Other versions, Macs and future updates may behave differently. The `launcher-engine.sh` helper used below is part of Soju, but ShieldBattery is not one of the launchers it officially targets.

## 1. Install Homebrew, Soju and Battle.net

Install [Homebrew](https://brew.sh/) if it is not already installed. Open Terminal and run:

```bash
brew install BCD1210/soju/soju
soju install
```

Select **Battle.net** during the Soju installation. Follow the prompts to install the required Wine runtime, Rosetta 2 (if needed) and Apple Game Porting Toolkit (GPTK). If prompted to obtain GPTK separately, follow Soju's instructions.

For troubleshooting the initial Soju setup:

```bash
soju doctor
```

Launch Windows Battle.net:

```bash
soju battlenet
```

Sign in to Battle.net and install **StarCraft: Remastered**. Start the game and verify that it plays normally, including HD graphics if available to your account. A custom game against computer opponents is sufficient for this initial test; ordinary Battle.net multiplayer is another useful check. Exit the game, then fully quit Battle.net before continuing.

## 2. Create Soju's patched launcher runtime

Soju already distributes a prebuilt alternate Wine runtime for browser-based launchers. It includes a patched Wine Mac driver and a patched build of DXMT for cross-process window rendering. This is the key to avoiding the blank or title-bar-only ShieldBattery window.

Run:

```bash
bash /opt/homebrew/opt/soju/libexec/scripts/launcher-engine.sh
```

On the tested Soju version, the script downloaded `launcher-support-v4`, prepared the engine, and printed this path (with your own username):

```text
~/.battlenet-macos/cx26-engine-launchers
```

If Homebrew is installed in a different location, derive the helper path instead:

```bash
bash "$(brew --prefix soju)/libexec/scripts/launcher-engine.sh"
```

The helper creates a separate runtime, leaving Soju's normal Battle.net engine at `~/.battlenet-macos/cx26-engine` unchanged. No installation of EA, Rockstar or Ubisoft is required.

## 3. Clone the working Battle.net bottle

This keeps ShieldBattery separate from the original Soju Battle.net bottle while retaining the working StarCraft installation and Battle.net's installation database.

Ensure the original game and Battle.net are closed. If Battle.net will not quit, `soju kill` stops the normal Soju Battle.net bottle; use that only after saving and exiting any running game.

Run this once:

```bash
cd ~/.battlenet-macos

test ! -e shieldbattery-bottle && cp -Rc bottle shieldbattery-bottle
```

On APFS, `cp -Rc` requests copy-on-write cloning, which avoids making a second full physical copy of the game initially. Wait for the copy to return to the prompt. If `shieldbattery-bottle` already exists, the command deliberately does nothing. Do not copy a new bottle on top of an existing one.

The paths should now be:

| Purpose | Path |
| --- | --- |
| Original Battle.net bottle | `~/.battlenet-macos/bottle` |
| Separate ShieldBattery bottle | `~/.battlenet-macos/shieldbattery-bottle` |
| Patched Wine/DXMT engine | `~/.battlenet-macos/cx26-engine-launchers` |

Because the entire working bottle was cloned, `drive_c/Program Files (x86)/StarCraft` and `drive_c/ProgramData/Battle.net/Agent/product.db` should already exist inside the ShieldBattery bottle. There is no need to copy those files individually.

The bottles have separate Windows registry and application data. As with ordinary Wine prefixes, some Windows user folders may link to shared macOS folders, and the clone can contain your Battle.net sign-in data. Never distribute the bottle itself.

## 4. Set up the ShieldBattery runtime environment

Open Terminal, or continue in the same Terminal session, and run the following commands together. All paths use `$HOME`, so no username needs to be edited.

```bash
export ENGINE="$HOME/.battlenet-macos/cx26-engine-launchers"
export WINEPREFIX="$HOME/.battlenet-macos/shieldbattery-bottle"
export DYLD_FALLBACK_LIBRARY_PATH="$ENGINE/lib:/usr/lib"
export ROSETTA_ADVERTISE_AVX=1
export WINEMSYNC=1
export WINE_SIMULATE_WRITECOPY=1
export WINEDLLOVERRIDES="winemenubuilder.exe="
export WINEDEBUG=fixme-all
```

Update the cloned Wine prefix using the patched engine:

```bash
"$ENGINE/bin/wine" wineboot -u
```

Perform the remaining installation commands in this same Terminal session so that the environment variables remain set. Do not use CrossOver or the regular Soju engine to install ShieldBattery into this cloned bottle.

## 5. Download and install ShieldBattery

Download the Windows ShieldBattery installer from the official [ShieldBattery website](https://shieldbattery.net/). Save it to your Downloads folder.

For example, the tested version's installer filename was `ShieldBattery-setup-12.5.5.exe`. If the filename differs, replace it below with the actual filename (or drag the installer from Finder into Terminal to insert its path).

```bash
"$ENGINE/bin/wine" "$HOME/Downloads/ShieldBattery-setup-12.5.5.exe"
```

Complete the Windows installer using its default location. If it offers to launch ShieldBattery, allow it to do so.

The ShieldBattery interface should render. Sign in or create an account as appropriate. Confirm that ShieldBattery detects the Windows StarCraft installation. If asked for the game location, use this Windows path:

```text
C:\Program Files (x86)\StarCraft
```

Selecting and playing a match is the real end-to-end test. The tested configuration successfully queued for and completed a ShieldBattery multiplayer game.

**Do not add `--disable-gpu` or replace DXMT with DXVK or D3DMetal for this test.** Those changes were not needed for the successful setup.

## 6. Create an easy, reusable launcher

Once ShieldBattery is installed, create a shell script so the environment does not need to be set manually each time. This is the launcher script used successfully on the tested Mac.

Run this once:

```bash
mkdir -p ~/bin

cat > ~/bin/shieldbattery <<'SCRIPT'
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

APP="$WINEPREFIX/drive_c/users/crossover/AppData/Local/Programs/shieldbattery-app"

cd "$APP"
exec "$ENGINE/bin/wine" "$APP/ShieldBattery.exe" "$@"
SCRIPT

chmod +x ~/bin/shieldbattery
```

Then launch ShieldBattery whenever needed by running:

```bash
~/bin/shieldbattery
```

The default installation path on the tested Mac used the Wine username `crossover`. If your installer used another username or location, locate the executable with:

```bash
find "$HOME/.battlenet-macos/shieldbattery-bottle/drive_c/users" \
  -iname ShieldBattery.exe -print
```

Update the `APP` variable in `~/bin/shieldbattery` to the directory containing that executable.

## 7. Troubleshooting and recovery

### A white window or only a title bar appears

Verify that the launcher is using `cx26-engine-launchers` rather than `cx26-engine` or CrossOver. Confirm that the patched `winemetal.so` exists:

```bash
ls -l "$HOME/.battlenet-macos/cx26-engine-launchers/lib/wine/x86_64-unix/winemetal.so"
```

Also confirm that `WINEPREFIX` is pointing at `shieldbattery-bottle` and that the `wineboot -u` step completed under the patched runtime. The tested setup rendered without disabling GPU acceleration or making special registry changes.

### A session gets stuck

Quit the game and ShieldBattery normally whenever possible. If they are unresponsive, the following uses the patched engine's wineserver to stop processes belonging to **only** the ShieldBattery bottle. Any unsaved activity in that bottle will be lost.

```bash
WINEPREFIX="$HOME/.battlenet-macos/shieldbattery-bottle" \
  "$HOME/.battlenet-macos/cx26-engine-launchers/bin/wineserver" -k
```

Then relaunch with `~/bin/shieldbattery`. This recovery command is a standard Wine recovery procedure; it was not needed to complete the initial successful multiplayer test.

### ShieldBattery launches but StarCraft is missing

Confirm the game and its installation record are present in the cloned bottle:

```bash
ls -l "$HOME/.battlenet-macos/shieldbattery-bottle/drive_c/Program Files (x86)/StarCraft/x86_64/StarCraft.exe"
ls -l "$HOME/.battlenet-macos/shieldbattery-bottle/drive_c/ProgramData/Battle.net/Agent/product.db"
```

If either is missing, verify that StarCraft was fully installed and working in Soju before cloning. Do not copy over an existing ShieldBattery bottle without backing up its settings and data.

### Menu-builder errors

Wine may print `menubuilder` or `wineshelllink` errors when creating desktop shortcuts. These appeared during setup but did not prevent this configuration from working. The launcher disables Wine's menu builder because a separate shell launcher is used instead.

### After a Soju update

Keep the existing working configuration until an update is needed. Future Soju versions may change their internal launcher-engine script or runtime components. If the patched engine needs to be regenerated, fully quit all applications using it and rerun the command in step 2. Compatibility after updates is not guaranteed.

## What was NOT required

The successful configuration did not require installing or using CrossOver, compiling DXMT, building Wine from source, manually patching libraries, setting up LLVM 15, or creating a custom native macOS `.app` launcher. The Metal Toolchain, Meson, Ninja and MinGW were investigated during troubleshooting but the final procedure uses Soju's precompiled components, not those build tools.

## References

1. [Soju GitHub project and installation instructions](https://github.com/BCD1210/soju)
2. [Soju patched launcher-engine helper](https://github.com/BCD1210/soju/blob/main/scripts/launcher-engine.sh)
3. [Soju launcher-support build recipe](https://github.com/BCD1210/soju/blob/main/scripts/build-launcher-support.sh)
4. [DXMT project](https://github.com/3Shain/dxmt)
5. [ShieldBattery website](https://shieldbattery.net/)

Credit to renzotc for reporting success with Soju and a separate DXMT-based environment, and to the Soju, Wine, DXMT and ShieldBattery developers for their work. This guide uses the prebuilt Soju launcher-support components instead of reproducing the original locally compiled DXMT setup.
