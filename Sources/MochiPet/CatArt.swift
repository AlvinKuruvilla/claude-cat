import AppKit
import MochiCore

/// Draws the cat: white body, pink ears, black screen, two paws and whatever it is holding. All in a view with y pointing down.
enum CatArt {
    static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    static let fur = color(0xFAF6F5), edge = color(0xCCBFC2), sakura = color(0xF5AEC4), screen = color(0x0C0C0F)
    static let yellow = color(0xFFD479), grey = color(0x9E9E9E)
    private static let ink: [Character: CGColor] = ["#": color(0xF7ECF8), "o": color(0xFF8FB1), "b": color(0x7CCBFF), "y": yellow]
    private static let bitInk: [Character: CGColor] = ["w": color(0xFFFFFF), "y": yellow, "k": color(0xB9A9EE), "b": color(0x4AA8EE), "o": color(0xFF6F9C)]
    private static let shade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [fur, color(0xE6DDDF)] as CFArray, locations: [0, 1])!

    /// How far arms, hearts and the bulb can reach outside the 120 x 108 cat.
    static let reach = NSEdgeInsets(top: 30, left: 26, bottom: 22, right: 26)

    // MARK: Shapes, on a 120 x 108 grid

    private static func path(_ build: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); build(p); return p }
    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private static let body = path {
        $0.move(to: p(22, 102))
        $0.addCurve(to: p(3, 74), control1: p(9, 102), control2: p(3, 90))
        $0.addCurve(to: p(17, 33), control1: p(3, 56), control2: p(12, 43))
        $0.addCurve(to: p(50, 20), control1: p(25, 24), control2: p(38, 20))
        $0.addCurve(to: p(70, 20), control1: p(56, 18.5), control2: p(64, 18.5))
        $0.addCurve(to: p(103, 33), control1: p(82, 20), control2: p(95, 24))
        $0.addCurve(to: p(117, 74), control1: p(108, 43), control2: p(117, 56))
        $0.addCurve(to: p(98, 102), control1: p(117, 90), control2: p(111, 102))
        $0.closeSubpath()
    }
    private static let ear = path {
        $0.move(to: p(17, 33))
        $0.addCurve(to: p(31, 3), control1: p(20.5, 26), control2: p(24, 5))
        $0.addCurve(to: p(50, 20), control1: p(37, 2), control2: p(44, 11))
        $0.addLine(to: p(48, 34)); $0.addLine(to: p(20, 42)); $0.closeSubpath()
    }
    private static let earPink = path {
        $0.move(to: p(24, 27))
        $0.addCurve(to: p(31.5, 9), control1: p(25, 19), control2: p(28, 10))
        $0.addCurve(to: p(42, 21), control1: p(35, 9), control2: p(39, 15))
        $0.addCurve(to: p(24, 27), control1: p(36, 22), control2: p(29, 24))
        $0.closeSubpath()
    }
    private static let paw = CGPath(roundedRect: CGRect(x: -12, y: -7, width: 24, height: 14), cornerWidth: 7, cornerHeight: 7, transform: nil)
    private static let pads = path { q in
        q.addEllipse(in: CGRect(x: -4, y: -0.8, width: 8, height: 5.6))
        for (x, y) in [(-5.4, -1.8), (-1.9, -3.6), (1.9, -3.6), (5.4, -1.8)] { q.addEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)) }
    }
    private static let logo = path { q in
        q.addEllipse(in: CGRect(x: 55.6, y: 94.6, width: 8.8, height: 6.8))
        for (x, y) in [(54.6, 93.4), (58.3, 91.2), (61.7, 91.2), (65.4, 93.4)] { q.addEllipse(in: CGRect(x: x - 1.7, y: y - 1.7, width: 3.4, height: 3.4)) }
    }
    private static let bookCover = path {
        $0.move(to: p(60, 86)); $0.addCurve(to: p(30, 83), control1: p(50, 80), control2: p(38, 80)); $0.addLine(to: p(30, 113))
        $0.addCurve(to: p(60, 116), control1: p(38, 110), control2: p(50, 110)); $0.addCurve(to: p(90, 113), control1: p(70, 110), control2: p(82, 110))
        $0.addLine(to: p(90, 83)); $0.addCurve(to: p(60, 86), control1: p(82, 80), control2: p(70, 80)); $0.closeSubpath()
    }
    private static let mugHandle = path {
        $0.move(to: p(15, -7)); $0.addLine(to: p(19, -7)); $0.addArc(center: p(19, -0.5), radius: 6.5, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false); $0.addLine(to: p(15, 6))
    }
    private static let question = path { q in
        for (x, y, w) in [(1, 0, 4), (0, 1, 2), (4, 1, 2), (4, 2, 2), (2, 3, 3), (2, 4, 2), (2, 6, 2)] as [(CGFloat, CGFloat, CGFloat)] { q.addRect(CGRect(x: x * 2 - 6, y: y * 3 - 10.5, width: w * 2, height: 3)) }
    }

    // MARK: The whole cat

    static func draw(_ pose: Pose, in r: NSRect, outlined: Bool) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: r.minX, y: r.minY); c.scaleBy(x: r.width / 120, y: r.width / 120)
        func fill(_ path: CGPath, _ color: CGColor) { c.addPath(path); c.setFillColor(color); c.fillPath() }
        func round(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double, _ color: CGColor) {
            fill(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(radius, h / 2), cornerHeight: min(radius, h / 2), transform: nil), color)
        }
        func turned(_ degrees: Double, _ x: Double, _ y: Double) { c.translateBy(x: x, y: y); c.rotate(by: degrees * .pi / 180); c.translateBy(x: -x, y: -y) }
        func furry(_ path: CGPath) {
            c.saveGState(); c.addPath(path); c.clip()
            c.drawLinearGradient(shade, start: p(0, 3), end: p(0, 102), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
        }
        func moveWithBody() {
            c.translateBy(x: 0, y: pose.up); turned(pose.tilt, pose.pivotX, pose.pivotY)
            c.translateBy(x: 60, y: 104); c.scaleBy(x: pose.wide, y: pose.tall); c.translateBy(x: -60, y: -104)
        }
        func bits() {
            c.setShouldAntialias(false); defer { c.setShouldAntialias(true) }
            for b in pose.bits {
                let cells = b.rows.enumerated().flatMap { j, row in row.enumerated().filter { $1 != "." }.map { i, ch in
                    (CGRect(x: b.x + Double(i) * b.cell, y: b.y + Double(j) * b.cell, width: b.cell, height: b.cell), ch)
                } }
                if outlined { // white marks need an edge to show on a white window
                    c.setFillColor(color(0x5B5278)); c.fill(cells.map { $0.0.insetBy(dx: -0.8, dy: -0.8) })
                }
                for (cell, ch) in cells { c.setFillColor(bitInk[ch == "k" ? "k" : b.ink]!); c.fill(cell) }
            }
        }

        if pose.bitsBehind { bits() }

        c.saveGState(); moveWithBody()
        func ears(_ paint: (CGPath, Bool) -> Void) {
            for (angle, flipped) in [(pose.leftEar, false), (pose.rightEar, true)] {
                c.saveGState()
                if flipped { c.translateBy(x: 120, y: 0); c.scaleBy(x: -1, y: 1) }
                let a = flipped ? -angle : angle
                turned(a, a < 0 ? 46 : 22, a < 0 ? 24 : 34) // hinge at the side that would otherwise poke out
                paint(ear, false); paint(earPink, true)
                c.restoreGState()
            }
        }
        if outlined { // keeps a white cat visible on a white window
            c.setStrokeColor(edge); c.setLineWidth(1.5)
            ears { path, pink in if !pink { c.addPath(path); c.strokePath() } }
            c.addPath(body); c.strokePath()
        }
        ears { path, pink in if pink { fill(path, sakura) } else { furry(path) } }
        furry(body)
        round(18, 34, 84, 57, 9, screen)
        c.translateBy(x: 24, y: 39); c.scaleBy(x: 1.5, y: 1.5)
        c.setShouldAntialias(pose.tilt != 0)
        for (path, color) in facePaths(pose.face) { fill(path, color) }
        c.setShouldAntialias(true)
        c.restoreGState()

        c.saveGState()
        if !pose.pawsStay { moveWithBody() }
        if pose.laptop > 0 {
            round(31, 109 - 27 * pose.laptop, 58, 27 * pose.laptop, 4, color(0x8A80AA))
            if pose.laptop > 0.9 { fill(logo, color(0xFFD3E0)) }
            round(8, 107, 104, 6, 3, color(0x5B5278))
        }
        if pose.book {
            fill(bookCover, color(0x7C69DB))
            c.setStrokeColor(color(0x4C3CA3)); c.setLineWidth(2.5); c.strokeLineSegments(between: [p(60, 86), p(60, 116)])
            if pose.page > 0.01, pose.page < 0.99 {
                let x = 60 + 28 * cos(pose.page * .pi), y = 84 - 16 * sin(pose.page * .pi)
                fill(path {
                    $0.move(to: p(60, 87)); $0.addQuadCurve(to: p(x, y), control: p((60 + x) / 2, y - 4)); $0.addLine(to: p(x, y + 27))
                    $0.addQuadCurve(to: p(60, 115), control: p((60 + x) / 2, y + 25)); $0.closeSubpath()
                }, color(0xFFF7E6))
            }
        }
        if let m = pose.mug {
            c.saveGState(); c.translateBy(x: m.x, y: m.y); c.rotate(by: m.angle * .pi / 180)
            c.addPath(mugHandle); c.setStrokeColor(color(0xE8658C)); c.setLineWidth(3.4); c.strokePath()
            round(-17, -14, 34, 28, 6, color(0xE8658C)); round(-17, -14, 34, 6, 3, color(0xF58DAC))
            c.restoreGState()
        }
        if let s = pose.sign {
            c.saveGState(); c.translateBy(x: s.x, y: s.y); c.rotate(by: s.angle * .pi / 180)
            round(-22, -15, 44, 30, 5, color(0x3F3566)); fill(question, yellow)
            c.restoreGState()
        }
        for (paw, showsPads) in [(pose.left, false), (pose.right, pose.beans)] {
            c.saveGState(); c.translateBy(x: paw.x, y: paw.y); c.rotate(by: paw.angle * .pi / 180); c.scaleBy(x: paw.scale, y: paw.scale)
            fill(Self.paw, fur); c.addPath(Self.paw); c.setStrokeColor(edge); c.setLineWidth(0.75); c.strokePath()
            if showsPads { fill(pads, sakura) }
            c.restoreGState()
        }
        c.restoreGState()
        if !pose.bitsBehind { bits() }
    }

    /// Pixel faces are built once, then reused.
    private static var faces: [Face: [(CGPath, CGColor)]] = [:]
    private static func facePaths(_ face: Face) -> [(CGPath, CGColor)] {
        if let known = faces[face] { return known }
        let paths = ink.mapValues { _ in CGMutablePath() }
        for (y, row) in face.rows().enumerated() {
            let cells = Array(row); var x = 0
            while x < cells.count {
                var n = 1; while x + n < cells.count, cells[x + n] == cells[x] { n += 1 }
                paths[cells[x]]?.addRect(CGRect(x: x, y: y, width: n, height: 1))
                x += n
            }
        }
        let made = paths.map { ($1 as CGPath, ink[$0]!) }
        faces[face] = made
        return made
    }

    // MARK: Notch size

    static let tinyBox = NSSize(width: 36, height: 32)
    private static let tinyHead = path {
        $0.move(to: p(6, 19.5)); $0.addCurve(to: p(0.5, 13), control1: p(2, 19.5), control2: p(0.5, 16.5)); $0.addCurve(to: p(4, 1), control1: p(0.5, 9), control2: p(2, 1.6))
        $0.addCurve(to: p(8.5, 4.2), control1: p(5.6, 0.6), control2: p(7.2, 2.6)); $0.addCurve(to: p(13.5, 4.2), control1: p(10, 3.8), control2: p(12, 3.8))
        $0.addCurve(to: p(18, 1), control1: p(14.8, 2.6), control2: p(16.4, 0.6)); $0.addCurve(to: p(21.5, 13), control1: p(20, 1.6), control2: p(21.5, 9))
        $0.addCurve(to: p(16, 19.5), control1: p(21.5, 16.5), control2: p(20, 19.5)); $0.closeSubpath()
    }
    private static let tinyEars = path {
        $0.addLines(between: [p(3, 6.4), p(4.4, 2.5), p(7.2, 5.4)]); $0.closeSubpath(); $0.addLines(between: [p(19, 6.4), p(17.6, 2.5), p(14.8, 5.4)]); $0.closeSubpath()
    }

    static func drawTiny(_ pose: TinyPose, at origin: NSPoint) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: origin.x, y: origin.y)
        func bar(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: CGColor) { // x and y are the middle
            let r = min(w, h) / 2
            c.addPath(CGPath(roundedRect: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)); c.setFillColor(color); c.fillPath()
        }
        c.saveGState()
        c.translateBy(x: 8.5, y: 6 + pose.up); c.translateBy(x: 11, y: 18); c.rotate(by: pose.tilt * .pi / 180); c.translateBy(x: -11, y: -18)
        c.setAlpha(pose.dim ? 0.6 : 1)
        c.addPath(tinyHead); c.setFillColor(fur); c.fillPath()
        c.addPath(tinyEars); c.setFillColor(sakura); c.fillPath()
        c.setAlpha(1)
        c.addPath(CGPath(roundedRect: CGRect(x: 3, y: 7, width: 16, height: 10), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)); c.setFillColor(color(0)); c.fillPath()
        let eye = pose.yellow ? yellow : pose.dim ? grey : ink["#"]!
        func happy(_ x: Double) {
            c.move(to: p(x - 2.3, 13.4)); c.addCurve(to: p(x + 2.3, 13.4), control1: p(x - 2, 9.6), control2: p(x + 2, 9.6))
            c.addLine(to: p(x + 1.1, 13.4)); c.addCurve(to: p(x - 1.1, 13.4), control1: p(x + 0.9, 11.3), control2: p(x - 0.9, 11.3)); c.closePath()
            c.setFillColor(eye); c.fillPath()
        }
        switch pose.eyes {
        case .open(let dx, let dy, let h): for x in [7.75, 14.25] { bar(x + dx, 12 + dy, 2.5, h, eye) }
        case .shut: for x in [7.75, 14.25] { bar(x, 12.4, 3.5, 1, eye) }
        case .happy: happy(7.75); happy(14.25)
        case .wink: bar(7.75, 12, 2.5, 4.5, eye); happy(14.25)
        }
        c.restoreGState()
        if pose.laptop {
            c.addPath(CGPath(roundedRect: CGRect(x: 12.5, y: 20.5, width: 14, height: 7.5), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil)); c.setFillColor(color(0x8A80AA)); c.fillPath()
            bar(19.5, 28.3, 23, 1.8, color(0x5B5278))
            bar(10.1, pose.leftPaw + 1.7, 5, 3.4, fur); bar(28.9, pose.rightPaw + 1.7, 5, 3.4, fur)
        }
        let mark = pose.pinkMarks ? ink["o"]! : pose.dim ? grey : yellow
        for m in pose.marks {
            switch m {
            case .dot(let x, let y, let w, let h): bar(x, y, w, h, mark)
            case .z(let x, let y, let s):
                c.addLines(between: [p(x, y), p(x + 4 * s, y), p(x + 4 * s, y + s), p(x + 1.6 * s, y + 3 * s), p(x + 4 * s, y + 3 * s), p(x + 4 * s, y + 4 * s), p(x, y + 4 * s), p(x, y + 3 * s), p(x + 2.4 * s, y + s), p(x, y + s)])
                c.closePath(); c.setFillColor(mark); c.fillPath()
            }
        }
    }
}
