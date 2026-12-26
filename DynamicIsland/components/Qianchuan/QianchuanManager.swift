/*
 * Atoll (DynamicIsland) - Qianchuan Monitor Manager
 *
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AppKit
import Defaults
import Foundation
import SwiftUI

@MainActor
final class QianchuanManager: ObservableObject {
    static let shared = QianchuanManager()

    @Published var config: QianchuanConfig
    @Published var summary: QianchuanSummaryResponse?
    @Published var isLoading: Bool = false
    @Published var isPulling: Bool = false
    @Published var errorMessage: String? {
        didSet {
            if (oldValue == nil) != (errorMessage == nil) {
                notifyLayoutChanged()
            }
        }
    }
    @Published var lastSyncText: String = "尚未同步"
    @Published var statusHint: String?
    @Published var isInlineSettingsOpen: Bool = false {
        didSet {
            if oldValue != isInlineSettingsOpen {
                notifyLayoutChanged()
            }
        }
    }
    @Published var hoveredAccountKey: String? = nil
    @Published var activeAlert: QianchuanDropAlertEvent? = nil {
        didSet {
            if (oldValue == nil) != (activeAlert == nil) {
                notifyLayoutChanged()
            }
        }
    }
    @Published var alertPulseBright: Bool = true
    @Published private(set) var isSleepingOffline: Bool = false
    @Published var manualWakeOverride: Bool = false
    @Published private(set) var layoutVersion: Int = 0

    // 设置表单草稿
    @Published var draftBaseUrl: String = ""
    @Published var draftToken: String = ""
    @Published var draftRefreshSec: Int = 180
    @Published var draftRotateSec: Int = 8
    @Published var draftSelectedKeys: [String] = []
    @Published var draftDropAlertEnabled: Bool = true
    @Published var draftDropAlertSound: Bool = true
    @Published var draftAutoSleepWhenOffline: Bool = true
    @Published var draftDropPctThreshold: Int = 30
    @Published var draftDropRoiThreshold: Double = 0.50
    @Published var draftTesting: Bool = false
    @Published var draftFeedbackOk: Bool = false
    @Published var draftFeedbackText: String? = nil

    private var rotateIndex: Int = 0
    private var refreshTimer: Timer?
    private var rotateTimer: Timer?
    private var alertPulseTimer: Timer?
    private let alertAutoCloseToken = UUID()
    private var acknowledgedAlertIds: Set<String> = []
    private var isStarted = false

    var onMenuBarUpdate: (() -> Void)?

    private init() {
        self.config = QianchuanConfigStore.load()
        loadDraftsFromConfig()
    }

    var hasToken: Bool {
        !config.token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var liveAccountCount: Int {
        visibleItems.filter(\.live).count
    }

    var hasAnyLiveAccount: Bool {
        liveAccountCount > 0
    }

    var shouldAutoSleepNow: Bool {
        config.autoSleepWhenOffline
            && hasToken
            && summary != nil
            && !manualWakeOverride
            && !hasAnyLiveAccount
    }

    var allItems: [QianchuanItem] {
        summary?.items ?? []
    }

    var visibleItems: [QianchuanItem] {
        let all = allItems
        guard !all.isEmpty else { return [] }
        if config.selectedAccountKeys.isEmpty {
            return all
        }
        let filtered = all.filter { config.selectedAccountKeys.contains($0.key) }
        return filtered.isEmpty ? all : filtered
    }

    var visibleTotals: QianchuanTotals? {
        let list = visibleItems
        guard !list.isEmpty else { return summary?.totals }
        let hasToday = list.contains { $0.mode == "live" || $0.mode == "today_cached" }
        let pool = hasToday
            ? list.filter { $0.mode == "live" || $0.mode == "today_cached" }
            : list.filter { $0.mode == "yesterday" }
        let sp = pool.reduce(0.0) { $0 + $1.spend }
        let gm = pool.reduce(0.0) { $0 + $1.gmv }
        let roi: Double? = sp > 0 ? (gm / sp) : nil
        return QianchuanTotals(
            spend: sp,
            gmv: gm,
            roi: roi,
            liveCount: list.filter(\.live).count,
            alertCount: list.filter { $0.status == "bad" }.count,
            modeLabel: hasToday ? "今日累计" : "昨日收盘"
        )
    }

    var pinnedItem: QianchuanItem? {
        guard !config.pinnedAccountKey.isEmpty else { return nil }
        return visibleItems.first(where: { $0.key == config.pinnedAccountKey })
    }

    var currentDisplayItem: QianchuanItem? {
        let list = visibleItems
        guard !list.isEmpty else { return nil }
        if !config.pinnedAccountKey.isEmpty,
           let pinned = list.first(where: { $0.key == config.pinnedAccountKey }) {
            return pinned
        }
        return list[rotateIndex % list.count]
    }

    func notifyLayoutChanged() {
        layoutVersion &+= 1
    }

    func startTimers() {
        isStarted = true
        restartRefreshTimer()
        restartRotateTimer()
        if hasToken && summary == nil && !isLoading {
            fetchSummary()
        } else {
            onMenuBarUpdate?()
        }
    }

    func stopTimers() {
        isStarted = false
        refreshTimer?.invalidate()
        rotateTimer?.invalidate()
        alertPulseTimer?.invalidate()
        refreshTimer = nil
        rotateTimer = nil
        alertPulseTimer = nil
        releaseAlertAutoCloseSuppression()
    }

    func restartRefreshTimer() {
        refreshTimer?.invalidate()
        guard Defaults[.enableQianchuanFeature] || Defaults[.showQianchuanQuickIcon] || Defaults[.showQianchuanMenuBarItem] else { return }
        let interval: TimeInterval = isSleepingOffline
            ? max(120, TimeInterval(config.refreshIntervalSec))
            : max(60, TimeInterval(config.refreshIntervalSec))
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isStarted, self.hasToken else { return }
                self.fetchSummary()
            }
        }
    }

    func restartRotateTimer() {
        rotateTimer?.invalidate()
        rotateTimer = nil
        guard !isSleepingOffline else { return }
        guard config.rotateIntervalSec > 0 && config.pinnedAccountKey.isEmpty else { return }
        rotateTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(config.rotateIntervalSec), repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if AppDelegate.shared?.isAnyNotchOpen == true {
                    return
                }
                let count = self.visibleItems.count
                guard count > 1 else { return }
                self.rotateIndex = (self.rotateIndex + 1) % count
                self.onMenuBarUpdate?()
            }
        }
    }

    func cleanBaseUrl(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        return s.isEmpty ? "https://qianchuan-workbench.pages.dev" : s
    }

    func fetchSummary(completion: ((Bool, String?) -> Void)? = nil) {
        let base = cleanBaseUrl(config.baseUrl)
        let tok = config.token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tok.isEmpty else {
            self.errorMessage = "请先填写只读小组件令牌"
            completion?(false, self.errorMessage)
            return
        }
        guard let url = URL(string: "\(base)/api/widget/summary") else {
            self.errorMessage = "工作台地址格式不正确"
            completion?(false, self.errorMessage)
            return
        }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        req.httpMethod = "GET"
        req.setValue(tok, forHTTPHeaderField: "X-Widget-Token")
        req.setValue("AtollQianchuan/3.1", forHTTPHeaderField: "User-Agent")

        self.isLoading = true
        self.errorMessage = nil

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLoading = false
                if let err {
                    self.errorMessage = "网络异常：\(err.localizedDescription)"
                    completion?(false, self.errorMessage)
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard let data else {
                    self.errorMessage = "响应为空 (HTTP \(code))"
                    completion?(false, self.errorMessage)
                    return
                }
                if code == 401 {
                    self.errorMessage = "令牌无效或已在网站停用"
                    completion?(false, self.errorMessage)
                    return
                }
                guard code == 200 else {
                    self.errorMessage = "接口返回异常 (HTTP \(code))"
                    completion?(false, self.errorMessage)
                    return
                }
                do {
                    let decoded = try JSONDecoder().decode(QianchuanSummaryResponse.self, from: data)
                    if decoded.ok {
                        self.summary = decoded
                        self.errorMessage = nil
                        self.lastSyncText = "\(QianchuanFmt.nowHHMM()) 已同步"
                        if self.rotateIndex >= self.visibleItems.count {
                            self.rotateIndex = 0
                        }
                        self.updateLiveSleepState(fromNetworkSync: true)
                        if !self.isSleepingOffline {
                            self.evaluateDropAlerts()
                        }
                        self.notifyLayoutChanged()
                        self.onMenuBarUpdate?()
                        completion?(true, nil)
                    } else {
                        self.errorMessage = decoded.message ?? "读取失败"
                        self.onMenuBarUpdate?()
                        completion?(false, self.errorMessage)
                    }
                } catch {
                    self.errorMessage = "数据解析失败"
                    self.onMenuBarUpdate?()
                    completion?(false, self.errorMessage)
                }
            }
        }.resume()
    }

    func pullNow() {
        let base = cleanBaseUrl(config.baseUrl)
        let tok = config.token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tok.isEmpty, let url = URL(string: "\(base)/api/widget/pull-now") else { return }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue(tok, forHTTPHeaderField: "X-Widget-Token")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data("{}".utf8)

        self.isPulling = true
        self.statusHint = "正在触发云端采样…"

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPulling = false
                if let err {
                    self.statusHint = "采样失败：\(err.localizedDescription)"
                    self.clearHintLater()
                    return
                }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard code == 200, let data,
                      let res = try? JSONDecoder().decode(QianchuanPullResponse.self, from: data) else {
                    self.statusHint = "采样异常 (HTTP \(code))"
                    self.clearHintLater()
                    return
                }
                if let sum = res.summary, sum.ok {
                    self.summary = sum
                    self.lastSyncText = "\(QianchuanFmt.nowHHMM()) 已更新"
                    if self.rotateIndex >= self.visibleItems.count {
                        self.rotateIndex = 0
                    }
                    self.updateLiveSleepState(fromNetworkSync: true)
                    if !self.isSleepingOffline {
                        self.evaluateDropAlerts()
                    }
                    self.notifyLayoutChanged()
                    self.onMenuBarUpdate?()
                }
                if res.throttled == true {
                    self.statusHint = "刚采过，请 \(res.waitSec ?? 30) 秒后再试"
                } else {
                    self.statusHint = "已完成最新一轮采样"
                }
                self.clearHintLater()
            }
        }.resume()
    }

    // MARK: - 根据网站开播状态自动关闭（休眠）与自动唤醒

    func updateLiveSleepState(fromNetworkSync: Bool) {
        if hasAnyLiveAccount && manualWakeOverride {
            manualWakeOverride = false
        }

        let nextSleep = shouldAutoSleepNow
        guard nextSleep != isSleepingOffline else { return }

        let wasSleeping = isSleepingOffline
        isSleepingOffline = nextSleep

        if nextSleep {
            if let alert = activeAlert, !alert.isTest {
                activeAlert = nil
                alertPulseTimer?.invalidate()
                alertPulseTimer = nil
                releaseAlertAutoCloseSuppression()
            }
            rotateTimer?.invalidate()
            rotateTimer = nil
            if DynamicIslandViewCoordinator.shared.currentView == .qianchuan {
                DynamicIslandViewCoordinator.shared.currentView =
                    HeaderToolbarStore.shared.renderedLeadingTabIDs.first?.notchView ?? .home
            }
            restartRefreshTimer()
        } else {
            restartRefreshTimer()
            restartRotateTimer()
            if wasSleeping && fromNetworkSync && hasAnyLiveAccount {
                statusHint = "检测到开播，已自动唤醒"
                clearHintLater()
                if config.dropAlertSound {
                    NSSound(named: NSSound.Name("Glass"))?.play()
                }
            }
        }

        HeaderToolbarStore.shared.objectWillChange.send()
        notifyLayoutChanged()
        onMenuBarUpdate?()
    }

    func toggleManualWakeOverride() {
        manualWakeOverride.toggle()
        updateLiveSleepState(fromNetworkSync: false)
    }

    func setAutoSleepWhenOffline(_ enabled: Bool) {
        config.autoSleepWhenOffline = enabled
        draftAutoSleepWhenOffline = enabled
        manualWakeOverride = false
        QianchuanConfigStore.save(config)
        updateLiveSleepState(fromNetworkSync: false)
    }

    // MARK: - 15 分钟严重下滑检测与刘海联动

    func evaluateDropAlerts() {
        guard config.dropAlertEnabled else { return }
        for item in visibleItems {
            guard item.live else { continue }
            let alertId = "\(item.key)|\(item.lastTs)"
            if acknowledgedAlertIds.contains(alertId) { continue }

            let curS = item.win15Spend ?? 0
            let prevS = item.prev15Spend ?? 0
            let baseSpendOK = (prevS >= config.dropMinBaseSpend) || (curS >= config.dropMinBaseSpend && item.delta15SpendPct != nil)
            if !baseSpendOK { continue }

            var reasons: [String] = []

            if let sp = item.delta15SpendPct, sp <= -Double(config.dropPctThreshold) {
                if item.prev15Spend != nil {
                    reasons.append("15m 消耗暴跌 \(Int(abs(round(sp))))%（\(QianchuanFmt.moneyCompact(prevS)) → \(QianchuanFmt.moneyCompact(curS))）")
                } else {
                    reasons.append("15m 消耗环比暴跌 \(Int(abs(round(sp))))%（当前 +\(QianchuanFmt.moneyCompact(curS))）")
                }
            }

            if let gp = item.delta15GmvPct, gp <= -Double(config.dropPctThreshold), (item.prev15Gmv ?? 0) >= 80 {
                let prevG = item.prev15Gmv ?? 0
                let curG = item.win15Gmv ?? 0
                reasons.append("15m 成交暴跌 \(Int(abs(round(gp))))%（\(QianchuanFmt.moneyCompact(prevG)) → \(QianchuanFmt.moneyCompact(curG))）")
            }

            let effBk = item.breakevenRoi
            if let rd = item.delta15RoiDiff, rd <= -config.dropRoiThreshold {
                if item.prev15Roi != nil {
                    reasons.append("15m ROI 骤降 \(String(format: "%.2f", abs(rd)))（\(QianchuanFmt.roi(item.prev15Roi)) → \(QianchuanFmt.roi(item.win15Roi))）")
                } else {
                    reasons.append("15m ROI 环比骤降 \(String(format: "%.2f", abs(rd)))（当前 \(QianchuanFmt.roi(item.win15Roi))）")
                }
            } else if let wr = item.win15Roi, let pr = item.prev15Roi, wr < effBk, wr < pr - 0.10 {
                reasons.append("15m ROI 跌破保本线（\(QianchuanFmt.roi(wr)) < \(QianchuanFmt.roi(effBk))）")
            }

            if !reasons.isEmpty {
                let ev = QianchuanDropAlertEvent(
                    id: alertId,
                    accountKey: item.key,
                    shortName: item.shortName,
                    label: item.label,
                    lastTs: item.lastTs,
                    reasons: reasons,
                    openUrl: item.openUrl ?? cleanBaseUrl(config.baseUrl) + "/#/monitor",
                    isTest: false
                )
                presentNotchAlert(ev, playSound: config.dropAlertSound)
                return
            }
        }
    }

    private func preferredNotchViewModelAndWindow() -> (DynamicIslandViewModel, NSWindow?)? {
        AppDelegate.shared?.activeNotchViewModelAndWindow()
    }

    private func releaseAlertAutoCloseSuppression() {
        guard let delegate = AppDelegate.shared else { return }
        for vm in delegate.allActiveNotchViewModels() {
            vm.setAutoCloseSuppression(false, token: alertAutoCloseToken)
        }
        delegate.vm.setAutoCloseSuppression(false, token: alertAutoCloseToken)
    }

    private func presentNotchAlert(_ ev: QianchuanDropAlertEvent, playSound: Bool) {
        activeAlert = ev
        isInlineSettingsOpen = false
        alertPulseBright = true

        alertPulseTimer?.invalidate()
        alertPulseTimer = Timer.scheduledTimer(withTimeInterval: 0.72, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.activeAlert != nil else { return }
                self.alertPulseBright.toggle()
            }
        }

        if playSound {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }

        if !Defaults[.enableQianchuanFeature] {
            HeaderToolbarStore.shared.addLeadingTab(.qianchuan)
        }

        if let delegate = AppDelegate.shared {
            delegate.cancelPendingNotchAutoClose()
            for vm in delegate.allActiveNotchViewModels() {
                vm.setAutoCloseSuppression(true, token: alertAutoCloseToken)
            }
            let (targetVM, targetWindow) = delegate.activeNotchViewModelAndWindow()
            if let targetWindow {
                targetWindow.alphaValue = 1
                targetWindow.orderFrontRegardless()
            }
            targetVM.open(target: .qianchuan)
            DispatchQueue.main.async { [weak self, weak targetWindow] in
                targetWindow?.orderFrontRegardless()
                self?.notifyLayoutChanged()
            }
        }

        notifyLayoutChanged()
        onMenuBarUpdate?()
    }

    func acknowledgeAlert(_ ev: QianchuanDropAlertEvent, closeNotch: Bool = true) {
        if !ev.isTest {
            acknowledgedAlertIds.insert(ev.id)
        }
        if activeAlert?.id == ev.id {
            activeAlert = nil
        }
        alertPulseTimer?.invalidate()
        alertPulseTimer = nil
        releaseAlertAutoCloseSuppression()

        if let delegate = AppDelegate.shared {
            for vm in delegate.allActiveNotchViewModels() {
                if closeNotch {
                    if vm.notchState == .open {
                        withAnimation(.smooth(duration: 0.25)) {
                            vm.close()
                        }
                    }
                } else {
                    vm.shouldRecheckHover.toggle()
                }
            }
        }

        notifyLayoutChanged()
        onMenuBarUpdate?()
    }

    func triggerTestAlert() {
        let sample = visibleItems.first
        let ev = QianchuanDropAlertEvent(
            id: "test-\(Date().timeIntervalSince1970)",
            accountKey: sample?.key ?? "test",
            shortName: sample?.shortName ?? "ELIS",
            label: sample?.label ?? "示例账户（测试效果）",
            lastTs: "刚刚 · 预览",
            reasons: [
                "15m 消耗暴跌 38%（¥420 → ¥260）",
                "15m ROI 骤降 0.65（2.18 → 1.53）"
            ],
            openUrl: sample?.openUrl ?? (cleanBaseUrl(config.baseUrl) + "/#/monitor"),
            isTest: true
        )
        if let (targetVM, _) = preferredNotchViewModelAndWindow(), targetVM.notchState == .open {
            isInlineSettingsOpen = false
            withAnimation(.smooth(duration: 0.2)) {
                targetVM.close()
            }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(550))
                guard let self else { return }
                self.presentNotchAlert(ev, playSound: self.draftDropAlertSound)
            }
        } else {
            presentNotchAlert(ev, playSound: draftDropAlertSound)
        }
    }

    private func clearHintLater() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(3200))
            self?.statusHint = nil
        }
    }

    func togglePin(_ accountKey: String) {
        if config.pinnedAccountKey == accountKey {
            config.pinnedAccountKey = ""
            statusHint = "已取消固定账户"
        } else {
            config.pinnedAccountKey = accountKey
            statusHint = "已置顶该账户"
        }
        QianchuanConfigStore.save(config)
        restartRotateTimer()
        onMenuBarUpdate?()
        clearHintLater()
    }

    func loadDraftsFromConfig() {
        draftBaseUrl = config.baseUrl
        draftToken = config.token
        draftRefreshSec = config.refreshIntervalSec
        draftRotateSec = config.rotateIntervalSec
        if config.selectedAccountKeys.isEmpty {
            draftSelectedKeys = allItems.map(\.key)
        } else {
            draftSelectedKeys = config.selectedAccountKeys
        }
        draftDropAlertEnabled = config.dropAlertEnabled
        draftDropAlertSound = config.dropAlertSound
        draftAutoSleepWhenOffline = config.autoSleepWhenOffline
        draftDropPctThreshold = config.dropPctThreshold
        draftDropRoiThreshold = config.dropRoiThreshold
        draftFeedbackText = nil
    }

    func toggleDraftAccount(_ key: String) {
        if draftSelectedKeys.contains(key) {
            if draftSelectedKeys.count <= 1 {
                draftFeedbackOk = false
                draftFeedbackText = "至少保留 1 个监控账户"
                return
            }
            draftSelectedKeys.removeAll { $0 == key }
        } else {
            draftSelectedKeys.append(key)
        }
        draftFeedbackText = nil
    }

    func selectAllDraftAccounts() {
        draftSelectedKeys = allItems.map(\.key)
        draftFeedbackText = nil
    }

    func saveSettingsFromDraft(completion: ((Bool, String) -> Void)? = nil) {
        config.baseUrl = cleanBaseUrl(draftBaseUrl)
        config.token = draftToken.trimmingCharacters(in: .whitespacesAndNewlines)
        config.refreshIntervalSec = draftRefreshSec
        config.rotateIntervalSec = draftRotateSec
        let allKeys = Set(allItems.map(\.key))
        if !allKeys.isEmpty && Set(draftSelectedKeys) == allKeys {
            config.selectedAccountKeys = []
        } else {
            config.selectedAccountKeys = draftSelectedKeys
        }
        if !config.pinnedAccountKey.isEmpty && !config.selectedAccountKeys.isEmpty && !config.selectedAccountKeys.contains(config.pinnedAccountKey) {
            config.pinnedAccountKey = ""
        }
        config.dropAlertEnabled = draftDropAlertEnabled
        config.dropAlertSound = draftDropAlertSound
        config.autoSleepWhenOffline = draftAutoSleepWhenOffline
        config.dropPctThreshold = draftDropPctThreshold
        config.dropRoiThreshold = draftDropRoiThreshold
        QianchuanConfigStore.save(config)

        rotateIndex = 0
        updateLiveSleepState(fromNetworkSync: false)
        restartRefreshTimer()
        restartRotateTimer()
        notifyLayoutChanged()
        onMenuBarUpdate?()
        draftTesting = true
        draftFeedbackText = nil

        fetchSummary { [weak self] ok, errMsg in
            guard let self else { return }
            self.draftTesting = false
            self.draftFeedbackOk = ok
            let msg = ok
                ? "已保存！当前监控 \(self.visibleItems.count)/\(self.allItems.count) 户"
                : (errMsg ?? "连接失败")
            self.draftFeedbackText = msg
            completion?(ok, msg)
        }
    }

    func openWorkbench(_ path: String = "") {
        let base = cleanBaseUrl(config.baseUrl)
        let target = path.isEmpty ? base : path
        if let url = URL(string: target) {
            NSWorkspace.shared.open(url)
        }
    }
}
