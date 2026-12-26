/*
 * Atoll (DynamicIsland) - Qianchuan Notch Views & Settings Pane
 *
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AppKit
import Defaults
import SwiftUI

// MARK: - 展开刘海内主标签视图（宽屏双列账户网格）

struct NotchQianchuanView: View {
    @ObservedObject private var manager = QianchuanManager.shared
    @EnvironmentObject private var vm: DynamicIslandViewModel
    @Default(.showQianchuanMenuBarItem) private var showQianchuanMenuBarItem

    private let columns = [
        GridItem(.flexible(), spacing: 8, alignment: .top),
        GridItem(.flexible(), spacing: 8, alignment: .top)
    ]

    var body: some View {
        VStack(spacing: 8) {
            headerBar

            if manager.isInlineSettingsOpen {
                inlineSettingsBody
            } else {
                dashboardBody
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            if manager.hasToken && manager.summary == nil && !manager.isLoading {
                manager.fetchSummary()
            }
            if !manager.hasToken && !manager.isInlineSettingsOpen {
                manager.loadDraftsFromConfig()
                manager.isInlineSettingsOpen = true
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(manager.activeAlert != nil || manager.errorMessage != nil ? QianchuanPalette.rose : QianchuanPalette.green)
                .frame(width: 7.5, height: 7.5)
                .shadow(color: (manager.activeAlert != nil || manager.errorMessage != nil ? QianchuanPalette.rose : QianchuanPalette.green).opacity(0.75), radius: 3)

            Text("千川实时盯盘")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(.white)
                .fixedSize()

            Text(manager.statusHint ?? manager.lastSyncText)
                .font(.system(size: 10.5))
                .foregroundColor(manager.statusHint != nil ? QianchuanPalette.cyan : .white.opacity(0.55))
                .lineLimit(1)

            if let label = manager.visibleTotals?.modeLabel, !manager.isInlineSettingsOpen {
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(label == "今日累计" ? QianchuanPalette.green : .white.opacity(0.75))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(5)
                    .fixedSize()
            }

            Spacer(minLength: 6)

            if !manager.isInlineSettingsOpen {
                Button(action: { manager.pullNow() }) {
                    HStack(spacing: 3) {
                        Image(systemName: manager.isPulling ? "hourglass" : "bolt.fill")
                            .font(.system(size: 10))
                        Text(manager.isPulling ? "采样中" : "采一轮")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Color.white.opacity(0.10))
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(manager.isPulling || !manager.hasToken)

                Button(action: { manager.openWorkbench() }) {
                    HStack(spacing: 2) {
                        Text("工作台")
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(QianchuanPalette.cyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(QianchuanPalette.cyan.opacity(0.14))
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .fixedSize()
            }

            Button(action: { manager.fetchSummary() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 24, height: 22)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .fixedSize()
            .help("立即刷新数据")
            .disabled(manager.isLoading)

            Button(action: {
                if !manager.isInlineSettingsOpen {
                    manager.loadDraftsFromConfig()
                }
                withAnimation(.smooth(duration: 0.2)) {
                    manager.isInlineSettingsOpen.toggle()
                }
            }) {
                Image(systemName: manager.isInlineSettingsOpen ? "xmark" : "gearshape")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(manager.isInlineSettingsOpen ? QianchuanPalette.cyan : .white.opacity(0.85))
                    .frame(width: 24, height: 22)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .fixedSize()
            .help(manager.isInlineSettingsOpen ? "返回看板" : "千川盯盘设置")
        }
        .padding(.trailing, 2)
    }

    private var dashboardBody: some View {
        VStack(spacing: 7) {
            if let alert = manager.activeAlert {
                QianchuanInlineAlertCard(
                    alert: alert,
                    pulseBright: manager.alertPulseBright,
                    onOpen: {
                        manager.acknowledgeAlert(alert, closeNotch: true)
                        manager.openWorkbench(alert.openUrl)
                    },
                    onAcknowledge: {
                        manager.acknowledgeAlert(alert, closeNotch: true)
                    }
                )
            }

            if let err = manager.errorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(QianchuanPalette.rose)
                        .font(.system(size: 11))
                    Text(err)
                        .font(.system(size: 11))
                        .foregroundColor(QianchuanPalette.rose.opacity(0.95))
                    Spacer()
                    Button("打开设置") {
                        manager.loadDraftsFromConfig()
                        manager.isInlineSettingsOpen = true
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(QianchuanPalette.cyan)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(QianchuanPalette.rose.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(QianchuanPalette.rose.opacity(0.32), lineWidth: 1))
                .cornerRadius(8)
            }

            if manager.visibleItems.isEmpty && !manager.isLoading {
                VStack(spacing: 6) {
                    Text(manager.hasToken ? "暂无可展示数据" : "尚未配置只读小组件令牌")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.88))
                    Text("点击右上角齿轮填写令牌（会与独立版千川盯盘自动共用同一份配置）")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.55))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.visibleItems.count == 1, let single = manager.visibleItems.first {
                // 单户：全宽舒展卡片，不浪费右侧空白
                QianchuanSingleAccountCard(
                    manager: manager,
                    item: single,
                    isPinned: manager.config.pinnedAccountKey == single.key,
                    onPin: { manager.togglePin(single.key) },
                    onOpen: { manager.openWorkbench(single.openUrl ?? "") }
                )
            } else {
                ScrollView(.vertical, showsIndicators: manager.visibleItems.count > 6) {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(manager.visibleItems) { item in
                            QianchuanAccountCard(
                                manager: manager,
                                item: item,
                                isPinned: manager.config.pinnedAccountKey == item.key,
                                onPin: { manager.togglePin(item.key) },
                                onOpen: { manager.openWorkbench(item.openUrl ?? "") }
                            )
                        }
                    }
                    .padding(.vertical, 1)
                    .padding(.trailing, 2)
                }

                if let tots = manager.visibleTotals {
                    HStack(spacing: 8) {
                        Text("\(tots.modeLabel)合计")
                            .foregroundColor(.white.opacity(0.58))
                        if manager.visibleItems.count < manager.allItems.count {
                            Text("(\(manager.visibleItems.count)/\(manager.allItems.count)户)")
                                .foregroundColor(QianchuanPalette.cyan.opacity(0.85))
                        }
                        Text("消耗 \(QianchuanFmt.moneyCompact(tots.spend))")
                            .foregroundColor(.white.opacity(0.92))
                        Text("·").foregroundColor(.white.opacity(0.32))
                        Text("成交 \(QianchuanFmt.moneyCompact(tots.gmv))")
                            .foregroundColor(QianchuanPalette.cyan)
                        Spacer()
                        Text("综合 ROI \(QianchuanFmt.roi(tots.roi))")
                            .fontWeight(.bold)
                            .foregroundColor((tots.roi ?? 0) >= 2.0 ? QianchuanPalette.green : QianchuanPalette.amber)
                    }
                    .font(.system(size: 11.5).monospacedDigit())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.08), lineWidth: 1))
                    .cornerRadius(7)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var inlineSettingsBody: some View {
        VStack(spacing: 8) {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("工作台地址")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.7))
                            TextField("https://qianchuan-workbench.pages.dev", text: $manager.draftBaseUrl)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("只读小组件令牌")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.7))
                            SecureField("qcw_...", text: $manager.draftToken)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11))
                        }
                    }

                    HStack(spacing: 10) {
                        Toggle("菜单栏常驻", isOn: $showQianchuanMenuBarItem)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.88))
                        Toggle("未开播自动关", isOn: $manager.draftAutoSleepWhenOffline)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.88))
                        Toggle("自动放大预警", isOn: $manager.draftDropAlertEnabled)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.88))
                        Toggle("提示音", isOn: $manager.draftDropAlertSound)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.88))
                            .disabled(!manager.draftDropAlertEnabled)
                        Spacer()
                        Picker("轮播", selection: $manager.draftRotateSec) {
                            Text("关").tag(0)
                            Text("5s").tag(5)
                            Text("8s").tag(8)
                            Text("15s").tag(15)
                        }
                        .frame(width: 96)
                        .font(.system(size: 11))
                        Picker("刷新", selection: $manager.draftRefreshSec) {
                            Text("1分").tag(60)
                            Text("3分").tag(180)
                            Text("5分").tag(300)
                            Text("15分").tag(900)
                        }
                        .frame(width: 96)
                        .font(.system(size: 11))
                        Button("试看") {
                            manager.triggerTestAlert()
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(QianchuanPalette.rose.opacity(0.8))
                        .cornerRadius(5)
                        .buttonStyle(.plain)
                    }

                    if !manager.allItems.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("监控账户筛选")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.86))
                                Spacer()
                                Button("全选") { manager.selectAllDraftAccounts() }
                                    .font(.system(size: 10.5))
                                    .foregroundColor(QianchuanPalette.cyan)
                                    .buttonStyle(.plain)
                            }
                            LazyVGrid(columns: columns, spacing: 5) {
                                ForEach(manager.allItems) { item in
                                    let checked = manager.draftSelectedKeys.contains(item.key)
                                    Button(action: { manager.toggleDraftAccount(item.key) }) {
                                        HStack(spacing: 6) {
                                            Image(systemName: checked ? "checkmark.square.fill" : "square")
                                                .font(.system(size: 11.5))
                                                .foregroundColor(checked ? QianchuanPalette.cyan : .white.opacity(0.38))
                                            Text(item.label)
                                                .font(.system(size: 11))
                                                .foregroundColor(checked ? .white : .white.opacity(0.5))
                                                .lineLimit(1)
                                            Spacer()
                                        }
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 4)
                                        .background(Color.white.opacity(checked ? 0.08 : 0.03))
                                        .cornerRadius(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if let fb = manager.draftFeedbackText {
                        Text(fb)
                            .font(.system(size: 10.5))
                            .foregroundColor(manager.draftFeedbackOk ? QianchuanPalette.green : QianchuanPalette.rose)
                    }
                }
                .padding(8)
                .background(Color.white.opacity(0.05))
                .cornerRadius(9)
            }

            HStack(spacing: 8) {
                Button(action: {
                    manager.saveSettingsFromDraft { ok, _ in
                        if ok {
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(600))
                                manager.isInlineSettingsOpen = false
                            }
                        }
                    }
                }) {
                    Text(manager.draftTesting ? "正在保存并连接…" : "保存并生效")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(QianchuanPalette.cyan)
                        .cornerRadius(7)
                }
                .buttonStyle(.plain)
                .disabled(manager.draftTesting)

                Button("更多设置…") {
                    SettingsWindowController.shared.showWindow(selectingTabRawValue: "qianchuan")
                }
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .cornerRadius(7)
                .buttonStyle(.plain)

                Button("返回") {
                    manager.isInlineSettingsOpen = false
                }
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.75))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .cornerRadius(7)
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct QianchuanInlineAlertCard: View {
    let alert: QianchuanDropAlertEvent
    let pulseBright: Bool
    let onOpen: () -> Void
    let onAcknowledge: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Circle()
                    .fill(pulseBright ? Color.white : QianchuanPalette.rose)
                    .frame(width: 8, height: 8)
                    .shadow(color: Color.white.opacity(pulseBright ? 0.85 : 0.2), radius: 4)
                Text(alert.isTest ? "提醒效果预览 · 15分钟严重下滑" : "15 分钟数据严重下滑")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Text(alert.shortName)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Color.black.opacity(0.26))
                    .clipShape(Capsule())
                Spacer()
                if !alert.lastTs.isEmpty {
                    Text(String(alert.lastTs.suffix(8)))
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundColor(.white.opacity(0.8))
                }
                Button(action: onAcknowledge) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.92))
                        .frame(width: 20, height: 20)
                        .background(Color.black.opacity(0.22))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6.5)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.92, green: 0.14, blue: 0.34).opacity(pulseBright ? 0.96 : 0.76),
                        Color(red: 0.68, green: 0.08, blue: 0.24).opacity(pulseBright ? 0.94 : 0.74)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3.5) {
                    ForEach(Array(alert.reasons.enumerated()), id: \.offset) { _, reason in
                        HStack(alignment: .top, spacing: 5) {
                            Text("•")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(QianchuanPalette.rose)
                            Text(reason)
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundColor(Color(red: 1.0, green: 0.86, blue: 0.90))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Spacer(minLength: 6)
                HStack(spacing: 6) {
                    Button(action: onOpen) {
                        HStack(spacing: 3) {
                            Text("去工作台")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(QianchuanPalette.rose)
                        .cornerRadius(7)
                    }
                    .buttonStyle(.plain)
                    .fixedSize()

                    Button(action: onAcknowledge) {
                        Text(alert.isTest ? "关闭预览" : "知道了")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.9))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(Color.white.opacity(0.13))
                            .cornerRadius(7)
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .padding(.horizontal, 11)
            .padding(.bottom, 8.5)
        }
        .background(Color(red: 0.11, green: 0.05, blue: 0.08).opacity(0.94))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                QianchuanPalette.rose.opacity(pulseBright ? 0.92 : 0.42),
                lineWidth: pulseBright ? 1.8 : 1.1
            )
        )
        .shadow(color: QianchuanPalette.rose.opacity(pulseBright ? 0.28 : 0.08), radius: 8, x: 0, y: 0)
    }
}

struct QianchuanSingleAccountCard: View {
    @ObservedObject var manager: QianchuanManager
    let item: QianchuanItem
    let isPinned: Bool
    let onPin: () -> Void
    let onOpen: () -> Void

    private var isHovered: Bool {
        manager.hoveredAccountKey == item.key
    }

    private var dotColor: Color {
        QianchuanPalette.color(for: item.status)
    }

    private var modeText: String {
        switch item.mode {
        case "live": return "直播中"
        case "today_cached": return "今日已播"
        case "yesterday": return "昨日收盘"
        default: return "暂无数据"
        }
    }

    private var modeColor: Color {
        switch item.mode {
        case "live": return QianchuanPalette.green
        case "today_cached": return QianchuanPalette.cyan
        case "yesterday": return .white.opacity(0.65)
        default: return .white.opacity(0.42)
        }
    }

    private var pulseInfo: (text: String, color: Color)? {
        if let w = item.win15Spend, w > 0 {
            if let p = item.delta15SpendPct {
                let arrow = p >= 0 ? "▲" : "▼"
                let col = p >= 0 ? QianchuanPalette.green : QianchuanPalette.rose
                return ("15m +\(QianchuanFmt.moneyCompact(w)) \(arrow)\(Int(abs(round(p))))%", col)
            }
            return ("15m +\(QianchuanFmt.moneyCompact(w))", QianchuanPalette.cyan)
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)
                Text(item.label)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(modeText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(modeColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(modeColor.opacity(0.14))
                    .cornerRadius(5)
                if let pulse = pulseInfo {
                    Text(pulse.text)
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(pulse.color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(pulse.color.opacity(0.14))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(pulse.color.opacity(0.28), lineWidth: 0.8))
                        .cornerRadius(5)
                }
                Spacer(minLength: 6)
                Button(action: onPin) {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11))
                        .foregroundColor(isPinned ? QianchuanPalette.cyan : .white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .help(isPinned ? "取消固定" : "固定到顶部菜单栏")
            }

            HStack(alignment: .center, spacing: 22) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("消耗")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                    Text(QianchuanFmt.moneyCompact(item.spend))
                        .font(.system(size: 15, weight: .semibold).monospacedDigit())
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("成交 GMV")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                    Text(QianchuanFmt.moneyCompact(item.gmv))
                        .font(.system(size: 15, weight: .semibold).monospacedDigit())
                        .foregroundColor(QianchuanPalette.cyan)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("账户余额")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                    if item.isShareWallet {
                        Text("共享钱包")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                    } else if let bal = item.balance {
                        HStack(spacing: 4) {
                            Text(QianchuanFmt.moneyFull(bal))
                                .font(.system(size: 14, weight: .medium).monospacedDigit())
                                .foregroundColor(item.balanceAlert ? QianchuanPalette.rose : .white.opacity(0.88))
                            if item.balanceAlert {
                                Text("偏低")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(QianchuanPalette.rose)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(QianchuanPalette.rose.opacity(0.18))
                                    .cornerRadius(4)
                            }
                        }
                    } else {
                        Text("—")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.45))
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("ROI")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                    Text(QianchuanFmt.roi(item.roi))
                        .font(.system(size: 20, weight: .bold).monospacedDigit())
                        .foregroundColor(dotColor)
                }
                VStack(alignment: .trailing, spacing: 2) {
                    Text("目标 \(QianchuanFmt.roi(item.targetRoi))")
                    Text("保本 \(QianchuanFmt.roi(item.breakevenRoi))")
                }
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundColor(.white.opacity(0.52))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.white.opacity(isHovered ? 0.11 : 0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(isPinned ? QianchuanPalette.cyan.opacity(0.55) : Color.white.opacity(isHovered ? 0.22 : 0.10), lineWidth: 1)
        )
        .cornerRadius(11)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                manager.hoveredAccountKey = item.key
            } else if manager.hoveredAccountKey == item.key {
                manager.hoveredAccountKey = nil
            }
        }
        .onTapGesture { onOpen() }
    }
}

struct QianchuanAccountCard: View {
    @ObservedObject var manager: QianchuanManager
    let item: QianchuanItem
    let isPinned: Bool
    let onPin: () -> Void
    let onOpen: () -> Void

    private var isHovered: Bool {
        manager.hoveredAccountKey == item.key
    }

    private var dotColor: Color {
        QianchuanPalette.color(for: item.status)
    }

    private var modeText: String {
        switch item.mode {
        case "live": return "直播中"
        case "today_cached": return "今日已播"
        case "yesterday": return "昨日收盘"
        default: return "暂无数据"
        }
    }

    private var modeColor: Color {
        switch item.mode {
        case "live": return QianchuanPalette.green
        case "today_cached": return QianchuanPalette.cyan
        case "yesterday": return .white.opacity(0.65)
        default: return .white.opacity(0.42)
        }
    }

    private var pulseInfo: (text: String, color: Color)? {
        if let w = item.win15Spend, w > 0 {
            if let p = item.delta15SpendPct {
                let arrow = p >= 0 ? "▲" : "▼"
                let col = p >= 0 ? QianchuanPalette.green : QianchuanPalette.rose
                return ("15m +\(QianchuanFmt.moneyCompact(w)) \(arrow)\(Int(abs(round(p))))%", col)
            }
            return ("15m +\(QianchuanFmt.moneyCompact(w))", QianchuanPalette.cyan)
        }
        if item.mode == "yesterday" {
            return ("目标 \(QianchuanFmt.roi(item.targetRoi))", .white.opacity(0.60))
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6.5, height: 6.5)
                Text(item.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(modeText)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(modeColor)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(modeColor.opacity(0.14))
                    .cornerRadius(4)
                Spacer(minLength: 2)
                Button(action: onPin) {
                    Image(systemName: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .foregroundColor(isPinned ? QianchuanPalette.cyan : .white.opacity(0.38))
                }
                .buttonStyle(.plain)
                .help(isPinned ? "取消固定" : "置顶该账户")
                Text("ROI \(QianchuanFmt.roi(item.roi))")
                    .font(.system(size: 12.5, weight: .bold).monospacedDigit())
                    .foregroundColor(dotColor)
                    .fixedSize()
            }

            HStack(spacing: 5) {
                Text("耗 \(QianchuanFmt.moneyCompact(item.spend)) · 成 \(QianchuanFmt.moneyCompact(item.gmv))")
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundColor(.white.opacity(0.82))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if let pulse = pulseInfo {
                    Text(pulse.text)
                        .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                        .foregroundColor(pulse.color)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(pulse.color.opacity(0.14))
                        .cornerRadius(4)
                        .fixedSize()
                }
            }

            HStack(spacing: 5) {
                if item.isShareWallet {
                    Text("共享钱包")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                } else if let bal = item.balance {
                    HStack(spacing: 3) {
                        Text("余额 \(QianchuanFmt.moneyFull(bal))")
                            .foregroundColor(item.balanceAlert ? QianchuanPalette.rose : .white.opacity(0.65))
                        if item.balanceAlert {
                            Text("偏低")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(QianchuanPalette.rose)
                                .padding(.horizontal, 3)
                                .background(QianchuanPalette.rose.opacity(0.18))
                                .cornerRadius(3)
                        }
                    }
                    .font(.system(size: 10).monospacedDigit())
                } else {
                    Text("余额 —")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                }
                Spacer(minLength: 2)
                Text("保本 \(QianchuanFmt.roi(item.breakevenRoi))")
                    .font(.system(size: 9.5).monospacedDigit())
                    .foregroundColor(.white.opacity(0.44))
                    .fixedSize()
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.white.opacity(isHovered ? 0.12 : 0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(isPinned ? QianchuanPalette.cyan.opacity(0.55) : Color.white.opacity(isHovered ? 0.22 : 0.10), lineWidth: 1)
        )
        .cornerRadius(9)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                manager.hoveredAccountKey = item.key
            } else if manager.hoveredAccountKey == item.key {
                manager.hoveredAccountKey = nil
            }
        }
        .onTapGesture { onOpen() }
    }
}

// MARK: - 右侧快捷按钮弹出面板

struct QianchuanQuickPopover: View {
    @ObservedObject private var manager = QianchuanManager.shared
    @ObservedObject private var coordinator = DynamicIslandViewCoordinator.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle()
                    .fill(manager.activeAlert != nil || manager.errorMessage != nil ? QianchuanPalette.rose : QianchuanPalette.green)
                    .frame(width: 8, height: 8)
                Text("千川实时盯盘")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(manager.lastSyncText)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            if let tots = manager.visibleTotals {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(tots.modeLabel)消耗").font(.system(size: 10)).foregroundStyle(.secondary)
                        Text(QianchuanFmt.moneyCompact(tots.spend)).font(.system(size: 13, weight: .semibold).monospacedDigit())
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("成交 GMV").font(.system(size: 10)).foregroundStyle(.secondary)
                        Text(QianchuanFmt.moneyCompact(tots.gmv)).font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .foregroundColor(QianchuanPalette.cyan)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("综合 ROI").font(.system(size: 10)).foregroundStyle(.secondary)
                        Text(QianchuanFmt.roi(tots.roi)).font(.system(size: 14, weight: .bold).monospacedDigit())
                            .foregroundColor((tots.roi ?? 0) >= 2.0 ? QianchuanPalette.green : QianchuanPalette.amber)
                    }
                }
                .padding(8)
                .background(Color.primary.opacity(0.06))
                .cornerRadius(8)
            } else {
                Text(manager.hasToken ? (manager.errorMessage ?? "正在等待数据同步…") : "请先配置只读令牌")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            ForEach(Array(manager.visibleItems.prefix(4))) { item in
                HStack(spacing: 6) {
                    Circle().fill(QianchuanPalette.color(for: item.status)).frame(width: 6, height: 6)
                    Text(item.shortName).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                    Spacer()
                    Text(QianchuanFmt.moneyCompact(item.spend)).font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                    Text("ROI \(QianchuanFmt.roi(item.roi))")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundColor(QianchuanPalette.color(for: item.status))
                }
            }

            Divider()

            HStack(spacing: 6) {
                Button("展开完整看板") {
                    if !Defaults[.enableQianchuanFeature] {
                        HeaderToolbarStore.shared.addLeadingTab(.qianchuan)
                    }
                    coordinator.currentView = .qianchuan
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("采一轮") { manager.pullNow() }
                    .controlSize(.small)
                    .disabled(manager.isPulling || !manager.hasToken)

                Spacer()

                Button("工作台") { manager.openWorkbench() }
                    .controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 320)
        .onAppear {
            if manager.hasToken && manager.summary == nil && !manager.isLoading {
                manager.fetchSummary()
            }
        }
    }
}

// MARK: - Atoll 设置窗口中的「千川盯盘」专属设置页

struct QianchuanSettingsPane: View {
    @ObservedObject private var manager = QianchuanManager.shared
    @Default(.enableQianchuanFeature) private var enableQianchuanFeature
    @Default(.showQianchuanQuickIcon) private var showQianchuanQuickIcon
    @Default(.showQianchuanMenuBarItem) private var showQianchuanMenuBarItem

    var body: some View {
        Form {
            Section("开播自动启停") {
                HStack(spacing: 10) {
                    if !manager.hasToken {
                        Image(systemName: "key.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("尚未配置小组件令牌")
                                .font(.subheadline.weight(.medium))
                            Text("配置后将自动同步网站开播状态")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if manager.summary == nil {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("正在等待首次开播状态同步…")
                                .font(.subheadline.weight(.medium))
                            Text("拉取网站数据后自动判断开播/休眠")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if manager.isSleepingOffline {
                        Text("🌙")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("未开播 · 已自动关闭（休眠待机中）")
                                .font(.subheadline.weight(.semibold))
                            Text("上次检测：\(manager.lastSyncText)，开播后将自动唤醒菜单栏与刘海看板")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if manager.manualWakeOverride && !manager.hasAnyLiveAccount {
                        Text("👀")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("未开播 · 临时展开查看中")
                                .font(.subheadline.weight(.semibold))
                            Text("开播后自动恢复托管；不需要查看时可点下方「恢复自动休眠」")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if manager.hasAnyLiveAccount {
                        Circle()
                            .fill(QianchuanPalette.green)
                            .frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("直播中 · 已自动唤醒")
                                .font(.subheadline.weight(.semibold))
                            Text("当前 \(manager.liveAccountCount) 个监控直播间正在开播 · \(manager.lastSyncText)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Circle()
                            .fill(Color.gray)
                            .frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("未开播（已关闭自动休眠）")
                                .font(.subheadline.weight(.medium))
                            Text("上次检测：\(manager.lastSyncText)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 2)

                Toggle("未开播自动关闭，开播自动唤醒", isOn: Binding(
                    get: { manager.config.autoSleepWhenOffline },
                    set: { manager.setAutoSleepWhenOffline($0) }
                ))

                HStack(spacing: 8) {
                    Button("立即检测开播状态") {
                        manager.fetchSummary()
                    }
                    .controlSize(.small)
                    .disabled(manager.isLoading || !manager.hasToken)

                    if manager.config.autoSleepWhenOffline && manager.hasToken && manager.summary != nil && !manager.hasAnyLiveAccount {
                        Button(manager.isSleepingOffline ? "临时展开查看" : "恢复自动休眠") {
                            manager.toggleManualWakeOverride()
                        }
                        .controlSize(.small)
                    }
                }
            }

            Section("显示与集成") {
                Toggle("在系统顶部菜单栏常驻显示千川数据", isOn: $showQianchuanMenuBarItem)
                Toggle("在左侧标签栏启用「千川实时盯盘」", isOn: $enableQianchuanFeature)
                    .onChange(of: enableQianchuanFeature) { _, enabled in
                        if enabled {
                            HeaderToolbarStore.shared.addLeadingTab(.qianchuan)
                        } else {
                            HeaderToolbarStore.shared.removeLeadingTab(.qianchuan)
                        }
                    }
                Toggle("在顶部栏右侧显示「千川快捷弹窗」图标", isOn: $showQianchuanQuickIcon)
                    .onChange(of: showQianchuanQuickIcon) { _, enabled in
                        if enabled {
                            HeaderToolbarStore.shared.addTrailingItem(.qianchuanQuick)
                        } else {
                            HeaderToolbarStore.shared.removeTrailingItem(.qianchuanQuick)
                        }
                    }
                Text("提示：配置文件自动与独立版千川盯盘共用 ~/Library/Application Support/QianchuanMenubar/config.json。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("连接与同步") {
                TextField("工作台地址", text: $manager.draftBaseUrl)
                SecureField("只读小组件令牌 (qcw_...)", text: $manager.draftToken)
                Picker("自动刷新间隔", selection: $manager.draftRefreshSec) {
                    Text("1 分钟").tag(60)
                    Text("3 分钟").tag(180)
                    Text("5 分钟").tag(300)
                    Text("15 分钟").tag(900)
                }
                Picker("菜单栏多户轮播", selection: $manager.draftRotateSec) {
                    Text("关闭轮播").tag(0)
                    Text("每 5 秒").tag(5)
                    Text("每 8 秒").tag(8)
                    Text("每 15 秒").tag(15)
                }
            }

            Section("15 分钟严重下滑告警") {
                Toggle("15 分钟下滑时自动放大刘海红闪预警", isOn: $manager.draftDropAlertEnabled)
                Toggle("同时播放提示音（Glass）", isOn: $manager.draftDropAlertSound)
                    .disabled(!manager.draftDropAlertEnabled)
                Picker("消耗/成交跌幅阈值", selection: $manager.draftDropPctThreshold) {
                    Text("≥ 20%").tag(20)
                    Text("≥ 30%").tag(30)
                    Text("≥ 40%").tag(40)
                    Text("≥ 50%").tag(50)
                }
                .disabled(!manager.draftDropAlertEnabled)
                Picker("ROI 骤降幅度阈值", selection: $manager.draftDropRoiThreshold) {
                    Text("跌 ≥ 0.30").tag(0.30)
                    Text("跌 ≥ 0.50").tag(0.50)
                    Text("跌 ≥ 0.80").tag(0.80)
                }
                .disabled(!manager.draftDropAlertEnabled)

                Button("试看提醒效果") {
                    manager.triggerTestAlert()
                }
            }

            if !manager.allItems.isEmpty {
                Section("监控账户筛选") {
                    HStack {
                        Text("勾选后仅统计并展示选中账户")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("全选") { manager.selectAllDraftAccounts() }
                            .controlSize(.small)
                    }
                    ForEach(manager.allItems) { item in
                        let checked = manager.draftSelectedKeys.contains(item.key)
                        Toggle(item.label, isOn: Binding(
                            get: { checked },
                            set: { _ in manager.toggleDraftAccount(item.key) }
                        ))
                    }
                }
            }

            Section {
                HStack {
                    Button(manager.draftTesting ? "正在保存并连接…" : "保存并测试连接") {
                        manager.saveSettingsFromDraft()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(manager.draftTesting)

                    Button("立即采样一轮") {
                        manager.pullNow()
                    }
                    .disabled(manager.isPulling || !manager.hasToken)

                    Button("打开网页工作台") {
                        manager.openWorkbench()
                    }
                }
                if let fb = manager.draftFeedbackText {
                    Text(fb)
                        .font(.caption)
                        .foregroundStyle(manager.draftFeedbackOk ? Color.green : Color.red)
                }
            }
        }
        .onAppear {
            manager.loadDraftsFromConfig()
        }
    }
}
