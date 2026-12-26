/*
 * Atoll (DynamicIsland) - Qianchuan Live Monitor Module
 *
 * Copyright (C) 2024-2026 Atoll Contributors
 * GPL-3.0 License
 */

import AppKit
import Foundation
import SwiftUI

// MARK: - 数据模型

struct QianchuanConfig: Codable {
    var baseUrl: String = "https://qianchuan-workbench.pages.dev"
    var token: String = ""
    var refreshIntervalSec: Int = 180
    var rotateIntervalSec: Int = 8
    var pinnedAccountKey: String = ""
    var selectedAccountKeys: [String] = []
    var dropAlertEnabled: Bool = true
    var dropAlertSound: Bool = true
    var dropPctThreshold: Int = 30
    var dropRoiThreshold: Double = 0.50
    var dropMinBaseSpend: Double = 50.0
    var autoSleepWhenOffline: Bool = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        baseUrl = (try? c.decode(String.self, forKey: .baseUrl)) ?? "https://qianchuan-workbench.pages.dev"
        token = (try? c.decode(String.self, forKey: .token)) ?? ""
        refreshIntervalSec = (try? c.decode(Int.self, forKey: .refreshIntervalSec)) ?? 180
        rotateIntervalSec = (try? c.decode(Int.self, forKey: .rotateIntervalSec)) ?? 8
        pinnedAccountKey = (try? c.decode(String.self, forKey: .pinnedAccountKey)) ?? ""
        selectedAccountKeys = (try? c.decode([String].self, forKey: .selectedAccountKeys)) ?? []
        dropAlertEnabled = (try? c.decode(Bool.self, forKey: .dropAlertEnabled)) ?? true
        dropAlertSound = (try? c.decode(Bool.self, forKey: .dropAlertSound)) ?? true
        dropPctThreshold = (try? c.decode(Int.self, forKey: .dropPctThreshold)) ?? 30
        dropRoiThreshold = (try? c.decode(Double.self, forKey: .dropRoiThreshold)) ?? 0.50
        dropMinBaseSpend = (try? c.decode(Double.self, forKey: .dropMinBaseSpend)) ?? 50.0
        autoSleepWhenOffline = (try? c.decode(Bool.self, forKey: .autoSleepWhenOffline)) ?? true
    }
}

struct QianchuanTotals: Codable {
    let spend: Double
    let gmv: Double
    let roi: Double?
    let liveCount: Int
    let alertCount: Int
    let modeLabel: String
}

struct QianchuanItem: Codable, Identifiable {
    var id: String { key }
    let key: String
    let label: String
    let shortName: String
    let connected: Bool
    let monEnabled: Bool
    let live: Bool
    let mode: String
    let status: String
    let spend: Double
    let gmv: Double
    let roi: Double?
    let orders: Int
    let roomSpend: Double
    let roomGmv: Double
    let roomRoi: Double?
    let roomTitle: String
    let acctSpend: Double
    let acctGmv: Double
    let lastTs: String
    let win15Spend: Double?
    let win15Gmv: Double?
    let win15Roi: Double?
    let prev15Spend: Double?
    let prev15Gmv: Double?
    let prev15Roi: Double?
    let delta15SpendPct: Double?
    let delta15GmvPct: Double?
    let delta15RoiDiff: Double?
    let targetRoi: Double
    let breakevenRoi: Double
    let balance: Double?
    let balanceAt: String
    let isShareWallet: Bool
    let balanceAlert: Bool
    let yesterdaySpend: Double
    let yesterdayGmv: Double
    let yesterdayRoi: Double?
    let spark: [Double]?
    let openUrl: String?
}

struct QianchuanSummaryResponse: Codable {
    let ok: Bool
    let generatedAt: Double?
    let bjDate: String?
    let bjTime: String?
    let yesterday: String?
    let intervalMin: Int?
    let totals: QianchuanTotals?
    let items: [QianchuanItem]?
    let message: String?
}

struct QianchuanPullResponse: Codable {
    let ok: Bool
    let throttled: Bool?
    let waitSec: Int?
    let summary: QianchuanSummaryResponse?
    let message: String?
}

struct QianchuanDropAlertEvent: Identifiable {
    let id: String
    let accountKey: String
    let shortName: String
    let label: String
    let lastTs: String
    let reasons: [String]
    let openUrl: String
    let isTest: Bool
}

// MARK: - 配色与格式化工具

enum QianchuanPalette {
    static let green = Color(red: 0.20, green: 0.96, blue: 0.62)
    static let cyan = Color(red: 0.13, green: 0.89, blue: 1.00)
    static let amber = Color(red: 0.98, green: 0.75, blue: 0.14)
    static let rose = Color(red: 1.00, green: 0.28, blue: 0.46)
    static let muted = Color(white: 0.62)

    static func color(for status: String) -> Color {
        switch status {
        case "good": return green
        case "warn": return amber
        case "bad": return rose
        default: return muted
        }
    }

    static func nsColor(for status: String) -> NSColor {
        switch status {
        case "good": return NSColor(red: 0.20, green: 0.96, blue: 0.62, alpha: 1.0)
        case "warn": return NSColor(red: 0.98, green: 0.75, blue: 0.14, alpha: 1.0)
        case "bad": return NSColor(red: 1.00, green: 0.28, blue: 0.46, alpha: 1.0)
        default: return NSColor(white: 0.62, alpha: 1.0)
        }
    }
}

enum QianchuanFmt {
    static func moneyCompact(_ val: Double) -> String {
        let absV = abs(val)
        if absV >= 10000 {
            return String(format: "¥%.2f万", val / 10000.0)
        }
        return String(format: "¥%.0f", val)
    }

    static func moneyFull(_ val: Double) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.maximumFractionDigits = 0
        nf.minimumFractionDigits = 0
        return "¥" + (nf.string(from: NSNumber(value: val)) ?? String(format: "%.0f", val))
    }

    static func roi(_ val: Double?) -> String {
        guard let v = val, v.isFinite else { return "—" }
        return String(format: "%.2f", v)
    }

    static func nowHHMM() -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df.string(from: Date())
    }
}

// MARK: - 配置持久化（与独立版千川盯盘共享 ~/Library/Application Support/QianchuanMenubar/config.json）

enum QianchuanConfigStore {
    static let dirURL: URL = {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("QianchuanMenubar", isDirectory: true)
    }()

    static var fileURL: URL {
        dirURL.appendingPathComponent("config.json")
    }

    static func load() -> QianchuanConfig {
        guard let data = try? Data(contentsOf: fileURL),
              let cfg = try? JSONDecoder().decode(QianchuanConfig.self, from: data) else {
            return QianchuanConfig()
        }
        return cfg
    }

    static func save(_ cfg: QianchuanConfig) {
        let fm = FileManager.default
        try? fm.createDirectory(at: dirURL, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(cfg) else { return }
        try? data.write(to: fileURL, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }
}
