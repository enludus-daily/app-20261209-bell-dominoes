import SwiftUI

/// 塔の 1 階を横から描く。tick は連鎖の時刻（こま）。-1 なら押す前
struct BoardCanvas: View {
    let level: Level
    let placed: [GridPoint: Piece]
    let result: ChainResult?
    let tick: Double
    var highlightSpots = true
    var reduceMotion = false

    var body: some View {
        Canvas { context, size in
            let g = BoardGeometry(level: level, size: size)
            drawBackground(&context, g: g, size: size)
            drawStones(&context, g: g)
            drawSpots(&context, g: g)
            drawObjects(&context, g: g)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("塔の階。鐘 \(level.bells.count) 個、花瓶 \(level.vases.count) 個"))
    }

    // MARK: - 背景：暗い壁・アーチの窓と夕方の空・梁

    private func drawBackground(_ ctx: inout GraphicsContext, g: BoardGeometry, size: CGSize) {
        let full = CGRect(origin: .zero, size: size)
        ctx.fill(Path(full), with: .color(Theme.wall))
        // 壁の石積み（細い目地）
        let brickH = g.cell * 0.5
        var y: CGFloat = 0
        var row = 0
        var joints = Path()
        while y < size.height {
            joints.move(to: CGPoint(x: 0, y: y))
            joints.addLine(to: CGPoint(x: size.width, y: y))
            let offset = row % 2 == 0 ? 0 : g.cell * 0.5
            var x = offset
            while x < size.width {
                joints.move(to: CGPoint(x: x, y: y))
                joints.addLine(to: CGPoint(x: x, y: y + brickH))
                x += g.cell
            }
            y += brickH
            row += 1
        }
        ctx.stroke(joints, with: .color(Color.black.opacity(0.22)), lineWidth: 0.7)

        // アーチの窓
        let win = g.windowRect
        var arch = Path()
        arch.move(to: CGPoint(x: win.minX, y: win.maxY))
        arch.addLine(to: CGPoint(x: win.minX, y: win.minY + win.width / 2))
        arch.addArc(center: CGPoint(x: win.midX, y: win.minY + win.width / 2), radius: win.width / 2,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        arch.addLine(to: CGPoint(x: win.maxX, y: win.maxY))
        arch.closeSubpath()
        ctx.fill(arch, with: .linearGradient(Gradient(colors: [Theme.skyTop, Theme.skyMid, Theme.skyLow]),
                                             startPoint: CGPoint(x: win.midX, y: win.minY),
                                             endPoint: CGPoint(x: win.midX, y: win.maxY)))
        var inner = ctx
        inner.clip(to: arch)
        // 沈む日と遠くの屋根
        let sunR = win.width * 0.16
        inner.fill(Path(ellipseIn: CGRect(x: win.midX + win.width * 0.08 - sunR, y: win.maxY - win.height * 0.32 - sunR,
                                          width: sunR * 2, height: sunR * 2)),
                   with: .color(Theme.sun.opacity(0.9)))
        var roofs = Path()
        roofs.move(to: CGPoint(x: win.minX, y: win.maxY))
        let steps: [(CGFloat, CGFloat)] = [(0, 0.80), (0.12, 0.74), (0.2, 0.82), (0.3, 0.62), (0.34, 0.55), (0.38, 0.62),
                                           (0.5, 0.78), (0.62, 0.70), (0.72, 0.84), (0.82, 0.66), (0.9, 0.72), (1.0, 0.76)]
        for (fx, fy) in steps {
            roofs.addLine(to: CGPoint(x: win.minX + win.width * fx, y: win.minY + win.height * fy))
        }
        roofs.addLine(to: CGPoint(x: win.maxX, y: win.maxY))
        roofs.closeSubpath()
        inner.fill(roofs, with: .color(Theme.skyTop.opacity(0.85)))
        // 鐘が鳴ると鳩が窓を横切る
        if let result, tick >= 0 {
            for (i, bell) in result.rung.enumerated() {
                guard let t = result.ringTimes[bell] else { continue }
                let s = (tick - Double(t)) / 7
                guard s > 0, s < 1 else { continue }
                let bx = win.minX + win.width * CGFloat(s) * 1.2 - win.width * 0.1
                let by = win.minY + win.height * (0.35 + 0.08 * CGFloat(i % 3)) - CGFloat(s) * win.height * 0.15
                let flap = CGFloat(sin(tick * 3 + Double(i))) * g.cell * 0.06
                var bird = Path()
                bird.move(to: CGPoint(x: bx - g.cell * 0.14, y: by - flap))
                bird.addQuadCurve(to: CGPoint(x: bx, y: by), control: CGPoint(x: bx - g.cell * 0.07, y: by - g.cell * 0.08))
                bird.addQuadCurve(to: CGPoint(x: bx + g.cell * 0.14, y: by - flap), control: CGPoint(x: bx + g.cell * 0.07, y: by - g.cell * 0.08))
                inner.stroke(bird, with: .color(Theme.inkDark.opacity(0.75)), lineWidth: 1.4)
            }
        }
        ctx.stroke(arch, with: .color(Theme.stone), lineWidth: max(3, g.cell * 0.12))

        // 梁
        let beam = CGRect(x: 0, y: g.origin.y - g.cell * 0.32, width: size.width, height: g.cell * 0.28)
        if beam.minY > -g.cell {
            ctx.fill(Path(beam), with: .color(Theme.wood))
            ctx.fill(Path(CGRect(x: beam.minX, y: beam.minY, width: beam.width, height: 2)), with: .color(Theme.woodLight))
        }
    }

    // MARK: - 石

    private func drawStones(_ ctx: inout GraphicsContext, g: BoardGeometry) {
        for y in g.firstRow..<Level.height {
            for x in 0..<Level.width where level.cell(GridPoint(x, y)) == .stone {
                let r = g.rect(GridPoint(x, y))
                let block = Path(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), cornerRadius: g.cell * 0.08)
                let lit = (x + y) % 3 == 0 ? Theme.stoneLight : Theme.stone
                ctx.fill(block, with: .color(lit))
                ctx.fill(Path(CGRect(x: r.minX + 1, y: r.maxY - g.cell * 0.14, width: r.width - 2, height: g.cell * 0.13)),
                         with: .color(Theme.stoneShade))
                ctx.fill(Path(CGRect(x: r.minX + 1, y: r.minY + 1, width: r.width - 2, height: 2)), with: .color(Color.white.opacity(0.35)))
                var crack = Path()
                crack.move(to: CGPoint(x: r.midX + (x % 2 == 0 ? -1 : 1) * g.cell * 0.1, y: r.minY + 2))
                crack.addLine(to: CGPoint(x: r.midX + (x % 2 == 0 ? -1 : 1) * g.cell * 0.1, y: r.maxY - g.cell * 0.14))
                ctx.stroke(crack, with: .color(Theme.stoneShade.opacity(0.7)), lineWidth: 0.8)
            }
        }
    }

    // MARK: - 置き場

    private func drawSpots(_ ctx: inout GraphicsContext, g: BoardGeometry) {
        guard tick < 0 else { return }
        for p in level.spots where placed[p] == nil {
            let r = g.rect(p)
            let ghost = CGRect(x: r.midX - g.cell * 0.16, y: r.minY + g.cell * 0.1, width: g.cell * 0.32, height: g.cell * 0.88)
            let path = Path(roundedRect: ghost, cornerRadius: g.cell * 0.06)
            ctx.fill(path, with: .color(Theme.brass.opacity(highlightSpots ? 0.16 : 0.08)))
            ctx.stroke(path, with: .color(Theme.brassLight.opacity(highlightSpots ? 0.85 : 0.4)),
                       style: StrokeStyle(lineWidth: 1.3, dash: [3, 3]))
        }
    }

    // MARK: - 物

    private func drawObjects(_ ctx: inout GraphicsContext, g: BoardGeometry) {
        var falls: [GridPoint: (dir: Int, time: Int)] = [:]
        var rings: [GridPoint: Int] = [:]
        var shatters: [GridPoint: Int] = [:]
        var bounces: [GridPoint: (dir: Int, time: Int)] = [:]
        var rolls: [GridPoint: (path: [GridPoint], time: Int)] = [:]
        if let result, tick >= 0 {
            for e in result.events {
                switch e {
                case .fall(let p, let d, let t, _): falls[p] = (d, t)
                case .ring(let p, let t): rings[p] = t
                case .shatter(let p, let t): shatters[p] = t
                case .bounce(let p, let d, let t): bounces[p] = (d, t)
                case .roll(let path, let t): if let first = path.first { rolls[first] = (path, t) }
                }
            }
        }

        for y in g.firstRow..<Level.height {
            for x in 0..<Level.width {
                let p = GridPoint(x, y)
                let r = g.rect(p)
                let cell = level.cell(p)
                if let piece = placed[p] {
                    switch piece {
                    case .domino: drawDomino(&ctx, r, g: g, fall: falls[p], heavy: false, start: false)
                    case .heavy: drawDomino(&ctx, r, g: g, fall: falls[p], heavy: true, start: false)
                    case .spring: drawSpring(&ctx, r, g: g, bounce: bounces[p], player: true)
                    }
                    continue
                }
                switch cell {
                case .startLeft, .startRight:
                    drawDomino(&ctx, r, g: g, fall: falls[p], heavy: false, start: true,
                               startDir: cell == .startRight ? 1 : -1)
                case .domino: drawDomino(&ctx, r, g: g, fall: falls[p], heavy: false, start: false, fixed: true)
                case .bell: drawBell(&ctx, r, g: g, p: p, ringAt: rings[p])
                case .vase: drawVase(&ctx, r, g: g, shatterAt: shatters[p])
                case .spring: drawSpring(&ctx, r, g: g, bounce: bounces[p], player: false)
                case .ball: drawBall(&ctx, g: g, origin: p, roll: rolls[p])
                case .empty, .stone, .spot: break
                }
            }
        }
    }

    /// 倒れたあとの傾き：となりに物があればもたれる、石ならわずか、空きなら寝る
    private func restingAngle(at p: GridPoint, dir: Int) -> Double {
        let q = GridPoint(p.x + dir, p.y)
        guard Level.inside(q) else { return 12 }
        if placed[q] != nil { return 32 }
        switch level.cell(q) {
        case .stone: return 10
        case .empty, .spot: return 88
        case .vase, .bell: return 26
        default: return 32
        }
    }

    private func fallAngle(_ fall: (dir: Int, time: Int)?, at p: GridPoint) -> Double {
        guard let fall else { return 0 }
        let f = min(max(tick - Double(fall.time), 0), 1)
        let eased = f * f * (3 - 2 * f)
        return Double(fall.dir) * restingAngle(at: p, dir: fall.dir) * eased
    }

    private func drawDomino(_ ctx: inout GraphicsContext, _ r: CGRect, g: BoardGeometry, fall: (dir: Int, time: Int)?,
                            heavy: Bool, start: Bool, fixed: Bool = false, startDir: Int = 1) {
        let w = g.cell * (heavy ? 0.36 : 0.28)
        let h = g.cell * 0.92
        let p = g.point(at: CGPoint(x: r.midX, y: r.midY)) ?? GridPoint(0, 0)
        let angle = fallAngle(fall, at: p)
        let dir = fall?.dir ?? startDir
        let pivot = CGPoint(x: r.midX + CGFloat(dir) * w / 2, y: r.maxY)
        var c = ctx
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: .degrees(angle))
        let body = CGRect(x: -CGFloat(dir) * w / 2 - w / 2, y: -h, width: w, height: h)
        let shape = Path(roundedRect: body, cornerRadius: w * 0.18)
        c.fill(Path(roundedRect: body.offsetBy(dx: 1.5, dy: 1.5), cornerRadius: w * 0.18), with: .color(.black.opacity(0.3)))
        c.fill(shape, with: .color(heavy ? Theme.ebony : Theme.ivory))
        c.stroke(shape, with: .color(heavy ? Theme.brassDeep : Theme.ivoryShade), lineWidth: 1)
        // 真ん中の線と点
        let mid = body.minY + h / 2
        c.fill(Path(CGRect(x: body.minX + w * 0.15, y: mid - 0.6, width: w * 0.7, height: 1.2)),
               with: .color(heavy ? Theme.brass : Theme.pip.opacity(0.6)))
        let pipR = w * 0.11
        let pipColor = heavy ? Theme.brassLight : Theme.pip
        let pipRows: [CGFloat] = heavy ? [0.3, 0.7] : (fixed ? [0.25, 0.68, 0.82] : [0.18, 0.32, 0.62, 0.75, 0.88])
        for fy in pipRows {
            c.fill(Path(ellipseIn: CGRect(x: body.midX - pipR, y: body.minY + h * fy - pipR, width: pipR * 2, height: pipR * 2)),
                   with: .color(pipColor))
        }
        if heavy {
            c.fill(Path(CGRect(x: body.minX, y: body.minY + h * 0.08, width: w, height: 2)), with: .color(Theme.brass))
            c.fill(Path(CGRect(x: body.minX, y: body.maxY - h * 0.08 - 2, width: w, height: 2)), with: .color(Theme.brass))
        }
        if start {
            // 最初の 1 枚：真鍮の帽子と向きの矢印
            c.fill(Path(roundedRect: CGRect(x: body.minX - 1, y: body.minY - 1, width: w + 2, height: h * 0.16), cornerRadius: 2),
                   with: .color(Theme.brass))
        }
        if start && fall == nil && tick < 0 {
            var arrow = Path()
            let ay = r.minY + g.cell * 0.18
            let ax = r.midX + CGFloat(startDir) * g.cell * 0.3
            arrow.move(to: CGPoint(x: ax - CGFloat(startDir) * g.cell * 0.12, y: ay - g.cell * 0.1))
            arrow.addLine(to: CGPoint(x: ax, y: ay))
            arrow.addLine(to: CGPoint(x: ax - CGFloat(startDir) * g.cell * 0.12, y: ay + g.cell * 0.1))
            ctx.stroke(arrow, with: .color(Theme.brassLight), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }

    private func drawBell(_ ctx: inout GraphicsContext, _ r: CGRect, g: BoardGeometry, p: GridPoint, ringAt: Int?) {
        // 吊るす縄：上の石か、見えている上端まで
        var topY = g.origin.y - g.cell * 0.2
        var yy = p.y - 1
        while yy >= g.firstRow {
            if level.cell(GridPoint(p.x, yy)) != .empty { topY = g.rect(GridPoint(p.x, yy)).maxY; break }
            yy -= 1
        }
        var rope = Path()
        rope.move(to: CGPoint(x: r.midX, y: topY))
        rope.addLine(to: CGPoint(x: r.midX, y: r.minY + g.cell * 0.12))
        ctx.stroke(rope, with: .color(Theme.woodLight), lineWidth: 1.6)

        var swing = 0.0
        var glow = 0.0
        var rung = false
        if let ringAt {
            let s = tick - Double(ringAt)
            if s >= 0 {
                rung = true
                swing = reduceMotion ? 0 : sin(s * 2.4) * 20 * exp(-s * 0.35)
                glow = max(0, 1 - s / 4)
            }
        }
        if glow > 0 {
            let rad = g.cell * (0.5 + (1 - glow) * 0.9)
            let ring = Path(ellipseIn: CGRect(x: r.midX - rad, y: r.midY - rad, width: rad * 2, height: rad * 2))
            ctx.stroke(ring, with: .color(Theme.brassLight.opacity(glow * 0.9)), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: r.midX - g.cell * 0.55, y: r.midY - g.cell * 0.55, width: g.cell * 1.1, height: g.cell * 1.1)),
                     with: .radialGradient(Gradient(colors: [Theme.sun.opacity(0.55 * glow), .clear]),
                                           center: CGPoint(x: r.midX, y: r.midY), startRadius: 0, endRadius: g.cell * 0.55))
        }
        var c = ctx
        c.translateBy(x: r.midX, y: r.minY + g.cell * 0.12)
        c.rotate(by: .degrees(swing))
        let w = g.cell * 0.78, h = g.cell * 0.72
        var bell = Path()
        bell.move(to: CGPoint(x: -w * 0.18, y: 0))
        bell.addQuadCurve(to: CGPoint(x: -w * 0.34, y: h * 0.62), control: CGPoint(x: -w * 0.34, y: h * 0.12))
        bell.addQuadCurve(to: CGPoint(x: -w * 0.5, y: h * 0.86), control: CGPoint(x: -w * 0.36, y: h * 0.8))
        bell.addLine(to: CGPoint(x: w * 0.5, y: h * 0.86))
        bell.addQuadCurve(to: CGPoint(x: w * 0.34, y: h * 0.62), control: CGPoint(x: w * 0.36, y: h * 0.8))
        bell.addQuadCurve(to: CGPoint(x: w * 0.18, y: 0), control: CGPoint(x: w * 0.34, y: h * 0.12))
        bell.closeSubpath()
        c.fill(bell, with: .linearGradient(Gradient(colors: rung ? [Theme.sun, Theme.brassLight, Theme.brass] : [Theme.brassLight, Theme.brass, Theme.brassDeep]),
                                           startPoint: CGPoint(x: -w / 2, y: 0), endPoint: CGPoint(x: w / 2, y: h)))
        c.stroke(bell, with: .color(Theme.brassDeep), lineWidth: 1)
        c.fill(Path(CGRect(x: -w * 0.5, y: h * 0.78, width: w, height: h * 0.08)), with: .color(Theme.brassDeep.opacity(0.7)))
        c.fill(Path(ellipseIn: CGRect(x: -w * 0.08, y: h * 0.84, width: w * 0.16, height: w * 0.16)), with: .color(Theme.brassDeep))
    }

    private func drawVase(_ ctx: inout GraphicsContext, _ r: CGRect, g: BoardGeometry, shatterAt: Int?) {
        let w = g.cell * 0.56, h = g.cell * 0.82
        let base = CGPoint(x: r.midX, y: r.maxY)
        if let shatterAt, tick >= Double(shatterAt) {
            let s = min(1, (tick - Double(shatterAt)) / 2)
            let shards: [(CGFloat, CGFloat, Double)] = [(-0.9, -0.5, 30), (0.8, -0.7, -40), (-0.4, -1.0, 70), (0.5, -0.3, -20), (-1.1, -0.2, 50), (1.0, -0.4, -60)]
            for (i, sh) in shards.enumerated() {
                var c = ctx
                let dx = sh.0 * g.cell * 0.6 * CGFloat(s)
                let dy = sh.1 * g.cell * 0.5 * CGFloat(sin(.pi * s)) + g.cell * 0.05 * CGFloat(s)
                c.translateBy(x: base.x + dx, y: base.y - g.cell * 0.2 + dy)
                c.rotate(by: .degrees(sh.2 * s))
                var shard = Path()
                let k = g.cell * (0.12 + 0.03 * CGFloat(i % 3))
                shard.move(to: CGPoint(x: -k, y: 0))
                shard.addLine(to: CGPoint(x: 0, y: -k * 0.9))
                shard.addLine(to: CGPoint(x: k * 0.8, y: k * 0.3))
                shard.closeSubpath()
                c.fill(shard, with: .color(i % 2 == 0 ? Theme.porcelain : Theme.cobalt))
            }
            return
        }
        var vase = Path()
        vase.move(to: CGPoint(x: base.x - w * 0.22, y: base.y))
        vase.addQuadCurve(to: CGPoint(x: base.x - w * 0.5, y: base.y - h * 0.45), control: CGPoint(x: base.x - w * 0.55, y: base.y - h * 0.1))
        vase.addQuadCurve(to: CGPoint(x: base.x - w * 0.16, y: base.y - h * 0.86), control: CGPoint(x: base.x - w * 0.45, y: base.y - h * 0.75))
        vase.addLine(to: CGPoint(x: base.x - w * 0.24, y: base.y - h))
        vase.addLine(to: CGPoint(x: base.x + w * 0.24, y: base.y - h))
        vase.addLine(to: CGPoint(x: base.x + w * 0.16, y: base.y - h * 0.86))
        vase.addQuadCurve(to: CGPoint(x: base.x + w * 0.5, y: base.y - h * 0.45), control: CGPoint(x: base.x + w * 0.45, y: base.y - h * 0.75))
        vase.addQuadCurve(to: CGPoint(x: base.x + w * 0.22, y: base.y), control: CGPoint(x: base.x + w * 0.55, y: base.y - h * 0.1))
        vase.closeSubpath()
        ctx.fill(vase, with: .color(Theme.porcelain))
        var band = ctx
        band.clip(to: vase)
        band.fill(Path(CGRect(x: base.x - w, y: base.y - h * 0.55, width: w * 2, height: h * 0.14)), with: .color(Theme.cobalt))
        band.fill(Path(ellipseIn: CGRect(x: base.x - w * 0.12, y: base.y - h * 0.36, width: w * 0.24, height: w * 0.24)), with: .color(Theme.cobalt.opacity(0.8)))
        ctx.stroke(vase, with: .color(Theme.cobalt.opacity(0.6)), lineWidth: 1)
    }

    private func drawSpring(_ ctx: inout GraphicsContext, _ r: CGRect, g: BoardGeometry, bounce: (dir: Int, time: Int)?, player: Bool) {
        var squash: CGFloat = 1
        if let bounce {
            let f = tick - Double(bounce.time)
            if f >= 0 && f <= 1.2 { squash = 1 - 0.45 * CGFloat(sin(.pi * min(f, 1))) }
        }
        let baseH = g.cell * 0.14
        ctx.fill(Path(roundedRect: CGRect(x: r.minX + g.cell * 0.12, y: r.maxY - baseH, width: g.cell * 0.76, height: baseH), cornerRadius: 3),
                 with: .color(player ? Theme.woodLight : Theme.wood))
        let top = r.maxY - baseH - g.cell * 0.6 * squash
        var coil = Path()
        let turns = 5
        let bottom = r.maxY - baseH
        coil.move(to: CGPoint(x: r.midX - g.cell * 0.22, y: bottom))
        for i in 0..<turns {
            let y1 = bottom - (bottom - top) * (CGFloat(i) + 0.5) / CGFloat(turns)
            let y2 = bottom - (bottom - top) * (CGFloat(i) + 1) / CGFloat(turns)
            coil.addLine(to: CGPoint(x: r.midX + g.cell * 0.22, y: y1))
            coil.addLine(to: CGPoint(x: r.midX - g.cell * 0.22, y: y2))
        }
        ctx.stroke(coil, with: .color(Theme.brass), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        ctx.fill(Path(roundedRect: CGRect(x: r.midX - g.cell * 0.3, y: top - g.cell * 0.08, width: g.cell * 0.6, height: g.cell * 0.1), cornerRadius: 2),
                 with: .color(Theme.brassLight))
    }

    private func drawBall(_ ctx: inout GraphicsContext, g: BoardGeometry, origin: GridPoint, roll: (path: [GridPoint], time: Int)?) {
        var center = CGPoint(x: g.rect(origin).midX, y: g.rect(origin).maxY - g.cell * 0.26)
        if let roll, roll.path.count > 1 {
            let s = max(0, tick - Double(roll.time))
            let i = min(Int(s), roll.path.count - 1)
            let j = min(i + 1, roll.path.count - 1)
            let f = CGFloat(min(1, s - Double(i)))
            let a = g.rect(roll.path[i]), b = g.rect(roll.path[j])
            center = CGPoint(x: a.midX + (b.midX - a.midX) * f, y: a.maxY - g.cell * 0.26 + (b.maxY - a.maxY) * f)
        }
        let rad = g.cell * 0.26
        let rect = CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2)
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [Theme.inkSoft, Theme.stoneDeep, Theme.pip]),
                                                              center: CGPoint(x: center.x - rad * 0.35, y: center.y - rad * 0.35),
                                                              startRadius: 0, endRadius: rad * 1.3))
    }
}

/// マスの位置
struct BoardGeometry {
    let firstRow: Int
    let cell: CGFloat
    let origin: CGPoint

    init(level: Level, size: CGSize) {
        firstRow = level.firstVisibleRow
        let rows = CGFloat(Level.height - firstRow)
        let c = min(size.width / CGFloat(Level.width), size.height / rows)
        cell = c
        origin = CGPoint(x: (size.width - c * CGFloat(Level.width)) / 2, y: size.height - c * rows)
    }

    func rect(_ p: GridPoint) -> CGRect {
        CGRect(x: origin.x + CGFloat(p.x) * cell, y: origin.y + CGFloat(p.y - firstRow) * cell, width: cell, height: cell)
    }

    var windowRect: CGRect {
        let w = cell * 3.2
        return CGRect(x: origin.x + cell * 2.9, y: origin.y + cell * 0.05, width: w, height: cell * 3.4)
    }

    func point(at location: CGPoint) -> GridPoint? {
        let x = Int(floor((location.x - origin.x) / cell))
        let y = Int(floor((location.y - origin.y) / cell)) + firstRow
        let p = GridPoint(x, y)
        return Level.inside(p) && y >= firstRow ? p : nil
    }
}
