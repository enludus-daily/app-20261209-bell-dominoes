import SwiftUI

/// 最初の案内（3 ページ）。動く見本で遊び方を見せる
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Int

    init(startPage: Int = 0) {
        _page = State(initialValue: startPage)
    }

    static let sample = Level(rows: [".........", ".........", ".........", ".........", ".........", "SDoBoBoV.", "#########"],
                              domino: 2, heavy: 0, spring: 0,
                              solution: [.init(x: 2, y: 5, piece: .domino), .init(x: 4, y: 5, piece: .domino)])

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(i <= page ? Theme.brass : Theme.stoneDeep)
                        .frame(height: 4)
                }
            }
            .padding(.top, 8)
            Spacer(minLength: 0)
            Group {
                switch page {
                case 0: pageView(title: "置く", body: "光る置き場にドミノを置く。置ける数は階ごとに決まっている。", tick: -1, placed: [:])
                case 1: animatedPage
                default: pageView(title: "鳴らす・割らない",
                                  body: "鐘が鳴るたびに音が重なって旋律になる。花瓶まで倒すと失敗。広告なし・記録は端末の中だけ。",
                                  tick: 40, placed: Self.sample.solutionMap)
                }
            }
            .id(page)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            Spacer(minLength: 0)
            Button {
                if page < 2 {
                    withAnimation(Theme.settle) { page += 1 }
                } else {
                    app.finishOnboarding()
                }
            } label: {
                if page < 2 { Text("次へ") } else { Text("塔を登る") }
            }
            .buttonStyle(BrassButtonStyle())
            .accessibilityIdentifier("main.onboardNext")
        }
        .padding(20)
        .background(LinearGradient(colors: [Theme.skyTop, Theme.wall], startPoint: .top, endPoint: .center).ignoresSafeArea())
    }

    private var animatedPage: some View {
        TimelineView(.animation(paused: app.options.calm || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let loop = 7.0
            let tick = (app.options.calm || reduceMotion) ? 4.5 : (t.truncatingRemainder(dividingBy: loop) / Theme.tick) - 3
            pageView(title: "押す", body: "最初の 1 枚を押すと、連鎖が始まる。置き方がずれると、そこで止まる。",
                     tick: tick, placed: Self.sample.solutionMap)
        }
    }

    private func pageView(title: LocalizedStringKey, body: LocalizedStringKey, tick: Double, placed: [GridPoint: Piece]) -> some View {
        let result = tick >= 0 ? Chain.run(Self.sample, placed: placed) : nil
        return VStack(spacing: 16) {
            BoardCanvas(level: Self.sample, placed: placed, result: result, tick: tick)
                .aspectRatio(9.0 / 7.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous).strokeBorder(Theme.stone, lineWidth: 2))
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(Theme.title(30))
                    .foregroundStyle(Theme.brassLight)
                Text(body)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                ForEach([Piece.domino, .heavy, .spring], id: \.self) { piece in
                    VStack(spacing: 4) {
                        PieceIcon(piece: piece).frame(width: 22, height: 32)
                        Text(piece.name).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(piece.detail).font(.system(size: 10)).foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: Theme.radiusChip, style: .continuous).fill(Theme.stoneDeep))
                }
            }
        }
    }
}
