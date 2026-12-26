# ShieldBattery on Apple Silicon macOS

Unofficial guided setup for Windows ShieldBattery and StarCraft: Remastered using Soju and DXMT. The documented working configuration used macOS 27.3.1.

1. Download and extract the repository ZIP. Open Terminal in the extracted folder.
2. Run `/bin/bash install-shieldbattery-macos.sh` as your normal user.
3. Follow the prompts for prerequisites, Battle.net, StarCraft and the [official Windows ShieldBattery installer](https://shieldbattery.net/).
4. Run the launcher command printed at completion and verify a match.

See the [setup and recovery guide](README-ShieldBattery-macOS.md) for prerequisites, existing installations, manual setup and testing limits.

Run `/bin/bash tests/install.sh` on a development Mac for isolated smoke tests with simulated third-party installers.
