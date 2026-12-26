/*
 * Atoll (DynamicIsland) - Header & Tabs Customizer Settings
 *
 * 顶部栏左右两侧功能自定义添加、删除与拖拽排序页面
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AtollExtensionKit
import Defaults
import SwiftUI

struct HeaderToolbarSettingsView: View {
    @ObservedObject private var toolbarStore = HeaderToolbarStore.shared
    @ObservedObject private var extensionManager = ExtensionNotchExperienceManager.shared
    @State private var selectedSide: Int = 0 // 0 = 左侧标签页, 1 = 右侧快捷按钮

    var body: some View {
        Form {
            Section {
                HStack {
                    Picker("编辑区域", selection: $selectedSide) {
                        Text("左侧标签页").tag(0)
                        Text("右侧快捷功能").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Spacer(minLength: 12)

                    Button("恢复默认") {
                        withAnimation(.smooth(duration: 0.2)) {
                            if selectedSide == 0 {
                                toolbarStore.resetLeadingToDefaults()
                            } else {
                                toolbarStore.resetTrailingToDefaults()
                            }
                        }
                    }
                    .controlSize(.small)
                }

                Text(selectedSide == 0
                     ? "拖拽或点击上下箭头即可调整左侧标签顺序；点「−」可隐藏，点下方「+ 添加」可随时重新加回。"
                     : "拖拽或点击上下箭头即可调整顶部栏右侧图标顺序；点「−」可移除，点下方「+ 添加」可随时加入。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if selectedSide == 0 {
                leadingEditorSections
            } else {
                trailingEditorSections
            }

            Section("后续扩展与第三方模块") {
                let activeExtensions = extensionManager.activeExperiences
                if activeExtensions.isEmpty {
                    Text("暂无外部 AtollExtensionKit 扩展。后续想继续接入更多自定义功能，既可以用 AtollExtensionKit 动态挂载，也可以在 HeaderToolbarRegistry.swift 注册新模块后直接在此处添加、删除和排序。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(activeExtensions, id: \.descriptor.id) { payload in
                        HStack(spacing: 10) {
                            Image(systemName: payload.descriptor.tab?.iconSymbolName ?? "puzzlepiece.extension")
                                .foregroundStyle(.indigo)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(payload.descriptor.tab?.title ?? payload.descriptor.id)
                                    .font(.system(size: 13, weight: .medium))
                                Text("来源扩展：\(payload.bundleIdentifier)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("已接入")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var leadingEditorSections: some View {
        let active = toolbarStore.visibleLeadingTabIDs
        let available = toolbarStore.availableToAddLeadingTabIDs

        Section("已显示的左侧标签（\(active.count) 个）") {
            ForEach(Array(active.enumerated()), id: \.element) { idx, itemID in
                let desc = HeaderToolbarRegistry.descriptor(for: itemID)
                toolbarRow(
                    icon: desc.icon,
                    title: desc.title,
                    subtitle: desc.subtitle,
                    isFirst: idx == 0,
                    isLast: idx == active.count - 1,
                    canRemove: active.count > 1,
                    onMoveUp: { toolbarStore.moveLeadingTab(id: itemID, offset: -1) },
                    onMoveDown: { toolbarStore.moveLeadingTab(id: itemID, offset: 1) },
                    onRemove: { toolbarStore.removeLeadingTab(itemID) }
                )
            }
            .onMove { source, destination in
                toolbarStore.moveLeadingTab(from: source, to: destination)
            }
        }

        Section("可添加的功能（\(available.count) 个）") {
            if available.isEmpty {
                Text("所有内置标签页都已添加到顶部栏。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(available) { itemID in
                    let desc = HeaderToolbarRegistry.descriptor(for: itemID)
                    addableRow(icon: desc.icon, title: desc.title, subtitle: desc.subtitle) {
                        withAnimation(.smooth(duration: 0.2)) {
                            toolbarStore.addLeadingTab(itemID)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var trailingEditorSections: some View {
        let active = toolbarStore.visibleTrailingItemIDs
        let available = toolbarStore.availableToAddTrailingItemIDs

        Section("已显示的右侧快捷功能（\(active.count) 个）") {
            if active.isEmpty {
                Text("右侧当前为空，可从下方点击「+ 添加」。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(active.enumerated()), id: \.element) { idx, itemID in
                    let desc = HeaderToolbarRegistry.descriptor(for: itemID)
                    toolbarRow(
                        icon: desc.icon,
                        title: desc.title,
                        subtitle: desc.subtitle,
                        isFirst: idx == 0,
                        isLast: idx == active.count - 1,
                        canRemove: true,
                        onMoveUp: { toolbarStore.moveTrailingItem(id: itemID, offset: -1) },
                        onMoveDown: { toolbarStore.moveTrailingItem(id: itemID, offset: 1) },
                        onRemove: { toolbarStore.removeTrailingItem(itemID) }
                    )
                }
                .onMove { source, destination in
                    toolbarStore.moveTrailingItem(from: source, to: destination)
                }
            }
        }

        Section("可添加的快捷功能（\(available.count) 个）") {
            if available.isEmpty {
                Text("所有内置快捷按钮都已添加到顶部栏。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(available) { itemID in
                    let desc = HeaderToolbarRegistry.descriptor(for: itemID)
                    addableRow(icon: desc.icon, title: desc.title, subtitle: desc.subtitle) {
                        withAnimation(.smooth(duration: 0.2)) {
                            toolbarStore.addTrailingItem(itemID)
                        }
                    }
                }
            }
        }
    }

    private func toolbarRow(
        icon: String,
        title: String,
        subtitle: String,
        isFirst: Bool,
        isLast: Bool,
        canRemove: Bool,
        onMoveUp: @escaping () -> Void,
        onMoveDown: @escaping () -> Void,
        onRemove: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)

            Button(action: onMoveUp) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .disabled(isFirst)
            .help("向前移动")

            Button(action: onMoveDown) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .disabled(isLast)
            .help("向后移动")

            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(canRemove ? Color.red : Color.secondary.opacity(0.4))
            }
            .buttonStyle(.borderless)
            .disabled(!canRemove)
            .help(canRemove ? "从顶部栏移除" : "至少保留 1 个标签页")
        }
        .padding(.vertical, 2)
    }

    private func addableRow(
        icon: String,
        title: String,
        subtitle: String,
        onAdd: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button(action: onAdd) {
                Label("添加", systemImage: "plus.circle.fill")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }
}
