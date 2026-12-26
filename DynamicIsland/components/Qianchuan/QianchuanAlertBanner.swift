/*
 * Atoll (DynamicIsland) - Qianchuan Alert Banner
 *
 * 屏幕右上角置顶红闪悬浮告警横幅（NSPanel，不抢输入焦点、全屏可见）
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AppKit
import Foundation
import SwiftUI

final class QianchuanAlertBannerModel: ObservableObject {
    @Published var event: QianchuanDropAlertEvent? = nil
    @Published var pulseBright: Bool = true
}

@MainActor
final class QianchuanAlertBannerController {
    private var panel: NSPanel?
    private var hostingController: NSHostingController<QianchuanAlertBannerView>?
    private let model = QianchuanAlertBannerModel()
    private var pulseTimer: Timer?
    private var isVisible = false

    var onAcknowledge: ((QianchuanDropAlertEvent) -> Void)?
    var onOpenUrl: ((String) -> Void)?

    func show(event: QianchuanDropAlertEvent, playSound: Bool) {
        model.event = event
        model.pulseBright = true

        if panel == nil {
            let view = QianchuanAlertBannerView(
                model: model,
                onAcknowledge: { [weak self] in
                    guard let self, let ev = self.model.event else { return }
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        self.hide()
                        self.onAcknowledge?(ev)
                    }
                },
                onOpen: { [weak self] in
                    guard let self, let ev = self.model.event else { return }
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        self.hide()
                        self.onAcknowledge?(ev)
                        self.onOpenUrl?(ev.openUrl)
                    }
                }
            )
            let hosting = NSHostingController(rootView: view)
            // 严禁开启 preferredContentSize：在 macOS 27 上与 borderless NSPanel 交互时会触发
            // NSHostingView.windowDidLayout() <-> NSWindow._setFrameCommon 无限递归栈溢出闪退。
            hosting.sizingOptions = []
            hosting.view.wantsLayer = true
            hosting.view.layer?.backgroundColor = NSColor.clear.cgColor

            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 432, height: 220),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .statusBar
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.hidesOnDeactivate = false
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            p.appearance = NSAppearance(named: .darkAqua)
            p.contentViewController = hosting
            self.hostingController = hosting
            self.panel = p
        }

        if let p = panel {
            let width: CGFloat = 432
            let reasonCount = max(1, event.reasons.count)
            let estimatedHeight: CGFloat = 152 + CGFloat(reasonCount) * 26
            let measuredHeight: CGFloat
            if let hosting = hostingController {
                let fit = hosting.sizeThatFits(in: CGSize(width: width, height: 600))
                measuredHeight = (fit.height.isFinite && fit.height > 120) ? fit.height : estimatedHeight
            } else {
                measuredHeight = estimatedHeight
            }
            let height = min(max(196, measuredHeight), 460)
            if let screen = NSScreen.main ?? NSScreen.screens.first {
                let vf = screen.visibleFrame
                let x = vf.maxX - width
                let y = vf.maxY - height + 4
                p.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
            }
            p.orderFrontRegardless()
            isVisible = true
        }

        pulseTimer?.invalidate()
        pulseTimer = Timer.scheduledTimer(withTimeInterval: 0.72, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isVisible else { return }
                self.model.pulseBright.toggle()
            }
        }

        if playSound {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }
    }

    func hide() {
        pulseTimer?.invalidate()
        pulseTimer = nil
        guard isVisible || panel?.isVisible == true else { return }
        isVisible = false
        panel?.orderOut(nil)
        // 不在此处将 model.event 置为 nil，防止隐藏期间 SwiftUI 视图尺寸塌缩为 0x0 触发布局震荡。
    }
}

struct QianchuanAlertBannerView: View {
    @ObservedObject var model: QianchuanAlertBannerModel
    let onAcknowledge: () -> Void
    let onOpen: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let btnShape = RoundedRectangle(cornerRadius: 9, style: .continuous)

        Group {
            if let ev = model.event {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(model.pulseBright ? Color.white : QianchuanPalette.rose)
                            .frame(width: 9, height: 9)
                            .shadow(color: Color.white.opacity(model.pulseBright ? 0.9 : 0.2), radius: 5)
                        Text(ev.isTest ? "提醒效果预览 · 15分钟严重下滑" : "15 分钟数据严重下滑")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text(ev.shortName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.28))
                            .clipShape(Capsule())
                        Button(action: onAcknowledge) {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white.opacity(0.9))
                                .frame(width: 22, height: 22)
                                .background(Color.black.opacity(0.22))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9.5)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.92, green: 0.14, blue: 0.34).opacity(model.pulseBright ? 0.98 : 0.78),
                                Color(red: 0.68, green: 0.08, blue: 0.24).opacity(model.pulseBright ? 0.96 : 0.78)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(ev.label)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Spacer()
                            if !ev.lastTs.isEmpty {
                                Text(String(ev.lastTs.suffix(8)))
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }

                        ForEach(Array(ev.reasons.enumerated()), id: \.offset) { _, reason in
                            HStack(alignment: .top, spacing: 6) {
                                Text("•")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(QianchuanPalette.rose)
                                Text(reason)
                                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                                    .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        HStack(spacing: 8) {
                            Button(action: onOpen) {
                                HStack(spacing: 4) {
                                    Text("立即去工作台查看")
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 10.5, weight: .bold))
                                }
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7.5)
                                .background(QianchuanPalette.rose)
                                .clipShape(btnShape)
                            }
                            .buttonStyle(.plain)

                            Button(action: onAcknowledge) {
                                Text(ev.isTest ? "关闭预览" : "知道了")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.white.opacity(0.88))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7.5)
                                    .background(Color.white.opacity(0.12))
                                    .clipShape(btnShape)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 13)
                    .padding(.bottom, 13)
                }
                .frame(width: 396)
                .background(Color(red: 0.08, green: 0.05, blue: 0.09).opacity(0.96))
                .clipShape(cardShape)
                .overlay(
                    cardShape.strokeBorder(
                        QianchuanPalette.rose.opacity(model.pulseBright ? 0.95 : 0.42),
                        lineWidth: model.pulseBright ? 2.0 : 1.25
                    )
                )
                .shadow(color: Color.black.opacity(0.55), radius: 14, x: 0, y: 6)
                .shadow(color: QianchuanPalette.rose.opacity(model.pulseBright ? 0.36 : 0.12), radius: 12, x: 0, y: 0)
                .padding(18)
            } else {
                Color.clear
                    .frame(width: 432, height: 196)
            }
        }
        .preferredColorScheme(.dark)
    }
}
