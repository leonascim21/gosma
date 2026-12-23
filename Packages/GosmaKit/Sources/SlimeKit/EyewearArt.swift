import DuelCore
import SwiftUI

/// The head as eyewear meets it, in face space: origin between the eyes, already tilted with the body.
struct HeadFit {
    let outline: [Vec]
    /// The goo it sits on, for shade and reflected colour. Nil when shown by itself.
    let tones: SlimeTones?

    /// Slimmer than the slime, so eyewear shown alone fills its cell.
    static let alone = HeadFit(outline: BodyFrame.resting.outline.map { ($0 + Vec(0, 55)) * Vec(0.8, 1) }, tones: nil)

    var top: Double { outline.reduce(0) { min($0, $1.y) } }

    /// The ring that leaves sight at the given heights of the left and right edge.
    func ring(_ left: Double, _ right: Double) -> Ring { Ring(left: edge(-1, at: left), right: edge(1, at: right)) }

    func edge(_ side: Double, at y: Double) -> Vec {
        var reach = -Double.infinity
        for (a, b) in zip(outline, outline[1...] + outline[...0]) where (a.y - y) * (b.y - y) <= 0 && a.y != b.y {
            reach = max(reach, mix(a.x, b.x, (y - a.y) / (b.y - a.y)) * side)
        }
        return reach.isFinite ? Vec(reach * side, y) : outline[0]
    }
}

/// Draws eyewear in face space, held by the head it goes around.
struct EyewearArt {
    private let eyewear: SlimeEyewear
    private let facing: Double
    private let head: HeadFit
    private let ring: Ring

    private static let lensRadius = 15.7
    /// Lenses sit a touch outside the eyes, which leaves the bridge room.
    private static let reach = FacePainter.eyeSpacing + 0.9

    init(_ eyewear: SlimeEyewear, facing: Double, head: HeadFit) {
        self.eyewear = eyewear
        self.facing = facing
        self.head = head
        ring = head.ring(-14, -14).grown(2.5)
    }

    private var isWorn: Bool { head.tones != nil }

    // MARK: On the goo

    /// The shade on the goo, to go under the eyes.
    func drawContact(in context: GraphicsContext) {
        guard let tones = head.tones else { return }
        onHead(context) { context in
            let shade = tones.deep.opacity(0.8)
            switch eyewear {
            case .none: break
            case .roundGlasses, .sunglasses, .heartGlasses:
                var edge = temples
                for side in [-1.0, 1.0] { edge.addPath(rim.applying(placement(side))) }
                context.shade(under: edge, shade, drop: Vec(1.5, 3.5), width: 10)
                for side in [-1.0, 1.0] { drawGlass(rim.applying(placement(side)), in: context) }
            case .monocle:
                let rim = rim.applying(placement(1))
                context.shade(under: rim, shade, drop: Vec(2, 4), width: 13)
                // It is pressed into the goo, which plumps up around the lower side and catches the light.
                let lip = Path(ellipseAt: pt(1, 1.5), Self.lensRadius + 1, Self.lensRadius + 1).applying(placement(1))
                context.shade(under: lip, tones.light.opacity(0.6), drop: .zero, width: 5.5)
                context.shade(under: chain, shade, drop: Vec(1, 2), width: 5)
                drawGlass(rim, in: context)
            case .eyepatch:
                context.shade(under: Path(strap.front, closed: false), shade, drop: Vec(0.5, 2.5), width: 9)
                context.shade(under: patch.applying(patchPlacement), shade, drop: Vec(1.5, 3), width: 8)
            }
        }
    }

    /// The glass itself lies under the eyes, so they stay crisp behind it.
    private func drawGlass(_ lens: Path, in context: GraphicsContext) {
        let clear = isWorn ? Color.white.opacity(0.22) : Tone(0.55, 0.80, 1).opacity(0.4)
        context.fill(lens, with: .color(eyewear == .heartGlasses ? Tone(1, 0.50, 0.68).opacity(0.85) : clear))
        gleam(lens, isWorn ? 0.6 : 0.95, in: context)
    }

    func draw(in context: GraphicsContext) {
        switch eyewear {
        case .none: break
        case .roundGlasses: drawRound(in: context)
        case .sunglasses: drawSunglasses(in: context)
        case .heartGlasses: drawHearts(in: context)
        case .monocle: drawMonocle(in: context)
        case .eyepatch: drawEyepatch(in: context)
        }
    }

    /// What goes around the head is cut off exactly where the goo turns away.
    private func onHead(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        isWorn ? context.inside(Path(smoothlyClosing: head.outline), draw) : draw(context)
    }

    // MARK: Lenses

    /// From lens space (x points away from the nose) to the front of the face, turned a little with the head's curve.
    private func placement(_ side: Double) -> CGAffineTransform {
        let x = side * Self.reach * (1 - 0.05 * abs(facing)) + facing
        let across = ((x - ring.center.x) / ring.half).clamped(to: -0.8...0.8), front = (1 - across * across).squareRoot()
        return CGAffineTransform(translationX: x, y: -1.2).rotated(by: -ring.tip * across / front * 0.8)
            .scaledBy(x: side * mix(1, front, 0.35), y: 1)
    }

    /// The middle of the rim's thickness, in lens space.
    private var rim: Path {
        switch eyewear {
        case .sunglasses: shade
        case .heartGlasses: heart
        default: Path(ellipseAt: .zero, Self.lensRadius, Self.lensRadius)
        }
    }

    private var shade: Path {
        var lens = Path()
        lens.move(to: pt(-13, -10.5))
        lens.addCurve(to: pt(14, -12.5), control1: pt(-5, -12), control2: pt(6, -13))
        lens.addCurve(to: pt(17.5, -8.5), control1: pt(17, -12.3), control2: pt(18, -11))
        lens.addCurve(to: pt(3, 12.5), control1: pt(16.5, 4), control2: pt(12.5, 12.5))
        lens.addCurve(to: pt(-14.5, -6), control1: pt(-8, 12.5), control2: pt(-13.5, 4))
        lens.addCurve(to: pt(-13, -10.5), control1: pt(-14.9, -8.6), control2: pt(-14.8, -10.2))
        lens.closeSubpath()
        return lens
    }

    /// Plumper than a playing-card heart, to leave the eye room.
    private var heart: Path {
        var heart = Path()
        heart.move(to: pt(0, 17.5))
        heart.addCurve(to: pt(9, -17), control1: pt(17, 9.5), control2: pt(25, -16.5))
        heart.addCurve(to: pt(0, -12.5), control1: pt(4.5, -17), control2: pt(1.2, -15))
        heart.addCurve(to: pt(-9, -17), control1: pt(-1.2, -15), control2: pt(-4.5, -17))
        heart.addCurve(to: pt(0, 17.5), control1: pt(-25, -16.5), control2: pt(-17, 9.5))
        heart.closeSubpath()
        return heart
    }

    // MARK: Frames

    /// The arms, from the hinges along the head to where it turns away.
    private var temples: Path {
        var path = Path()
        for side in [-1.0, 1.0] {
            let hinge = pt(eyewear == .heartGlasses ? 19 : 16.5, -6).applying(placement(side))
            let turn = acos(((hinge.x - ring.center.x) / ring.half).clamped(to: -1...1))
            let end = side > 0 ? 0 : Double.pi
            guard side * (ring.point(end).x - hinge.x) > 0 else { continue }
            path.addLines(ring.arc(from: turn, to: isWorn ? end : end - side * 0.75, steps: 16))
        }
        return path
    }

    /// A rounded bar, lit from the upper left, with the goo's colour coming back up from below.
    private func tube(_ path: Path, _ width: Double, _ material: Material, in context: GraphicsContext) {
        let box = path.boundingRect, start = pt(box.minX, box.minY), end = pt(box.maxX, box.maxY)
        func stroke(_ share: Double, _ shift: Double, _ near: Color, _ far: Color) {
            context.stroke(path.offsetBy(dx: shift * width * 0.8, dy: shift * width),
                           with: .linearGradient(Gradient(colors: [near, far]), startPoint: start, endPoint: end),
                           style: StrokeStyle(lineWidth: width * share, lineCap: .round, lineJoin: .round))
        }
        let dark = material.deep.mixed(with: material.base, 0.4)
        stroke(1, 0, dark.color, dark.mixed(with: material.deep, 0.6).color)
        if let tones = head.tones { stroke(0.34, 0.27, tones.base.opacity(0.15), tones.base.opacity(0.45)) }
        for step in 1...5 {
            let height = Double(step) / 5
            let near = material.base.mixed(with: material.light, height), far = dark.mixed(with: material.base, height)
            stroke(0.92 - 0.74 * height, -0.04 - 0.16 * height, near.opacity(0.55), far.opacity(0.55))
        }
        // The light itself, only where the bar faces it.
        context.stroke(path.offsetBy(dx: -0.18 * width, dy: -0.22 * width), with: .linearGradient(
            Gradient(stops: [.init(color: .white.opacity(0.32), location: 0), .init(color: .white.opacity(0), location: 0.42)]),
            startPoint: start, endPoint: end), style: StrokeStyle(lineWidth: width * 0.17, lineCap: .round, lineJoin: .round))
    }

    private func bridge(_ inner: Double, _ y: Double, rise: Double) -> Path {
        let left = pt(-inner, y).applying(placement(-1)), right = pt(-inner, y).applying(placement(1))
        var bridge = Path()
        bridge.move(to: left)
        bridge.addQuadCurve(to: right, control: pt((left.x + right.x) / 2, (left.y + right.y) / 2 - rise))
        return bridge
    }

    /// One soft reflection, from the upper left of the glass down to a clean curve.
    private func gleam(_ lens: Path, _ strength: Double, in context: GraphicsContext) {
        let box = lens.boundingRect
        context.inside(lens) { context in
            context.fill(Path(ellipseAt: pt(box.minX + 1, box.minY + 1), box.width * 0.6, box.height * 0.62),
                         Gradient(colors: [.white.opacity(strength * 0.4), .white.opacity(strength * 0.1)]),
                         from: pt(box.minX + 3, box.minY + 3), to: pt(box.midX, box.midY + 1))
        }
    }

    private func drawRound(in context: GraphicsContext) {
        let shell = Material(light: Tone(0.95, 0.62, 0.36), base: Tone(0.55, 0.26, 0.15), deep: Tone(0.28, 0.10, 0.09))
        onHead(context) { tube(temples, 4.4, shell, in: $0) }
        tube(bridge(15.5, -4, rise: 7), 4.4, shell, in: context)
        for side in [-1.0, 1.0] {
            let lens = rim.applying(placement(side))
            if !isWorn { drawGlass(lens, in: context) }
            gleam(lens, 0.2, in: context)
            tube(lens, 5, shell, in: context)
        }
    }

    private func drawSunglasses(in context: GraphicsContext) {
        let coal = Material.coal
        onHead(context) { tube(temples, 5, coal, in: $0) }
        tube(bridge(13.5, -7, rise: 3), 5.4, coal, in: context)
        for side in [-1.0, 1.0] {
            let lens = rim.applying(placement(side)), box = lens.boundingRect
            context.fill(lens, from: Tone(0.07, 0.05, 0.14).color, to: Tone(0.30, 0.25, 0.46).color, y: box.minY, box.maxY)
            gleam(lens, 0.85, in: context)
            tube(lens, 4.6, coal, in: context)
        }
    }

    private func drawHearts(in context: GraphicsContext) {
        let rose = Material.rose
        onHead(context) { tube(temples, 4.4, rose, in: $0) }
        tube(bridge(19, -5, rise: 3.5), 4.4, rose, in: context)
        for side in [-1.0, 1.0] {
            let lens = rim.applying(placement(side))
            if !isWorn { drawGlass(lens, in: context) }
            context.fill(lens, with: .color(rose.base.opacity(0.14)))
            gleam(lens, 0.2, in: context)
            tube(lens, 4.8, rose, in: context)
        }
    }

    // MARK: Monocle

    /// From the rim down across the cheek and around the side, always the same length.
    private var chain: Path {
        let start = pt(11.5, 12.5).applying(placement(1))
        let end = isWorn ? head.edge(1, at: 14) + Vec(2, 0) : Vec(start.x + 19, start.y + 8)
        let sag = isWorn ? (46 - (end.x - start.x)).clamped(to: 12...34) : 15
        var chain = Path()
        chain.move(to: start)
        chain.addCurve(to: end.point, control1: pt(mix(start.x, end.x, 0.15), start.y + sag),
                       control2: pt(mix(start.x, end.x, 0.7), end.y + sag))
        return chain
    }

    private func drawMonocle(in context: GraphicsContext) {
        // Deeper in the shade than other gold, or it gets lost on yellow goo.
        let gold = Material(light: Material.gold.light, base: Material.gold.base, deep: Tone(0.74, 0.34, 0.02))
        let lens = rim.applying(placement(1))
        if !isWorn { drawGlass(lens, in: context) }
        onHead(context) { context in
            func beads(_ width: Double, _ color: Color, _ shift: Double) {
                context.stroke(chain.offsetBy(dx: shift, dy: shift), with: .color(color),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, dash: [0.1, 3.1]))
            }
            beads(3, gold.deep.color, 0)
            beads(2.2, gold.base.color, -0.2)
            beads(1, gold.light.color, -0.5)
        }
        gleam(lens, 0.2, in: context)
        tube(lens, 5, gold, in: context)
        context.ball(pt(11.5, 12.5).applying(placement(1)), 2.8, gold)
        if !isWorn, let end = chain.currentPoint { context.ball(end, 3.4, gold) }
    }

    // MARK: Eyepatch

    /// Tilted around the head: low past the patch, clear of the open eye even when it looks up.
    private var strap: Ring {
        var ring = head.ring(-8, max(-31, head.top * 0.76)).grown(isWorn ? 2.5 : -4)
        ring.tip = 0.12
        return ring
    }

    private var patchPlacement: CGAffineTransform { placement(-1).scaledBy(x: -1, y: 1).rotated(by: -0.08) }

    private var patch: Path {
        var patch = Path()
        patch.move(to: pt(-12, -12))
        patch.addCurve(to: pt(13, -13), control1: pt(-5, -15), control2: pt(6, -15.5))
        patch.addCurve(to: pt(1, 16), control1: pt(20, -10), control2: pt(14.5, 16))
        patch.addCurve(to: pt(-12, -12), control1: pt(-12.5, 16), control2: pt(-20, -9))
        patch.closeSubpath()
        return patch
    }

    private func drawEyepatch(in context: GraphicsContext) {
        let leather = Material.coal
        if !isWorn { tube(Path(strap.back, closed: false), 4, Material(light: leather.base, base: leather.deep, deep: leather.deep), in: context) }
        onHead(context) { tube(Path(strap.front, closed: false), 4.6, leather, in: $0) }
        var context = context
        context.concatenate(patchPlacement)
        context.fill(patch, with: .radialGradient(leather.gradient, center: pt(-6, -9), startRadius: 0, endRadius: 30))
        context.inside(patch) { context in
            context.soften(9, steps: 6) { context, width, share in
                context.stroke(patch.offsetBy(dx: -1, dy: -1.5), with: .color(leather.deep.opacity(0.8 * share)), lineWidth: width)
            }
        }
        let seam = patch.applying(CGAffineTransform(scaleX: 0.8, y: 0.8))
        context.stroke(seam, with: .color(leather.light.mixed(with: .white, 0.3).opacity(0.8)),
                       style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [2.4, 2.93]))
        context.fill(.heart(at: pt(0.2, 0.9), 5.6), with: .color(leather.deep.opacity(0.8)))
        context.fill(.heart(at: pt(0, 0), 5.6), Material.rose.gradient, from: pt(-4, -7), to: pt(4, 9))
    }
}
