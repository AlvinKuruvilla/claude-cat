import Foundation

/// A small pixel picture floating around the cat.
public struct Bit: Equatable {
    public var name: String, x: Double, y: Double, cell: Double
    /// w white, y yellow, k lilac, b blue, o pink
    public var ink: Character
    init(_ name: String, _ x: Double, _ y: Double, _ cell: Double, _ ink: Character) { self.name = name; self.x = x; self.y = y; self.cell = cell; self.ink = ink }
    public var rows: [[Character]] { Face.lines(Sprites.extras[name]!) }
}

public struct Paw: Equatable {
    public var x: Double, y: Double, angle: Double, scale: Double
    init(_ x: Double, _ y: Double, _ angle: Double = 0, _ scale: Double = 1) { self.x = x; self.y = y; self.angle = angle; self.scale = scale }
    static let left = Paw(35, 99), right = Paw(85, 99)
}

/// Where every part of the cat is at one moment, on its 120 x 108 grid.
public struct Pose: Equatable {
    public struct Prop: Equatable { public var x: Double, y: Double, angle: Double }
    public var face: Face
    public var up = 0.0, tilt = 0.0, pivotX = 60.0, pivotY = 104.0, wide = 1.0, tall = 1.0
    public var leftEar = 0.0, rightEar = 0.0
    public var left = Paw.left, right = Paw.right
    /// 0 no laptop, 1 open.
    public var laptop = 0.0
    public var book = false
    /// How far a page has turned, 0 to 1.
    public var page = 0.0
    public var mug: Prop?, sign: Prop?
    /// Paws and props stay put while the body moves.
    public var pawsStay = false
    public var beans = false
    public var bits: [Bit] = [], bitsBehind = false

    init(_ face: Face, _ set: (inout Pose) -> Void = { _ in }) { self.face = face; set(&self) }
    public static func still(_ face: Face) -> Pose { Pose(face) }
}

public enum Loop: String, CaseIterable {
    case type, think, read, sip, idea, stretch, wave, tap, wait, cheer, shades, yawn, sleep, hover, pet, drag, confused

    /// Seconds until the loop starts over.
    public var length: Double {
        switch self {
        case .type, .think, .read, .sip, .shades, .yawn, .sleep: 6
        case .idea, .hover, .drag: 5
        case .stretch: 5.5
        case .wave: 3.2
        case .tap: 3.4
        case .wait: 5.4
        case .cheer: 2.4
        case .pet: 4
        case .confused: 4.6
        }
    }
    /// The moment to hold when the Mac is set to reduce motion.
    public var stillAt: Double {
        switch self {
        case .type: 0.62
        case .think: 1.9
        case .read: 0.7
        case .sip: 2.6
        case .idea: 3
        case .stretch: 2.4
        case .wave: 2
        case .tap: 0.3
        case .wait: 0.2
        case .cheer: 0.3
        case .shades: 3.2
        case .yawn: 2.2
        case .sleep: 1
        case .hover: 0.6
        case .pet: 1
        case .drag: 0.6
        case .confused: 1.4
        }
    }
    /// Pictures a second. Sleep is slow enough to need fewer.
    public var rate: Double { self == .sleep ? 5 : 12.5 }

    public func pose(at t: Double) -> Pose {
        switch self {
        case .type: Self.type(t)
        case .think: Self.think(t)
        case .read: Self.read(t)
        case .sip: Self.sip(t)
        case .idea: Self.idea(t)
        case .stretch: Self.stretch(t)
        case .wave: Self.wave(t)
        case .tap: Self.tap(t)
        case .wait: Self.wait(t)
        case .cheer: Self.cheer(t)
        case .shades: Self.shades(t)
        case .yawn: Self.yawn(t)
        case .sleep: Self.sleep(t)
        case .hover: Self.hover(t, lookX: cos(t.mod(5) / 5 * 2 * .pi), lookY: sin(t.mod(5) / 5 * 2 * .pi))
        case .pet: Self.pet(t)
        case .drag: Self.drag(t, heldX: 60, heldY: -4)
        case .confused: Self.confused(t)
        }
    }
}

// The loops, as designed on the animation sheet. u is the time inside the loop.
extension Loop {
    private static func type(_ t: Double) -> Pose {
        let u = t.mod(6), typing = u < 4.4, right = Int(t * 10) % 2 == 1
        let face = typing
            ? Face.named("neutral") { $0.mouth = u > 2.6 ? "tiny" : "flat"; $0.mouthRow = 21; $0.dx = Int(u * 4) % 6 - 2; $0.dy = 2; $0.lid = blink(u, 1.9) }
            : Face.named("happy")
        return Pose(face) {
            $0.up = typing ? (right ? 0.9 : 0) : arc(u, 4.9, 5.3, 5)
            $0.leftEar = (4.6..<4.76).contains(u) ? -13 : 0
            $0.left = Paw(21, typing && !right ? 100 : 106, typing && !right ? -8 : 0)
            $0.right = Paw(99, typing && right ? 100 : 106, typing && right ? 8 : 0)
            $0.laptop = 1; $0.pawsStay = true
            guard typing else { return }
            for (i, s) in ["lt", "sl", "gt", "br"].enumerated() {
                let a = (t + Double(i) * 0.8).mod(3.2) / 3.2
                if a < 0.8 { $0.bits.append(Bit(s, i % 2 == 1 ? 123 + sin(a * 5) * 4 : -14 - sin(a * 5) * 4, 84 - a * 100, 3.2, "w")) }
            }
        }
    }
    private static func think(_ t: Double) -> Pose {
        let u = t.mod(6), away = (3..<4.6).contains(u)
        return Pose(.named("thinking") {
            $0.extras = (0..<(Int(u * 1.6) % 4)).map { .init("dot", 34 + $0 * 4, 3) }
            $0.dx = away ? -4 : 0; $0.lid = blink(u, 1.4, 4.6); $0.mouth = away ? "smirk" : "flat"
        }) {
            $0.tilt = -3 + 1.5 * sin(u / 6 * 2 * .pi)
            $0.right = Paw(76, 87 + (Int(u * 3) % 2 == 1 ? 1.2 : 0), -24)
            $0.rightEar = away ? 9 : 0
        }
    }
    private static func read(_ t: Double) -> Pose {
        let u = t.mod(6), line = u.mod(1.5) / 1.5, page = min(1, max(0, (u - 4.6) / 0.7)), turning = page > 0.01 && page < 0.99
        return Pose(.named("neutral") {
            $0.dx = round(-3 + line * 6); $0.dy = 1 + Int(u / 1.5) % 2; $0.mouth = "flat"; $0.mouthRow = 21; $0.lid = blink(u, 4.5)
        }) {
            $0.book = true; $0.page = page; $0.pawsStay = true
            $0.left = Paw(29, 103, 80)
            $0.right = turning ? Paw(84, 95, 100) : Paw(91, 103, 100)
            $0.rightEar = (2.1..<2.25).contains(u) ? 11 : 0
        }
    }
    private static func sip(_ t: Double) -> Pose {
        let u = t.mod(6), lift = ease(1.3, 1.9, u) - ease(3.6, 4.2, u), y = 101 - lift * 21
        return Pose(u < 1.3 ? .named("neutral") { $0.dy = 2; $0.lid = blink(u, 0.6) } : .named(u < 4 ? "relaxed" : "delicious")) {
            $0.mug = .init(x: 60, y: y, angle: -lift * 9); $0.pawsStay = true
            $0.left = Paw(39, y + 4, 34); $0.right = Paw(82, y + 4, -34)
            $0.tilt = lift * 1.5; $0.leftEar = lift * -5; $0.rightEar = lift * 5
        }
    }
    private static func idea(_ t: Double) -> Pose {
        let u = t.mod(5), lit = (1.6..<4.4).contains(u)
        return Pose(u < 1.6 ? .named("thinking") { $0.extras = []; $0.lid = blink(u, 0.8) } : .named(u < 2.3 ? "surprised" : "happy")) {
            $0.up = arc(u, 1.6, 1.95, 9) + arc(u, 2.4, 2.75, 9) + arc(u, 2.8, 3.15, 6)
            $0.right = u < 1.6 ? Paw(76, 87, -24) : u > 2.3 ? Paw(111, 47, 118) : .right
            guard lit else { return }
            $0.leftEar = 5; $0.rightEar = -5
            let s = 1 + 0.5 * (1 - ease(1.6, 1.85, u))
            $0.bits = [Bit("bulb", 60 - 8.75 * s, -28, 2.5 * s, "y")]
            if Int(u * 4) % 2 == 1 { $0.bits += [Bit("dash", 36, -20, 2, "w"), Bit("dash", 78, -20, 2, "w")] }
        }
    }
    private static func stretch(_ t: Double) -> Pose {
        let u = t.mod(5.5), up = ease(1, 1.7, u) - ease(3.4, 3.7, u), land = arc(u, 3.7, 4.1, 0.07)
        let face = u < 1 ? Face.named("sleepy") { $0.left = "half"; $0.right = "half"; $0.extras = []; $0.whiskers = "rest" }
            : u < 3.6 ? .named("laughing") { $0.mouth = "tiny"; $0.mouthRow = 21 } : .named("neutral") { $0.lid = blink(u, 4.6) }
        return Pose(face) {
            $0.tall = 1 + up * 0.11 + land; $0.wide = 1 - up * 0.05 - land; $0.tilt = up * 3 * sin(u * 3)
            $0.left = Paw(35 - up * 27, 99 - up * 60, up * 62); $0.right = Paw(85 + up * 27, 99 - up * 60, -up * 62)
            $0.leftEar = up * -9; $0.rightEar = up * 9
        }
    }
    private static func wave(_ t: Double) -> Pose {
        let u = t.mod(3.2), swing = sin(t * 13)
        let face = u < 1.5 ? Face.named("shocked") { $0.extras = Int(t * 5) % 3 > 0 ? [.init("bang", 23, 3)] : [] }
            : .named("happy") { $0.mouth = Int(t * 6) % 2 == 1 ? "open" : "talkSmileSmall"; $0.extras = [.init("bang", 23, 3)] }
        return Pose(face) {
            $0.up = arc(u, 0, 0.34, 12) + arc(u, 0.36, 0.66, 8); $0.tall = 1 + arc(u, 0.66, 0.86, 0.06)
            $0.right = Paw(112 + swing * 3, 42, -62 + swing * 24); $0.beans = true
            $0.leftEar = 4; $0.rightEar = -4; $0.tilt = swing * 1.2
        }
    }
    private static func tap(_ t: Double) -> Pose {
        let u = t.mod(3.4), near = u < 1.35, hit = [0.25, 0.6, 0.95].contains { u >= $0 && u < $0 + 0.13 }
        return Pose(near ? .named("surprised") { $0.mouth = "tiny"; $0.mouthRow = 22 } : .named("sad") { $0.lid = blink(u, 2.4); $0.whiskers = "rest" }) {
            $0.right = near ? Paw(103, hit ? 60 : 67, 0, hit ? 1.75 : 1.5) : Paw(97, 78, 0, 1.25); $0.beans = true
            $0.tilt = near ? 2 : 0; $0.wide = near ? 1.02 : 1
            guard hit else { return }
            $0.leftEar = 6; $0.rightEar = -6
            $0.bits = [Bit("dash", 128, 52, 2.4, "k"), Bit("dash", 128, 66, 2.4, "k"), Bit("tick", 122, 28, 2.4, "k"), Bit("tick", 134, 34, 2.4, "k")]
        }
    }
    private static func wait(_ t: Double) -> Pose {
        let u = t.mod(5.4), side = (1.2..<2.6).contains(u) ? -4 : (3.2..<4.2).contains(u) ? 4 : 0
        return Pose(.named("sad") { $0.dx = side; $0.lid = blink(u, 0.6, 2.8); $0.mouth = "wavy"; $0.mouthRow = 21; $0.whiskers = "rest" }) {
            $0.sign = .init(x: 60, y: 102, angle: 4 * sin(u / 5.4 * 4 * .pi)); $0.pawsStay = true
            $0.left = Paw(37, 106, 70); $0.right = Paw(83, 106, 110)
            $0.leftEar = side < 0 ? -7 : 0; $0.rightEar = side > 0 ? 7 : 0
            $0.up = (4.6..<5).contains(u) ? -2 : 0
        }
    }
    private static func cheer(_ t: Double) -> Pose {
        let h = -abs(sin(t * 5.2)) * 13
        return Pose(.named(Int(t * 0.9) % 2 == 1 ? "laughing" : "happy")) {
            $0.up = h; $0.tall = 1 + (h > -2 ? -0.05 : 0.02)
            $0.left = Paw(8, 44 + h * 0.2, 62); $0.right = Paw(112, 44 + h * 0.2, -62)
            $0.leftEar = h * 0.7; $0.rightEar = -h * 0.7
            $0.bitsBehind = true
            $0.bits = (0..<16).map { i in
                let n = Double(i), a = (t * 0.42 + n * 0.618).mod(1)
                return Bit(i % 3 == 0 ? "dash" : "px", -20 + Double(i * 47 % 158) + sin(t * 3 + n) * 4, -30 + a * 140, 2, ["w", "y", "b"][i % 3])
            }
        }
    }
    private static func shades(_ t: Double) -> Pose {
        let u = t.mod(6), lid = 1 - ease(0.5, 1.1, u), typing = u < 0.5
        let face = typing ? Face.named("neutral") { $0.dy = 1 } : u < 1.6 ? .named("confident") : .named("cool") { $0.dy = round(-14 * (1 - ease(1.6, 2.2, u))) }
        return Pose(face) {
            $0.laptop = max(lid, 0.2); $0.pawsStay = true
            $0.left = typing ? Paw(21, 106) : Paw(42, 90 + (1 - lid) * 13); $0.right = typing ? Paw(99, 106) : Paw(78, 90 + (1 - lid) * 13)
            $0.tilt = u > 2.3 ? 2.5 * sin((u - 2.3) * 2.6) : 0
            let on = Int(u * 3) % 2 == 1
            if u > 2.5, on { $0.bits.append(Bit("spark", 104, 14, 2.6, "w")) }
            if u > 2.8, !on { $0.bits.append(Bit("spark", 2, 26, 2, "w")) }
        }
    }
    private static func yawn(_ t: Double) -> Pose {
        let u = t.mod(6), y = ease(0.8, 1.5, u) - ease(2.6, 3, u), nod = ease(3.4, 5, u) - ease(5.2, 5.32, u), awake = u > 5.32
        let face = y > 0.3
            ? Face.named("sleepy") { $0.left = "squeeze"; $0.right = "squeeze"; $0.mouth = y > 0.75 ? "bigo" : "talkRoundSmall"; $0.mouthRow = y > 0.75 ? 20 : 21; $0.extras = u > 1.9 ? [.init("tear", 40, 10)] : [] }
            : awake ? .named("embarrassed")
            : .named("sleepy") { $0.left = nod > 0.55 ? "flat" : "half"; $0.right = $0.left; $0.extras = [] }
        return Pose(face) {
            $0.tall = 1 + y * 0.06 - nod * 0.05; $0.tilt = nod * 5
            $0.leftEar = -y * 9 - nod * 9; $0.rightEar = y * 9 + nod * 9 + (awake ? -6 : 0)
            $0.right = y > 0.3 ? Paw(74, 86, -20) : .right
        }
    }
    private static func sleep(_ t: Double) -> Pose {
        let u = t.mod(6), breath = sin(u / 3 * 2 * .pi) * 0.022
        return Pose(.named("sleepy") { $0.extras = [] }) {
            $0.tall = 0.97 + breath; $0.wide = 1.015 - breath * 0.6
            $0.leftEar = -11 + ((4.1..<4.2).contains(u) || (4.34..<4.44).contains(u) ? 13 : 0); $0.rightEar = 11
            for i in 0..<3 {
                let a = (t / 4.5 + Double(i) / 3).mod(1)
                if a < 0.92 { $0.bits.append(Bit("z", 92 + a * 26 + sin(a * 9) * 3, 12 - a * 40, 1.1 + a * 1.5, "w")) }
            }
        }
    }
    /// lookX and lookY: which way the pointer is, -1 to 1.
    public static func hover(_ t: Double, lookX: Double, lookY: Double) -> Pose {
        let u = t.mod(5)
        return Pose((4.2..<4.85).contains(u) ? .named("winking") : .named("neutral") { $0.dx = round(lookX * 4); $0.dy = round(lookY * 2); $0.lid = blink(u, 2) }) {
            $0.tilt = lookX * 2.5; $0.leftEar = lookX * 5; $0.rightEar = lookX * 5
        }
    }
    private static func pet(_ t: Double) -> Pose {
        Pose(t.mod(4) < 3 ? .named("loving") : .named("kissy") { $0.extras = [] }) {
            $0.tilt = 3.5 * sin(t * 3.1); $0.tall = 0.97 + 0.02 * sin(t * 6.2); $0.wide = 1.02
            $0.leftEar = -8; $0.rightEar = 8
            for (i, x) in [-16.0, 112, 8, 96].enumerated() {
                let a = (t * 0.4 + Double(i) / 4).mod(1)
                if a < 0.9 { $0.bits.append(Bit("heart", x + sin(a * 6 + Double(i)) * 4, 34 - a * 58, i % 2 == 1 ? 2.2 : 1.5, "o")) }
            }
        }
    }
    /// heldX and heldY: the spot the pointer holds, which the cat swings from.
    public static func drag(_ t: Double, heldX: Double, heldY: Double) -> Pose {
        let s = sin(t * 2.6)
        return Pose(.named(t.mod(5) < 2.6 ? "silly" : "funny")) {
            $0.pivotX = heldX; $0.pivotY = heldY; $0.tilt = s * 9
            $0.up = 4; $0.tall = 1.05; $0.wide = 0.97
            $0.left = Paw(37 - s * 3, 109, 84 + s * 14); $0.right = Paw(83 - s * 3, 109, 96 + s * 14)
            $0.leftEar = 8; $0.rightEar = -8
        }
    }
    private static func confused(_ t: Double) -> Pose {
        let u = t.mod(4.6), scratch = (0.4..<2.6).contains(u) ? sin(t * 20) * 3 : 0
        return Pose(.named("confused") { $0.extras = Int(u * 2) % 5 > 0 ? [.init("q", 39, 3)] : []; $0.lid = blink(u, 3.2) }) {
            $0.tilt = 6; $0.right = Paw(101 + scratch, 22 + scratch * 0.5, -48)
            $0.rightEar = scratch * 2.2; $0.leftEar = -4
        }
    }

    // MARK: Timing

    private static func ease(_ a: Double, _ b: Double, _ t: Double) -> Double { let v = min(1, max(0, (t - a) / (b - a))); return v * v * (3 - 2 * v) }
    /// A hop between two moments: 0, up to -height, and back.
    static func arc(_ t: Double, _ a: Double, _ b: Double, _ height: Double) -> Double { t >= a && t < b ? -height * sin(.pi * (t - a) / (b - a)) : 0 }
    private static func round(_ v: Double) -> Int { Int((v + 0.5).rounded(.down)) }
    private static func blink(_ t: Double, _ starts: Double...) -> Face.Lid? {
        for a in starts where t >= a && t < a + 0.26 { return t >= a + 0.07 && t < a + 0.19 ? .shut : .half }
        return nil
    }
}

extension Double {
    /// Remainder that keeps loops going round. For times, which are never negative.
    func mod(_ n: Double) -> Double { truncatingRemainder(dividingBy: n) }
}
