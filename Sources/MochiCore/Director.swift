import Foundation

/// Picks which loop plays, from what the sessions are doing and how you touch the cat.
public struct Director {
    public enum Touch: Equatable { case dragging, petted, hovering }
    static let waveFor: TimeInterval = 60

    public private(set) var loop = Loop.sleep
    private enum Scene: Equatable { case dragged, petted, watching, needsYou(String), waiting, done(String), working, idle, confused }
    private var scene: Scene?
    private var began = Date.distantPast
    private var ends: Date?
    private var bag: [Loop] = []
    private let pick: (Int) -> Int

    /// pick(n) returns a number from 0 up to n - 1.
    public init(pick: @escaping (Int) -> Int = { Int.random(in: 0..<$0) }) { self.pick = pick }

    /// Returns true when a different loop starts.
    @discardableResult
    public mutating func update(_ mood: Mood, touch: Touch? = nil, now: Date = Date()) -> Bool {
        let next = Self.scene(mood, touch)
        if next != scene { scene = next; start(first(in: next), now) }
        else if let ends, now >= ends { start(following(next), now) }
        else { return false }
        return true
    }

    private static func scene(_ mood: Mood, _ touch: Touch?) -> Scene {
        if touch == .dragging { return .dragged }
        switch mood {
        case .needsYou(let s, _): return .needsYou(s.id) // nothing but dragging may cover this up
        case .confused: return .confused
        case .stillWaiting: return touch == .petted ? .petted : .waiting
        case .done(let s): return touch == .petted ? .petted : .done(s.id)
        case .working, .sleeping: return touch == .petted ? .petted : touch == .hovering ? .watching : mood == .working ? .working : .idle
        }
    }

    private mutating func first(in scene: Scene) -> (Loop, TimeInterval?) {
        switch scene {
        case .dragged: (.drag, nil)
        case .petted: (.pet, nil)
        case .watching: (.hover, nil)
        case .needsYou: (.wave, Self.waveFor)
        case .waiting: (.wait, nil)
        case .done: ([.cheer, .shades][pick(2)], nil)
        case .working: typing()
        case .idle: (.yawn, Loop.yawn.length)
        case .confused: (.confused, nil)
        }
    }
    private mutating func following(_ scene: Scene) -> (Loop, TimeInterval?) {
        switch scene {
        case .needsYou: return (.tap, nil)
        case .idle: return (.sleep, nil)
        case .working where loop == .type:
            // Every activity comes up once before any repeats.
            if bag.isEmpty { bag = [.think, .read, .sip, .idea, .stretch] }
            let l = bag.remove(at: pick(bag.count))
            return (l, l.length)
        case .working: return typing()
        default: return (loop, nil)
        }
    }
    private func typing() -> (Loop, TimeInterval?) { (.type, Loop.type.length * Double(1 + pick(2))) }
    private mutating func start(_ next: (Loop, TimeInterval?), _ now: Date) { loop = next.0; began = now; ends = next.1.map { now.addingTimeInterval($0) } }

    // MARK: Poses

    /// One steady loop for each mood, for Macs set to reduce motion.
    public static func still(_ mood: Mood) -> Loop {
        switch mood {
        case .needsYou: .wave
        case .stillWaiting: .wait
        case .done: .cheer
        case .working: .type
        case .sleeping: .sleep
        case .confused: .confused
        }
    }

    private func time(_ now: Date) -> Double {
        let t = max(0, now.timeIntervalSince(began)), sway = 2 * Double.pi / 2.6
        return loop == .shades && t > 3 ? 3 + (t - 3).mod(sway) : t // the laptop only shuts once
    }

    /// look: where the pointer is, -1 to 1 each way. held: the spot on the cat it is being dragged by.
    public func pose(now: Date = Date(), look: (x: Double, y: Double) = (0, 0), held: (x: Double, y: Double) = (60, 10)) -> Pose {
        let t = time(now)
        var p = switch loop {
        case .hover: Loop.hover(t, lookX: look.x, lookY: look.y)
        case .drag: Loop.drag(t, heldX: held.x, heldY: held.y)
        default: loop.pose(at: t)
        }
        if loop != .drag { p.tall *= 1 + Loop.arc(t, 0, 0.24, 0.07) } // a quick squash softens the cut between loops
        return p
    }
    public func tinyPose(now: Date = Date()) -> TinyPose { TinyLoop(loop).pose(at: time(now)) }
}
