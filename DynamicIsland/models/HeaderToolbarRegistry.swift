/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import Combine
import Defaults
import Foundation
import SwiftUI

// MARK: - 顶部栏可扩展模块注册表
//
// 后续如果需要向顶部栏集成更多自定义功能：
// 1. 左侧主标签页：在 `NotchTabItemID` 中新增一个 case，并在 `HeaderToolbarRegistry.leadingDescriptors` 中补全描述信息；
//    随后在 `NotchViews`、`NotchOpenDestination`、`ContentView` 中挂载对应视图即可自动出现在「顶部栏定制」中支持添加/删除/排序。
// 2. 右侧快捷按钮：在 `HeaderTrailingItemID` 中新增一个 case，并在 `HeaderToolbarRegistry.trailingDescriptors` 中补全描述信息；
//    随后在 `DynamicIslandHeader.trailingControlView(for:)` 中补全按钮视图即可自动支持添加/删除/排序。

enum NotchTabItemID: String, CaseIterable, Codable, Identifiable, Hashable, Defaults.Serializable {
    case home
    case qianchuan
    case shelf
    case timer
    case stats
    case llmUsage
    case notes
    case terminal

    var id: String { rawValue }

    var notchView: NotchViews {
        switch self {
        case .home: return .home
        case .qianchuan: return .qianchuan
        case .shelf: return .shelf
        case .timer: return .timer
        case .stats: return .stats
        case .llmUsage: return .llmUsage
        case .notes: return .notes
        case .terminal: return .terminal
        }
    }

    var openDestination: NotchOpenDestination {
        switch self {
        case .home: return .home
        case .qianchuan: return .qianchuan
        case .shelf: return .shelf
        case .timer: return .timer
        case .stats: return .stats
        case .llmUsage: return .llmUsage
        case .notes: return .notes
        case .terminal: return .terminal
        }
    }
}

enum HeaderTrailingItemID: String, CaseIterable, Codable, Identifiable, Hashable, Defaults.Serializable {
    case qianchuanQuick
    case mirror
    case clipboard
    case colorPicker
    case timerPopover
    case perAppVolume
    case caffeinate
    case hyperkey
    case screenCleaning
    case keyboardCleaning
    case customizeToolbar
    case settings
    case recording
    case focus
    case battery

    var id: String { rawValue }
}

struct NotchTabDescriptor: Identifiable, Hashable {
    let id: NotchTabItemID
    let title: String
    let subtitle: String
    let icon: String
    let defaultTabLabel: String
}

struct HeaderTrailingDescriptor: Identifiable, Hashable {
    let id: HeaderTrailingItemID
    let title: String
    let subtitle: String
    let icon: String
}

enum HeaderToolbarDefaults {
    static let leadingTabs: [NotchTabItemID] = [
        .home,
        .qianchuan,
        .shelf,
        .timer
    ]

    static let trailingItems: [HeaderTrailingItemID] = [
        .clipboard,
        .colorPicker,
        .timerPopover,
        .perAppVolume,
        .caffeinate,
        .hyperkey,
        .customizeToolbar,
        .settings,
        .recording,
        .focus,
        .battery
    ]
}

enum HeaderToolbarRegistry {
    static let leadingDescriptors: [NotchTabItemID: NotchTabDescriptor] = [
        .home: NotchTabDescriptor(
            id: .home,
            title: "主页 / 媒体与日历",
            subtitle: "播放控制、日历和摄像头镜像主页",
            icon: "house.fill",
            defaultTabLabel: "Home"
        ),
        .qianchuan: NotchTabDescriptor(
            id: .qianchuan,
            title: "千川实时盯盘",
            subtitle: "实时监控账户消耗、成交、ROI 与 15 分钟下滑告警",
            icon: "chart.line.uptrend.xyaxis",
            defaultTabLabel: "千川"
        ),
        .shelf: NotchTabDescriptor(
            id: .shelf,
            title: "文件暂存架",
            subtitle: "拖拽暂存文件并快速隔空投送/分享",
            icon: "tray.fill",
            defaultTabLabel: "Shelf"
        ),
        .timer: NotchTabDescriptor(
            id: .timer,
            title: "计时器",
            subtitle: "倒计时与常用时间预设",
            icon: "timer",
            defaultTabLabel: "Timer"
        ),
        .stats: NotchTabDescriptor(
            id: .stats,
            title: "系统监控",
            subtitle: "CPU、内存、GPU、网络和磁盘实时曲线",
            icon: "chart.xyaxis.line",
            defaultTabLabel: "Stats"
        ),
        .llmUsage: NotchTabDescriptor(
            id: .llmUsage,
            title: "AI 用量",
            subtitle: "Claude、Cursor 等大模型额度监控",
            icon: "chart.bar.doc.horizontal",
            defaultTabLabel: "Usage"
        ),
        .notes: NotchTabDescriptor(
            id: .notes,
            title: "笔记 / 剪贴板",
            subtitle: "Apple 备忘录双向同步或独立剪贴板标签",
            icon: "note.text",
            defaultTabLabel: "Notes"
        ),
        .terminal: NotchTabDescriptor(
            id: .terminal,
            title: "下拉终端",
            subtitle: "在刘海内保留持久化的命令行会话",
            icon: "apple.terminal",
            defaultTabLabel: "Terminal"
        )
    ]

    static let trailingDescriptors: [HeaderTrailingItemID: HeaderTrailingDescriptor] = [
        .qianchuanQuick: HeaderTrailingDescriptor(
            id: .qianchuanQuick,
            title: "千川快捷弹窗",
            subtitle: "在顶部栏右侧快速弹出实时盯盘汇总与跳转入口",
            icon: "chart.line.uptrend.xyaxis"
        ),
        .mirror: HeaderTrailingDescriptor(
            id: .mirror,
            title: "摄像头镜像",
            subtitle: "一键开启或关闭刘海镜像预览",
            icon: "web.camera"
        ),
        .clipboard: HeaderTrailingDescriptor(
            id: .clipboard,
            title: "剪贴板",
            subtitle: "快速打开剪贴板历史或外部剪贴板工具",
            icon: "list.clipboard"
        ),
        .colorPicker: HeaderTrailingDescriptor(
            id: .colorPicker,
            title: "取色器",
            subtitle: "屏幕吸管取色与色值历史",
            icon: "eyedropper"
        ),
        .timerPopover: HeaderTrailingDescriptor(
            id: .timerPopover,
            title: "计时器弹窗",
            subtitle: "当计时器设为弹窗模式时显示在右侧",
            icon: "timer"
        ),
        .perAppVolume: HeaderTrailingDescriptor(
            id: .perAppVolume,
            title: "应用音量",
            subtitle: "独立调节各应用音量混音器",
            icon: "slider.vertical.3"
        ),
        .caffeinate: HeaderTrailingDescriptor(
            id: .caffeinate,
            title: "保持唤醒",
            subtitle: "咖啡杯防休眠快捷开关",
            icon: "cup.and.saucer"
        ),
        .screenCleaning: HeaderTrailingDescriptor(
            id: .screenCleaning,
            title: "屏幕清洁",
            subtitle: "全屏黑屏方便擦拭显示器",
            icon: "sparkles.tv.fill"
        ),
        .keyboardCleaning: HeaderTrailingDescriptor(
            id: .keyboardCleaning,
            title: "键盘锁定清洁",
            subtitle: "临时锁定键盘输入方便擦拭按键",
            icon: "keyboard.badge.eye"
        ),
        .hyperkey: HeaderTrailingDescriptor(
            id: .hyperkey,
            title: "Fn 超级键",
            subtitle: "将 Fn 键映射为 ⌃⌥⌘⇧ 超级修饰键，一键开关与查看状态",
            icon: "command.square"
        ),
        .customizeToolbar: HeaderTrailingDescriptor(
            id: .customizeToolbar,
            title: "定制顶部栏",
            subtitle: "一键打开顶部栏添加、删除与排序设置页",
            icon: "slider.horizontal.3"
        ),
        .settings: HeaderTrailingDescriptor(
            id: .settings,
            title: "系统设置",
            subtitle: "打开 Easy 设置窗口",
            icon: "gearshape"
        ),
        .recording: HeaderTrailingDescriptor(
            id: .recording,
            title: "录屏指示器",
            subtitle: "录屏时显示红点状态提示",
            icon: "record.circle"
        ),
        .focus: HeaderTrailingDescriptor(
            id: .focus,
            title: "专注模式指示器",
            subtitle: "开启专注模式时显示状态图标",
            icon: "moon.fill"
        ),
        .battery: HeaderTrailingDescriptor(
            id: .battery,
            title: "电池状态",
            subtitle: "显示电量与充电状态",
            icon: "battery.100.bolt"
        )
    ]

    static func descriptor(for id: NotchTabItemID) -> NotchTabDescriptor {
        leadingDescriptors[id] ?? NotchTabDescriptor(
            id: id,
            title: id.rawValue,
            subtitle: "",
            icon: "puzzlepiece.extension",
            defaultTabLabel: id.rawValue
        )
    }

    static func descriptor(for id: HeaderTrailingItemID) -> HeaderTrailingDescriptor {
        trailingDescriptors[id] ?? HeaderTrailingDescriptor(
            id: id,
            title: id.rawValue,
            subtitle: "",
            icon: "puzzlepiece.extension"
        )
    }
}

@MainActor
final class HeaderToolbarStore: ObservableObject {
    static let shared = HeaderToolbarStore()

    @Published private(set) var leadingOrder: [NotchTabItemID] = []
    @Published private(set) var trailingOrder: [HeaderTrailingItemID] = []

    private var cancellables = Set<AnyCancellable>()

    private init() {
        migrateIfNeeded()
        reloadFromDefaults()

        Defaults.publisher(.customLeadingTabsOrder, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reloadFromDefaults()
            }
            .store(in: &cancellables)

        Defaults.publisher(.customTrailingHeaderOrder, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reloadFromDefaults()
            }
            .store(in: &cancellables)

        // 监听底层功能开关变化，确保设置页其他地方切换功能时视图同步刷新
        func voidPublisher<T: Defaults.Serializable>(_ key: Defaults.Key<T>) -> AnyPublisher<Void, Never> {
            Defaults.publisher(key, options: []).map { _ in () }.eraseToAnyPublisher()
        }
        var publishers: [AnyPublisher<Void, Never>] = []
        publishers.append(voidPublisher(.enableQianchuanFeature))
        publishers.append(voidPublisher(.showQianchuanQuickIcon))
        publishers.append(voidPublisher(.showCustomizeToolbarIcon))
        publishers.append(voidPublisher(.showStandardMediaControls))
        publishers.append(voidPublisher(.showCalendar))
        publishers.append(voidPublisher(.showMirror))
        publishers.append(voidPublisher(.dynamicShelf))
        publishers.append(voidPublisher(.enableTimerFeature))
        publishers.append(voidPublisher(.timerDisplayMode))
        publishers.append(voidPublisher(.enableStatsFeature))
        publishers.append(voidPublisher(.enableLLMUsageFeature))
        publishers.append(voidPublisher(.enableNotes))
        publishers.append(voidPublisher(.enableClipboardManager))
        publishers.append(voidPublisher(.clipboardDisplayMode))
        publishers.append(voidPublisher(.enableTerminalFeature))
        publishers.append(voidPublisher(.showClipboardIcon))
        publishers.append(voidPublisher(.showColorPickerIcon))
        publishers.append(voidPublisher(.enableColorPickerFeature))
        publishers.append(voidPublisher(.enablePerAppVolume))
        publishers.append(voidPublisher(.showPerAppVolumeIcon))
        publishers.append(voidPublisher(.enableCaffeinate))
        publishers.append(voidPublisher(.showCaffeinateIcon))
        publishers.append(voidPublisher(.showHyperkeyHeaderIcon))
        publishers.append(voidPublisher(.enableHyperkey))
        publishers.append(voidPublisher(.showScreenCleaningIcon))
        publishers.append(voidPublisher(.showKeyboardCleaningIcon))
        publishers.append(voidPublisher(.settingsIconInNotch))
        publishers.append(voidPublisher(.showRecordingIndicator))
        publishers.append(voidPublisher(.showDoNotDisturbIndicator))
        publishers.append(voidPublisher(.showBatteryIndicator))

        Publishers.MergeMany(publishers)
            .debounce(for: .milliseconds(60), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        QianchuanManager.shared.$isSleepingOffline
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    // MARK: - 首次启动迁移

    func migrateIfNeeded() {
        if !Defaults[.didInitializeCustomHeaderLayout] {
            var initialLeading: [NotchTabItemID] = []
            for id in [NotchTabItemID.home, .qianchuan, .shelf, .timer, .stats, .llmUsage, .notes, .terminal] {
                if id == .qianchuan || isLeadingFeatureEnabled(id) {
                    initialLeading.append(id)
                }
            }
            if initialLeading.isEmpty {
                initialLeading = HeaderToolbarDefaults.leadingTabs
            }

            var initialTrailing: [HeaderTrailingItemID] = []
            let allTrailingCandidates: [HeaderTrailingItemID] = [
                .mirror,
                .clipboard,
                .colorPicker,
                .timerPopover,
                .perAppVolume,
                .caffeinate,
                .hyperkey,
                .screenCleaning,
                .keyboardCleaning,
                .customizeToolbar,
                .settings,
                .recording,
                .focus,
                .battery
            ]
            for id in allTrailingCandidates {
                if id == .customizeToolbar || id == .hyperkey || isTrailingFeatureEnabled(id) {
                    initialTrailing.append(id)
                }
            }

            Defaults[.enableQianchuanFeature] = true
            Defaults[.showCustomizeToolbarIcon] = true
            Defaults[.showHyperkeyHeaderIcon] = true
            Defaults[.customLeadingTabsOrder] = deduplicated(initialLeading)
            Defaults[.customTrailingHeaderOrder] = deduplicated(initialTrailing)
            Defaults[.didInitializeCustomHeaderLayout] = true
            Defaults[.didAddHyperkeyToToolbar] = true
            reloadFromDefaults()
        }

        // 幂等升级迁移：确保旧配置升级后也会自动把「Fn 超级键」图标插入顶部栏
        if !Defaults[.didAddHyperkeyToToolbar] {
            var trailing = deduplicated(Defaults[.customTrailingHeaderOrder])
            if !trailing.contains(.hyperkey) {
                if let idx = trailing.firstIndex(of: .customizeToolbar) {
                    trailing.insert(.hyperkey, at: idx)
                } else {
                    trailing.append(.hyperkey)
                }
                Defaults[.customTrailingHeaderOrder] = trailing
            }
            Defaults[.showHyperkeyHeaderIcon] = true
            Defaults[.didAddHyperkeyToToolbar] = true
            reloadFromDefaults()
        }
    }

    private func reloadFromDefaults() {
        let rawLeading = deduplicated(Defaults[.customLeadingTabsOrder])
        leadingOrder = rawLeading.isEmpty ? [.home] : rawLeading
        trailingOrder = deduplicated(Defaults[.customTrailingHeaderOrder])
    }

    private func deduplicated<T: Hashable>(_ items: [T]) -> [T] {
        var seen = Set<T>()
        return items.filter { seen.insert($0).inserted }
    }

    // MARK: - 左侧标签页状态与增删排序

    var visibleLeadingTabIDs: [NotchTabItemID] {
        leadingOrder.filter { isLeadingFeatureEnabled($0) }
    }

    /// 实际渲染在刘海顶部栏的左侧标签（未开播休眠时自动隐藏千川标签但不破坏用户自定义排序）
    var renderedLeadingTabIDs: [NotchTabItemID] {
        visibleLeadingTabIDs.filter { id in
            if id == .qianchuan && QianchuanManager.shared.isSleepingOffline {
                return false
            }
            return true
        }
    }

    var availableToAddLeadingTabIDs: [NotchTabItemID] {
        let activeSet = Set(visibleLeadingTabIDs)
        return NotchTabItemID.allCases.filter { !activeSet.contains($0) }
    }

    var orderedNotchViews: [NotchViews] {
        var views = visibleLeadingTabIDs.map(\.notchView)
        for fallback in [NotchViews.home, .qianchuan, .shelf, .timer, .stats, .llmUsage, .colorPicker, .notes, .clipboard, .terminal, .extensionExperience] {
            if !views.contains(fallback) {
                views.append(fallback)
            }
        }
        return views
    }

    func isLeadingFeatureEnabled(_ id: NotchTabItemID) -> Bool {
        switch id {
        case .home:
            return Defaults[.enableMinimalisticUI]
                || Defaults[.showStandardMediaControls]
                || Defaults[.showCalendar]
                || Defaults[.showMirror]
        case .qianchuan:
            return Defaults[.enableQianchuanFeature]
        case .shelf:
            return Defaults[.dynamicShelf]
        case .timer:
            return Defaults[.enableTimerFeature] && Defaults[.timerDisplayMode] == .tab
        case .stats:
            return Defaults[.enableStatsFeature]
        case .llmUsage:
            return Defaults[.enableLLMUsageFeature]
        case .notes:
            return Defaults[.enableNotes]
                || (ClipboardProviderManager.usesBuiltInClipboard && Defaults[.clipboardDisplayMode] == .separateTab)
        case .terminal:
            return Defaults[.enableTerminalFeature]
        }
    }

    private func setLeadingFeatureEnabled(_ id: NotchTabItemID, enabled: Bool) {
        switch id {
        case .home:
            if enabled {
                if !Defaults[.showStandardMediaControls] && !Defaults[.showCalendar] && !Defaults[.showMirror] {
                    Defaults[.showStandardMediaControls] = true
                }
            } else {
                Defaults[.showStandardMediaControls] = false
                Defaults[.showCalendar] = false
                Defaults[.showMirror] = false
            }
        case .qianchuan:
            Defaults[.enableQianchuanFeature] = enabled
            if enabled {
                QianchuanManager.shared.startTimers()
            }
        case .shelf:
            Defaults[.dynamicShelf] = enabled
        case .timer:
            if enabled {
                Defaults[.enableTimerFeature] = true
                Defaults[.timerDisplayMode] = .tab
            } else {
                if Defaults[.timerDisplayMode] == .tab {
                    Defaults[.timerDisplayMode] = .popover
                }
            }
        case .stats:
            Defaults[.enableStatsFeature] = enabled
        case .llmUsage:
            Defaults[.enableLLMUsageFeature] = enabled
        case .notes:
            if enabled {
                if !Defaults[.enableNotes] && Defaults[.clipboardDisplayMode] != .separateTab {
                    Defaults[.enableNotes] = true
                }
            } else {
                Defaults[.enableNotes] = false
                if Defaults[.clipboardDisplayMode] == .separateTab {
                    Defaults[.clipboardDisplayMode] = .panel
                }
            }
        case .terminal:
            Defaults[.enableTerminalFeature] = enabled
        }
    }

    func addLeadingTab(_ id: NotchTabItemID) {
        var order = deduplicated(Defaults[.customLeadingTabsOrder])
        if !order.contains(id) {
            order.append(id)
        }
        Defaults[.customLeadingTabsOrder] = order
        setLeadingFeatureEnabled(id, enabled: true)
        reloadFromDefaults()
        enforceMinimumNotchWidth()
        objectWillChange.send()
    }

    func removeLeadingTab(_ id: NotchTabItemID) {
        let currentVisible = visibleLeadingTabIDs
        // 保护：左侧至少保留 1 个可用标签页
        guard currentVisible.count > 1 || !currentVisible.contains(id) else { return }

        var order = deduplicated(Defaults[.customLeadingTabsOrder])
        order.removeAll { $0 == id }
        Defaults[.customLeadingTabsOrder] = order
        setLeadingFeatureEnabled(id, enabled: false)
        reloadFromDefaults()

        if DynamicIslandViewCoordinator.shared.currentView == id.notchView,
           let first = visibleLeadingTabIDs.first {
            DynamicIslandViewCoordinator.shared.currentView = first.notchView
        }
        enforceMinimumNotchWidth()
        objectWillChange.send()
    }

    func moveLeadingTab(from source: IndexSet, to destination: Int) {
        var active = visibleLeadingTabIDs
        active.move(fromOffsets: source, toOffset: destination)
        let inactive = Defaults[.customLeadingTabsOrder].filter { !active.contains($0) }
        Defaults[.customLeadingTabsOrder] = deduplicated(active + inactive)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func moveLeadingTab(id: NotchTabItemID, offset: Int) {
        var active = visibleLeadingTabIDs
        guard let idx = active.firstIndex(of: id) else { return }
        let target = idx + offset
        guard active.indices.contains(target) else { return }
        active.swapAt(idx, target)
        let inactive = Defaults[.customLeadingTabsOrder].filter { !active.contains($0) }
        Defaults[.customLeadingTabsOrder] = deduplicated(active + inactive)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func resetLeadingToDefaults() {
        Defaults[.customLeadingTabsOrder] = HeaderToolbarDefaults.leadingTabs
        Defaults[.showStandardMediaControls] = true
        Defaults[.enableQianchuanFeature] = true
        Defaults[.dynamicShelf] = true
        Defaults[.enableTimerFeature] = true
        Defaults[.timerDisplayMode] = .tab
        Defaults[.enableStatsFeature] = false
        Defaults[.enableLLMUsageFeature] = false
        Defaults[.enableNotes] = false
        Defaults[.enableTerminalFeature] = false
        QianchuanManager.shared.startTimers()
        reloadFromDefaults()
        enforceMinimumNotchWidth()
        objectWillChange.send()
    }

    // MARK: - 右侧快捷功能状态与增删排序

    var visibleTrailingItemIDs: [HeaderTrailingItemID] {
        trailingOrder.filter { isTrailingFeatureEnabled($0) }
    }

    /// 实际渲染在刘海顶部栏的右侧快捷按钮（未开播休眠时自动隐藏千川快捷图标但不破坏用户自定义排序）
    var renderedTrailingItemIDs: [HeaderTrailingItemID] {
        visibleTrailingItemIDs.filter { id in
            if id == .qianchuanQuick && QianchuanManager.shared.isSleepingOffline {
                return false
            }
            return true
        }
    }

    var availableToAddTrailingItemIDs: [HeaderTrailingItemID] {
        let activeSet = Set(visibleTrailingItemIDs)
        return HeaderTrailingItemID.allCases.filter { !activeSet.contains($0) }
    }

    func isTrailingFeatureEnabled(_ id: HeaderTrailingItemID) -> Bool {
        switch id {
        case .qianchuanQuick:
            return Defaults[.showQianchuanQuickIcon]
        case .mirror:
            return Defaults[.showMirror]
        case .clipboard:
            return Defaults[.enableClipboardManager]
                && Defaults[.showClipboardIcon]
                && (ClipboardProviderManager.resolvedProvider.isExternal
                    || Defaults[.clipboardDisplayMode] != .separateTab)
        case .colorPicker:
            return Defaults[.enableColorPickerFeature] && Defaults[.showColorPickerIcon]
        case .timerPopover:
            return Defaults[.enableTimerFeature] && Defaults[.timerDisplayMode] == .popover
        case .perAppVolume:
            return Defaults[.enablePerAppVolume] && Defaults[.showPerAppVolumeIcon]
        case .caffeinate:
            return Defaults[.enableCaffeinate] && Defaults[.showCaffeinateIcon]
        case .hyperkey:
            return Defaults[.showHyperkeyHeaderIcon]
        case .screenCleaning:
            return Defaults[.showScreenCleaningIcon]
        case .keyboardCleaning:
            return Defaults[.showKeyboardCleaningIcon]
        case .customizeToolbar:
            return Defaults[.showCustomizeToolbarIcon]
        case .settings:
            return Defaults[.settingsIconInNotch]
        case .recording:
            return Defaults[.enableScreenRecordingDetection] && Defaults[.showRecordingIndicator]
        case .focus:
            return Defaults[.enableDoNotDisturbDetection] && Defaults[.showDoNotDisturbIndicator]
        case .battery:
            return Defaults[.showBatteryIndicator]
        }
    }

    private func setTrailingFeatureEnabled(_ id: HeaderTrailingItemID, enabled: Bool) {
        switch id {
        case .qianchuanQuick:
            Defaults[.showQianchuanQuickIcon] = enabled
            if enabled {
                Defaults[.enableQianchuanFeature] = true
                QianchuanManager.shared.startTimers()
            }
        case .mirror:
            Defaults[.showMirror] = enabled
        case .clipboard:
            if enabled {
                Defaults[.enableClipboardManager] = true
                Defaults[.showClipboardIcon] = true
                if !ClipboardProviderManager.resolvedProvider.isExternal && Defaults[.clipboardDisplayMode] == .separateTab {
                    Defaults[.clipboardDisplayMode] = .panel
                }
            } else {
                Defaults[.showClipboardIcon] = false
            }
        case .colorPicker:
            if enabled { Defaults[.enableColorPickerFeature] = true }
            Defaults[.showColorPickerIcon] = enabled
        case .timerPopover:
            if enabled {
                Defaults[.enableTimerFeature] = true
                Defaults[.timerDisplayMode] = .popover
            } else if Defaults[.timerDisplayMode] == .popover {
                Defaults[.timerDisplayMode] = .tab
            }
        case .perAppVolume:
            if enabled { Defaults[.enablePerAppVolume] = true }
            Defaults[.showPerAppVolumeIcon] = enabled
        case .caffeinate:
            if enabled { Defaults[.enableCaffeinate] = true }
            Defaults[.showCaffeinateIcon] = enabled
        case .hyperkey:
            Defaults[.showHyperkeyHeaderIcon] = enabled
        case .screenCleaning:
            Defaults[.showScreenCleaningIcon] = enabled
        case .keyboardCleaning:
            Defaults[.showKeyboardCleaningIcon] = enabled
        case .customizeToolbar:
            Defaults[.showCustomizeToolbarIcon] = enabled
        case .settings:
            Defaults[.settingsIconInNotch] = enabled
        case .recording:
            if enabled { Defaults[.enableScreenRecordingDetection] = true }
            Defaults[.showRecordingIndicator] = enabled
        case .focus:
            if enabled { Defaults[.enableDoNotDisturbDetection] = true }
            Defaults[.showDoNotDisturbIndicator] = enabled
        case .battery:
            Defaults[.showBatteryIndicator] = enabled
        }
    }

    func addTrailingItem(_ id: HeaderTrailingItemID) {
        var order = deduplicated(Defaults[.customTrailingHeaderOrder])
        if !order.contains(id) {
            order.append(id)
        }
        Defaults[.customTrailingHeaderOrder] = order
        setTrailingFeatureEnabled(id, enabled: true)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func removeTrailingItem(_ id: HeaderTrailingItemID) {
        var order = deduplicated(Defaults[.customTrailingHeaderOrder])
        order.removeAll { $0 == id }
        Defaults[.customTrailingHeaderOrder] = order
        setTrailingFeatureEnabled(id, enabled: false)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func moveTrailingItem(from source: IndexSet, to destination: Int) {
        var active = visibleTrailingItemIDs
        active.move(fromOffsets: source, toOffset: destination)
        let inactive = Defaults[.customTrailingHeaderOrder].filter { !active.contains($0) }
        Defaults[.customTrailingHeaderOrder] = deduplicated(active + inactive)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func moveTrailingItem(id: HeaderTrailingItemID, offset: Int) {
        var active = visibleTrailingItemIDs
        guard let idx = active.firstIndex(of: id) else { return }
        let target = idx + offset
        guard active.indices.contains(target) else { return }
        active.swapAt(idx, target)
        let inactive = Defaults[.customTrailingHeaderOrder].filter { !active.contains($0) }
        Defaults[.customTrailingHeaderOrder] = deduplicated(active + inactive)
        reloadFromDefaults()
        objectWillChange.send()
    }

    func resetTrailingToDefaults() {
        Defaults[.customTrailingHeaderOrder] = HeaderToolbarDefaults.trailingItems
        Defaults[.showQianchuanQuickIcon] = false
        Defaults[.showClipboardIcon] = true
        Defaults[.showColorPickerIcon] = true
        Defaults[.showPerAppVolumeIcon] = true
        Defaults[.showCaffeinateIcon] = true
        Defaults[.showHyperkeyHeaderIcon] = true
        Defaults[.showScreenCleaningIcon] = false
        Defaults[.showKeyboardCleaningIcon] = false
        Defaults[.showCustomizeToolbarIcon] = true
        Defaults[.settingsIconInNotch] = true
        Defaults[.showRecordingIndicator] = true
        Defaults[.showDoNotDisturbIndicator] = true
        Defaults[.showBatteryIndicator] = true
        reloadFromDefaults()
        objectWillChange.send()
    }
}
