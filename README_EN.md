<div align="center">

<img src="docs/assets/icon.png" alt="YOMO Icon" width="96" height="96" />

# YOMO

**Y**ou **O**nly **M**enu **O**nce

*A single-process, single-icon, zero-dependency native macOS utility suite*

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.10-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-34C759?style=flat-square)](#why-yomo)
[![Build](https://img.shields.io/badge/Xcode-Not%20Required-0A84FF?style=flat-square)](#quick-start)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](#license)

[简体中文](README.md) · **English**

[Why YOMO](#why-yomo) · [Menu Bar Styles](#menu-bar-status-badge) · [Modules & Examples](#core-modules--usage-examples) · [Quick Start](#quick-start) · [FAQ](#faq)

<br />

<table>
  <tr>
    <td align="center" width="38%">
      <img src="docs/screenshots/popover-overview.png" alt="YOMO Liquid Glass Popover" width="290" />
      <br />
      <sub><b>Liquid Glass Popover</b> · 120Hz drag-and-drop Bento grid with 1x / 2x / 4x tile resizing</sub>
    </td>
    <td align="center" width="62%">
      <img src="docs/screenshots/console-dashboard.png" alt="YOMO Hub Console" width="490" />
      <br />
      <sub><b>Floating-Sidebar Hub Console</b> · Modern card-based UI with on-demand module toggles</sub>
    </td>
  </tr>
</table>

</div>

---

## Why YOMO?

Menu bar space on notched MacBooks is precious. Just to glance at network speed, memory usage, AirPods battery, toggle external HiDPI modes, or keep the screen awake, many users end up running 5–6 separate menu bar apps—crowding the notch, spawning background processes, and draining battery with constant polling.

**YOMO (You Only Menu Once)** follows one simple philosophy: **one native icon, one lightweight process, solving everyday macOS friction cleanly.**

| Dimension | Traditional Multi-App Stack | YOMO |
| :--- | :--- | :--- |
| **Menu Bar Footprint** | 5–6 separate icons, easily hidden behind the notch | **1 compact vector badge** with 4 switchable styles |
| **Processes & Deps** | Multiple daemons, often Electron or heavy libraries | **Single native Swift process** (AppKit + SwiftUI), **zero third-party dependencies** |
| **System Integration** | Frequently spawns `ps`, `system_profiler`, `caffeinate` | **100% native macOS APIs** (IOKit, CoreAudio, IOBluetooth, CoreWLAN, MonitorPanel) |
| **Idle Energy Impact** | Continuous polling and background UI redraws | **Event-driven & stealth idle**: skips SwiftUI updates while closed, pauses automatically on display sleep |
| **Visual Craft** | Mismatched UI across different apps | **Native Liquid Glass Popover** (`NSGlassEffectView` on macOS 26+, automatic vibrancy fallback on macOS 14–15) |
| **Build Requirement** | Often requires a multi-GB full Xcode install | **Command Line Tools only** — build & package `.app` in one command |

---

## Menu Bar Status Badge

YOMO condenses battery level, Wi-Fi signal, CPU/memory usage, and live network throughput into a single crisp vector badge. Choose from **4 layout styles**, **semantic status colors** (charging green, low-battery red, Low Power Mode orange, kernel memory pressure), or an **adaptive monochrome template**:

<div align="center">
  <img src="docs/screenshots/badge-styles.png" alt="YOMO 4 Menu Bar Badge Styles" width="720" />
</div>

- **D. Ring + Capsule (Default)**: Battery ring + centered Wi-Fi glyph on the left; stacked memory percentage and live dominant network speed (auto upload/download arrow) on the right.
- **A. Dual Ring + Memory**: Ultra-compact single icon — outer battery ring, inner CPU ring, centered memory readout.
- **B. Tri-Arc + Wi-Fi**: Three segmented arcs mapping battery, CPU, and memory levels around a centered Wi-Fi icon.
- **C. Split Arc + Wi-Fi**: Minimalist dual-arc design that blends naturally into the native menu bar.

---

## Core Modules & Usage Examples

Every extension module can be enabled or disabled independently in **Hub Console → Modules**. Disabled modules are hidden from the popover and incur zero runtime overhead.

### 1. DuoBar Status Bar & System Telemetry

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-telemetry.png" alt="System Telemetry Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Real-Time Hardware Overview</b>: CPU load &amp; sparkline, load average, segmented memory bar (App / Wired / Compressed) with kernel pressure level, disk availability, local IP, and live upload/download speeds.</li>
        <li><b>Processes and TCP listeners</b> — YOMO checks the PID, process start time and listening socket again after confirmation. For other users or an unknown process, only inspection is available.</li>
        <li><b>Quick Wi-Fi Controls</b>: View band (2.4G / 5G / 6G), RSSI, and link speed, toggle Wi-Fi power, and scan/join nearby networks on demand.</li>
        <li><b>Deep Battery Insights</b>: Battery health, cycle count, wattage, estimated time remaining, and one-click Low Power Mode toggle.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Fans suddenly spinning up? Click the menu bar badge → tap the bottom CPU/Memory/Disk tile → instantly spot the runaway process without launching Activity Monitor.
      </blockquote>
    </td>
  </tr>
</table>

---

### 2. Bluetooth & Audio (AirPods Optimized)

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-audio.png" alt="Bluetooth and Audio Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>AirPods battery levels</b> show the left earbud, right earbud, and case percentages reported by macOS while connected. Readings are hidden after disconnection.</li>
        <li><b>One-Click Bluetooth Connect/Disconnect</b>: Pair-toggle headphones and peripherals right from the floating panel.</li>
        <li><b>Instant CoreAudio Routing</b>: Switch default output and input devices independently (without altering system alert sounds), paired with a tactile capsule volume scrubber and mute button.</li>
        <li><b>Prevent Call Quality Drop (Anti-HFP)</b>: When a call app switches AirPods to the low-bitrate HFP microphone profile, switch input back to the Built-in Mac Microphone in one tap to restore full stereo audio quality.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Audio turns muddy during a meeting with Bluetooth headphones? Open YOMO → Bluetooth &amp; Audio → select Built-in Microphone as input to restore crisp stereo playback immediately.
      </blockquote>
    </td>
  </tr>
</table>

---

### 3. Display / HiDPI & Refresh Rate Switcher

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-display.png" alt="Display HiDPI Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Native Multi-Display Engine</b>: Bridges macOS's native display engine directly — no virtual displays or system plist hacks required.</li>
        <li><b>Instant HiDPI &amp; Refresh Rate Switching</b>: Clearly displays native panel resolution and rendered backing pixels, with HiDPI-only filtering, aspect ratio grouping, and refresh rate pills.</li>
        <li><b>Safe Rollback &amp; Smooth Re-Anchoring</b>: The floating panel gracefully hides during display reconfiguration and re-anchors neatly underneath the new menu bar position, with one-click rollback to the previous mode.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Want sharper text density on an external 2K/4K monitor for coding, or a quick switch to 1080p HiDPI for screen recording? Open YOMO → HiDPI → pick your display and switch in one click, with instant undo if needed.
      </blockquote>
    </td>
  </tr>
</table>

---

### 4. KeepAwake (Native Sleep Prevention)

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-keepawake.png" alt="KeepAwake Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Kernel-Managed Timeout</b>: Uses native <code>IOKit</code> power assertions with kernel-enforced timeouts — no <code>caffeinate</code> child process.</li>
        <li><b>Zero Leftover State</b>: Countdown runs against an absolute timestamp; even if the app exits unexpectedly, the kernel releases the assertion cleanly.</li>
        <li><b>Quick Presets</b>: 15 min, 30 min, 1 hr, 2 hr, or indefinite (∞) keep-awake in one tap.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Running a long build, downloading large files, or presenting on a projector? Open YOMO → KeepAwake → tap "1 Hour" and let macOS automatically return to normal sleep behavior when the timer ends.
      </blockquote>
    </td>
  </tr>
</table>

---

### 5. Mouse Scroll Reverser

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-scroll.png" alt="Mouse Scroll Reverser Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Discrete wheel mode</b> — Continuous events from trackpads and some smooth-scrolling mice keep their direction. Disabling both axes removes the event tap.</li>
        <li><b>Separate Axis Controls</b>: Toggle vertical (up/down) and horizontal (tilt/side wheel) reversal independently.</li>
        <li><b>Zero Idle Overhead</b>: Completely tears down the <code>CGEventTap</code> when turned off or disabled (0% idle CPU).</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Love natural scrolling on your MacBook trackpad, but want traditional scrolling on an external mouse? Open YOMO → toggle Scroll Reverser on in one click—no extra standalone scroll utility needed.
      </blockquote>
    </td>
  </tr>
</table>

---

### 6. Clipboard History &amp; Vision OCR

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-clipboard.png" alt="Clipboard History Subpage" width="270" />
    </td>
    <td width="62%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Instant Global Hotkey (<code>⇧⌘V</code>) &amp; Spacebar Quick Preview</b>: Zero-permission native Carbon global shortcut jumps straight into Clipboard History from any app; hover over any image or long text entry and hold <b>Spacebar</b> for an instant floating full-size / full-text preview.</li>
        <li><b>Text &amp; Image History</b>: Automatically records copied text and screenshots (with off-main-thread PNG encoding), displaying source app icons and relative timestamps.</li>
        <li><b>On-Demand Vision OCR &amp; QR/Barcode Scanning</b>: Extract text (OCR) and scan QR/barcodes directly from any copied image using Apple's native offline <code>Vision</code> framework.</li>
        <li><b>Pause capture and hide previews</b> — Filtering uses sensitive pasteboard markers and the foreground app at sampling time. Fast app switches and unmarked secrets can bypass filtering. History and images are stored unencrypted under <code>~/Library/Application Support/YOMO</code> with owner-only permissions. Pause recording before handling secrets.</li>
        <li><b>Search, Pin &amp; Auto-Cleanup</b>: Instant search by text or source app, All / Text / Image / Pinned filters, one-click pinning, and a configurable auto-cleanup timer with custom retention hours.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Copied several terminal commands, URLs, and screenshots in a row and need one from five minutes ago? Press <code>⇧⌘V</code> → filter or search → click to restore instantly, or pin frequently used snippets.
      </blockquote>
    </td>
  </tr>
</table>

---

### 7. Keyboard Lock (Cleaning Mode)

<table>
  <tr>
    <td width="46%" align="center">
      <img src="docs/screenshots/console-keyboard-lock.png" alt="Keyboard Lock Console" width="340" />
    </td>
    <td width="54%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Blocks All Keys &amp; Media Keys</b>: Uses a native Quartz <code>CGEventTap</code> to swallow all keyboard input plus top-row media/function keys (brightness, volume, playback) while keeping your mouse and trackpad fully usable.</li>
        <li><b>Fail-Safe Unlocking</b>: Unlock anytime via the floating bottom HUD pill, the YOMO popover button, or the emergency chord <code>⌃⌥⌘U</code>; automatically unlocks on Mac sleep or app exit.</li>
        <li><b>Zero Idle Overhead</b>: Completely tears down the event tap when unlocked (0% CPU) and shares Accessibility permission with Mouse Scroll Reverser.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Need to wipe down your MacBook keyboard—or keep a cat from typing across your open editor? Click the Keyboard Lock button in YOMO, clean freely, then click the bottom unlock HUD or press <code>⌃⌥⌘U</code>.
      </blockquote>
    </td>
  </tr>
</table>

---

### 8. Space Cleaner &amp; Startup Items

<table>
  <tr>
    <td width="46%" align="center">
      <img src="docs/screenshots/console-space-cleaner.png" alt="Space Cleaner Console" width="340" />
    </td>
    <td width="54%" valign="top">
      <p><b>Highlights</b></p>
      <ul>
        <li><b>Zero-Subprocess Tiered Space Cleaner</b>: Native API scanning for system/app caches, developer build artifacts, and uninstalled app leftovers—automatically guarding Apple core services and currently running apps, with expandable paths, per-item checkboxes, and a cleanup report.</li>
        <li><b>Grouped Startup Items Manager</b>: Groups <code>launchd</code> background items by app with real running status and app icons, reversible one-click toggles for user <code>LaunchAgents</code>, on-demand admin auth for system daemons, and direct links to macOS Login Items &amp; Extensions settings.</li>
        <li><b>On-Demand Scanning</b>: Zero background scanning when the cleaner page is closed.</li>
      </ul>
      <p><b>Example</b></p>
      <blockquote>
        Check the permanent deletion list before confirming. Archives, leftovers and installers require individual selection. Items moved to Trash still occupy storage. The report lists both totals separately.
      </blockquote>
    </td>
  </tr>
</table>

---

### Appearance & Customization

<table>
  <tr>
    <td width="38%" align="center">
      <img src="docs/screenshots/popover-settings.png" alt="Appearance Settings" width="270" />
    </td>
    <td width="62%" valign="top">
      <ul>
        <li><b>Drag-and-Drop Bento Grid</b>: Reorder tiles directly at 120Hz in the popover, or enter Layout Mode to resize tiles (<code>1x / 2x / 4x</code>) with smart first-fit row packing.</li>
        <li><b>Three Glass Themes</b>: Switch live between <code>Dark Smoked</code>, <code>Light Frosted</code>, and <code>Follow System</code>.</li>
        <li><b>Badge Personalization</b>: Combine 4 menu bar badge layouts with semantic colors or monochrome templates.</li>
        <li><b>Refresh Cadence</b>: Choose <code>1s</code>, <code>2s</code>, or <code>3s</code> sampling intervals.</li>
        <li><b>Updates</b> — Before replacing an app, YOMO checks the GitHub release checksum, version, bundle ID, architecture, minimum OS and code integrity. A read-only location requires manual installation.</li>
      </ul>
    </td>
  </tr>
</table>

---

## Quick Start

### Option 1: Download Release DMG (Recommended)

1. Download a published DMG from [Releases](https://github.com/vvkis/YOMO/releases) or build **YOMO-v1.7.3.dmg** locally using the steps below.
2. Open the `.dmg` and drag **`YOMO.app`** into **`Applications`**.
3. Launch **YOMO**, open **Appearance & Style**, and enable **Launch at Login**.

> [!NOTE]
> The default build uses an ad hoc signature without Apple notarization. A checksum checks file integrity and cannot independently authenticate the publisher. Verify the source and build locally from trusted code if macOS blocks the app.

### Option 2: Build from Source

- **OS**: macOS 14.0 (Sonoma) or later (Apple Silicon & Intel)
- **Build tools** — Use Command Line Tools with macOS SDK 26 or later. Tested with Swift 6.4.2 and macOS SDK 27.2 without full Xcode.

Install Command Line Tools if needed:

```bash
xcode-select --install
```

Build, run, or package a release locally:

```bash
# 1. Clone the repository
git clone https://github.com/vvkis/YOMO.git
cd YOMO

# 2. Build Release binary and bundle YOMO.app
./scripts/build-app.sh
open dist/YOMO.app

# Run isolated regression checks
./scripts/test.sh

# 3. (Optional) Build Release DMG + clean source ZIP + SHA256 checksums
./scripts/build-release.sh
# Outputs: dist/YOMO-v1.7.3.dmg, dist/YOMO-v1.7.3-source.zip, dist/SHA256SUMS.txt
```

### Permissions

System sampling, clipboard history and OCR run locally. Automatic checks contact GitHub about eight seconds after launch if at least 24 hours have elapsed since the previous check. Disable automatic checks under Software Update in the dashboard. Manual checks and downloads use the network.

| Permission | Purpose | Required? |
| :--- | :--- | :--- |
| **Location Services** | macOS 14+ requires Location access to read the current Wi-Fi SSID and scan nearby networks | Optional (signal bars & network speeds still work without it) |
| **Bluetooth** | Read paired Bluetooth status, AirPods battery levels, and toggle connections | Only when using the Bluetooth module |
| **Accessibility** | Scroll reversal, keyboard lock and optional auto-paste window verification and key delivery | Only for these features |

---

## FAQ

<details>
<summary><b>1. Why does Wi-Fi show as connected without displaying the network name (SSID)?</b></summary>
<br />
Starting with macOS 14 (Sonoma), Apple classifies Wi-Fi SSIDs as location-sensitive data and returns <code>nil</code> unless Location permission is granted. Click <b>Authorize</b> inside YOMO's Wi-Fi page, or enable <b>YOMO</b> in <i>System Settings → Privacy &amp; Security → Location Services</i>.
</details>

<details>
<summary><b>2. Why doesn't building YOMO require the full Xcode app?</b></summary>
<br />
YOMO is structured as a pure Swift Package Manager project without dependencies on Xcode-only macro plugins, allowing fast compilation with just Command Line Tools.
</details>

<details>
<summary><b>3. Do disabled modules really have zero background overhead?</b></summary>
<br />
Yes. Turning off a module in <b>Hub Console → Modules</b> hides it from the popover and skips its refresh paths entirely; disabling KeepAwake also immediately releases any active sleep-prevention assertion.
</details>

<details>
<summary><b>4. How do I completely uninstall YOMO?</b></summary>
<br />
Disable <b>Launch at Login</b> in YOMO, quit the app, and move <code>/Applications/YOMO.app</code> to the Trash. To completely remove preferences, clipboard history data, and all caches as well:
<pre><code>defaults delete com.yomo.suite 2&gt;/dev/null || true
rm -rf \
  "$HOME/Library/Application Support/YOMO" \
  "$HOME/Library/Caches/com.yomo.suite" \
  "$HOME/Library/HTTPStorages/com.yomo.suite" \
  "$HOME/Library/Saved Application State/com.yomo.suite.savedState"</code></pre>
</details>

---

## Contributing

Issues, feature suggestions, and Pull Requests are warmly welcome!

## License

Licensed under the [MIT License](LICENSE).

<div align="center">
  <br />
  <sub>If YOMO made your Mac menu bar a little cleaner, consider leaving a ⭐ Star!</sub>
</div>
