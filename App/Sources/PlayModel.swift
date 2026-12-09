import Foundation
import Observation

/// 置き方（画面から切り離した決まり。テストする）
struct Board: Equatable, Sendable {
    let level: Level
    private(set) var placed: [GridPoint: Piece] = [:]
    private(set) var history: [GridPoint] = []

    init(level: Level) { self.level = level }

    static func == (a: Board, b: Board) -> Bool { a.placed == b.placed && a.history == b.history && a.level.rows == b.level.rows }

    func remaining(_ piece: Piece) -> Int {
        (level.inventory[piece] ?? 0) - placed.values.filter { $0 == piece }.count
    }

    var usedAll: Bool { Piece.allCases.allSatisfy { remaining($0) == 0 } }

    func canPlace(_ piece: Piece, at p: GridPoint) -> Bool {
        level.cell(p) == .spot && placed[p] == nil && remaining(piece) > 0
    }

    enum TapResult: Equatable { case placed, removed, none }

    /// 置き場をタップ：空きなら選んだ駒を置く、置いてあれば外す
    mutating func tap(_ p: GridPoint, with piece: Piece) -> TapResult {
        if placed[p] != nil {
            placed[p] = nil
            history.removeAll { $0 == p }
            return .removed
        }
        guard canPlace(piece, at: p) else { return .none }
        placed[p] = piece
        history.append(p)
        return .placed
    }

    mutating func undo() {
        guard let last = history.popLast() else { return }
        placed[last] = nil
    }

    mutating func clear() {
        placed = [:]
        history = []
    }

    mutating func apply(_ solution: [Placement]) {
        clear()
        for s in solution {
            placed[s.point] = s.piece
            history.append(s.point)
        }
    }

    func run() -> ChainResult { Chain.run(level, placed: placed) }
}

/// 1 面を遊ぶ間の状態
@MainActor
@Observable
final class PlayModel {
    enum Phase: Equatable { case arranging, playing, finished }

    let stage: Stage
    private(set) var board: Board
    var selected: Piece = .domino
    private(set) var phase: Phase = .arranging
    private(set) var result: ChainResult?
    private(set) var startDate: Date?
    private(set) var pushes = 0
    /// 再生中に鳴った鐘の数（振動のきっかけ）
    private(set) var ringCount = 0
    private(set) var shatterCount = 0
    private(set) var placeCount = 0
    /// 止まった絵の時刻（撮影用）。nil なら時計で動かす
    var frozenTick: Double?
    @ObservationIgnored private var playback: Task<Void, Never>?
    @ObservationIgnored var onFinish: ((ChainResult) -> Void)?

    init(stage: Stage) {
        self.stage = stage
        self.board = Board(level: stage.level)
        if (board.level.inventory[.domino] ?? 0) == 0 {
            selected = Piece.allCases.first { (board.level.inventory[$0] ?? 0) > 0 } ?? .domino
        }
    }

    var level: Level { board.level }

    func tap(_ p: GridPoint) {
        guard phase == .arranging else { return }
        switch board.tap(p, with: selected) {
        case .placed:
            placeCount += 1
            SoundBank.shared.place()
            if board.remaining(selected) == 0,
               let next = Piece.allCases.first(where: { board.remaining($0) > 0 }) {
                selected = next
            }
        case .removed:
            placeCount += 1
        case .none:
            break
        }
    }

    func undo() {
        guard phase == .arranging else { return }
        board.undo()
    }

    /// 置いた駒を残して、倒れた駒を起こす
    func retry() {
        playback?.cancel()
        phase = .arranging
        result = nil
        startDate = nil
        frozenTick = nil
    }

    func clearAll() {
        retry()
        board.clear()
    }

    func replace(with placements: [Placement]) {
        board.apply(placements)
    }

    func applySolution(count: Int? = nil) {
        let sol = count.map { Array(level.solution.prefix($0)) } ?? level.solution
        board.apply(sol)
    }

    /// 押す：連鎖を計算して、時間に合わせて音と振動を鳴らす
    func push(animated: Bool = true) {
        guard phase == .arranging else { return }
        let r = board.run()
        result = r
        pushes += 1
        phase = .playing
        startDate = Date()
        ringCount = 0
        shatterCount = 0
        guard animated else {
            ringCount = r.rung.count
            shatterCount = r.broken.count
            finish(r)
            return
        }
        let level = self.level
        playback = Task { [weak self] in
            var cues: [(Double, ChainEvent)] = r.events.map { (Double($0.time) * Theme.tick, $0) }
            cues.sort { $0.0 < $1.0 }
            let start = Date()
            for (at, event) in cues {
                let wait = at - Date().timeIntervalSince(start)
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
                if Task.isCancelled { return }
                self?.cue(event, level: level)
            }
            let end = Double(r.duration + 3) * Theme.tick
            let rest = end - Date().timeIntervalSince(start)
            if rest > 0 { try? await Task.sleep(nanoseconds: UInt64(rest * 1_000_000_000)) }
            if Task.isCancelled { return }
            self?.finish(r)
        }
    }

    private func cue(_ event: ChainEvent, level: Level) {
        let sound = SoundBank.shared
        switch event {
        case .fall(_, _, _, let heavy): sound.clack(heavy: heavy)
        case .ring(let p, _):
            ringCount += 1
            sound.bell(Melody.frequency(for: p, in: level))
        case .shatter:
            shatterCount += 1
            sound.shatter()
        case .bounce: sound.boing()
        case .roll: sound.roll()
        }
    }

    private func finish(_ r: ChainResult) {
        phase = .finished
        onFinish?(r)
    }

    /// 撮影・デモ用：結果まで一気に進める
    func showFinished() {
        push(animated: false)
    }

    /// 今の再生の時刻（こま）
    func currentTick(at date: Date) -> Double {
        if let frozenTick { return frozenTick }
        guard let startDate else { return phase == .finished ? 1_000 : -1 }
        if phase == .finished { return 1_000 }
        return date.timeIntervalSince(startDate) / Theme.tick
    }

    func freeze(at tick: Double) {
        if result == nil {
            let r = board.run()
            result = r
            phase = .playing
            ringCount = r.rung.filter { (r.ringTimes[$0] ?? 0) <= Int(tick) }.count
        }
        frozenTick = tick
    }
}
