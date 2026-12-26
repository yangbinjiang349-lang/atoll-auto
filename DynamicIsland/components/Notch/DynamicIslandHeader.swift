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

import Defaults
import SwiftUI

struct DynamicIslandHeader: View {
    @EnvironmentObject var vm: DynamicIslandViewModel
    @EnvironmentObject var webcamManager: WebcamManager
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = DynamicIslandViewCoordinator.shared
    @ObservedObject var clipboardManager = ClipboardManager.shared
    @ObservedObject var shelfState = ShelfStateViewModel.shared
    @ObservedObject var timerManager = TimerManager.shared
    @ObservedObject var doNotDisturbManager = DoNotDisturbManager.shared
    @ObservedObject var screenCleaningManager = ScreenCleaningManager.shared
    @ObservedObject var keyboardCleaningManager = KeyboardCleaningManager.shared
    @ObservedObject var caffeinateManager = CaffeinateManager.shared
    @ObservedObject private var toolbarStore = HeaderToolbarStore.shared
    @ObservedObject private var qianchuanManager = QianchuanManager.shared
    @ObservedObject private var hyperkeyManager = HyperkeyManager.shared
    @ObservedObject private var accessibilityPermission = AccessibilityPermissionStore.shared
    @State private var showClipboardPopover = false
    @State private var showColorPickerPopover = false
    @State private var showTimerPopover = false
    @State private var showPerAppVolumePopover = false
    @State private var showCaffeinatePopover = false
    @State private var showHyperkeyPopover = false
    @State private var showQianchuanPopover = false
    @Default(.enableTimerFeature) var enableTimerFeature
    @Default(.timerDisplayMode) var timerDisplayMode
    @Default(.showClipboardIcon) var showClipboardIcon
    @Default(.showColorPickerIcon) var showColorPickerIcon
    @Default(.enablePerAppVolume) var enablePerAppVolume
    @Default(.showPerAppVolumeIcon) var showPerAppVolumeIcon
    @Default(.enableCaffeinate) var enableCaffeinate
    @Default(.showCaffeinateIcon) var showCaffeinateIcon
    @Default(.showScreenCleaningIcon) var showScreenCleaningIcon
    @Default(.showKeyboardCleaningIcon) var showKeyboardCleaningIcon
    @Default(.showQianchuanQuickIcon) private var showQianchuanQuickIcon
    @Default(.showHyperkeyHeaderIcon) private var showHyperkeyHeaderIcon
    @Default(.enableHyperkey) private var enableHyperkey
    @Default(.showCustomizeToolbarIcon) private var showCustomizeToolbarIcon
    @Default(.customTrailingHeaderOrder) private var customTrailingHeaderOrder
    @Default(.clipboardDisplayMode) var clipboardDisplayMode
    @Default(.clipboardProvider) var clipboardProvider
    @Default(.showBatteryIndicator) var showBatteryIndicator
    @Default(.showBatteryPercentInside) var showBatteryPercentInside
    @Default(.showMinimalisticBatteryIndicator) var showMinimalisticBatteryIndicator
    @Default(.enableMinimalisticUI) var enableMinimalisticUI
    @Default(.tabBarPosition) var tabBarPosition
    
    /// Point size per symbol, so the row reads as one size.
    ///
    /// Equal point size is equal *cap height*, which is not equal optical size.
    /// Measured at 15pt medium: `gearshape` covers 289pt² of ink against
    /// `web.camera`'s 208 — 39% more — and `list.clipboard` stands 19pt tall
    /// against `timer`'s 16. These sizes were solved so every glyph lands on
    /// 16pt of ink height, which is what actually makes a mixed row look even.
    private static let headerGlyphSizes: [String: CGFloat] = [
        "web.camera": 14.5,
        "list.clipboard": 13,
        "eyedropper": 14.3,
        "timer": 14.4,
        "gearshape": 14.2,
        // Not solved against measured ink the way the others were: the three
        // sliders stand slightly taller than `timer`, so this trims to match.
        "slider.vertical.3": 13.8,
        // Unlike the sizes above, these two were not solved against measured
        // ink height -- they are the row default, nudged down because the cup
        // glyph carries a saucer and so reads a shade wider than `timer`.
        "cup.and.saucer": 14.0,
        "cup.and.saucer.fill": 14.0,
        "chart.line.uptrend.xyaxis": 14.2,
        "command.square": 14.2,
        "slider.horizontal.3": 14.2
    ]

    /// One glyph in the header row, on a common centre.
    ///
    /// The 20pt box clears the largest frame any of these symbols asks for
    /// (19pt, `list.clipboard`), so none of them is clipped — a smaller box
    /// silently cuts the tall ones.
    private func headerGlyph(_ name: String, color: Color = .white) -> some View {
        Image(systemName: name)
            .foregroundColor(color)
            .font(.system(size: Self.headerGlyphSizes[name] ?? 14.4, weight: .medium))
            .frame(width: 20, height: 20)
    }

    private var trailingSpacing: CGFloat {
        toolbarStore.renderedTrailingItemIDs.count > 4 ? 4 : 8
    }

    private var trailingButtonSize: CGFloat {
        toolbarStore.renderedTrailingItemIDs.count > 4 ? 26 : 30
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack {
                // With the tab bar on the left it is drawn beside the content
                // instead, so the header keeps only its trailing controls.
                if !enableMinimalisticUI && tabBarPosition == .top {
                    let shouldShowTabs = coordinator.alwaysShowTabs || vm.notchState == .open || !shelfState.items.isEmpty
                    if shouldShowTabs {
                        TabSelectionView()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .animation(.smooth.delay(0.1), value: vm.notchState)
            .zIndex(2)
            .padding(8)

            if vm.notchState == .open {
                let spacerWidth = min(vm.closedNotchSize.width, 300)
                Rectangle()
                    .fill(enableMinimalisticUI ? .clear : (NSScreen.screen(named: coordinator.selectedScreen)?.safeAreaInsets.top ?? 0 > 0 ? .black : .clear))
                    .frame(width: spacerWidth)
                    .mask {
                        NotchShape()
                    }
            }

            // 30pt targets sitting 4pt apart read as one run of buttons rather
            // than as separate ones; 8 is the gap Apple leaves between controls
            // of this size.
            HStack(spacing: trailingSpacing) {
                if vm.notchState == .open && !enableMinimalisticUI {
                    ForEach(toolbarStore.renderedTrailingItemIDs, id: \.self) { itemID in
                        trailingControlView(for: itemID)
                    }
                } else if vm.notchState == .open && enableMinimalisticUI && showBatteryIndicator {
                    // In minimalistic notch mode, show the battery pill only when
                    // showMinimalisticBatteryIndicator is enabled (and not DI mode).
                    if !shouldUseDynamicIslandMode(for: vm.screen) && showMinimalisticBatteryIndicator {
                        MinimalisticBatteryView(
                            levelBattery: batteryModel.levelBattery,
                            isPluggedIn: batteryModel.isPluggedIn,
                            isCharging: batteryModel.isCharging,
                            isInLowPowerMode: batteryModel.isInLowPowerMode,
                            bodyWidth: 28,
                            bodyHeight: 14,
                            isForNotification: false,
                            showPercentInside: showBatteryPercentInside
                        )
                        .padding(.trailing, 4)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }
                }
            }
            .contextMenu {
                Button("自定义顶部栏（添加 / 删除 / 排序）…") {
                    SettingsWindowController.shared.showWindow(selectingTabRawValue: "toolbar")
                }
                Button("千川盯盘设置…") {
                    SettingsWindowController.shared.showWindow(selectingTabRawValue: "qianchuan")
                }
                Button("Fn 超级键设置…") {
                    SettingsWindowController.shared.showWindow(selectingTabRawValue: "hyperkey")
                }
            }
            .font(.system(.headline, design: .rounded))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .animation(.smooth.delay(0.1), value: vm.notchState)
            .zIndex(2)
        }
        .foregroundColor(.gray)
        .environmentObject(vm)
        .onChange(of: coordinator.shouldToggleClipboardPopover) { _ in
            // Only toggle if clipboard is enabled
            if Defaults[.enableClipboardManager] {
                if ClipboardProviderManager.handleClipboardTrigger() { return }
                switch clipboardDisplayMode {
                case .panel:
                    ClipboardPanelManager.shared.toggleClipboardPanel()
                case .popover:
                    showClipboardPopover.toggle()
                case .separateTab:
                    if coordinator.currentView == .notes {
                        coordinator.currentView = .home
                    } else {
                        coordinator.currentView = .notes
                    }
                case .notchTab:
                    // Same as the header button: don't let the armed auto-close fire after
                    // we switch into the clipboard tab.
                    AppDelegate.shared?.cancelPendingNotchAutoClose()
                    if coordinator.currentView == .clipboard {
                        coordinator.currentView = .home
                    } else {
                        coordinator.currentView = .clipboard
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ToggleClipboardPopover"))) { _ in
            // Handle keyboard shortcut for popover mode
            if Defaults[.enableClipboardManager] && clipboardDisplayMode == .popover {
                showClipboardPopover.toggle()
            }
        }
        .onChange(of: enablePerAppVolume) { _, newValue in
            if !newValue {
                showPerAppVolumePopover = false
                vm.isPerAppVolumePopoverActive = false
            }
        }
        .onChange(of: enableCaffeinate) { _, newValue in
            if !newValue {
                showCaffeinatePopover = false
                vm.isCaffeinatePopoverActive = false
            }
        }
        .onChange(of: enableTimerFeature) { _, newValue in
            if !newValue {
                showTimerPopover = false
                vm.isTimerPopoverActive = false
            }
        }
        .onChange(of: timerDisplayMode) { _, mode in
            if mode == .tab {
                showTimerPopover = false
                vm.isTimerPopoverActive = false
            }
        }
    }
}

private extension DynamicIslandHeader {
    @ViewBuilder
    func trailingControlView(for item: HeaderTrailingItemID) -> some View {
        switch item {
        case .qianchuanQuick:
            Button(action: {
                withAnimation(.smooth) {
                    showQianchuanPopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph(
                            "chart.line.uptrend.xyaxis",
                            color: qianchuanManager.activeAlert != nil ? QianchuanPalette.rose : .white
                        )
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .help("千川实时盯盘")
            .popover(isPresented: $showQianchuanPopover, arrowEdge: .bottom) {
                QianchuanQuickPopover()
            }
            .onChange(of: showQianchuanPopover) { _, isActive in
                vm.isQianchuanPopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .mirror:
            Button(action: {
                vm.toggleCameraPreview()
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("web.camera")
                    }
            }
            .buttonStyle(PlainButtonStyle())

        case .clipboard:
            Button(action: {
                if ClipboardProviderManager.handleClipboardTrigger() { return }
                switch clipboardDisplayMode {
                case .panel:
                    ClipboardPanelManager.shared.toggleClipboardPanel()
                case .popover:
                    showClipboardPopover.toggle()
                case .separateTab:
                    coordinator.currentView = .notes
                case .notchTab:
                    AppDelegate.shared?.cancelPendingNotchAutoClose()
                    coordinator.currentView = (coordinator.currentView == .clipboard) ? .home : .clipboard
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("list.clipboard")
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .popover(isPresented: $showClipboardPopover, arrowEdge: .bottom) {
                ClipboardPopover()
            }
            .onChange(of: showClipboardPopover) { isActive in
                vm.isClipboardPopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }
            .onAppear {
                if ClipboardProviderManager.usesBuiltInClipboard && !clipboardManager.isMonitoring {
                    clipboardManager.startMonitoring()
                }
            }

        case .colorPicker:
            Button(action: {
                switch Defaults[.colorPickerDisplayMode] {
                case .panel:
                    ColorPickerPanelManager.shared.toggleColorPickerPanel()
                case .popover:
                    showColorPickerPopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("eyedropper")
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .popover(isPresented: $showColorPickerPopover, arrowEdge: .bottom) {
                ColorPickerPopover()
            }
            .onChange(of: showColorPickerPopover) { isActive in
                vm.isColorPickerPopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .timerPopover:
            Button(action: {
                withAnimation(.smooth) {
                    showTimerPopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("timer")
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .popover(isPresented: $showTimerPopover, arrowEdge: .bottom) {
                TimerPopover()
            }
            .onChange(of: showTimerPopover) { isActive in
                vm.isTimerPopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .perAppVolume:
            Button(action: {
                withAnimation(.smooth) {
                    showPerAppVolumePopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("slider.vertical.3")
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .popover(isPresented: $showPerAppVolumePopover, arrowEdge: .bottom) {
                PerAppVolumePopover()
            }
            .onChange(of: showPerAppVolumePopover) { isActive in
                vm.isPerAppVolumePopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .caffeinate:
            Button(action: {
                withAnimation(.smooth) {
                    showCaffeinatePopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph(
                            caffeinateManager.isActive ? "cup.and.saucer.fill" : "cup.and.saucer",
                            color: caffeinateManager.isActive ? .yellow : .white
                        )
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .popover(isPresented: $showCaffeinatePopover, arrowEdge: .bottom) {
                CaffeinatePopover()
            }
            .onChange(of: showCaffeinatePopover) { isActive in
                vm.isCaffeinatePopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .screenCleaning:
            QuickToggleButton(
                isActive: screenCleaningManager.isActive,
                help: "Clean screen",
                size: trailingButtonSize,
                action: { screenCleaningManager.toggle() }
            ) {
                headerGlyph(
                    "sparkles.tv.fill",
                    color: screenCleaningManager.isActive ? .accentColor : .white
                )
            }

        case .keyboardCleaning:
            QuickToggleButton(
                isActive: keyboardCleaningManager.isActive,
                help: "Clean keyboard",
                size: trailingButtonSize,
                action: { keyboardCleaningManager.toggle() }
            ) {
                headerGlyph(
                    "keyboard.badge.eye",
                    color: keyboardCleaningManager.isActive ? .accentColor : .white
                )
            }

        case .customizeToolbar:
            Button(action: {
                SettingsWindowController.shared.showWindow(selectingTabRawValue: "toolbar")
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("slider.horizontal.3")
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .help("自定义顶部栏（添加 / 删除 / 排序）")

        case .hyperkey:
            Button(action: {
                withAnimation(.smooth) {
                    showHyperkeyPopover.toggle()
                }
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        ZStack(alignment: .topTrailing) {
                            let iconColor: Color = {
                                if hyperkeyManager.isHyperHeld { return .cyan }
                                if !enableHyperkey { return .white.opacity(0.45) }
                                if !accessibilityPermission.isAuthorized { return .orange }
                                return .white
                            }()
                            headerGlyph("command.square", color: iconColor)
                            if enableHyperkey && hyperkeyManager.isRunning {
                                Circle()
                                    .fill(hyperkeyManager.isHyperHeld ? Color.cyan : Color.green)
                                    .frame(width: 5, height: 5)
                                    .offset(x: 1, y: 1)
                            }
                        }
                    }
            }
            .buttonStyle(PlainButtonStyle())
            .help("Fn 超级键（Hyperkey）")
            .popover(isPresented: $showHyperkeyPopover, arrowEdge: .bottom) {
                HyperkeyQuickPopover()
            }
            .onChange(of: showHyperkeyPopover) { _, isActive in
                vm.isHyperkeyPopoverActive = isActive
                if !isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        vm.shouldRecheckHover.toggle()
                    }
                }
            }

        case .settings:
            Button(action: {
                SettingsWindowController.shared.showWindow()
            }) {
                Capsule()
                    .fill(.black)
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .overlay {
                        headerGlyph("gearshape")
                    }
            }
            .buttonStyle(PlainButtonStyle())

        case .recording:
            if !shouldSuppressStatusIndicators {
                RecordingIndicator()
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
            }

        case .focus:
            if doNotDisturbManager.isDoNotDisturbActive && !shouldSuppressStatusIndicators {
                FocusIndicator()
                    .frame(width: trailingButtonSize, height: trailingButtonSize)
                    .transition(.opacity)
            }

        case .battery:
            DynamicIslandBatteryView(
                batteryWidth: trailingButtonSize,
                isCharging: batteryModel.isCharging,
                isInLowPowerMode: batteryModel.isInLowPowerMode,
                isPluggedIn: batteryModel.isPluggedIn,
                levelBattery: batteryModel.levelBattery,
                maxCapacity: batteryModel.maxCapacity,
                timeToFullCharge: batteryModel.timeToFullCharge,
                isForNotification: false
            )
        }
    }

    var shouldSuppressStatusIndicators: Bool {
        Defaults[.settingsIconInNotch]
            && Defaults[.enableClipboardManager]
            && Defaults[.showClipboardIcon]
            && Defaults[.showColorPickerIcon]
            && Defaults[.enableTimerFeature]
    }
}

/// Quick toggle button in the notch: same capsule styling as the existing camera/clipboard/color-picker
/// buttons, just with an added "active" highlight state.
private struct QuickToggleButton<Glyph: View>: View {
    let isActive: Bool
    let help: LocalizedStringKey
    var size: CGFloat = 30
    let action: () -> Void
    @ViewBuilder let glyph: Glyph

    var body: some View {
        Button(action: action) {
            Capsule()
                .fill(.black)
                .frame(width: size, height: size)
                .overlay { glyph }
        }
        .buttonStyle(PlainButtonStyle())
        .help(help)
        // The active state is conveyed only by icon color, which VoiceOver can't hear; add a
        // selected trait so it announces the toggle state.
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

#Preview {
    DynamicIslandHeader()
        .environmentObject(DynamicIslandViewModel())
        .environmentObject(WebcamManager.shared)
}
