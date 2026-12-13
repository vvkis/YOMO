import AppKit
import IOKit
import SwiftUI
import KeyboardLockModule
import ScrollReverserModule
@testable import CoreKit
@testable import ClipboardModule
@testable import DuoBarModule
@testable import SpaceCleanerModule
@testable import DisplayHiDPIModule
@testable import KeepAwakeModule
@testable import AudioBluetoothModule

@main @MainActor
struct Regression {
    static let fm = FileManager.default
    static let root = URL(fileURLWithPath: fm.currentDirectoryPath).deletingLastPathComponent().appendingPathComponent("tmp").appendingPathComponent("YOMO-Test-\(UUID().uuidString)")
    static var checks = 0

    static func check(_ condition: Bool, _ label: String) throws {
        if !condition { throw NSError(domain: "Regression", code: 1, userInfo: [NSLocalizedDescriptionKey: label]) }
        checks += 1
        print("PASS", label)
    }

    static func put(_ relative: String, _ data: Data = Data(repeating: 42, count: 900_000)) throws -> URL {
        let file = root.appendingPathComponent(relative)
        try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
        return file
    }

    static func main() async {
        defer { try? fm.removeItem(at: root) }
        do {
            try cleaner()
            try startup()
            try update()
            try await clipboard()
            try devices()
            try bluetoothBattery()
            try layout()
            try settingsNavigation()
            if CommandLine.arguments.contains("--release") { try verifyPackage() }
            print("Passed \(checks) checks")
        } catch {
            print("FAIL", error.localizedDescription)
            try? fm.removeItem(at: root)
            exit(1)
        }
    }

    static func cleaner() throws {
        let chrome = try put("Library/Caches/Google/Chrome/cache")
        let logs = try put("Library/Logs/Fake/old")
        let saved = try put("Library/Saved Application State/org.example.yomofixture.savedState/session")
        let reports = try put("Library/Logs/DiagnosticReports/recent.ips")
        let archive = try put("Library/Developer/Xcode/Archives/build.xcarchive/info")
        let other = try put("Documents/private")
        let history = try put("Library/Caches/JetBrains/IDE/LocalHistory/snapshot")
        let token = try put(".cache/huggingface/token")
        let weights = try put(".cache/huggingface/hub/fixture")
        let custom = try put("Library/Caches/UnknownApp/fixture")
        try fm.createSymbolicLink(at: root.appendingPathComponent("Library/Caches/alias"), withDestinationURL: other.deletingLastPathComponent())
        let items = SpaceCleanerEngine.scanAll(runningApps: [:], home: root.path) { _ in }.flatMap(\.items)
        try check(items.filter { $0.inventory.values.contains { $0[saved.path] != nil } }.count == 1 &&
                  items.contains { $0.category == .appLeftovers && !$0.isSelected }, "saved state belongs only to optional leftovers")
        try check(!items.contains { $0.paths.contains { $0.hasSuffix("/alias") } }, "redirected cache excluded")
        try check(items.contains { !$0.allowsBulkSelection && $0.deletionAction == .moveToTrash &&
            $0.paths.contains { archive.path.hasPrefix($0) } }, "archives require opt-in and go to Trash")
        let planned = items.flatMap(\.paths)
        try check(!planned.contains { history.path.hasPrefix($0) || token.path.hasPrefix($0) } &&
                  planned.contains { weights.path.hasPrefix($0) }, "exclude IDE local history and model credentials")
        try check(items.contains { item in !item.isSelected && item.deletionAction == .moveToTrash &&
            item.paths.contains { custom.path.hasPrefix($0) } }, "unknown caches are opt-in")
        let fresh = try put("Library/Logs/Fake/new")
        let selected = items.filter { $0.isSelected && $0.id != "sys.diagnosticReports" }
        try check(selected.contains { $0.id == "app.chromeCache" }, "Chrome fixture selected")
        let result = SpaceCleanerEngine.executeCleanup(items: selected, runningBundleIDs: ["com.google.chrome"], home: root.path) { _ in }
        try check([chrome, saved, fresh, reports, other, archive].allSatisfy { fm.fileExists(atPath: $0.path) }, "live apps, new and unselected files preserved")
        try check(!fm.fileExists(atPath: logs.path) && result.totalRemovedFiles == 1, "only planned file deleted")
        let progress = Progress(totalUnitCount: 1)
        progress.cancel()
        try check(SpaceCleanerEngine.scanAll(runningApps: [:], cancellation: progress, home: root.path) { _ in }.isEmpty, "cancelled scan stops")
    }

    static func startup() throws {
        let label = "org.example.yomofixture"
        let data = try PropertyListSerialization.data(fromPropertyList: ["Label": label], format: .xml, options: 0)
        let source = try put("Library/Application Support/YOMO/DisabledLaunchAgents/test.plist", data)
        let destination = try put("Library/LaunchAgents/test.plist", Data("fresh".utf8))
        let item = StartupItemInfo(id: label, label: label, displayName: "Test", scope: .userLaunchAgent,
            sourcePath: source.path, executablePath: nil, appBundlePath: nil, runAtLoad: true, keepAlive: false,
            isEnabled: false, isStoredInDisabledVault: true, isRunning: false, isOrphanedBinary: false,
            canToggleDirectly: true, canMoveToTrash: true)
        var invoked = false
        let collision = SpaceCleanerEngine.toggleUserLaunchAgent(item, enabled: true, home: root.path) { _ in invoked = true; return 1 }
        try check(try !collision.ok && !invoked && Data(contentsOf: destination) == Data("fresh".utf8), "same-name launch item untouched")
        try fm.removeItem(at: destination)
        let failed = SpaceCleanerEngine.toggleUserLaunchAgent(item, enabled: true, home: root.path) { args in
            invoked = true
            return ["print", "bootstrap"].contains(args[0]) ? 1 : 0
        }
        try check(try !failed.ok && invoked && Data(contentsOf: source) == data && !fm.fileExists(atPath: destination.path), "failed bootstrap restores source")
        let success = SpaceCleanerEngine.toggleUserLaunchAgent(item, enabled: true, home: root.path) { $0[0] == "print" ? 1 : 0 }
        try check(try success.ok && Data(contentsOf: destination) == data, "simulated restore succeeds")
    }

    static func update() throws {
        try check(AppUpdateStore.isVersion("1.6.3+build.2", newerThan: "1.6.2"), "semantic version metadata")
        let archive = try put("update/archive.invalid", Data("fixture".utf8))
        let sums = try put("update/sums", Data((String(repeating: "0", count: 64) + "  unrelated").utf8))
        for index in 0...2 {
            if index == 2 {
                try Data((String(repeating: "0", count: 64) + "  archive.invalid").utf8).write(to: sums)
            }
            let release = AppReleaseInfo(tagName: "v1.7.0", version: "1.7.0", title: "", notes: "", publishedAt: nil,
                htmlURL: archive, assetName: "archive.invalid", assetDownloadURL: archive, assetSizeBytes: 7,
                checksumsURL: index == 0 ? nil : sums)
            let result = AppUpdateStore.verifyAndExtract(archiveURL: archive, stageRoot: archive.deletingLastPathComponent(),
                                                       release: release, expectedBundleID: "org.example")
            var code = 0
            if case .failure(let error) = result { code = (error as NSError).code }
            try check(code == -10, "reject missing/absent/mismatched checksum \(index)")
        }
        for success in [false, true] {
            let stage = "YOMO-Update-" + UUID().uuidString
            let target = try put(stage + "/target/version", Data("old".utf8)).deletingLastPathComponent()
            let staged = try put(stage + "/staged/version", Data("new".utf8)).deletingLastPathComponent()
            let work = try put(stage + "/work/sentinel", Data()).deletingLastPathComponent()
            let script = AppUpdateStore.buildSwapShellScript(oldPID: Int32.max, stagedAppPath: staged.path,
                targetAppPath: target.path, stagingRootPath: work.path)
                .replacingOccurrences(of: "/usr/bin/open -n", with: success ? "/usr/bin/touch \"$ROOT/ready\" && /usr/bin/true" : "/usr/bin/false")
                .replacingOccurrences(of: "/usr/bin/open ", with: "/usr/bin/true ")
            let shell = Process()
            shell.executableURL = URL(fileURLWithPath: "/bin/sh")
            shell.arguments = ["-c", script]
            try shell.run()
            shell.waitUntilExit()
            let value = try String(contentsOf: target.appendingPathComponent("version"), encoding: .utf8)
            try check(value == (success ? "new" : "old") && (shell.terminationStatus == 0) == success, "upgrade handshake \(success)")
        }
    }

    static func clipboard() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let pin = ClipboardEntry(kind: .text, text: "keep", contentHash: "keep", isPinned: true)
        let file = try put("clipboard/clipboard-history.json", JSONEncoder().encode([pin]))
        let store = ClipboardStore(enabled: true, storage: file.deletingLastPathComponent(), pasteboard: board)
        board.clearContents()
        board.setString("queued", forType: .string)
        store.setUIActive(true)
        store.clearUnpinned()
        try await Task.sleep(nanoseconds: 200_000_000)
        store.stop()
        try check(store.entries.map(\.id) == [pin.id], "pending copy cannot repopulate cleared history")
        let saved = try JSONDecoder().decode([ClipboardEntry].self, from: Data(contentsOf: file))
        try check(saved.map(\.id) == [pin.id], "quit flush preserves pinned item")
        store.clearAll()
        store.stop()
        try check(try JSONDecoder().decode([ClipboardEntry].self, from: Data(contentsOf: file)).isEmpty, "clear all survives immediate quit")
        _ = try put("clipboard/clipboard-images/invalid.png", Data("invalid".utf8))
        for name in ["invalid.png", "missing.png"] {
            let previous = board.changeCount
            let image = ClipboardEntry(kind: .image, imageFileName: name, contentHash: "image")
            _ = store.copyEntry(image, triggerAutoPaste: false)
            try check(board.changeCount == previous && board.string(forType: .string) == "queued", "preserve clipboard for " + name)
        }
    }

    static func devices() throws {
        var count = 0
        let keepAwake = KeepAwakeStore(create: { _, id in
            count += 1
            id.pointee = 42
            return count == 1 ? kIOReturnSuccess : kIOReturnError
        }, release: { _ in kIOReturnSuccess })
        keepAwake.activate(duration: .minutes30)
        keepAwake.activate(duration: .hour1)
        try check(keepAwake.isActive && keepAwake.selectedDuration == .minutes30 && keepAwake.errorMessage != nil, "failed assertion replacement preserves session")
        keepAwake.deactivate()
        let mode = DisplayModeOption(id: "a", modeNumber: 1, width: 1920, height: 1080, pixelWidth: 1920, pixelHeight: 1080,
                                     refreshRate: 59.94, isHiDPI: false, isDefault: true, isNative: true, isCurrent: true, cgModeIndex: 0)
        let display = DisplayDeviceInfo(id: 1, name: "Fixture", isBuiltin: false, isMain: true, vendorID: 1, productID: 1,
            nativePixelWidth: 1920, nativePixelHeight: 1080, currentWidth: 1920, currentHeight: 1080,
            currentPixelWidth: 1920, currentPixelHeight: 1080, currentRefreshRate: 59.94, currentIsHiDPI: false,
            currentModeNumber: nil, usesMonitorPanel: false, defaultNativeMode: mode, nativeAspectModes: [mode],
            otherAspectModes: [], refreshRateModes: [mode])
        try check(display.filteredModes(filter: .hiDPIOnly, includeOtherAspects: true).isEmpty, "strict HiDPI filter")
        var wifi = WiFiState()
        wifi.isConnected = true
        try check(wifi.signalBars == 0, "unknown RSSI")
        var battery = BatteryStats()
        try check(battery.percentageText == "—" && battery.cycleCount == nil, "missing battery")
        let port = { (start: UInt64) in
            ListeningPortItem(port: 3000, pid: 42, uid: 501, processName: "fixture", bindAddress: "127.0.0.1",
                              isLoopbackOnly: true, requiresSudo: false, icon: nil, processStart: start)
        }
        try check(port(1).id != port(2).id, "PID reuse invalidates confirmation")
        for style in BadgeStyle.allCases {
            for dark in [true, false] {
                for percent in [0, 5, 20, 35, 58, 99, 100] {
                    battery.hasBattery = percent > 0
                    battery.percentage = percent
                    let image = StatusBadgeRenderer.render(battery: battery, wifi: wifi, cpu: CPUStats(totalUsage: 80),
                        memory: MemoryStats(), network: NetworkStats(), style: style, semanticColor: true,
                        showBatteryPercentInRing: true, isDarkMenuBar: dark)
                    if !(image.representations.first is NSBitmapImageRep) { try check(false, "static bitmap") }
                }
            }
        }
        try check(true, "56 static bitmap badges")
    }

    static func bluetoothBattery() throws {
        let audio = AudioBluetoothStore()
        func earbuds(_ connected: Bool, left: Int?, right: Int?, box: Int?, main: Int? = nil) -> BluetoothDeviceInfo {
            BluetoothDeviceInfo(name: "Earbuds", address: "test", isConnected: connected, minorType: "",
                                leftBattery: left, rightBattery: right, caseBattery: box, mainBattery: main)
        }
        let paired = earbuds(false, left: 80, right: 79, box: 95, main: 80)
        audio.bluetoothDevices = [paired]
        try check(paired.statusWithoutBattery == "未连接" && !paired.hasAnyBattery && !paired.hasSplitEarbudBattery &&
                  paired.leftBattery == nil && paired.rightBattery == nil && paired.caseBattery == nil && paired.mainBattery == nil,
                  "discard all reported percentages while disconnected")
        try check(paired.isAudioDevice && paired.symbolName == "airpodspro" &&
                  audio.connectedAudioBluetooth == nil && audio.primarySubtitle == "未连接" && audio.compactBluetoothLabel == "未连接",
                  "paired earbuds retain identity without appearing connected")
        audio.bluetoothPoweredOn = false
        try check(audio.compactBluetoothLabel == "蓝牙已关闭", "Bluetooth off is distinct from unpaired audio")
        audio.bluetoothPoweredOn = true
        let keyboard = BluetoothDeviceInfo(name: "Keys", address: "test2", isConnected: false, minorType: "Keyboard",
                                           leftBattery: nil, rightBattery: nil, caseBattery: nil, mainBattery: 65)
        try check(!keyboard.hasAnyBattery && keyboard.mainBattery == nil, "hide disconnected peripheral battery")
        let reconnected = earbuds(true, left: 62, right: 58, box: nil)
        audio.bluetoothDevices = [reconnected]
        try check(audio.primarySubtitle == "Earbuds · L62% R58%" && reconnected.caseBattery == nil,
                  "reconnection only uses newly supplied readings")
        let partial = earbuds(true, left: nil, right: 37, box: 55)
        try check(partial.hasSplitEarbudBattery && partial.leftBattery == nil &&
                  partial.rightBattery == 37 && partial.caseBattery == 55, "keep partial split readings")
        let empty = BluetoothDeviceInfo(name: "Headset", address: "test", isConnected: true, minorType: "Headset",
                                        leftBattery: nil, rightBattery: nil, caseBattery: nil, mainBattery: nil)
        audio.bluetoothDevices = [empty]
        try check(!empty.hasAnyBattery && empty.statusWithoutBattery == "已连接 · 暂无电量数据" &&
                  audio.primarySubtitle == empty.name, "connected without a battery report")
    }

    static func layout() throws {
        _ = NSApplication.shared
        let audio = AudioBluetoothStore()
        audio.bluetoothDevices = (1...6).map {
            BluetoothDeviceInfo(name: "Headset", address: "test\($0)", isConnected: true, minorType: "headset",
                                leftBattery: 80, rightBattery: 70, caseBattery: 60, mainBattery: nil)
        }
        for i in 1...8 {
            audio.outputDevices.append(AudioDeviceInfo(id: UInt32(i), name: "Speaker", isInput: false, isOutput: true,
                isBuiltin: i == 1, isBluetooth: false, isContinuity: false, isCurrentDefault: i == 8))
            audio.inputDevices.append(AudioDeviceInfo(id: UInt32(i + 10), name: "Mic", isInput: true, isOutput: false,
                isBuiltin: i == 1, isBluetooth: false, isContinuity: false, isCurrentDefault: i == 8))
        }
        for height: CGFloat in [420, 600] {
            let view = AudioBluetoothPopoverView(store: audio, onBack: {})
                .environment(\.popoverHeight, height)
                .frame(width: 316).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            let size = NSHostingView(rootView: view).fittingSize
            try check(size.height <= height && size.height > 100, "audio layout \(size) fits \(height) pt")
        }
    }

    static func settingsNavigation() throws {
        // A sizing loop blocks the main run loop, so the timeout must run off the main queue.
        let timeout = DispatchWorkItem {
            fputs("FAIL settings navigation stalled during layout\n", stderr)
            exit(1)
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: timeout)
        defer { timeout.cancel() }

        let store = DuoBarStore()
        let modules = ModuleSettings()
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let clipboard = ClipboardStore(enabled: false, storage: root.appendingPathComponent("navigation"), pasteboard: board)
        let view = PopoverRootView(store: store, moduleSettings: modules, displayStore: DisplayHiDPIStore(),
            keepAwakeStore: KeepAwakeStore(), audioBluetoothStore: AudioBluetoothStore(),
            scrollReverserStore: ScrollReverserStore(), clipboardStore: clipboard,
            keyboardLockStore: KeyboardLockStore(), spaceCleanerStore: SpaceCleanerStore(),
            updateStore: AppUpdateStore(), onDismiss: {}, onOpenConsole: { _ in }, onQuit: {})

        for height: CGFloat in [600, 420] {
            let panel = GlassPopoverPanel(rootView: view)
            panel.isReleasedWhenClosed = false
            defer { panel.close() }
            panel.setContentSize(NSSize(width: 356, height: height))

            // A standalone fittingSize query misses the animated transition between the two pages.
            func render() {
                panel.displayIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.4))
                panel.contentView?.layoutSubtreeIfNeeded()
            }
            render()
            withAnimation(.interactiveSpring(response: 0.26, dampingFraction: 0.84)) {
                modules.isEditingOverviewLayout = true
            }
            render()
            for page: PopoverPage in [.settings, .overview] {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                    store.navigate(to: page)
                }
                render()
                try check(store.currentPage == page && modules.isEditingOverviewLayout,
                          "layout editor → \(page) remains responsive at \(height) pt")
            }
            modules.isEditingOverviewLayout = false
        }
    }

    static func verifyPackage() throws {
        let base = URL(fileURLWithPath: fm.currentDirectoryPath)
        let info = try Data(contentsOf: base.appendingPathComponent("Resources/Info.plist"))
        let values = try PropertyListSerialization.propertyList(from: info, format: nil) as! [String: Any]
        let version = values["CFBundleShortVersionString"] as! String
        let asset = "YOMO-v\(version).dmg"
        let original = base.appendingPathComponent("dist/" + asset)
        let archive = root.appendingPathComponent(asset)
        try fm.copyItem(at: original, to: archive)
        let release = AppReleaseInfo(tagName: "v" + version, version: version, title: "", notes: "", publishedAt: nil,
            htmlURL: original, assetName: asset, assetDownloadURL: original, assetSizeBytes: 0,
            checksumsURL: base.appendingPathComponent("dist/SHA256SUMS.txt"))
        let staged = try AppUpdateStore.verifyAndExtract(archiveURL: archive, stageRoot: root, release: release,
            expectedBundleID: values["CFBundleIdentifier"] as! String).get()
        try check(staged.sha256Verified, "real DMG validates and stages without installing")
    }
}
