import SwiftUI

/// 押したあとの結果（下に固定）
struct ResultPanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.locale) private var locale
    let stage: Stage
    let result: ChainResult
    let pushes: Int
    let level: Level
    let retry: () -> Void
    let next: () -> Void
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 12) {
            if result.isWin { win } else { fail }
        }
        .frame(maxWidth: .infinity)
        .stonePanel(padding: 14)
        .scaleEffect(appeared ? 1 : 0.9)
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { appeared = true } }
    }

    private var stars: Int { Stars.forPushes(pushes) }

    private var win: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("全部の鐘が鳴った")
                    .font(Theme.title(22))
                    .foregroundStyle(Theme.brassLight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: i < stars ? "star.fill" : "star")
                            .foregroundStyle(i < stars ? Theme.brass : Theme.stoneShade)
                            .scaleEffect(appeared ? 1 : 0.2)
                            .animation(.spring(response: 0.35, dampingFraction: 0.55).delay(0.12 * Double(i)), value: appeared)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("星 \(stars)"))
            }
            (pushes == 1 ? Text("1 回目の「押す」で全部つながった") : Text("\(pushes) 回目で鳴らしきった"))
                .font(Theme.caption)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button {
                    replayMelody()
                } label: {
                    Label("旋律", systemImage: "music.note")
                }
                .buttonStyle(BrassButtonStyle(prominent: false))
                .accessibilityIdentifier("main.melody")
                if case .daily(let day) = stage {
                    ShareLink(item: ShareText.make(day: day, bells: result.rung.count, pushes: pushes,
                                                   english: !(locale.language.languageCode?.identifier ?? "ja").hasPrefix("ja"))) {
                        Label("共有", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(BrassButtonStyle(prominent: false))
                    .accessibilityIdentifier("main.share")
                }
                Button(action: next) {
                    Label(nextTitle, systemImage: "arrow.up")
                }
                .buttonStyle(BrassButtonStyle())
                .accessibilityIdentifier("main.next")
            }
        }
    }

    private var nextTitle: LocalizedStringKey {
        switch stage {
        case .floor: "次の階へ"
        case .daily: "塔へ"
        }
    }

    private var fail: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: result.broken.isEmpty ? "bell.slash" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(result.broken.isEmpty ? Theme.inkSoft : Theme.danger)
                VStack(alignment: .leading, spacing: 2) {
                    if !result.broken.isEmpty {
                        Text("花瓶が割れた")
                            .font(Theme.title(20))
                            .foregroundStyle(Theme.ink)
                        Text("連鎖が花瓶まで届いた。どこで止めるかを見直そう")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.inkSoft)
                    } else {
                        Text("鐘があと \(result.bellCount - result.rung.count) 個")
                            .font(Theme.title(20))
                            .foregroundStyle(Theme.ink)
                        Text("連鎖が止まった所に、駒が足りないかもしれない")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            Button(action: retry) {
                Label("置き直す", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(BrassButtonStyle())
            .accessibilityIdentifier("main.retry")
        }
    }

    private func replayMelody() {
        let freqs = result.rung.map { Melody.frequency(for: $0, in: level) }
        Task { @MainActor in
            for f in freqs {
                SoundBank.shared.bell(f)
                try? await Task.sleep(nanoseconds: 380_000_000)
            }
        }
    }
}
