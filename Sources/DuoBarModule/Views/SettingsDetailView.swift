import SwiftUI
import CoreKit

struct SettingsDetailView: View {
    @ObservedObject var store: DuoBarStore
    @ObservedObject var prefs: AppPreferences
    @ObservedObject var moduleSettings: ModuleSettings
    @ObservedObject var updateStore: AppUpdateStore
    let onBack: () -> Void
    let onOpenConsole: () -> Void

    @Environment(\.popoverHeight) private var panelHeight

    var body: some View {
        let available = max(100, panelHeight - 12)
        // Measuring both fixed and scrolling copies during a page transition can loop in SwiftUI.
        ScrollView(.vertical) {
            settings
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: available, alignment: .top)
        .onAppear { store.refreshLaunchAtLoginState() }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 11) {
            SubpageHeader(title: "外观与样式", onBack: onBack)

            // Glass Appearance Mode
            VStack(alignment: .leading, spacing: 6) {
                Text("玻璃外观")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Picker("玻璃外观", selection: Binding(
                    get: { moduleSettings.glassAppearance },
                    set: { moduleSettings.glassAppearance = $0 }
                )) {
                    ForEach(GlassAppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .glassBentoCard(cornerRadius: 15)

            // Icon Style Picker
            VStack(alignment: .leading, spacing: 8) {
                Text("菜单栏图标样式")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(BadgeStyle.allCases) { style in
                        styleButton(style)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .glassBentoCard(cornerRadius: 15)

            // Switches & Refresh
            VStack(alignment: .leading, spacing: 9) {
                switchRow("图标语义配色", detail: "用颜色提示电量和内存压力", isOn: $prefs.semanticColor)

                if prefs.badgeStyle == .capsule {
                    Divider().opacity(0.45)
                    switchRow("电量环显示百分比", detail: "关闭后显示完整圆环", isOn: $prefs.showBatteryPercentInRing)
                }

                Divider().opacity(0.45)

                HStack {
                    Text("刷新频率")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Picker("刷新频率", selection: $prefs.refreshInterval) {
                        Text("1 秒").tag(1.0)
                        Text("2 秒").tag(2.0)
                        Text("3 秒").tag(3.0)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }

                Divider().opacity(0.45)

                switchRow("开机自动启动", detail: store.loginError, isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))

                Divider().opacity(0.45)

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("版本 \(updateStore.displayCurrentVersion)")
                            .font(.system(size: 12, weight: .medium))
                            .monospacedDigit()
                        Text(popoverUpdateSubtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(updateStore.hasUpdateAvailable ? ConsoleTheme.accent : Color.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if updateStore.hasUpdateAvailable {
                        Button("去升级") {
                            onOpenConsole()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(ConsoleTheme.accent))
                    } else if case .checking = updateStore.state {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Button("检查更新") {
                            updateStore.checkForUpdates(userInitiated: true)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.primary.opacity(0.09)))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .glassBentoCard(cornerRadius: 15)
        }
        .padding(14)
    }

    private func switchRow(_ title: String, detail: String? = nil, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .medium))
                if let detail {
                    Text(detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func styleButton(_ style: BadgeStyle) -> some View {
        let selected = prefs.badgeStyle == style
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button {
            prefs.badgeStyle = style
        } label: {
            VStack(spacing: 4) {
                BadgePreview(store: store, style: style)
                Text(style.label)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(shape.fill(selected ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.045)))
            .overlay(shape.strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: selected ? 1.5 : 0.5))
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(7)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var popoverUpdateSubtitle: String {
        switch updateStore.state {
        case .idle:
            return "点击检查新版本"
        case .checking:
            return "正在检查更新…"
        case .upToDate:
            return "已是最新版本"
        case .available(let release):
            return "发现新版本 \(release.displayVersion)"
        case .downloading(_, let progress, _, _):
            return "下载中 \(Int(round(progress * 100)))%"
        case .verifying:
            return "准备安装中…"
        case .readyToInstall(let release, _, _, _):
            return "\(release.displayVersion) 已就绪"
        case .installing:
            return "正在升级重启…"
        case .failed:
            return "检查失败，请重试"
        }
    }
}

struct BadgePreview: View {
    let store: DuoBarStore
    let style: BadgeStyle
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let image = StatusBadgeRenderer.render(
            battery: store.latestBattery, wifi: store.latestWiFi, cpu: store.latestCPU,
            memory: store.latestMemory, network: store.latestNetwork, style: style,
            semanticColor: store.prefs.semanticColor,
            showBatteryPercentInRing: store.prefs.showBatteryPercentInRing,
            isDarkMenuBar: colorScheme == .dark
        )
        Image(nsImage: image)
            .renderingMode(.original)
            .frame(width: 64, height: 24)
            .accessibilityHidden(true)
    }
}
