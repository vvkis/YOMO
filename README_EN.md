<div align="center">
<img src="docs/assets/icon.png" width="88" alt="YOMO">

# YOMO

**Check your Mac’s status, switch devices, and search clipboard history from one menu bar icon.**

[Download v1.7.3](https://github.com/vvkis/YOMO/releases/download/v1.7.3/YOMO-v1.7.3.dmg) · [Release notes](https://github.com/vvkis/YOMO/releases/tag/v1.7.3) · [简体中文](README.md)

macOS 14 or later · Apple Silicon and Intel · Swift / SwiftUI · [MIT](LICENSE)

</div>

YOMO shows battery, Wi-Fi, and network activity in the menu bar. Click the icon for quick controls. Open the console to manage modules, inspect processes, or review startup items.

<p align="center">
<img src="docs/screenshots/popover-overview.png" width="30%" alt="Menu bar controls">
<img src="docs/screenshots/console-dashboard.png" width="64%" alt="Module dashboard">
</p>

## Install or upgrade

1. Download [YOMO-v1.7.3.dmg](https://github.com/vvkis/YOMO/releases/download/v1.7.3/YOMO-v1.7.3.dmg). Existing users can also open **外观与样式** (Appearance) and select **检查更新** (Check for updates).
2. For a manual upgrade, quit YOMO first. Open the DMG and drag YOMO to Applications. Choose Replace to upgrade without deleting your preferences.
3. Launch YOMO and click its menu bar icon. Select **排版** to reorder tiles and click the number on a tile to resize it. Appearance settings include badge style, refresh interval, and launch at login.

> The app is ad hoc signed and has not been notarized by Apple. Verify the download source. If macOS blocks launch, you can build from source below. Compare the result of `shasum -a 256 YOMO-v1.7.3.dmg` with the [checksum file](https://github.com/vvkis/YOMO/releases/download/v1.7.3/SHA256SUMS.txt). A matching hash alone cannot authenticate the publisher.

## What changed in v1.7.3

- Opening Appearance during layout editing no longer hangs the panel. Return to continue editing. Badge previews have transparent backgrounds and settings controls align with their labels.
- Disconnected devices no longer show old battery readings. Missing readings stay blank instead of showing 0%. Bluetooth connection status and audio output are displayed separately.
- Cache cleanup targets a narrower set of files. Cleanup, startup changes, and automatic pasting recheck their targets. The updater verifies downloads and supports rollback on failure.

## Features

| Module | What you can do |
| --- | --- |
| [System monitor](docs/screenshots/popover-telemetry.png) | Inspect CPU, memory, disk, processes, and listening ports. Choose from [four badge styles](docs/screenshots/badge-styles.png). |
| [Bluetooth and audio](docs/screenshots/popover-audio.png) | Connect paired devices, see AirPods earbud and case readings supplied by macOS, and switch speakers and microphones independently. |
| [Displays](docs/screenshots/popover-display.png) | Filter HiDPI modes and change resolution or refresh rate. Available modes depend on your hardware and connection. |
| [Keep awake](docs/screenshots/popover-keepawake.png) | Prevent sleep for a set time during downloads or presentations. |
| [Reverse scrolling](docs/screenshots/popover-scroll.png) | Reverse each axis independently or apply changes only to your mouse. |
| [Clipboard](docs/screenshots/popover-clipboard.png) | Press **⇧⌘V** to search history. Hover and press Space to preview an item. Pin snippets or extract text from images. |
| [Keyboard lock](docs/screenshots/console-keyboard-lock.png) | Block keystrokes during cleaning. Click the floating bar or press **⌃⌥⌘U** to unlock. |
| [Storage and startup](docs/screenshots/console-space-cleaner.png) | Scan on demand. Review paths and actions before confirming. Permanent deletions bypass Trash. Items in Trash still occupy disk space. |

## Permissions and data

- **Location Services** allows access to Wi-Fi names and nearby network scans.
- **Bluetooth** provides paired device status, battery information, and connection controls.
- **Accessibility** enables scroll reversal, keyboard lock, and automatic paste.
- System monitoring, clipboard history, and OCR run locally. Clipboard contents may be sensitive. Adjust retention or disable the module as needed.
- Automatic update checks are enabled by default. Once 24 hours have elapsed since the last check, the next launch queries GitHub. You can disable checks under **控制台 → 模块总览 → 软件更新**.

## Build from source

Use Command Line Tools with the macOS 26 SDK or newer. Full Xcode and third-party Swift packages are optional. To install the tools, run `xcode-select --install`.

```bash
git clone https://github.com/vvkis/YOMO.git
cd YOMO
./scripts/build-app.sh
open dist/YOMO.app
```

| Command | Purpose |
| --- | --- |
| `./scripts/test.sh` | Run regression checks for devices, clipboard, cleanup, and panel navigation. |
| `./scripts/build-release.sh` | Generate a universal app, DMG, source ZIP, and SHA-256 manifest in `dist/`. |
| `./scripts/test.sh --release` | After packaging, verify and extract the DMG without replacing your installed app. |

Build caches use the `tmp/` directory next to the repository. When [reporting an issue](https://github.com/vvkis/YOMO/issues), include your YOMO and macOS versions and steps to reproduce. Redact personal information from screenshots.
