import SwiftUI

/// 塔の地図（ホーム）。下から上へ登る
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 12) {
                        header
                        towerScroll
                            .frame(maxWidth: 440)
                    }
                    VStack(spacing: 14) {
                        dailyCard
                        statsRow
                        Spacer(minLength: 0)
                        mainButtons
                    }
                    .frame(minWidth: 260, maxWidth: 340)
                }
                .padding(20)
            } else {
                VStack(spacing: 12) {
                    header
                    dailyCard
                    statsRow
                    towerScroll
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .safeAreaInset(edge: .bottom) {
                    mainButtons
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                        .background(Theme.wall.opacity(0.92).ignoresSafeArea())
                }
            }
        }
        .background(background.ignoresSafeArea())
    }

    private var background: some View {
        LinearGradient(colors: [Theme.skyTop, Theme.wall, Theme.wall], startPoint: .top, endPoint: .center)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("鐘の塔ドミノ")
                    .font(Theme.title(28))
                    .foregroundStyle(Theme.ink)
                    .kerning(-0.5)
                Text("連鎖で、塔の鐘を全部鳴らせ")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Button { app.showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.stoneDeep))
            }
            .accessibilityLabel(Text("設定"))
            .accessibilityIdentifier("main.settings")
        }
    }

    // MARK: - 今日の階

    private var dailyCard: some View {
        let today = app.today
        let stars = app.progress.dailyStars[today]
        let streak = app.progress.streak(today: today)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("今日の階")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.brassLight)
                Text(Date.now, format: .dateTime.month().day())
                    .font(Theme.label)
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.brass)
                    Text("続けて \(streak) 日")
                        .font(Theme.label)
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                }
            }
            HStack(spacing: 6) {
                ForEach((0..<7).reversed(), id: \.self) { back in
                    let day = today - back
                    let s = app.progress.dailyStars[day]
                    Button { app.open(.daily(day: day)) } label: {
                        VStack(spacing: 2) {
                            Image(systemName: s != nil ? "bell.fill" : (back == 0 ? "bell" : "bell.slash"))
                                .font(.system(size: 14))
                                .foregroundStyle(s != nil ? Theme.brass : (back == 0 ? Theme.brassLight : Theme.stoneShade))
                            Text(dayLabel(back))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.inkSoft)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusChip, style: .continuous)
                            .fill(back == 0 ? Theme.wall : Theme.wall.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(back == 0 ? Text("今日の階") : Text("\(back) 日前の階"))
                    .accessibilityIdentifier("daily.\(back)")
                }
            }
            if let stars {
                Text("今日は鳴らした・星 \(stars)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.good)
            } else {
                Text("全員に同じ 1 階。日付が変わると新しい階になる")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .stonePanel(padding: 14)
    }

    private func dayLabel(_ back: Int) -> LocalizedStringKey {
        back == 0 ? "今日" : "\(back)日前"
    }

    private var statsRow: some View {
        HStack(spacing: 8) {
            stat(value: app.progress.clearedFloors, label: "登った階", icon: "building.columns.fill")
            stat(value: app.progress.bellsRung, label: "鳴らした鐘", icon: "bell.fill")
            stat(value: app.progress.totalStars, label: "星", icon: "star.fill")
        }
    }

    private func stat(value: Int, label: LocalizedStringKey, icon: String) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption).foregroundStyle(Theme.brass)
                Text("\(value)")
                    .font(Theme.number(20))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
            }
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.inkSoft)
                .kerning(0.4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: Theme.radiusChip, style: .continuous).fill(Theme.stoneDeep))
    }

    // MARK: - 塔

    private var towerScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TowerRoof()
                        .frame(height: 120)
                    LazyVStack(spacing: 6) {
                        ForEach(rows, id: \.self) { row in
                            HStack(spacing: 6) {
                                ForEach(row, id: \.self) { floor in
                                    FloorTile(floor: floor,
                                              stars: app.progress.floorStars[floor],
                                              gate: app.gate(.floor(floor)),
                                              current: floor == app.progress.nextFloor) {
                                        app.open(.floor(floor))
                                    }
                                    .id(floor)
                                }
                            }
                            if row.first == Tower.freeFloors + 1 {
                                proDivider
                            }
                        }
                    }
                    .padding(10)
                    .background(TowerWall())
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.bottom)
            .task {
                // 塔ができあがってから、いま登る階まで動かす
                try? await Task.sleep(nanoseconds: 150_000_000)
                proxy.scrollTo(app.progress.nextFloor, anchor: .center)
            }
        }
    }

    /// 4 部屋ずつ、上の階から並べる
    private var rows: [[Int]] {
        let total = Tower.totalFloors
        return stride(from: total, to: 0, by: -4).map { top in
            Array(stride(from: max(top - 3, 1), through: top, by: 1))
        }
    }

    private var proDivider: some View {
        HStack(spacing: 6) {
            Rectangle().fill(Theme.brass.opacity(0.6)).frame(height: 1)
            Text("ここから上は Pro")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.brassLight)
                .fixedSize()
            Rectangle().fill(Theme.brass.opacity(0.6)).frame(height: 1)
        }
        .padding(.vertical, 4)
    }

    private var climbFloor: Int { min(app.progress.nextFloor, Tower.totalFloors) }

    private var mainButtons: some View {
        HStack(spacing: 10) {
            Button { app.open(app.todayStage) } label: {
                Label("今日の階", systemImage: "sun.horizon.fill")
            }
            .buttonStyle(BrassButtonStyle(prominent: false))
            .accessibilityIdentifier("main.daily")
            Button { app.open(.floor(climbFloor)) } label: {
                Label("\(climbFloor) 階を登る", systemImage: "arrow.up.circle.fill")
            }
            .buttonStyle(BrassButtonStyle())
            .accessibilityIdentifier("main.continue")
        }
    }
}

/// 塔の 1 部屋（アーチの窓）
struct FloorTile: View {
    let floor: Int
    let stars: Int?
    let gate: Access.Gate
    let current: Bool
    let action: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text("\(floor)")
                    .font(Theme.number(17))
                    .foregroundStyle(stars != nil ? Theme.inkDark : Theme.ink)
                if let stars {
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star")
                                .font(.system(size: 7))
                                .foregroundStyle(Theme.brassDeep)
                        }
                    }
                } else if gate == .locked || gate == .trial {
                    Image(systemName: gate == .trial ? "gift.fill" : "lock.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.brassLight)
                } else {
                    Image(systemName: "bell")
                        .font(.system(size: 9))
                        .foregroundStyle(current ? Theme.brassLight : Theme.stoneShade)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                ArchShape()
                    .fill(stars != nil
                          ? AnyShapeStyle(LinearGradient(colors: [Theme.sun, Theme.brass], startPoint: .top, endPoint: .bottom))
                          : AnyShapeStyle(Theme.wall))
                    .overlay {
                        ArchShape().stroke(current ? Theme.brassLight : Theme.stoneShade.opacity(0.7), lineWidth: current ? 2 : 1)
                    }
                    .allowsHitTesting(false)
            }
            .opacity(gate == .notYet ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(gate == .notYet)
        .accessibilityLabel(label)
        .accessibilityIdentifier("floor.\(floor)")
    }

    private var label: Text {
        if let stars { return Text("\(floor) 階、星 \(stars)") }
        switch gate {
        case .locked: return Text("\(floor) 階、Pro")
        case .trial: return Text("\(floor) 階、1 回だけ試せる")
        case .notYet: return Text("\(floor) 階、まだ登れない")
        case .open: return Text("\(floor) 階")
        }
    }
}

struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(rect.width / 2, rect.height * 0.4)
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: rect.width / 2,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// 塔の屋根と大きな鐘
struct TowerRoof: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            var roof = Path()
            roof.move(to: CGPoint(x: w * 0.5, y: 0))
            roof.addLine(to: CGPoint(x: w * 0.97, y: size.height * 0.72))
            roof.addLine(to: CGPoint(x: w * 0.03, y: size.height * 0.72))
            roof.closeSubpath()
            ctx.fill(roof, with: .linearGradient(Gradient(colors: [Theme.cobalt.opacity(0.9), Theme.skyTop]),
                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            ctx.stroke(roof, with: .color(Theme.brassDeep), lineWidth: 1)
            // 鐘の窓
            let win = CGRect(x: w * 0.42, y: size.height * 0.34, width: w * 0.16, height: size.height * 0.36)
            ctx.fill(ArchShape().path(in: win), with: .color(Theme.wall))
            var bell = Path()
            let bw = win.width * 0.7, bx = win.midX, by = win.minY + win.height * 0.3
            bell.move(to: CGPoint(x: bx - bw * 0.2, y: by))
            bell.addQuadCurve(to: CGPoint(x: bx - bw * 0.5, y: by + bw * 0.75), control: CGPoint(x: bx - bw * 0.4, y: by + bw * 0.2))
            bell.addLine(to: CGPoint(x: bx + bw * 0.5, y: by + bw * 0.75))
            bell.addQuadCurve(to: CGPoint(x: bx + bw * 0.2, y: by), control: CGPoint(x: bx + bw * 0.4, y: by + bw * 0.2))
            bell.closeSubpath()
            ctx.fill(bell, with: .color(Theme.brass))
            // 軒
            ctx.fill(Path(CGRect(x: 0, y: size.height * 0.72, width: w, height: size.height * 0.1)), with: .color(Theme.stone))
            ctx.fill(Path(CGRect(x: 0, y: size.height * 0.82, width: w, height: size.height * 0.18)), with: .color(Theme.stoneShade))
        }
        .accessibilityHidden(true)
    }
}

/// 塔の壁（部屋の後ろ）
struct TowerWall: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.stoneShade))
            var joints = Path()
            let h: CGFloat = 16
            var y: CGFloat = 0
            var row = 0
            while y < size.height {
                joints.move(to: CGPoint(x: 0, y: y))
                joints.addLine(to: CGPoint(x: size.width, y: y))
                var x: CGFloat = row % 2 == 0 ? 0 : 18
                while x < size.width {
                    joints.move(to: CGPoint(x: x, y: y))
                    joints.addLine(to: CGPoint(x: x, y: y + h))
                    x += 36
                }
                y += h
                row += 1
            }
            ctx.stroke(joints, with: .color(Theme.stoneDeep.opacity(0.35)), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }
}
