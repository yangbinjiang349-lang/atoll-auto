/*
 * Atoll (DynamicIsland) - Qianchuan System Menu Bar Item
 *
 * 在 macOS 顶部菜单栏常驻显示千川实时盯盘数据（与原独立版一致）
 * 左键点击直接展开/收起 Atoll 的千川看板，右键弹出快捷菜单。
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AppKit
import Combine
import Defaults
import Foundation

@MainActor
final class QianchuanMenuBarController: NSObject {
    static let shared = QianchuanMenuBarController()

    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()
    private var started = false

    private override init() {
        super.init()
    }

    func start() {
        guard !started else { return }
        started = true

        QianchuanManager.shared.onMenuBarUpdate = { [weak self] in
            self?.updateTitle()
        }

        Defaults.publisher(.showQianchuanMenuBarItem)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncVisibility()
            }
            .store(in: &cancellables)

        Defaults.publisher(.enableQianchuanFeature)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncVisibility()
            }
            .store(in: &cancellables)

        QianchuanManager.shared.$isSleepingOffline
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncVisibility()
            }
            .store(in: &cancellables)

        syncVisibility()
    }

    func stop() {
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
        started = false
    }

    private func syncVisibility() {
        let shouldKeepPolling = Defaults[.showQianchuanMenuBarItem]
            || Defaults[.enableQianchuanFeature]
            || Defaults[.showQianchuanQuickIcon]
        if shouldKeepPolling {
            QianchuanManager.shared.startTimers()
        }

        let shouldShow = Defaults[.showQianchuanMenuBarItem] && !QianchuanManager.shared.isSleepingOffline
        if shouldShow {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                if let button = item.button {
                    button.target = self
                    button.action = #selector(handleStatusClick(_:))
                    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
                    button.imagePosition = .imageLeft
                    button.font = NSFont.monospacedDigitSystemFont(ofSize: 12.2, weight: .medium)
                }
                statusItem = item
            }
            updateTitle()
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func makeDotImage(color: NSColor) -> NSImage {
        let size = NSSize(width: 9, height: 9)
        let img = NSImage(size: size, flipped: false) { _ in
            let rect = NSRect(x: 1, y: 1, width: 7, height: 7)
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        img.isTemplate = false
        return img
    }

    func updateTitle() {
        guard let button = statusItem?.button else { return }
        let manager = QianchuanManager.shared

        if let alert = manager.activeAlert {
            button.image = makeDotImage(color: QianchuanPalette.nsColor(for: "bad"))
            button.title = " ⚠️ \(alert.shortName) 15m下滑"
            return
        }

        if !manager.hasToken {
            button.image = makeDotImage(color: QianchuanPalette.nsColor(for: "warn"))
            button.title = " 千川盯盘 · 待配置"
            return
        }

        if let item = manager.currentDisplayItem {
            button.image = makeDotImage(color: QianchuanPalette.nsColor(for: item.status))
            if item.mode == "live" || item.mode == "today_cached" {
                let arrow: String
                if let p = item.delta15SpendPct {
                    arrow = p >= 0 ? " ▲" : " ▼"
                } else {
                    arrow = ""
                }
                button.title = " \(item.shortName) \(QianchuanFmt.moneyCompact(item.spend)) · \(QianchuanFmt.roi(item.roi))\(arrow)"
            } else if item.mode == "yesterday" {
                button.title = " \(item.shortName) 昨\(QianchuanFmt.moneyCompact(item.spend)) · \(QianchuanFmt.roi(item.roi))"
            } else {
                button.title = " \(item.shortName) 暂无数据"
            }
            return
        }

        if manager.errorMessage != nil {
            button.image = makeDotImage(color: QianchuanPalette.nsColor(for: "bad"))
            button.title = " 千川盯盘 · 离线"
        } else {
            button.image = makeDotImage(color: QianchuanPalette.nsColor(for: "idle"))
            button.title = " 千川盯盘"
        }
    }

    @objc private func handleStatusClick(_ sender: AnyObject?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        toggleQianchuanNotch()
    }

    private func activeViewModel() -> DynamicIslandViewModel? {
        AppDelegate.shared?.activeNotchViewModelAndWindow().0
    }

    private func toggleQianchuanNotch() {
        let coordinator = DynamicIslandViewCoordinator.shared
        guard let vm = activeViewModel() else { return }

        if vm.notchState == .open && coordinator.currentView == .qianchuan {
            vm.close()
        } else {
            if !Defaults[.enableQianchuanFeature] {
                HeaderToolbarStore.shared.addLeadingTab(.qianchuan)
            }
            vm.open(target: .qianchuan)
        }
    }

    private func showContextMenu() {
        guard let statusItem, let button = statusItem.button else { return }
        let menu = NSMenu()
        menu.addItem(withTitle: "展开千川实时看板", action: #selector(menuOpenNotch), keyEquivalent: "").target = self
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "立即刷新数据", action: #selector(menuRefresh), keyEquivalent: "").target = self
        menu.addItem(withTitle: "触发云端采一轮", action: #selector(menuPullNow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "打开网页工作台", action: #selector(menuOpenWorkbench), keyEquivalent: "").target = self
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "千川盯盘设置…", action: #selector(menuOpenSettings), keyEquivalent: "").target = self
        menu.addItem(withTitle: "隐藏顶部菜单栏显示", action: #selector(menuHideItem), keyEquivalent: "").target = self
        statusItem.menu = menu
        button.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpenNotch() {
        if !Defaults[.enableQianchuanFeature] {
            HeaderToolbarStore.shared.addLeadingTab(.qianchuan)
        }
        activeViewModel()?.open(target: .qianchuan)
    }

    @objc private func menuRefresh() {
        QianchuanManager.shared.fetchSummary()
    }

    @objc private func menuPullNow() {
        QianchuanManager.shared.pullNow()
    }

    @objc private func menuOpenWorkbench() {
        QianchuanManager.shared.openWorkbench()
    }

    @objc private func menuOpenSettings() {
        SettingsWindowController.shared.showWindow(selectingTabRawValue: "qianchuan")
    }

    @objc private func menuHideItem() {
        Defaults[.showQianchuanMenuBarItem] = false
    }
}
