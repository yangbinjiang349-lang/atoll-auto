/*
 * Easy (DynamicIsland) - Fn Hyperkey Engine
 *
 * 将 Fn（🌐）键或其它修饰键改造为超级修饰键（默认 ⌃⌥⌘⇧）。
 * 使用 CGEvent.tapCreate 拦截 keyDown / keyUp / flagsChanged，依赖辅助功能权限。
 * Copyright (C) 2024-2026 Easy Contributors
 * GPL-3.0 License
 */

import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import Defaults
import Foundation

enum HyperkeyTriggerKey: String, CaseIterable, Identifiable {
    case fn
    case capsLock
    case rightOption
    case rightCommand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fn: return "Fn / 🌐 地球键"
        case .capsLock: return "Caps Lock 大写锁定"
        case .rightOption: return "右 Option (⌥)"
        case .rightCommand: return "右 Command (⌘)"
        }
    }

    var shortLabel: String {
        switch self {
        case .fn: return "Fn"
        case .capsLock: return "Caps"
        case .rightOption: return "右⌥"
        case .rightCommand: return "右⌘"
        }
    }

    var keyCode: Int64 {
        switch self {
        case .fn: return 63
        case .capsLock: return 57
        case .rightOption: return 61
        case .rightCommand: return 54
        }
    }

    var nativeFlag: CGEventFlags {
        switch self {
        case .fn: return .maskSecondaryFn
        case .capsLock: return .maskAlphaShift
        case .rightOption: return .maskAlternate
        case .rightCommand: return .maskCommand
        }
    }
}

enum HyperkeyQuickTapAction: String, CaseIterable, Identifiable {
    case none
    case escape

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "无动作（仅作修饰键）"
        case .escape: return "发送 Esc 键"
        }
    }
}

final class HyperkeyManager: ObservableObject {
    static let shared = HyperkeyManager()

    /// 魔数标记，用于防止自己合成的 Esc 事件再次被拦截造成递归
    private static let syntheticEventTag: Int64 = 0x45535948

    /// 原生 Fn 功能键 / 导航键虚拟键码（开启「保留原生功能」时透传）
    private static let preservedFnKeyCodes: Set<Int64> = [
        51, 117,                     // Delete (Backspace) / Forward Delete
        123, 124, 125, 126,          // 左 / 右 / 下 / 上方向键
        115, 116, 119, 121, 114,     // Home / PageUp / End / PageDown / Help
        122, 120, 99, 118, 96, 97,   // F1 - F6
        98, 100, 101, 109, 103, 111, // F7 - F12
        105, 107, 113, 106, 64, 79, 80, 90 // F13 - F20
    ]

    @Published private(set) var isRunning: Bool = false
    @Published private(set) var isHyperHeld: Bool = false
    @Published private(set) var lastCapturedCombo: String = ""
    @Published private(set) var lastCapturedTime: Date?
    @Published private(set) var statusHint: String = "尚未启动"
    @Published private(set) var appleFnUsageConflict: Bool = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var cancellables = Set<AnyCancellable>()

    private var isTriggerDown: Bool = false
    private var usedAsModifier: Bool = false
    private var triggerDownTimestamp: Date = .distantPast
    private var modifiedDownKeyCodes: Set<Int64> = []

    // 缓存当前生效配置，避免在 CGEvent 回调中频繁读取 Defaults
    private var enabled: Bool = true
    private var triggerKey: HyperkeyTriggerKey = .fn
    private var includeControl: Bool = true
    private var includeOption: Bool = true
    private var includeCommand: Bool = true
    private var includeShift: Bool = true
    private var preserveFunctionKeys: Bool = true
    private var quickTapAction: HyperkeyQuickTapAction = .none

    private let tapLocations: [CGEventTapLocation] = [.cghidEventTap, .cgSessionEventTap]

    private init() {
        reloadConfigFromDefaults()
        refreshSystemFnUsage()
        setupObservers()
    }

    // MARK: - 配置同步与监听

    private func reloadConfigFromDefaults() {
        enabled = Defaults[.enableHyperkey]
        triggerKey = HyperkeyTriggerKey(rawValue: Defaults[.hyperkeyTriggerKey]) ?? .fn
        includeControl = Defaults[.hyperkeyIncludeControl]
        includeOption = Defaults[.hyperkeyIncludeOption]
        includeCommand = Defaults[.hyperkeyIncludeCommand]
        includeShift = Defaults[.hyperkeyIncludeShift]
        preserveFunctionKeys = Defaults[.hyperkeyPreserveFunctionKeys]
        quickTapAction = HyperkeyQuickTapAction(rawValue: Defaults[.hyperkeyQuickTapAction]) ?? .none
    }

    private func setupObservers() {
        func voidPub<T: Defaults.Serializable>(_ key: Defaults.Key<T>) -> AnyPublisher<Void, Never> {
            Defaults.publisher(key, options: []).map { _ in () }.eraseToAnyPublisher()
        }

        let configPublishers: [AnyPublisher<Void, Never>] = [
            voidPub(.hyperkeyTriggerKey),
            voidPub(.hyperkeyIncludeControl),
            voidPub(.hyperkeyIncludeOption),
            voidPub(.hyperkeyIncludeCommand),
            voidPub(.hyperkeyIncludeShift),
            voidPub(.hyperkeyPreserveFunctionKeys),
            voidPub(.hyperkeyQuickTapAction)
        ]

        Publishers.MergeMany(configPublishers)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let oldTrigger = self.triggerKey
                self.reloadConfigFromDefaults()
                if oldTrigger != self.triggerKey {
                    self.resetPressedState()
                }
                self.updateStatusHint()
                self.refreshSystemFnUsage()
            }
            .store(in: &cancellables)

        Defaults.publisher(.enableHyperkey, options: [])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] change in
                guard let self else { return }
                self.enabled = change.newValue
                if change.newValue {
                    self.start(promptIfNeeded: false)
                } else {
                    self.stop()
                }
            }
            .store(in: &cancellables)

        Task { @MainActor [weak self] in
            AccessibilityPermissionStore.shared.$isAuthorized
                .removeDuplicates()
                .receive(on: DispatchQueue.main)
                .sink { [weak self] authorized in
                    guard let self else { return }
                    if authorized && self.enabled && !self.isRunning {
                        self.start(promptIfNeeded: false)
                    } else if !authorized && self.isRunning {
                        self.stop(reason: "需要辅助功能权限才能拦截键盘")
                    } else {
                        self.updateStatusHint()
                    }
                }
                .store(in: &cancellables)
        }
    }

    // MARK: - 启停控制

    func startIfEnabled() {
        reloadConfigFromDefaults()
        refreshSystemFnUsage()
        if enabled {
            start(promptIfNeeded: false)
        } else {
            stop()
        }
    }

    @discardableResult
    func start(promptIfNeeded: Bool) -> Bool {
        refreshSystemFnUsage()
        reloadConfigFromDefaults()

        guard enabled else {
            stop()
            return false
        }

        if isRunning {
            updateStatusHint()
            return true
        }

        if !AXIsProcessTrusted() {
            if promptIfNeeded {
                Task { @MainActor in
                    AccessibilityPermissionStore.shared.requestAuthorizationPrompt()
                }
            }
            isRunning = false
            statusHint = "需要辅助功能权限才能拦截键盘"
            return false
        }

        guard installEventTap() else {
            isRunning = false
            statusHint = "事件监听挂载失败，请重新勾选辅助功能权限"
            return false
        }

        isRunning = true
        updateStatusHint()
        NSLog("✅ [Hyperkey] 已启动，触发键=%@，映射=%@", triggerKey.shortLabel, modifierSymbolsString())
        return true
    }

    func stop(reason: String? = nil) {
        removeEventTap()
        resetPressedState()
        isRunning = false
        if let reason {
            statusHint = reason
        } else if !enabled {
            statusHint = "已关闭"
        } else {
            statusHint = "等待辅助功能权限"
        }
    }

    private func resetPressedState() {
        isTriggerDown = false
        usedAsModifier = false
        modifiedDownKeyCodes.removeAll()
        if isHyperHeld {
            isHyperHeld = false
        }
    }

    private func updateStatusHint() {
        if !enabled {
            statusHint = "已关闭"
        } else if !AXIsProcessTrusted() {
            statusHint = "需要辅助功能权限才能拦截键盘"
        } else if isRunning {
            let symbols = modifierSymbolsString()
            if symbols.isEmpty {
                statusHint = "未勾选目标修饰键，当前不会改写"
            } else {
                statusHint = "运行中 · 按住 \(triggerKey.shortLabel) 即触发 \(symbols)"
            }
        } else {
            statusHint = "待启动"
        }
    }

    // MARK: - 修饰键计算与系统检测

    private var targetFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if includeControl { flags.insert(.maskControl) }
        if includeOption { flags.insert(.maskAlternate) }
        if includeCommand { flags.insert(.maskCommand) }
        if includeShift { flags.insert(.maskShift) }
        return flags
    }

    func modifierSymbolsString() -> String {
        var s = ""
        if includeControl { s += "⌃" }
        if includeOption { s += "⌥" }
        if includeCommand { s += "⌘" }
        if includeShift { s += "⇧" }
        return s
    }

    func refreshSystemFnUsage() {
        let value = UserDefaults(suiteName: "com.apple.HIToolbox")?.integer(forKey: "AppleFnUsageType") ?? 0
        appleFnUsageConflict = (value != 0)
    }

    func openKeyboardSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.Keyboard-Settings.extension",
            "x-apple.systempreferences:com.apple.preference.keyboard"
        ]
        for raw in candidates {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    // MARK: - CGEventTap 挂载与回调

    private func installEventTap() -> Bool {
        removeEventTap()

        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.keyUp.rawValue)
            | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, cgEvent, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(cgEvent) }
            let manager = Unmanaged<HyperkeyManager>
                .fromOpaque(userInfo)
                .takeUnretainedValue()
            return manager.handleEvent(cgEvent: cgEvent, type: type)
        }

        var createdTap: CFMachPort?
        for location in tapLocations {
            if let tap = CGEvent.tapCreate(
                tap: location,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
            ) {
                createdTap = tap
                break
            }
        }

        guard let tap = createdTap else { return false }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    private func removeEventTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handleEvent(cgEvent: CGEvent, type: CGEventType) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if enabled, let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(cgEvent)
        }

        // 忽略本模块合成的事件，防止递归
        if cgEvent.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventTag {
            return Unmanaged.passUnretained(cgEvent)
        }

        guard enabled else {
            return Unmanaged.passUnretained(cgEvent)
        }

        let target = targetFlags
        guard !target.isEmpty else {
            return Unmanaged.passUnretained(cgEvent)
        }

        let keyCode = cgEvent.getIntegerValueField(.keyboardEventKeycode)

        if type == .flagsChanged {
            if keyCode == triggerKey.keyCode {
                let isPress: Bool
                switch triggerKey {
                case .fn:
                    isPress = cgEvent.flags.contains(.maskSecondaryFn)
                case .capsLock:
                    isPress = !isTriggerDown
                case .rightOption, .rightCommand:
                    isPress = !isTriggerDown && cgEvent.flags.contains(triggerKey.nativeFlag)
                }

                if isPress {
                    isTriggerDown = true
                    usedAsModifier = false
                    triggerDownTimestamp = Date()
                    if !isHyperHeld {
                        isHyperHeld = true
                    }
                    var newFlags = cgEvent.flags
                    newFlags.remove(triggerKey.nativeFlag)
                    newFlags.formUnion(target)
                    cgEvent.flags = newFlags
                    return Unmanaged.passUnretained(cgEvent)
                } else {
                    let wasUsed = usedAsModifier
                    let elapsed = Date().timeIntervalSince(triggerDownTimestamp)
                    isTriggerDown = false
                    usedAsModifier = false
                    if isHyperHeld {
                        isHyperHeld = false
                    }
                    var newFlags = cgEvent.flags
                    newFlags.remove(triggerKey.nativeFlag)
                    newFlags.subtract(target)
                    cgEvent.flags = newFlags

                    if !wasUsed && elapsed < 0.35 && quickTapAction == .escape {
                        DispatchQueue.main.async { [weak self] in
                            self?.postSyntheticEscape()
                        }
                    }
                    return Unmanaged.passUnretained(cgEvent)
                }
            } else if isTriggerDown {
                var newFlags = cgEvent.flags
                newFlags.remove(triggerKey.nativeFlag)
                newFlags.formUnion(target)
                cgEvent.flags = newFlags
                return Unmanaged.passUnretained(cgEvent)
            }
            return Unmanaged.passUnretained(cgEvent)
        }

        if type == .keyDown {
            guard isTriggerDown else {
                return Unmanaged.passUnretained(cgEvent)
            }

            if triggerKey == .fn && preserveFunctionKeys && Self.preservedFnKeyCodes.contains(keyCode) {
                var newFlags = cgEvent.flags
                newFlags.subtract(target)
                newFlags.insert(.maskSecondaryFn)
                cgEvent.flags = newFlags
                return Unmanaged.passUnretained(cgEvent)
            }

            usedAsModifier = true
            modifiedDownKeyCodes.insert(keyCode)

            var newFlags = cgEvent.flags
            newFlags.remove(triggerKey.nativeFlag)
            newFlags.formUnion(target)
            cgEvent.flags = newFlags

            let combo = "\(modifierSymbolsString()) + \(Self.keyName(for: keyCode))"
            lastCapturedCombo = combo
            lastCapturedTime = Date()
            return Unmanaged.passUnretained(cgEvent)
        }

        if type == .keyUp {
            let hadModifiedDown = modifiedDownKeyCodes.remove(keyCode) != nil
            guard isTriggerDown || hadModifiedDown else {
                return Unmanaged.passUnretained(cgEvent)
            }

            if !hadModifiedDown && triggerKey == .fn && preserveFunctionKeys && Self.preservedFnKeyCodes.contains(keyCode) {
                return Unmanaged.passUnretained(cgEvent)
            }

            var newFlags = cgEvent.flags
            newFlags.remove(triggerKey.nativeFlag)
            if isTriggerDown {
                newFlags.formUnion(target)
            } else {
                newFlags.subtract(target)
            }
            cgEvent.flags = newFlags
            return Unmanaged.passUnretained(cgEvent)
        }

        return Unmanaged.passUnretained(cgEvent)
    }

    private func postSyntheticEscape() {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 53, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 53, keyDown: false) else {
            return
        }
        down.flags = []
        up.flags = []
        down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventTag)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        lastCapturedCombo = "轻按 \(triggerKey.shortLabel) → Esc"
        lastCapturedTime = Date()
    }

    // MARK: - 键码转易读名称

    static func keyName(for keyCode: Int64) -> String {
        switch keyCode {
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 22: return "6"
        case 23: return "5"
        case 24: return "="
        case 25: return "9"
        case 26: return "7"
        case 27: return "-"
        case 28: return "8"
        case 29: return "0"
        case 30: return "]"
        case 31: return "O"
        case 32: return "U"
        case 33: return "["
        case 34: return "I"
        case 35: return "P"
        case 36: return "Return"
        case 37: return "L"
        case 38: return "J"
        case 39: return "'"
        case 40: return "K"
        case 41: return ";"
        case 42: return "\\"
        case 43: return ","
        case 44: return "/"
        case 45: return "N"
        case 46: return "M"
        case 47: return "."
        case 48: return "Tab"
        case 49: return "Space"
        case 50: return "`"
        case 51: return "Delete"
        case 53: return "Esc"
        case 115: return "Home"
        case 116: return "PgUp"
        case 117: return "FwdDel"
        case 119: return "End"
        case 121: return "PgDn"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default: return "Key(\(keyCode))"
        }
    }
}
