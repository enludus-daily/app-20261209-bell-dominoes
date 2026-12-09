import Foundation

/// 置く駒
enum Piece: String, CaseIterable, Sendable, Codable, Hashable {
    /// ふつうのドミノ：となりの 1 マスを倒す
    case domino
    /// 重いドミノ：となりが空きなら、その先のマスまで届く
    case heavy
    /// ばね：倒れてきた向きの、1 段上のマスを打つ
    case spring
}

struct GridPoint: Hashable, Sendable, Codable {
    let x: Int
    let y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
}

/// 面の地図の 1 マス
enum Cell: Character, Sendable {
    case empty = "."
    case stone = "#"
    case spot = "o"
    case startRight = "S"
    case startLeft = "s"
    case domino = "D"
    case bell = "B"
    case vase = "V"
    case ball = "O"
    case spring = "^"
}

struct Placement: Hashable, Sendable {
    let x: Int
    let y: Int
    let piece: Piece
    var point: GridPoint { GridPoint(x, y) }
}

/// 塔の 1 階（1 面）。横から見た 9 × 7 マス。y は上が 0
struct Level: Sendable {
    static let width = 9
    static let height = 7

    let rows: [String]
    let inventory: [Piece: Int]
    let solution: [Placement]
    let cells: [[Cell]]

    init(rows: [String], domino: Int, heavy: Int, spring: Int, solution: [Placement]) {
        self.rows = rows
        self.inventory = [.domino: domino, .heavy: heavy, .spring: spring]
        self.solution = solution
        self.cells = rows.map { row in row.map { Cell(rawValue: $0) ?? .empty } }
    }

    static func inside(_ p: GridPoint) -> Bool {
        p.x >= 0 && p.x < width && p.y >= 0 && p.y < height
    }

    func cell(_ p: GridPoint) -> Cell {
        guard Self.inside(p), p.y < cells.count, p.x < cells[p.y].count else { return .empty }
        return cells[p.y][p.x]
    }

    /// 下が石（いちばん下の段は床）
    func isSupported(_ p: GridPoint) -> Bool {
        p.y + 1 >= Self.height || cell(GridPoint(p.x, p.y + 1)) == .stone
    }

    private func points(where match: (Cell) -> Bool) -> [GridPoint] {
        var out: [GridPoint] = []
        for y in 0..<Self.height {
            for x in 0..<Self.width where match(cell(GridPoint(x, y))) {
                out.append(GridPoint(x, y))
            }
        }
        return out
    }

    var spots: [GridPoint] { points { $0 == .spot } }
    var vases: [GridPoint] { points { $0 == .vase } }
    /// 鐘は左から順に並べる（音の高さを決めるのに使う）
    var bells: [GridPoint] { points { $0 == .bell }.sorted { ($0.x, $0.y) < ($1.x, $1.y) } }

    var pieceCount: Int { inventory.values.reduce(0, +) }

    /// 中身のある最も上の段（描くときに空の段を詰める）
    var contentTop: Int {
        for y in 0..<Self.height where (0..<Self.width).contains(where: { cell(GridPoint($0, y)) != .empty }) {
            return y
        }
        return Self.height - 1
    }

    /// 描く最初の段。少なくとも 5 段は見せる
    var firstVisibleRow: Int { max(0, min(contentTop - 1, Self.height - 5)) }

    var solutionMap: [GridPoint: Piece] {
        Dictionary(uniqueKeysWithValues: solution.map { ($0.point, $0.piece) })
    }
}
