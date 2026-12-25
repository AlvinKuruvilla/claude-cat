/// One pixel face, put together from eyes, a mouth, whiskers and small extras.
public struct Face: Hashable {
    public enum Lid: String { case half, shut }
    struct Extra: Hashable {
        var name: String, x: Int, y: Int
        init(_ name: String, _ x: Int, _ y: Int) { self.name = name; self.x = x; self.y = y }
    }
    var left: String, right: String, mouth: String, mouthRow: Int, whiskers: String, blush: Bool, extras: [Extra]
    /// Moves the eyes, so the cat can look around.
    var dx = 0, dy = 0
    var lid: Lid?

    public static let names = Sprites.faces.keys.sorted()

    /// A drawn face by name, with changes for this moment.
    static func named(_ name: String, _ change: (inout Face) -> Void = { _ in }) -> Face {
        var f = Sprites.faces[name]!
        change(&f)
        return f
    }
    public static func named(_ name: String, lid: Lid?) -> Face { named(name) { $0.lid = lid } }

    /// 32 rows of 48 cells: # white, o pink, b blue, y yellow, . empty
    public func rows() -> [String] {
        var g = Array(repeating: Array(repeating: Character("."), count: 48), count: 32)
        func set(_ x: Int, _ y: Int, _ c: Character) { if (0..<48).contains(x), (0..<32).contains(y) { g[y][x] = c } }
        func put(_ sprite: String, _ x: Int, _ y: Int, flip: Bool = false, holeShift: Int = 0) {
            let lines = Self.lines(sprite), width = lines.map(\.count).max() ?? 0
            let fill: Character = sprite.contains("o") ? "o" : "#"
            for (j, line) in lines.enumerated() {
                let cells = line + Array(repeating: ".", count: width - line.count)
                for (i, c) in (flip ? cells.reversed() : cells).enumerated() where c != "." { set(x + i, y + j, c == "_" ? fill : c) }
                for (i, c) in cells.enumerated() where c == "_" { set(x + i + holeShift, y + j, ".") } // the glint stays on the same side
            }
        }
        func eye(_ name: String) -> String { lid.flatMap { Sprites.eyes[name + "@" + $0.rawValue] } ?? Sprites.eyes[name]! }
        func row(_ name: String) -> Int { (["happy": 8, "squeeze": 6, "wide": 4, "shock": 4, "cry": 8, "sad": 4, "brow": 4][name] ?? 5) + dy }

        put(eye(left), 7 + dx, row(left))
        let r = eye(right)
        put(r, 41 - Self.width(r) + dx, row(right), flip: right != "up", holeShift: right == "shades" ? 2 : 0)
        if left == "shades" { for x in 20..<28 { set(x, row("shades"), "#"); set(x, row("shades") + 1, "#") } }
        let m = Sprites.mouths[mouth]!
        put(m, 24 - Self.width(m) / 2, mouthRow)
        if blush { put("oooooo/oooooo", 7, 20); put("oooooo/oooooo", 35, 20) }
        else if let w = Sprites.whiskers[whiskers] { put(w, 3, 18); put(w, 38, 18, flip: true) }
        for e in extras { put(Sprites.extras[e.name]!, e.x, e.y) }
        return g.map { String($0) }
    }

    static func lines(_ sprite: String) -> [[Character]] { sprite.split(separator: "/", omittingEmptySubsequences: false).map(Array.init) }
    private static func width(_ sprite: String) -> Int { lines(sprite).map(\.count).max() ?? 0 }
}
