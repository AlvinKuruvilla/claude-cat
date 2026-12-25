import Foundation

/// The cat at notch size, where only the eyes, a tiny laptop and a few dots fit. Drawn in a 36 x 32 box.
public struct TinyPose: Equatable {
    public enum Eyes: Equatable { case open(dx: Double, dy: Double, height: Double), shut, happy, wink }
    public enum Mark: Equatable { case dot(x: Double, y: Double, width: Double, height: Double), z(x: Double, y: Double, size: Double) }
    public var eyes = Eyes.open(dx: 0, dy: 0, height: 4.5)
    public var yellow = false, dim = false
    public var up = 0.0, tilt = 0.0
    public var laptop = false, leftPaw = 25.2, rightPaw = 25.2
    public var marks: [Mark] = [], pinkMarks = false
}

public enum TinyLoop: String, CaseIterable {
    case type, look, think, cheer, alert, wait, hover, sleep

    public init(_ loop: Loop) {
        switch loop {
        case .type: self = .type
        case .think, .idea: self = .think
        case .read, .sip, .stretch, .confused, .drag: self = .look
        case .wave, .tap: self = .alert
        case .wait: self = .wait
        case .cheer, .shades: self = .cheer
        case .yawn, .sleep: self = .sleep
        case .hover, .pet: self = .hover
        }
    }
    public var stillAt: Double {
        switch self {
        case .type: 0.6
        case .look: 0.5
        case .think: 1.9
        case .cheer: 0.3
        case .alert: 0.15
        case .wait: 0.5
        case .hover: 2
        case .sleep: 1
        }
    }
    public var rate: Double { self == .sleep ? 4 : 10 }

    public func pose(at t: Double) -> TinyPose {
        var p = TinyPose()
        func within(_ v: Double, _ a: Double, _ b: Double) -> Bool { v >= a && v < b }
        switch self {
        case .type:
            let u = t.mod(5), typing = u < 3.9, right = Int(t * 9) % 2 == 1
            p.eyes = !typing ? .happy : within(u, 2, 2.14) ? .shut : .open(dx: [-1, -0.3, 0.4, 1.1][Int(u * 4) % 4], dy: 0.8, height: 3.6)
            p.up = -4 + (typing && right ? 0.4 : 0); p.laptop = true
            if typing { if right { p.rightPaw = 23.6 } else { p.leftPaw = 23.6 } }
        case .look:
            let u = t.mod(5), dx = within(u, 1, 2.2) ? -1.8 : within(u, 2.5, 3.8) ? 1.8 : 0
            p.eyes = within(u, 2.24, 2.4) || within(u, 4.4, 4.54) ? .shut : .open(dx: dx, dy: 0, height: 4.5); p.tilt = dx * 2
        case .think:
            p.eyes = .open(dx: 1.2, dy: -1.2, height: 3.6); p.tilt = -4; p.up = 1.5
            p.marks = (0..<(Int(t * 1.6) % 4)).map { .dot(x: 26.5 + Double($0) * 3.2, y: 4.5, width: 2, height: 2) }
        case .cheer:
            p.eyes = .happy; p.up = -abs(sin(t * 5.2)) * 4; p.pinkMarks = true
            p.marks = [3, 32.5, 6, 29.5, 34].enumerated().map { .dot(x: $1, y: 2 + (t * 0.5 + Double($0) * 0.37).mod(1) * 26, width: 1.7, height: 1.7) }
        case .alert:
            let u = t.mod(2)
            p.eyes = .open(dx: 0, dy: 0, height: 6); p.yellow = true
            p.up = Loop.arc(u, 0, 0.3, 5) + Loop.arc(u, 0.32, 0.58, 3); p.tilt = within(u, 0.6, 1.2) ? sin(t * 24) * 3 : 0
            if Int(t * 4) % 4 > 0 { p.marks = [.dot(x: 33, y: 9, width: 2, height: 6), .dot(x: 33, y: 14.4, width: 2, height: 2)] }
        case .wait:
            let u = t.mod(4.5)
            p.eyes = within(u, 1.4, 1.55) ? .shut : .open(dx: within(u, 2, 3.2) ? 1.6 : 0, dy: 0, height: 4.5); p.yellow = true
            p.up = Loop.arc(u, 3.8, 4.1, 1.6)
        case .hover:
            let u = t.mod(3.4), d = within(u, 0.4, 1.4) ? 1.0 : 0
            p.eyes = within(u, 1.6, 2.5) ? .wink : .open(dx: d, dy: d, height: 4.5); p.tilt = within(u, 1.6, 2.5) ? 6 : 0
        case .sleep:
            p.eyes = .shut; p.dim = true; p.up = 1 + sin(t * 2) * 0.5
            p.marks = [0, 0.5].map { let a = (t / 3.2 + $0).mod(1); return .z(x: 29 + a * 2, y: 11 - a * 9, size: 0.6 + a * 0.5) }
        }
        return p
    }
}
