import SwiftUI
import CoreKit

public struct ScrollReverserPopoverView: View {
    @ObservedObject public var store: ScrollReverserStore
    public let onBack: () -> Void

    public init(store: ScrollReverserStore, onBack: @escaping () -> Void) {
        self.store = store
        self.onBack = onBack
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SubpageHeader(title: "鼠标滚轮翻转", onBack: onBack) {
                Toggle("", isOn: Binding(
                    get: { store.desiredEnabled },
                    set: { store.setEnabled($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
            }

            // 1. Status Hero Card
            HStack(spacing: 12) {
                ZStack {
                    if store.isActive {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 44, height: 44)
                    } else {
                        GlassNeutralCircle(size: 44) { EmptyView() }
                    }
                    Image(systemName: store.isActive ? "computermouse.fill" : "computermouse")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(store.isActive ? Color.white : Color.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isActive ? "滚轮翻转已开启" : (store.desiredEnabled ? "滚轮翻转已暂停" : "滚轮翻转已关闭"))
                        .font(.system(size: 13.5, weight: .bold))
                    Text(store.desiredEnabled ? store.statusSubtitle : "可分别翻转垂直和水平滚动方向")
                        .font(.system(size: 11))
                        .foregroundStyle(store.isActive ? Color.accentColor : Color.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .glassBentoCard(cornerRadius: 18)

            // 2. Accessibility Permission Banner (only when not yet trusted)
            if !store.hasAccessibilityPermission {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("需要辅助功能权限")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("授权后即可仅翻转离散滚轮方向")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Button("前往授权") {
                        store.requestAccessibilityPermission()
                        store.openAccessibilitySettings()
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                }
                .padding(10)
                .glassBentoCard(cornerRadius: 14)
            }

            // 3. Reversal Options Bento Card
            VStack(spacing: 9) {
                Toggle(isOn: $store.mouseOnly) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("仅翻转离散滚轮")
                            .font(.system(size: 12, weight: .medium))
                        Text("连续滚动的鼠标和触控板不翻转")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                Divider().opacity(0.45)

                Toggle(isOn: $store.reverseVertical) {
                    Text("翻转垂直滚轮（上下滚动）")
                        .font(.system(size: 12, weight: .medium))
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                Divider().opacity(0.45)

                Toggle(isOn: $store.reverseHorizontal) {
                    Text("翻转水平滚轮（左右倾斜/侧滚轮）")
                        .font(.system(size: 12, weight: .medium))
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .padding(11)
            .glassBentoCard(cornerRadius: 16)

            if let msg = store.statusMessage {
                Text(msg)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 4)
            }

            HStack {
                Spacer()
                Button("辅助功能设置…") {
                    store.openAccessibilitySettings()
                }
                .font(.system(size: 11.5))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
        }
        .padding(14)
        .onAppear {
            store.refreshPermissionState()
        }
    }
}

public struct ScrollReverserConsoleView: View {
    @ObservedObject public var store: ScrollReverserStore
    @ObservedObject public var moduleSettings: ModuleSettings

    public init(store: ScrollReverserStore, moduleSettings: ModuleSettings) {
        self.store = store
        self.moduleSettings = moduleSettings
    }

    public var body: some View {
        ConsolePageContainer(
            title: "滚轮翻转",
            subtitle: "基于 Quartz CGEventTap 原生翻转外接离散鼠标滚轮方向，同时完整保留触控板自然滚动，关闭时零后台开销。",
            trailing: {
                HStack(spacing: 8) {
                    Text("启用模块")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    ConsoleSwitch(isOn: Binding(
                        get: { moduleSettings.scrollReverserEnabled },
                        set: { enabled in
                            moduleSettings.scrollReverserEnabled = enabled
                            store.syncWithModuleEnabled(enabled)
                        }
                    ))
                }
            }
        ) {
            if !store.hasAccessibilityPermission {
                ConsoleBanner(
                    icon: "hand.raised.circle.fill",
                    tint: .orange,
                    title: "尚未获得辅助功能权限",
                    subtitle: "macOS 要求在「系统设置 → 隐私与安全性 → 辅助功能」中勾选 YOMO 后，才允许翻转鼠标滚轮方向。"
                ) {
                    ConsoleActionButton("前往授权", variant: .prominent) {
                        store.requestAccessibilityPermission()
                        store.openAccessibilitySettings()
                    }
                }
            }

            ConsoleCard {
                ConsoleRow(
                    title: "开启鼠标滚轮翻转",
                    subtitle: store.statusMessage ?? store.statusSubtitle
                ) {
                    ConsoleSwitch(
                        isOn: Binding(
                            get: { store.desiredEnabled },
                            set: { store.setEnabled($0) }
                        ),
                        disabled: !moduleSettings.scrollReverserEnabled
                    )
                }
            }

            ConsoleCard("翻转规则") {
                ConsoleRow(
                    title: "仅翻转离散滚轮",
                    subtitle: "根据事件类型判断，触控板和部分平滑滚动鼠标不翻转"
                ) {
                    ConsoleSwitch(isOn: $store.mouseOnly)
                }

                ConsoleRowDivider()

                ConsoleRow(
                    title: "翻转垂直滚轮",
                    subtitle: "反转常规上下滚轮方向，对齐 Windows 传统习惯"
                ) {
                    ConsoleSwitch(isOn: $store.reverseVertical)
                }

                ConsoleRowDivider()

                ConsoleRow(
                    title: "翻转水平滚轮",
                    subtitle: "同时反转侧边滚轮或左右倾斜滚轮方向"
                ) {
                    ConsoleSwitch(isOn: $store.reverseHorizontal)
                }
            }
        }
        .onAppear {
            store.refreshPermissionState()
        }
    }
}
