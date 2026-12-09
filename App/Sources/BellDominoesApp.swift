import SwiftUI

@main
struct BellDominoesApp: App {
    @State private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        Group {
            if let scene = app.options.screenshotScene {
                ScreenshotScene(name: scene)
            } else {
                NavigationStack(path: $app.path) {
                    HomeView()
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .play(let stage): PlayScreen(stage: stage)
                            }
                        }
                }
                .fullScreenCover(isPresented: $app.showOnboarding) {
                    OnboardingView()
                }
            }
        }
        .sheet(isPresented: $app.showPaywall) { PaywallView() }
        .sheet(isPresented: $app.showSettings) { SettingsView() }
        .task {
            await app.store.load()
            app.refreshTimbre()
        }
        .task {
            guard app.options.demo else { return }
            app.progress = SampleProgress.make(today: app.today)
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            app.open(.floor(1))
        }
    }
}

/// 遊ぶ画面の入れ物（面ごとに状態を作る）
struct PlayScreen: View {
    @Environment(AppModel.self) private var app
    @State private var model: PlayModel

    init(stage: Stage) {
        _model = State(initialValue: PlayModel(stage: stage))
    }

    var body: some View {
        PlayView(model: model)
            .task {
                guard app.options.demo else { return }
                // デモ：正解を 1 枚ずつ置いて、押して、鳴り終わりを見せる（15〜20 秒）
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                for s in model.level.solution {
                    model.selected = s.piece
                    withAnimation(Theme.press) { model.tap(s.point) }
                    try? await Task.sleep(nanoseconds: 700_000_000)
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
                model.push()
            }
    }
}

/// 撮影用の見本の記録
enum SampleProgress {
    static func make(today: Int) -> Progress {
        var p = Progress()
        p.onboarded = true
        for floor in 1...11 { p.floorStars[floor] = [3, 2, 3, 3, 1, 2, 3, 3, 2, 3, 3][floor - 1] }
        for back in 1...4 { p.dailyStars[today - back] = 3 }
        p.bellsRung = 41
        p.totalPushes = 19
        return p
    }
}

/// -screenshotScene <名前> で開く画面（CI の撮影）
struct ScreenshotScene: View {
    @Environment(AppModel.self) private var app
    let name: String
    @State private var model: PlayModel?
    @State private var ready = false

    static let sampleFloor = 12

    var body: some View {
        Group {
            if ready { content } else { Theme.wall }
        }
        .ignoresSafeArea(edges: [])
        .task { prepare() }
    }

    @ViewBuilder
    private var content: some View {
        switch name {
        case "onboarding":
            OnboardingView(startPage: 1)
        case "paywall":
            PaywallView()
        case "settings":
            SettingsView()
        case "play", "chain", "result", "fail", "daily":
            if let model { NavigationStack { PlayView(model: model) } }
        case "wide":
            if let model {
                WideFrame { NavigationStack { PlayView(model: model) } }
            }
        case "widehome":
            WideFrame { NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) } }
        default:
            NavigationStack { HomeView().toolbar(.hidden, for: .navigationBar) }
        }
    }

    private func prepare() {
        app.progress = SampleProgress.make(today: app.today)
        let stage: Stage = name == "daily" ? .daily(day: app.today) : .floor(Self.sampleFloor)
        let m = PlayModel(stage: stage)
        switch name {
        case "play", "daily":
            m.applySolution(count: max(1, m.level.solution.count - 1))
        case "wide":
            m.applySolution(count: max(1, m.level.solution.count - 1))
        case "chain":
            m.applySolution()
            let r = m.board.run()
            m.freeze(at: Double(r.duration) * 0.6)
        case "result":
            m.applySolution()
            m.showFinished()
        case "fail":
            // 重いドミノをふつうのドミノにすると、穴の花瓶に落ちる
            let wrong = m.level.solution.map { $0.piece == .heavy ? Placement(x: $0.x, y: $0.y, piece: .domino) : $0 }
            m.applySolution()
            m.replace(with: wrong)
            m.showFinished()
        default:
            break
        }
        model = m
        ready = true
    }
}

/// 広い画面（iPhone Duo の内側）の並びを、普通の画面に縮めて撮る
struct WideFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: 900, height: 640)
            let scale = proxy.size.width / size.width
            content()
                .environment(\.horizontalSizeClass, .regular)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: size.height * scale, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .background(Theme.wall.ignoresSafeArea())
    }
}
