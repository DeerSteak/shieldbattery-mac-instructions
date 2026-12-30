# ShieldBattery on Apple Silicon macOS

Unofficial guided setup for Windows ShieldBattery and StarCraft: Remastered using Soju and DXMT. The documented working configuration used macOS 27.3.1.

1. Download and extract the repository ZIP. Open Terminal in the extracted folder.
2. Run `/bin/bash install-shieldbattery-macos.sh` as your normal user.
3. Follow the prompts for prerequisites, Battle.net, StarCraft and the [official Windows ShieldBattery installer](https://shieldbattery.net/).
4. Choose **y** for each Desktop shortcut you want. Double-click **ShieldBattery.command** for ShieldBattery or **Battle.net.command** for regular Windows Battle.net. The default Terminal commands are `~/bin/shieldbattery` and `~/bin/battlenet`.
5. Sign in and verify a match.

**RetinaMode** applies only to the ShieldBattery bottle. Type `on` for 192 DPI or `off` for 96 DPI. Press Return to keep the current settings.

To change it later, quit ShieldBattery and StarCraft, rerun `/bin/bash install-shieldbattery-macos.sh`, and confirm reuse of the existing bottle. Choose `on` or `off`, then press Return to skip launcher and shortcut setup. Relaunch ShieldBattery.

Setup copies each shortcut icon from its installed Windows application when available. Move either shortcut to `~/Applications` or `/Applications` if desired. Keep the launchers in `~/bin`. Battle.net uses the original Soju bottle when available. StarCraft II compatibility is unverified.

See the [setup and recovery guide](README-ShieldBattery-macOS.md) for prerequisites, existing installations, manual setup and testing limits.

Run `/bin/bash tests/install.sh` on a development Mac for isolated smoke tests with simulated third-party installers.
