import Foundation

/// 連鎖の中のできごと。time は「こま」（1 こまで隣へ倒れる）
enum ChainEvent: Equatable, Sendable {
    case fall(GridPoint, dir: Int, time: Int, heavy: Bool)
    case ring(GridPoint, time: Int)
    case shatter(GridPoint, time: Int)
    case bounce(GridPoint, dir: Int, time: Int)
    /// 玉が転がる。path[i] に time + i こまで着く
    case roll(path: [GridPoint], time: Int)

    var time: Int {
        switch self {
        case .fall(_, _, let t, _), .ring(_, let t), .shatter(_, let t), .bounce(_, _, let t), .roll(_, let t): t
        }
    }

    /// できごとが終わるこま
    var endTime: Int {
        switch self {
        case .roll(let path, let t): t + max(path.count - 1, 0)
        default: time + 1
        }
    }
}

struct ChainResult: Equatable, Sendable {
    /// 鳴った順
    var rung: [GridPoint] = []
    var ringTimes: [GridPoint: Int] = [:]
    var broken: [GridPoint] = []
    var events: [ChainEvent] = []
    let bellCount: Int

    var allRung: Bool { rung.count == bellCount }
    var isWin: Bool { allRung && broken.isEmpty }
    var duration: Int { events.map(\.endTime).max() ?? 0 }
    var fallen: Set<GridPoint> {
        var out = Set<GridPoint>()
        for case .fall(let p, _, _, _) in events { out.insert(p) }
        return out
    }
}

/// 連鎖の決まり。scripts/levels/sim.py と同じ計算をする（面はそちらで作り、解けることを両方で確かめる）
enum Chain {
    static func run(_ level: Level, placed: [GridPoint: Piece]) -> ChainResult {
        var sim = Simulator(level: level, placed: placed, unknown: [])
        return sim.run() ?? ChainResult(bellCount: level.bells.count)
    }

    fileprivate enum Kind: Equatable {
        case out, empty, stone, start, domino, heavy, spring, bell, vase, ball
        var isObject: Bool { !(self == .out || self == .empty || self == .stone) }
    }

    fileprivate struct Simulator {
        let level: Level
        let placed: [GridPoint: Piece]
        let unknown: Set<GridPoint>
        var branchAt: GridPoint?
        var triggered = Set<GridPoint>()
        var movedBall = Set<GridPoint>()
        var queue: [(time: Int, seq: Int, point: GridPoint, dir: Int)] = []
        var seq = 0
        var result: ChainResult

        init(level: Level, placed: [GridPoint: Piece], unknown: Set<GridPoint>) {
            self.level = level
            self.placed = placed
            self.unknown = unknown
            self.result = ChainResult(bellCount: level.bells.count)
        }

        mutating func kind(_ x: Int, _ y: Int) -> Kind {
            let p = GridPoint(x, y)
            guard Level.inside(p) else { return .out }
            if unknown.contains(p) {
                if branchAt == nil { branchAt = p }
                return .empty
            }
            if let piece = placed[p] {
                switch piece {
                case .domino: return .domino
                case .heavy: return .heavy
                case .spring: return .spring
                }
            }
            if movedBall.contains(p) { return .empty }
            switch level.cell(p) {
            case .empty, .spot: return .empty
            case .stone: return .stone
            case .startLeft, .startRight: return .start
            case .domino: return .domino
            case .bell: return .bell
            case .vase: return .vase
            case .ball: return .ball
            case .spring: return .spring
            }
        }

        mutating func push(_ time: Int, _ x: Int, _ y: Int, _ dir: Int) {
            seq += 1
            queue.append((time, seq, GridPoint(x, y), dir))
        }

        mutating func popFirst() -> (time: Int, seq: Int, point: GridPoint, dir: Int)? {
            guard !queue.isEmpty else { return nil }
            var best = 0
            for i in 1..<queue.count where (queue[i].time, queue[i].seq) < (queue[best].time, queue[best].seq) {
                best = i
            }
            return queue.remove(at: best)
        }

        mutating func dominoFall(_ p: GridPoint, dir d: Int, time t: Int, heavy: Bool) {
            result.events.append(.fall(p, dir: d, time: t, heavy: heavy))
            let fx = p.x + d
            let k = kind(fx, p.y)
            if k.isObject {
                push(t + 1, fx, p.y, d)
            } else if k == .empty {
                if heavy && kind(fx + d, p.y).isObject {
                    push(t + 1, fx + d, p.y, d)
                } else if !level.isSupported(GridPoint(fx, p.y)) && kind(fx, p.y + 1).isObject {
                    push(t + 1, fx, p.y + 1, d)
                }
            }
        }

        mutating func roll(_ p: GridPoint, dir d: Int, time t: Int) {
            movedBall.insert(p)
            var cx = p.x, cy = p.y, tt = t
            var path = [p]
            for _ in 0..<40 {
                let below: Kind = cy + 1 < Level.height ? kind(cx, cy + 1) : .stone
                if below == .empty {
                    cy += 1; tt += 1
                    path.append(GridPoint(cx, cy))
                    continue
                }
                if below.isObject {
                    push(tt + 1, cx, cy + 1, d)
                    break
                }
                let k = kind(cx + d, cy)
                if k == .out || k == .stone { break }
                if k.isObject {
                    push(tt + 1, cx + d, cy, d)
                    break
                }
                cx += d; tt += 1
                path.append(GridPoint(cx, cy))
            }
            result.events.append(.roll(path: path, time: t))
        }

        /// 置き場をまだ決めていないマスに連鎖が届いたら nil（branchAt にそのマス）
        mutating func run() -> ChainResult? {
            for y in 0..<Level.height {
                for x in 0..<Level.width {
                    let c = level.cell(GridPoint(x, y))
                    if c == .startRight { push(0, x, y, 1) }
                    if c == .startLeft { push(0, x, y, -1) }
                }
            }
            while let next = popFirst() {
                let p = next.point, t = next.time, d = next.dir
                if triggered.contains(p) { continue }
                let k = kind(p.x, p.y)
                if branchAt != nil { return nil }
                guard k.isObject else { continue }
                triggered.insert(p)
                switch k {
                case .start:
                    dominoFall(p, dir: level.cell(p) == .startRight ? 1 : -1, time: t, heavy: false)
                case .domino:
                    dominoFall(p, dir: d, time: t, heavy: false)
                case .heavy:
                    dominoFall(p, dir: d, time: t, heavy: true)
                case .bell:
                    result.rung.append(p)
                    result.ringTimes[p] = t
                    result.events.append(.ring(p, time: t))
                    if kind(p.x + d, p.y).isObject { push(t + 1, p.x + d, p.y, d) }
                case .vase:
                    result.broken.append(p)
                    result.events.append(.shatter(p, time: t))
                case .spring:
                    result.events.append(.bounce(p, dir: d, time: t))
                    if kind(p.x + d, p.y - 1).isObject { push(t + 1, p.x + d, p.y - 1, d) }
                case .ball:
                    roll(p, dir: d, time: t)
                case .out, .empty, .stone:
                    break
                }
                if branchAt != nil { return nil }
            }
            return result
        }
    }
}

/// 解き手：連鎖が実際に調べた置き場だけを分けて探す
enum Solver {
    static func solutions(_ level: Level, limit: Int = 8) -> [[GridPoint: Piece]] {
        var found: [[GridPoint: Piece]] = []
        search(level, placed: [:], unknown: Set(level.spots), inventory: level.inventory, limit: limit, found: &found)
        return found
    }

    private static func search(_ level: Level, placed: [GridPoint: Piece], unknown: Set<GridPoint>,
                               inventory: [Piece: Int], limit: Int, found: inout [[GridPoint: Piece]]) {
        if found.count >= limit { return }
        var sim = Chain.Simulator(level: level, placed: placed, unknown: unknown)
        if let result = sim.run() {
            if result.isWin { found.append(placed) }
            return
        }
        guard let spot = sim.branchAt else { return }
        var rest = unknown
        rest.remove(spot)
        search(level, placed: placed, unknown: rest, inventory: inventory, limit: limit, found: &found)
        for piece in Piece.allCases where (inventory[piece] ?? 0) > 0 {
            var inv = inventory
            inv[piece, default: 0] -= 1
            var next = placed
            next[spot] = piece
            search(level, placed: next, unknown: rest, inventory: inv, limit: limit, found: &found)
        }
    }
}
