import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            List {
                Section {
                    Toggle("効果音と鐘の音", isOn: $app.settings.sound)
                    Toggle("振動", isOn: $app.settings.haptics)
                } header: { Text("音と振動") }
                .listRowBackground(Theme.stoneDeep)

                Section {
                    ForEach(Timbre.allCases) { timbre in
                        Button {
                            if timbre.isPro && !app.isPro {
                                app.showSettings = false
                                app.showPaywall = true
                            } else {
                                app.settings.timbre = timbre
                                SoundBank.shared.bell(Melody.scale[4])
                            }
                        } label: {
                            HStack {
                                Text(timbre.name).foregroundStyle(Theme.ink)
                                Spacer()
                                if timbre.isPro && !app.isPro {
                                    Text("Pro").font(Theme.caption).foregroundStyle(Theme.brassLight)
                                } else if app.settings.timbre == timbre {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.brass)
                                }
                            }
                        }
                        .accessibilityIdentifier("timbre.\(timbre.rawValue)")
                    }
                } header: { Text("鐘の音色") }
                .listRowBackground(Theme.stoneDeep)

                Section {
                    Button("Pro について") {
                        app.showSettings = false
                        app.showPaywall = true
                    }
                    .accessibilityIdentifier("main.openPro")
                    Button("購入を復元") {
                        Task { await app.store.restore(); app.refreshTimbre() }
                    }
                    Button("遊び方をもう一度見る") {
                        app.showSettings = false
                        app.showOnboarding = true
                    }
                } header: { Text("Pro と使い方") }
                .listRowBackground(Theme.stoneDeep)
                .foregroundStyle(Theme.ink)

                Section {
                    Text("記録は端末の中だけに保存し、外へ送りません。広告・ログイン・解析はありません。")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.inkSoft)
                    HStack {
                        Text("登った階")
                        Spacer()
                        Text("\(app.progress.clearedFloors) / \(Tower.totalFloors)").monospacedDigit()
                    }
                    .foregroundStyle(Theme.ink)
                } header: { Text("プライバシーと記録") }
                .listRowBackground(Theme.stoneDeep)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.wall)
            .tint(Theme.brass)
            .navigationTitle(Text("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                        .accessibilityIdentifier("main.closeSettings")
                }
            }
            .toolbarBackground(Theme.wall, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }
}

extension Timbre {
    var name: LocalizedStringKey {
        switch self {
        case .brass: "真鍮の鐘"
        case .glass: "ガラスの鐘"
        case .wood: "木の鐘"
        }
    }
}
