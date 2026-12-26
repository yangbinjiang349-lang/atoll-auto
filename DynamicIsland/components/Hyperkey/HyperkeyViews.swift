/*
 * Easy (DynamicIsland) - Fn Hyperkey Views
 *
 * 包含：
 * 1. HyperkeyQuickPopover：刘海顶部栏右侧按钮弹出的紧凑状态与快捷开关面板
 * 2. HyperkeySettingsPane：设置窗口中的「Fn 超级键」完整配置与实时测试页面
 * Copyright (C) 2024-2026 Easy Contributors
 * GPL-3.0 License
 */

import AppKit
import Defaults
import SwiftUI

// MARK: - 顶部栏快捷弹窗

struct HyperkeyQuickPopover: View {
    @ObservedObject private var manager = HyperkeyManager.shared
    @ObservedObject private var accessibility = AccessibilityPermissionStore.shared
    @Default(.enableHyperkey) private var enableHyperkey
    @Default(.hyperkeyTriggerKey) private var hyperkeyTriggerKey
    @Default(.hyperkeyIncludeControl) private var includeControl
    @Default(.hyperkeyIncludeOption) private var includeOption
    @Default(.hyperkeyIncludeCommand) private var includeCommand
    @Default(.hyperkeyIncludeShift) private var includeShift

    private var trigger: HyperkeyTriggerKey {
        HyperkeyTriggerKey(rawValue: hyperkeyTriggerKey) ?? .fn
    }

    private var statusColor: Color {
        if !enableHyperkey { return .gray }
        if !accessibility.isAuthorized { return .orange }
        return manager.isRunning ? .green : .orange
    }

    private var statusLabel: String {
        if !enableHyperkey { return "已关闭" }
        if !accessibility.isAuthorized { return "待授权" }
        return manager.isRunning ? "运行中" : "待启动"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text("Fn 超级键")
                    .font(.system(size: 13, weight: .semibold))
                Text(statusLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.14))
                    .clipShape(Capsule())
                Spacer()
                Toggle("", isOn: $enableHyperkey)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            // 键帽指示条
            HStack(spacing: 5) {
                Text(trigger.shortLabel)
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(manager.isHyperHeld ? Color.cyan.opacity(0.28) : Color.primary.opacity(0.08))
                    .foregroundStyle(manager.isHyperHeld ? Color.cyan : .primary)
                    .cornerRadius(6)

                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                keyCap("⌃", active: includeControl, held: manager.isHyperHeld)
                keyCap("⌥", active: includeOption, held: manager.isHyperHeld)
                keyCap("⌘", active: includeCommand, held: manager.isHyperHeld)
                keyCap("⇧", active: includeShift, held: manager.isHyperHeld)
                Spacer()
            }

            HStack(spacing: 6) {
                Text(manager.lastCapturedCombo.isEmpty ? "按住 \(trigger.shortLabel) + 任意键试试" : "最近触发：\(manager.lastCapturedCombo)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(manager.lastCapturedCombo.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.05))
            .cornerRadius(7)

            if !accessibility.isAuthorized {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.system(size: 12))
                    Text("需要辅助功能权限才能拦截 \(trigger.shortLabel)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("立即授权") {
                        accessibility.requestAuthorizationPrompt()
                    }
                    .font(.system(size: 11, weight: .medium))
                    .controlSize(.small)
                }
                .padding(8)
                .background(Color.orange.opacity(0.10))
                .cornerRadius(7)
            } else if trigger == .fn && manager.appleFnUsageConflict {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundStyle(.yellow)
                        .font(.system(size: 12))
                    Text("建议关闭系统 🌐 键默认动作")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("键盘设置") {
                        manager.openKeyboardSystemSettings()
                    }
                    .font(.system(size: 11))
                    .controlSize(.small)
                }
                .padding(8)
                .background(Color.yellow.opacity(0.10))
                .cornerRadius(7)
            }

            Divider()

            HStack {
                Text(manager.statusHint)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button("打开完整设置…") {
                    SettingsWindowController.shared.showWindow(selectingTabRawValue: "hyperkey")
                }
                .font(.system(size: 11, weight: .medium))
                .buttonStyle(.link)
            }
        }
        .padding(14)
        .frame(width: 286)
        .onAppear {
            accessibility.refreshStatus()
            manager.refreshSystemFnUsage()
        }
    }

    private func keyCap(_ symbol: String, active: Bool, held: Bool) -> some View {
        let highlight = active && held
        return Text(symbol)
            .font(.system(size: 12, weight: .semibold))
            .frame(width: 26, height: 24)
            .background(
                highlight
                    ? Color.cyan.opacity(0.32)
                    : (active ? Color.primary.opacity(0.11) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(
                        highlight ? Color.cyan : (active ? Color.primary.opacity(0.16) : Color.clear),
                        lineWidth: highlight ? 1.2 : 0.8
                    )
            )
            .foregroundStyle(active ? (highlight ? AnyShapeStyle(Color.cyan) : AnyShapeStyle(.primary)) : AnyShapeStyle(.secondary.opacity(0.45)))
            .cornerRadius(6)
    }
}

// MARK: - 设置窗口完整配置页

struct HyperkeySettingsPane: View {
    @ObservedObject private var manager = HyperkeyManager.shared
    @ObservedObject private var accessibility = AccessibilityPermissionStore.shared
    @Default(.enableHyperkey) private var enableHyperkey
    @Default(.showHyperkeyHeaderIcon) private var showHyperkeyHeaderIcon
    @Default(.hyperkeyTriggerKey) private var hyperkeyTriggerKey
    @Default(.hyperkeyIncludeControl) private var includeControl
    @Default(.hyperkeyIncludeOption) private var includeOption
    @Default(.hyperkeyIncludeCommand) private var includeCommand
    @Default(.hyperkeyIncludeShift) private var includeShift
    @Default(.hyperkeyPreserveFunctionKeys) private var preserveFunctionKeys
    @Default(.hyperkeyQuickTapAction) private var quickTapAction

    private var trigger: HyperkeyTriggerKey {
        HyperkeyTriggerKey(rawValue: hyperkeyTriggerKey) ?? .fn
    }

    private var selectedModifierCount: Int {
        [includeControl, includeOption, includeCommand, includeShift].filter { $0 }.count
    }

    var body: some View {
        Group {
            // 状态与权限区
            Section {
                HStack(spacing: 10) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 9, height: 9)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用超级修饰键（Hyperkey）")
                            .font(.body.weight(.medium))
                        Text(manager.statusHint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { enableHyperkey },
                        set: { newValue in
                            enableHyperkey = newValue
                            if newValue {
                                manager.start(promptIfNeeded: true)
                            } else {
                                manager.stop()
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                // 辅助功能权限卡片
                if !accessibility.isAuthorized {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.raised.fill")
                                .foregroundStyle(.orange)
                            Text("需要「辅助功能」权限")
                                .font(.subheadline.weight(.semibold))
                        }
                        Text("请在 系统设置 → 隐私与安全性 → 辅助功能 中勾选 **Easy**。授权后会自动生效，无需重启应用。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button("请求授权") {
                                accessibility.requestAuthorizationPrompt()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)

                            Button("打开辅助功能设置") {
                                accessibility.openSystemSettings()
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Text("辅助功能权限已就绪")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("重启监听") {
                            manager.stop()
                            manager.start(promptIfNeeded: false)
                        }
                        .controlSize(.mini)
                    }
                }

                // 系统 🌐 键冲突提示
                if trigger == .fn && manager.appleFnUsageConflict {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.yellow)
                            Text("检测到系统「按下 🌐 键时」未关闭")
                                .font(.subheadline.weight(.semibold))
                        }
                        Text("建议设为「不执行任何操作」，避免轻按 Fn 时意外切换输入法或弹出表情符号框。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button("前往键盘设置") {
                                manager.openKeyboardSystemSettings()
                            }
                            .controlSize(.small)

                            Button("重新检测") {
                                manager.refreshSystemFnUsage()
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("运行状态与权限")
            }

            // 映射配置区
            Section {
                Picker("触发键", selection: $hyperkeyTriggerKey) {
                    ForEach(HyperkeyTriggerKey.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("按住触发键时同时发送的修饰键（至少保留 1 个）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        modifierChip("⌃ Control", isOn: Binding(
                            get: { includeControl },
                            set: { v in if v || selectedModifierCount > 1 { includeControl = v } }
                        ))
                        modifierChip("⌥ Option", isOn: Binding(
                            get: { includeOption },
                            set: { v in if v || selectedModifierCount > 1 { includeOption = v } }
                        ))
                        modifierChip("⌘ Command", isOn: Binding(
                            get: { includeCommand },
                            set: { v in if v || selectedModifierCount > 1 { includeCommand = v } }
                        ))
                        modifierChip("⇧ Shift", isOn: Binding(
                            get: { includeShift },
                            set: { v in if v || selectedModifierCount > 1 { includeShift = v } }
                        ))
                    }
                }
                .padding(.vertical, 2)

                if trigger == .fn {
                    Toggle("保留 Fn + F1~F12 / 方向键 / 删除键的原生功能", isOn: $preserveFunctionKeys)
                }

                Picker("轻按一下触发键", selection: $quickTapAction) {
                    ForEach(HyperkeyQuickTapAction.allCases) { action in
                        Text(action.title).tag(action.rawValue)
                    }
                }

                Toggle("在刘海顶部栏右侧显示超级键快捷图标", isOn: $showHyperkeyHeaderIcon)
            } header: {
                Text("按键映射配置")
            }

            // 实时测试区
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Spacer()
                        largeKeyCap("⌃", label: "Control", active: includeControl, held: manager.isHyperHeld)
                        largeKeyCap("⌥", label: "Option", active: includeOption, held: manager.isHyperHeld)
                        largeKeyCap("⌘", label: "Command", active: includeCommand, held: manager.isHyperHeld)
                        largeKeyCap("⇧", label: "Shift", active: includeShift, held: manager.isHyperHeld)
                        Spacer()
                    }
                    .padding(.vertical, 4)

                    HStack {
                        Text("最近捕获的组合键")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(manager.lastCapturedCombo.isEmpty ? "等待按下 \(trigger.shortLabel) + 任意键…" : manager.lastCapturedCombo)
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .foregroundStyle(manager.lastCapturedCombo.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.cyan))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.05))
                    .cornerRadius(8)

                    Text("现在可以在 Raycast、系统设置或 Easy 快捷键设置中，直接按住 `\(trigger.shortLabel) + 任意字母` 录制无冲突的全局快捷键！")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } header: {
                Text("实时按键测试")
            }
        }
        .onAppear {
            accessibility.refreshStatus()
            manager.refreshSystemFnUsage()
        }
    }

    private var statusDotColor: Color {
        if !enableHyperkey { return .gray }
        if !accessibility.isAuthorized { return .orange }
        return manager.isRunning ? .green : .orange
    }

    private func modifierChip(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isOn.wrappedValue ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06))
                .foregroundStyle(isOn.wrappedValue ? Color.accentColor : .secondary)
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isOn.wrappedValue ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.12), lineWidth: 1)
                )
                .cornerRadius(7)
        }
        .buttonStyle(.plain)
    }

    private func largeKeyCap(_ symbol: String, label: String, active: Bool, held: Bool) -> some View {
        let highlight = active && held
        return VStack(spacing: 3) {
            Text(symbol)
                .font(.system(size: 22, weight: .semibold))
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(highlight ? Color.cyan : .secondary)
        }
        .frame(width: 68, height: 56)
        .background(
            highlight
                ? Color.cyan.opacity(0.26)
                : (active ? Color.primary.opacity(0.09) : Color.primary.opacity(0.03))
        )
        .foregroundStyle(active ? (highlight ? AnyShapeStyle(Color.cyan) : AnyShapeStyle(.primary)) : AnyShapeStyle(.secondary.opacity(0.4)))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    highlight ? Color.cyan : (active ? Color.primary.opacity(0.18) : Color.primary.opacity(0.06)),
                    lineWidth: highlight ? 1.6 : 1
                )
        )
        .cornerRadius(10)
        .animation(.easeOut(duration: 0.12), value: highlight)
    }
}
