import Foundation
import Observation
import SwiftUI

/// 起動引数（UI テスト・撮影・デモ）
struct LaunchOptions: Sendable {
    let uiTestFresh: Bool
    let screenshotScene: String?
    let demo: Bool

    static var current: LaunchOptions {
        let args = ProcessInfo.processInfo.arguments
        let scene = UserDefaults.standard.string(forKey: "screenshotScene")
        return LaunchOptions(uiTestFresh: args.contains("-uiTestFresh"),
                             screenshotScene: (scene?.isEmpty ?? true) ? nil : scene,
                             demo: args.contains("-demo"))
    }

    /// 保存されたデータを読まず・書かない
    var isEphemeral: Bool { uiTestFresh || screenshotScene != nil || demo }
    /// 動きを止める（案内の見本など）
    var calm: Bool { uiTestFresh || screenshotScene != nil }
}

/// 画面の行き先
enum Route: Hashable {
    case play(Stage)
}

@MainActor
@Observable
final class AppModel {
    static let progressKey = "belltower.progress.v1"
    static let settingsKey = "belltower.settings.v1"

    struct Settings: Codable, Equatable {
        var sound = true
        var haptics = true
        var timbre: Timbre = .brass
    }

    let options: LaunchOptions
    var progress: Progress
    var settings: Settings { didSet { applySettings(); saveSettings() } }
    var path: [Route] = []
    var showOnboarding: Bool
    var showPaywall = false
    var showSettings = false
    let store: PurchaseStore
    /// 撮影では Pro を見せる場面だけ true にする
    var previewPro = false

    var isPro: Bool { previewPro || store.entitlements.isPro }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.enludus.daily.032" }
    static var proID: String { ProductID.pro(bundleID: bundleID) }

    init(options: LaunchOptions = .current) {
        self.options = options
        var loaded = Progress()
        var loadedSettings = Settings()
        if !options.isEphemeral {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Self.progressKey),
               let p = try? JSONDecoder().decode(Progress.self, from: data) {
                loaded = p
            }
            if let data = defaults.data(forKey: Self.settingsKey),
               let s = try? JSONDecoder().decode(Settings.self, from: data) {
                loadedSettings = s
            }
        }
        progress = loaded
        settings = loadedSettings
        showOnboarding = !loaded.onboarded && options.screenshotScene == nil && !options.demo
        store = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        applySettings()
    }

    var today: Int { DailyFloor.dayNumber(for: Date()) }
    var todayStage: Stage { .daily(day: today) }

    func gate(_ stage: Stage) -> Access.Gate {
        Access.gate(for: stage, isPro: isPro, progress: progress, today: today)
    }

    func open(_ stage: Stage) {
        switch gate(stage) {
        case .open:
            path.append(.play(stage))
        case .trial:
            progress.trialUsed = true
            save()
            path.append(.play(stage))
        case .locked:
            showPaywall = true
        case .notYet:
            break
        }
    }

    /// 遊んでいる面を次の面に入れ替える
    func replaceTop(with stage: Stage) {
        let g = gate(stage)
        guard g == .open || g == .trial else {
            if g == .locked { showPaywall = true }
            return
        }
        if g == .trial {
            progress.trialUsed = true
            save()
        }
        if path.isEmpty {
            path.append(.play(stage))
        } else {
            path[path.count - 1] = .play(stage)
        }
    }

    func finishOnboarding() {
        progress.onboarded = true
        showOnboarding = false
        save()
    }

    /// 1 面を鳴らしきったときだけ保存する（毎秒は保存しない）
    func record(_ stage: Stage, result: ChainResult, pushes: Int) {
        guard result.isWin else { return }
        progress.record(stage, stars: Stars.forPushes(pushes), bells: result.rung.count, pushes: pushes)
        save()
    }

    func save() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: Self.progressKey)
    }

    private func saveSettings() {
        guard !options.isEphemeral, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }

    private func applySettings() {
        SoundBank.shared.enabled = settings.sound && options.screenshotScene == nil && !options.uiTestFresh
        SoundBank.shared.timbre = (settings.timbre.isPro && !isPro) ? .brass : settings.timbre
    }

    func refreshTimbre() { applySettings() }

    /// 次の面（塔なら 1 つ上の階）
    func next(after stage: Stage) -> Stage? {
        switch stage {
        case .floor(let n): n < Tower.totalFloors ? .floor(n + 1) : nil
        case .daily: .floor(progress.nextFloor)
        }
    }
}
