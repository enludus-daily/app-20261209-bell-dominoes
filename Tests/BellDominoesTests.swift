import Foundation
import Testing
@testable import BellDominoes

/// 決まった乱数（テストを毎回同じにする）
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private func level(_ rows: [String], domino: Int = 0, heavy: Int = 0, spring: Int = 0) -> Level {
    // 7 段にそろえる（上を空きで埋める）
    let padded = Array(repeating: ".........", count: Level.height - rows.count) + rows
    return Level(rows: padded, domino: domino, heavy: heavy, spring: spring, solution: [])
}

struct ChainRuleTests {
    @Test func startTopplesTheNeighbourAndRingsTheBell() {
        let lv = level(["SDB......", "#########"])
        let r = Chain.run(lv, placed: [:])
        #expect(r.isWin)
        #expect(r.ringTimes[GridPoint(2, 5)] == 2)
    }

    @Test func aGapStopsTheChain() {
        let lv = level(["So.B.....", "#########"], domino: 1)
        #expect(!Chain.run(lv, placed: [:]).allRung)
        #expect(Chain.run(lv, placed: [GridPoint(1, 5): .domino]).allRung == false)  // まだ 1 マス空く
    }

    @Test func aBellPassesTheChainOn() {
        let lv = level(["SBoB.....", "#########"], domino: 1)
        #expect(Chain.run(lv, placed: [GridPoint(2, 5): .domino]).isWin)
    }

    @Test func aNormalDominoFallsIntoThePitAndBreaksTheVase() {
        // 1 段目の端から落ちると、斜め下の花瓶を倒す
        let lv = level(["So.B.....", "##V##....", "#########"], domino: 1, heavy: 1)
        let normal = Chain.run(lv, placed: [GridPoint(1, 4): .domino])
        #expect(normal.broken == [GridPoint(2, 5)])
        #expect(!normal.isWin)
        let heavy = Chain.run(lv, placed: [GridPoint(1, 4): .heavy])
        #expect(heavy.isWin)
        #expect(heavy.broken.isEmpty)
    }

    @Test func aSpringHitsOneStepUp() {
        let lv = level(["...B.....", "So^#.....", "#########"], domino: 1)
        #expect(Chain.run(lv, placed: [GridPoint(1, 5): .domino]).isWin)
    }

    @Test func aBallRollsAcrossAndFallsDown() {
        let lv = level(["SO.......", "##.......", "##B......", "#########"])
        let r = Chain.run(lv, placed: [:])
        #expect(r.isWin)
        #expect(r.events.contains { if case .roll(let path, _) = $0 { return path.count >= 3 } else { return false } })
    }

    @Test func nothingFallsTwice() {
        let lv = level(["SDDB.....", "#########"])
        let r = Chain.run(lv, placed: [:])
        #expect(r.fallen.count == 3)
        #expect(r.rung.count == 1)
    }
}

struct LevelDataTests {
    static var all: [Level] { LevelData.tower + LevelData.daily }

    @Test func thereAreEnoughFloors() {
        #expect(LevelData.tower.count == 100)
        #expect(LevelData.daily.count >= 60)
        #expect(Tower.freeFloors == 40)
    }

    @Test func everyLevelHasTheRightShape() {
        for lv in Self.all {
            #expect(lv.rows.count == Level.height)
            #expect(lv.rows.allSatisfy { $0.count == Level.width })
            #expect((2...4).contains(lv.bells.count))
            #expect((3...8).contains(lv.pieceCount))
            #expect(lv.spots.count >= lv.pieceCount + 3, "置き場が駒の数 + 3 より少ない")
        }
    }

    /// うれしい：すべての面に解がある（決まりと同じ計算で確かめる）
    @Test func everyStoredSolutionRingsEveryBell() {
        for (i, lv) in Self.all.enumerated() {
            let r = Chain.run(lv, placed: lv.solutionMap)
            #expect(r.isWin, "面 \(i) の解で鐘が鳴りきらない")
            for s in lv.solution { #expect(lv.cell(s.point) == .spot) }
            for piece in Piece.allCases {
                #expect(lv.solution.filter { $0.piece == piece }.count <= (lv.inventory[piece] ?? 0))
            }
        }
    }

    /// 解き手でも解け、どの解も駒を全部使う（置く数に意味がある）
    @Test func theSolverAgreesAndEverySolutionUsesAllPieces() {
        for (i, lv) in Self.all.enumerated() {
            let sols = Solver.solutions(lv, limit: 6)
            #expect(!sols.isEmpty, "面 \(i) が解けない")
            #expect(sols.count <= 2, "面 \(i) の解が多すぎる")
            for s in sols { #expect(s.count == lv.pieceCount, "面 \(i) に駒を余らせても解ける置き方がある") }
        }
    }

    @Test func noLevelIsSolvedWithoutPlacingAnything() {
        for lv in Self.all { #expect(!Chain.run(lv, placed: [:]).isWin) }
    }

    /// 惜しい：正解の駒を 1 マスずらすと、半分以上の面で鐘が鳴りきらない
    @Test func shiftingOnePieceByOneCellUsuallyFails() {
        var levelsMostlyFailing = 0
        for lv in Self.all {
            let sol = lv.solutionMap
            var variants = 0, fails = 0
            for (p, piece) in sol {
                for dx in [-1, 1] {
                    let q = GridPoint(p.x + dx, p.y)
                    guard lv.cell(q) == .spot, sol[q] == nil else { continue }
                    var moved = sol
                    moved[p] = nil
                    moved[q] = piece
                    variants += 1
                    if !Chain.run(lv, placed: moved).isWin { fails += 1 }
                }
            }
            if variants == 0 || Double(fails) / Double(variants) >= 0.5 { levelsMostlyFailing += 1 }
        }
        #expect(Double(levelsMostlyFailing) / Double(Self.all.count) >= 0.5)
    }

    /// 怖い：でたらめに置くと、全部鳴るのは 5% 未満、花瓶を倒すのは 3〜5 割
    @Test func randomPlacementRarelyWinsAndOftenBreaksAVase() {
        var rng = SplitMix64(state: 2026_12_09)
        var trials = 0, wins = 0, vases = 0
        for lv in Self.all {
            let pieces = Piece.allCases.flatMap { Array(repeating: $0, count: lv.inventory[$0] ?? 0) }
            for _ in 0..<100 {
                let spots = lv.spots.shuffled(using: &rng)
                var placed: [GridPoint: Piece] = [:]
                for (s, p) in zip(spots, pieces) { placed[s] = p }
                let r = Chain.run(lv, placed: placed)
                trials += 1
                if !r.broken.isEmpty { vases += 1 } else if r.allRung { wins += 1 }
            }
        }
        let winRate = Double(wins) / Double(trials)
        let vaseRate = Double(vases) / Double(trials)
        #expect(winRate < 0.05, "でたらめでも鳴りすぎる \(winRate)")
        #expect((0.30...0.50).contains(vaseRate), "花瓶の割れる割合 \(vaseRate)")
    }

    @Test func higherFloorsBringNewParts() {
        let early = LevelData.tower.prefix(3).flatMap(\.rows).joined()
        #expect(!early.contains("^") && LevelData.tower.prefix(3).allSatisfy { ($0.inventory[.heavy] ?? 0) == 0 })
        #expect(LevelData.tower.suffix(60).contains { ($0.inventory[.spring] ?? 0) > 0 })
        #expect(LevelData.tower.suffix(90).contains { ($0.inventory[.heavy] ?? 0) > 0 })
    }
}

struct BoardTests {
    @Test func placingUsesThePieceAndTappingAgainRemovesIt() {
        let lv = LevelData.tower[0]
        var b = Board(level: lv)
        let spot = lv.spots[0]
        #expect(b.tap(spot, with: .domino) == .placed)
        #expect(b.remaining(.domino) == (lv.inventory[.domino] ?? 0) - 1)
        #expect(b.tap(spot, with: .domino) == .removed)
        #expect(b.remaining(.domino) == lv.inventory[.domino])
    }

    @Test func youCannotPlaceMoreThanYouHave() {
        let lv = LevelData.tower[0]
        var b = Board(level: lv)
        let n = lv.inventory[.domino] ?? 0
        for s in lv.spots.prefix(n) { _ = b.tap(s, with: .domino) }
        #expect(b.remaining(.domino) == 0)
        if lv.spots.count > n {
            #expect(b.tap(lv.spots[n], with: .domino) == .none)
        }
        #expect(b.tap(GridPoint(0, 0), with: .domino) == .none)  // 置き場でない所
    }

    @Test func undoTakesBackTheLastPiece() {
        let lv = LevelData.tower[0]
        var b = Board(level: lv)
        _ = b.tap(lv.spots[0], with: .domino)
        _ = b.tap(lv.spots[1], with: .domino)
        b.undo()
        #expect(b.placed[lv.spots[1]] == nil)
        #expect(b.placed[lv.spots[0]] == .domino)
    }
}

struct ProgressTests {
    @Test func nextFloorIsTheLowestUnclearedOne() {
        var p = Progress()
        #expect(p.nextFloor == 1)
        p.record(.floor(1), stars: 3, bells: 2, pushes: 1)
        p.record(.floor(2), stars: 1, bells: 3, pushes: 5)
        #expect(p.nextFloor == 3)
        #expect(p.isReachable(3) && !p.isReachable(4))
        #expect(p.bellsRung == 5)
    }

    @Test func recordKeepsTheBestStars() {
        var p = Progress()
        p.record(.floor(1), stars: 3, bells: 2, pushes: 1)
        p.record(.floor(1), stars: 1, bells: 2, pushes: 4)
        #expect(p.floorStars[1] == 3)
    }

    @Test func streakCountsConsecutiveDailyClears() {
        var p = Progress()
        for d in [96, 97, 98, 99] { p.record(.daily(day: d), stars: 2, bells: 3, pushes: 2) }
        #expect(p.streak(today: 99) == 4)
        #expect(p.streak(today: 100) == 4)   // 今日はまだでも昨日まで続いている
        #expect(p.streak(today: 101) == 0)
    }

    @Test func starsDependOnPushes() {
        #expect(Stars.forPushes(1) == 3)
        #expect(Stars.forPushes(3) == 2)
        #expect(Stars.forPushes(4) == 1)
    }

    @Test func dailyFloorIsTheSameForEveryoneAndChangesDaily() {
        for day in 300..<400 {
            #expect(DailyFloor.index(forDay: day) != DailyFloor.index(forDay: day + 1))
            #expect(DailyFloor.index(forDay: day) == DailyFloor.index(forDay: day))
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let date = cal.date(from: DateComponents(year: 2026, month: 1, day: 11))!
        #expect(DailyFloor.dayNumber(for: date, calendar: cal) == 10)
    }

    @Test func freeTrialAndProGates() {
        var p = Progress()
        for f in 1...40 { p.floorStars[f] = 1 }
        #expect(Access.gate(for: .floor(40), isPro: false, progress: p, today: 100) == .open)
        #expect(Access.gate(for: .floor(41), isPro: false, progress: p, today: 100) == .trial)
        p.trialUsed = true
        #expect(Access.gate(for: .floor(41), isPro: false, progress: p, today: 100) == .locked)
        #expect(Access.gate(for: .floor(41), isPro: true, progress: p, today: 100) == .open)
        #expect(Access.gate(for: .floor(43), isPro: true, progress: p, today: 100) == .notYet)
        #expect(Access.gate(for: .daily(day: 100), isPro: false, progress: p, today: 100) == .open)
        #expect(Access.gate(for: .daily(day: 99), isPro: false, progress: p, today: 100) == .locked)
        #expect(Access.gate(for: .daily(day: 80), isPro: true, progress: p, today: 100) == .open)
        #expect(Access.gate(for: .daily(day: 60), isPro: true, progress: p, today: 100) == .locked)
        #expect(Access.gate(for: .daily(day: 101), isPro: true, progress: p, today: 100) == .notYet)
    }

    @Test func melodyNotesStayInTheScale() {
        for lv in LevelData.tower {
            for n in Melody.notes(of: lv) { #expect((0..<Melody.scale.count).contains(n)) }
        }
    }

    @Test func shareTextHidesTheAnswer() {
        let text = ShareText.make(day: 342, bells: 3, pushes: 2, english: false)
        #expect(text.contains("🔔🔔🔔"))
        #expect(!text.contains("#"))
    }
}
