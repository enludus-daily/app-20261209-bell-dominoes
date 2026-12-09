import SwiftUI

/// 1 面を遊ぶ画面。置く → 押す → 見る
struct PlayView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: PlayModel
    @State private var winCount = 0

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 12) {
                        header
                        board
                        melodyPanel
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 14) {
                        shelf
                        floorNotes
                        hintPanel
                        Spacer(minLength: 0)
                        controls
                    }
                    .frame(minWidth: 240, maxWidth: 320)
                }
                .padding(20)
            } else {
                VStack(spacing: 10) {
                    header
                    board
                    melodyPanel
                    shelf
                    floorNotes
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .safeAreaInset(edge: .bottom) {
                    controls
                        .padding(.horizontal, 14)
                        .padding(.bottom, 6)
                }
            }
        }
        .background(Theme.wall.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(trigger: model.placeCount) { _, _ in app.settings.haptics ? .selection : nil }
        .sensoryFeedback(trigger: model.ringCount) { _, new in app.settings.haptics && new > 0 ? .impact(weight: .medium) : nil }
        .sensoryFeedback(trigger: model.shatterCount) { _, new in app.settings.haptics && new > 0 ? .error : nil }
        .sensoryFeedback(trigger: winCount) { _, _ in app.settings.haptics ? .success : nil }
        .onAppear {
            model.onFinish = { [weak app = self.app, weak model = self.model] result in
                guard let app, let model else { return }
                app.record(model.stage, result: result, pushes: model.pushes)
                if result.isWin { winCount += 1 }
                if result.isWin, case .floor(let n) = model.stage, n == Tower.freeFloors, !app.isPro {
                    app.showPaywall = true
                }
            }
        }
    }

    // MARK: - 上

    private var title: Text {
        switch model.stage {
        case .floor(let n): Text("\(n) 階")
        case .daily: Text("今日の階")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                if !app.path.isEmpty { app.path.removeLast() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.stoneDeep))
            }
            .accessibilityLabel(Text("塔へ戻る"))
            .accessibilityIdentifier("main.back")
            VStack(alignment: .leading, spacing: 0) {
                title
                    .font(Theme.title(24))
                    .foregroundStyle(Theme.ink)
                Text("押した回数 \(model.pushes)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .monospacedDigit()
            }
            Spacer()
            bellCounter
        }
    }

    private var bellCounter: some View {
        let rung = model.phase == .arranging ? 0 : model.ringCount
        return HStack(spacing: 4) {
            Image(systemName: "bell.fill")
                .foregroundStyle(Theme.brass)
                .symbolEffect(.bounce, value: rung)
            Text("\(rung)/\(model.level.bells.count)")
                .font(Theme.number(20))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.stoneDeep))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("鳴った鐘 \(rung) / \(model.level.bells.count)"))
    }

    // MARK: - 盤

    private var aspect: CGFloat {
        CGFloat(Level.width) / CGFloat(Level.height - model.level.firstVisibleRow)
    }

    private var board: some View {
        TimelineView(.animation(paused: model.phase != .playing || model.frozenTick != nil)) { timeline in
            BoardCanvas(level: model.level, placed: model.board.placed, result: model.result,
                        tick: model.currentTick(at: timeline.date),
                        highlightSpots: model.board.remaining(model.selected) > 0,
                        reduceMotion: reduceMotion)
        }
        .aspectRatio(aspect, contentMode: .fit)
        .overlay { spotButtons }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous)
                .strokeBorder(Theme.stone.opacity(0.7), lineWidth: 2)
                .allowsHitTesting(false)
        }
        .modifier(Shake(amount: model.shatterCount > 0 && !reduceMotion ? 1 : 0))
        .animation(.linear(duration: 0.45), value: model.shatterCount)
    }

    private var spotButtons: some View {
        GeometryReader { proxy in
            let g = BoardGeometry(level: model.level, size: proxy.size)
            ForEach(model.level.spots, id: \.self) { p in
                let r = g.rect(p)
                Button {
                    withAnimation(Theme.press) { model.tap(p) }
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
                .accessibilityIdentifier("spot.\(p.x).\(p.y)")
                .accessibilityLabel(spotLabel(p))
                .disabled(model.phase != .arranging)
            }
        }
    }

    private func spotLabel(_ p: GridPoint) -> Text {
        switch model.board.placed[p] {
        case .domino: Text("置き場 \(p.x + 1)-\(Level.height - p.y)：ドミノ")
        case .heavy: Text("置き場 \(p.x + 1)-\(Level.height - p.y)：重いドミノ")
        case .spring: Text("置き場 \(p.x + 1)-\(Level.height - p.y)：ばね")
        case nil: Text("置き場 \(p.x + 1)-\(Level.height - p.y)：空き")
        }
    }

    // MARK: - 鐘の旋律

    private var melodyPanel: some View {
        let notes = Melody.notes(of: model.level)
        let rungList: [GridPoint] = model.phase == .arranging ? [] : Array((model.result?.rung ?? []).prefix(model.ringCount))
        let rungSet = Set(rungList)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("鐘の旋律")
                    .font(Theme.label)
                    .foregroundStyle(Theme.inkSoft)
                    .kerning(0.6)
                (model.level.vases.isEmpty ? Text("全部鳴らす") : Text("花瓶は倒さない"))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 4)
            StaffView(notes: notes, lit: model.level.bells.map { rungSet.contains($0) })
                .frame(height: 44)
                .frame(maxWidth: 220)
        }
        .stonePanel(padding: 10)
    }

    // MARK: - 棚

    private var shelf: some View {
        HStack(spacing: 8) {
            ForEach(Piece.allCases.filter { (model.level.inventory[$0] ?? 0) > 0 }, id: \.self) { piece in
                PieceChip(piece: piece, remaining: model.board.remaining(piece), selected: model.selected == piece) {
                    withAnimation(Theme.press) { model.selected = piece }
                }
                .accessibilityIdentifier("main.piece.\(piece.rawValue)")
                .disabled(model.phase != .arranging)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// この階の中身と、気をつけること（画面の下を空けない）
    private var floorNotes: some View {
        let lv = model.level
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                noteChip(icon: "bell.fill", Text("鐘 \(lv.bells.count)"))
                noteChip(icon: "drop.fill", Text("花瓶 \(lv.vases.count)"))
                noteChip(icon: "square.dashed", Text("置き場 \(lv.spots.count)"))
                noteChip(icon: "square.stack.3d.up.fill", Text("駒 \(lv.pieceCount)"))
            }
            ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "lightbulb.fill").font(.caption2).foregroundStyle(Theme.brass)
                    Text(tip)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stonePanel(padding: 12)
    }

    private func noteChip(icon: String, _ text: Text) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 10)).foregroundStyle(Theme.brass)
            text.font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(Capsule().fill(Theme.wall))
    }

    private var tips: [LocalizedStringKey] {
        let lv = model.level
        var out: [LocalizedStringKey] = []
        if (lv.inventory[.heavy] ?? 0) > 0 { out.append("ふつうのドミノは段の端から斜め下へ倒れる。穴をこえるなら重いドミノ") }
        if (lv.inventory[.spring] ?? 0) > 0 || lv.rows.joined().contains("^") { out.append("ばねは、倒れてきた向きの 1 段上を打つ") }
        if lv.rows.joined().contains("O") { out.append("玉は転がって段を落ち、最初に当たった物を倒す") }
        if !lv.vases.isEmpty { out.append("鐘は鳴ると、揺れでとなりも打つ。鐘のすぐ先に駒を置くと花瓶まで届くことがある") }
        out.append("駒は全部使う。置き場のいくつかは、おとり")
        out.append("高い所の鐘ほど高い音。鳴った順に旋律になる")
        return Array(out.prefix(3))
    }

    private var hintPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("遊び方")
                .font(Theme.label)
                .foregroundStyle(Theme.inkSoft)
            Text("光る置き場をタップして駒を置く。もう一度タップで外す。置けたら「押す」。")
                .font(Theme.caption)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stonePanel(padding: 12)
    }

    // MARK: - 下の操作（固定）

    @ViewBuilder
    private var controls: some View {
        if model.phase == .finished, let result = model.result {
            ResultPanel(stage: model.stage, result: result, pushes: model.pushes, level: model.level,
                        retry: { withAnimation(Theme.settle) { model.retry() } },
                        next: goNext)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            HStack(spacing: 10) {
                Button { withAnimation(Theme.press) { model.undo() } } label: {
                    Label("戻す", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(BrassButtonStyle(prominent: false))
                .accessibilityIdentifier("main.undo")
                .disabled(model.board.history.isEmpty || model.phase != .arranging)

                Button { withAnimation(Theme.press) { model.clearAll() } } label: {
                    Label("やり直す", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(BrassButtonStyle(prominent: false))
                .accessibilityIdentifier("main.reset")
                .disabled(model.phase != .arranging)

                Button { model.push() } label: {
                    Label("押す", systemImage: "hand.point.right.fill")
                }
                .buttonStyle(BrassButtonStyle())
                .accessibilityIdentifier("main.push")
                .disabled(model.phase != .arranging)
            }
            .labelStyle(.titleAndIcon)
        }
    }

    private func goNext() {
        guard let next = app.next(after: model.stage) else {
            app.path.removeAll()
            return
        }
        app.replaceTop(with: next)
    }
}

/// 棚の駒の札
struct PieceChip: View {
    let piece: Piece
    let remaining: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                PieceIcon(piece: piece)
                    .frame(width: 24, height: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(piece.name)
                        .font(Theme.caption)
                        .foregroundStyle(selected ? Theme.inkDark : Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("× \(max(remaining, 0))")
                        .font(Theme.number(17))
                        .foregroundStyle(selected ? Theme.inkDark : Theme.ink)
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                    .fill(selected ? Theme.brassLight : Theme.stoneDeep)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                            .strokeBorder(selected ? Theme.brassDeep : Theme.stone.opacity(0.5), lineWidth: selected ? 2 : 1)
                    }
                    .allowsHitTesting(false)
            }
            .opacity(remaining == 0 && !selected ? 0.55 : 1)
            .scaleEffect(selected ? 1.03 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(piece.name) + Text(" ") + Text("残り \(remaining)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension Piece {
    var name: LocalizedStringKey {
        switch self {
        case .domino: "ドミノ"
        case .heavy: "重いドミノ"
        case .spring: "ばね"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .domino: "となりの 1 マスを倒す"
        case .heavy: "空きを 1 マスこえて届く"
        case .spring: "1 段上のマスを打つ"
        }
    }
}

/// 駒の小さな絵（棚・案内）
struct PieceIcon: View {
    let piece: Piece
    var body: some View {
        Canvas { ctx, size in
            let r = CGRect(origin: .zero, size: size)
            switch piece {
            case .domino, .heavy:
                let heavy = piece == .heavy
                let w = size.width * (heavy ? 0.8 : 0.62)
                let body = CGRect(x: r.midX - w / 2, y: 1, width: w, height: size.height - 2)
                let shape = Path(roundedRect: body, cornerRadius: w * 0.18)
                ctx.fill(shape, with: .color(heavy ? Theme.ebony : Theme.ivory))
                ctx.stroke(shape, with: .color(heavy ? Theme.brass : Theme.ivoryShade), lineWidth: 1)
                ctx.fill(Path(CGRect(x: body.minX + 2, y: body.midY - 0.5, width: w - 4, height: 1)), with: .color(heavy ? Theme.brass : Theme.pip.opacity(0.5)))
                for fy in [0.25, 0.75] as [CGFloat] {
                    let pr = w * 0.12
                    ctx.fill(Path(ellipseIn: CGRect(x: body.midX - pr, y: body.minY + body.height * fy - pr, width: pr * 2, height: pr * 2)),
                             with: .color(heavy ? Theme.brassLight : Theme.pip))
                }
            case .spring:
                var coil = Path()
                let bottom = size.height - 4
                coil.move(to: CGPoint(x: r.midX - size.width * 0.35, y: bottom))
                for i in 0..<4 {
                    let y1 = bottom - (bottom - 6) * (CGFloat(i) + 0.5) / 4
                    let y2 = bottom - (bottom - 6) * (CGFloat(i) + 1) / 4
                    coil.addLine(to: CGPoint(x: r.midX + size.width * 0.35, y: y1))
                    coil.addLine(to: CGPoint(x: r.midX - size.width * 0.35, y: y2))
                }
                ctx.stroke(coil, with: .color(Theme.brass), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: bottom, width: size.width, height: 4), cornerRadius: 1), with: .color(Theme.woodLight))
                ctx.fill(Path(roundedRect: CGRect(x: 1, y: 2, width: size.width - 2, height: 4), cornerRadius: 1), with: .color(Theme.brassLight))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 五線に鐘の音を並べる（鳴った鐘は光る）
struct StaffView: View {
    let notes: [Int]
    let lit: [Bool]

    var body: some View {
        Canvas { ctx, size in
            let gap = size.height / 6
            var lines = Path()
            for i in 1...5 {
                let y = gap * CGFloat(i)
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.stroke(lines, with: .color(Theme.stone.opacity(0.45)), lineWidth: 0.7)
            guard !notes.isEmpty else { return }
            let step = size.width / CGFloat(notes.count + 1)
            for (i, n) in notes.enumerated() {
                let x = step * CGFloat(i + 1)
                let y = size.height - gap * 0.5 - CGFloat(n) * gap * 0.62
                let on = i < lit.count && lit[i]
                let r = gap * 0.75
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.8, width: r * 2, height: r * 1.6)),
                         with: .color(on ? Theme.brassLight : Theme.stoneShade.opacity(0.7)))
                if on {
                    ctx.stroke(Path(ellipseIn: CGRect(x: x - r * 1.7, y: y - r * 1.5, width: r * 3.4, height: r * 3)),
                               with: .color(Theme.brassLight.opacity(0.5)), lineWidth: 1)
                }
                var stem = Path()
                stem.move(to: CGPoint(x: x + r, y: y))
                stem.addLine(to: CGPoint(x: x + r, y: y - gap * 2.2))
                ctx.stroke(stem, with: .color(on ? Theme.brassLight : Theme.stoneShade.opacity(0.7)), lineWidth: 1.2)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("鐘 \(notes.count) 個のうち \(lit.filter { $0 }.count) 個が鳴った"))
    }
}

/// 花瓶が割れたときの横揺れ（減衰）
struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = sin(amount * .pi * 6) * 8 * (1 - amount)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}
