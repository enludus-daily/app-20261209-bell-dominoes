import Foundation

/// 塔の階数と、無料と Pro の境目
enum Tower {
    static let freeFloors = 40
    static var totalFloors: Int { LevelData.tower.count }
    /// Pro を買う前に 1 回だけ遊べる階
    static let trialFloor = 41
    /// 過ぎた毎日の階を遊べる日数（Pro）
    static let pastDays = 30

    static func level(floor: Int) -> Level {
        LevelData.tower[min(max(floor, 1), totalFloors) - 1]
    }
}

/// 日付から、その日の階を決める（全員同じ・前日と違う）
enum DailyFloor {
    static var epoch: DateComponents { DateComponents(year: 2026, month: 1, day: 1) }

    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.date(from: epoch) ?? Date(timeIntervalSince1970: 0)
        let a = calendar.startOfDay(for: start)
        let b = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    static func index(forDay day: Int) -> Int {
        let n = LevelData.daily.count
        return ((day * 37) % n + n) % n
    }

    static func level(forDay day: Int) -> Level {
        LevelData.daily[index(forDay: day)]
    }
}

/// どの面を遊ぶか
enum Stage: Hashable, Sendable, Codable {
    case floor(Int)
    case daily(day: Int)

    var level: Level {
        switch self {
        case .floor(let n): Tower.level(floor: n)
        case .daily(let day): DailyFloor.level(forDay: day)
        }
    }
}

/// 星：1 回目の「押す」で全部鳴れば 3、3 回までなら 2、それより多ければ 1
enum Stars {
    static func forPushes(_ pushes: Int) -> Int {
        switch pushes {
        case ...1: 3
        case 2...3: 2
        default: 1
        }
    }
}

/// 遊んだ記録（端末の中だけ。1 面ごとに保存する）
struct Progress: Codable, Equatable, Sendable {
    /// 階 → いちばん良い星
    var floorStars: [Int: Int] = [:]
    /// 毎日の階を鳴らした日（dayNumber）→ 星
    var dailyStars: [Int: Int] = [:]
    var trialUsed = false
    var bellsRung = 0
    var totalPushes = 0
    var onboarded = false

    /// 次に登る階（鳴らしていない最も低い階）
    var nextFloor: Int {
        var n = 1
        while floorStars[n] != nil { n += 1 }
        return n
    }

    var clearedFloors: Int { floorStars.count }
    var totalStars: Int { floorStars.values.reduce(0, +) + dailyStars.values.reduce(0, +) }

    /// その階に入れるか（下の階を鳴らしていること）
    func isReachable(_ floor: Int) -> Bool { floor <= nextFloor }

    /// 今日まで続けて毎日の階を鳴らした日数（今日がまだなら昨日まで）
    func streak(today: Int) -> Int {
        var day = dailyStars[today] != nil ? today : today - 1
        var count = 0
        while dailyStars[day] != nil {
            count += 1
            day -= 1
        }
        return count
    }

    mutating func record(_ stage: Stage, stars: Int, bells: Int, pushes: Int) {
        switch stage {
        case .floor(let n): floorStars[n] = max(floorStars[n] ?? 0, stars)
        case .daily(let day): dailyStars[day] = max(dailyStars[day] ?? 0, stars)
        }
        bellsRung += bells
        totalPushes += pushes
    }
}

/// 無料・おためし・Pro の範囲
enum Access {
    enum Gate: Equatable { case open, trial, locked, notYet }

    static func gate(for stage: Stage, isPro: Bool, progress: Progress, today: Int) -> Gate {
        switch stage {
        case .floor(let n):
            if !progress.isReachable(n) { return .notYet }
            if n <= Tower.freeFloors || isPro { return .open }
            if n == Tower.trialFloor && !progress.trialUsed { return .trial }
            return .locked
        case .daily(let day):
            if day > today { return .notYet }
            if day == today || isPro { return day >= today - Tower.pastDays ? .open : .locked }
            return .locked
        }
    }
}

/// 鐘の音の高さ：高い所の鐘ほど高い音（五音音階）
enum Melody {
    /// ド レ ミ ソ ラ ド' レ' ミ'
    static let scale: [Double] = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66, 1318.51]

    static func noteIndex(for bell: GridPoint, in level: Level) -> Int {
        let row = Level.height - 1 - bell.y  // 下からの段
        let order = level.bells.firstIndex(of: bell) ?? 0
        return min(scale.count - 1, max(0, row - 1 + order))
    }

    static func frequency(for bell: GridPoint, in level: Level) -> Double {
        scale[noteIndex(for: bell, in: level)]
    }

    /// 面の旋律（左から順の音の番号）
    static func notes(of level: Level) -> [Int] {
        level.bells.map { noteIndex(for: $0, in: level) }
    }
}

/// 共有する短い文（答えは出さない）
enum ShareText {
    static func make(day: Int, bells: Int, pushes: Int, english: Bool) -> String {
        let chimes = String(repeating: "🔔", count: bells)
        if english {
            return "Belltower Dominoes · Day \(day)\n\(chimes) in \(pushes) push\(pushes == 1 ? "" : "es")"
        }
        return "鐘の塔ドミノ 毎日の階 \(day)\n\(chimes) \(pushes) 回で鳴らした"
    }
}
