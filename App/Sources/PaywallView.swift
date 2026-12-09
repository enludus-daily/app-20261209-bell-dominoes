import StoreKit
import SwiftUI

/// Pro の画面（40 階を登りきったとき・鍵の階を開いたとき・設定から）
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Theme.stoneDeep))
                        }
                        .accessibilityLabel(Text("閉じる"))
                        .accessibilityIdentifier("main.closePaywall")
                    }
                    TowerRoof().frame(height: 90)
                    Text("鐘の塔 Pro")
                        .font(Theme.title(32))
                        .foregroundStyle(Theme.brassLight)
                    Text("塔は 100 階まで。上の階ほど、重いドミノとばねの組み合わせが深くなる。")
                        .font(.body)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 8) {
                        row(icon: "building.columns.fill", title: "41〜100 階（60 階ぶん）", free: "40 階まで")
                        row(icon: "calendar", title: "過ぎた 30 日の「今日の階」", free: "今日だけ")
                        row(icon: "bell.and.waves.left.and.right.fill", title: "鐘の音色：ガラス・木", free: "真鍮")
                        row(icon: "gift.fill", title: "41 階は買う前に 1 回試せる", free: "")
                    }
                    Text("1 階あたり 約 8 円。広告なし・買い切り・家族で共有できます。")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.inkSoft)
                    if let message {
                        Text(message).font(Theme.caption).foregroundStyle(Theme.brassLight)
                    }
                }
                .padding(20)
            }
            VStack(spacing: 8) {
                purchaseButton
                Button("購入を復元") {
                    Task {
                        busy = true
                        await app.store.restore()
                        busy = false
                        if app.store.entitlements.isPro {
                            message = "復元しました"
                        } else {
                            message = "復元できる購入が見つかりませんでした"
                        }
                        app.refreshTimbre()
                    }
                }
                .font(Theme.label)
                .foregroundStyle(Theme.inkSoft)
                .frame(minHeight: 44)
                .accessibilityIdentifier("main.restore")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .background(Theme.wall.ignoresSafeArea())
        .task {
            if app.store.loadState == .idle { await app.store.load() }
        }
    }

    @ViewBuilder
    private var purchaseButton: some View {
        if app.isPro {
            Text("Pro を使っています")
                .font(Theme.title(18))
                .foregroundStyle(Theme.good)
                .frame(maxWidth: .infinity, minHeight: 50)
        } else if let product = app.store.products.first {
            Button {
                Task {
                    busy = true
                    let outcome = await app.store.purchase(product)
                    busy = false
                    switch outcome {
                    case .purchased: message = "ありがとうございます。塔の上が開きました"; app.refreshTimbre()
                    case .pending: message = "承認を待っています"
                    case .cancelled: break
                    case .failed: message = "購入できませんでした。もう一度お試しください"
                    }
                }
            } label: {
                Text("Pro にする \(product.displayPrice)（買い切り）")
            }
            .buttonStyle(BrassButtonStyle())
            .disabled(busy)
            .accessibilityIdentifier("main.buy")
        } else if app.store.loadState == .loading || app.store.loadState == .idle {
            ProgressView().tint(Theme.brass).frame(maxWidth: .infinity, minHeight: 50)
        } else {
            VStack(spacing: 4) {
                Text("いまは購入できません")
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                Text("通信のよい所で開き直してください")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
        }
    }

    private func row(icon: String, title: LocalizedStringKey, free: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Theme.brass)
                .frame(width: 28)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(free)
                .font(Theme.caption)
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusChip, style: .continuous).fill(Theme.stoneDeep))
    }
}
