import SwiftUI

/// Goo knocked out of a slime: droplets and strands that fly, fall and splat on the floor.
struct GooBurst: Sendable {
    private struct Droplet: Sendable {
        var position: Vec
        var velocity: Vec
        var radius: Double
        /// Depth of the floor where it lands, so splats don't line up in a row.
        var ground: Double
        /// Where its strand is still attached to the body, if it has one.
        var root: Vec?
        var isInFront: Bool
        var landedAt: Double?
    }

    private static let gravity = 1700.0
    private static let strandLife = 0.24

    private var droplets: [Droplet]
    private var age = 0.0
    private let tones: SlimeTones

    /// - span: range of x where goo may land, so it never flies out of the picture.
    init(from center: Vec, count: Int, power: Double, span: ClosedRange<Double>, tones: SlimeTones, seed: Double) {
        self.tones = tones
        droplets = (0..<count).map { index in
            func random(_ salt: Double) -> Double { hash01(Double(index) + 1, seed + salt) }
            // Fan out evenly, with some disorder.
            let fan = (Double(index) + 0.2 + 0.6 * random(1)) / Double(count) * 2 - 1
            let start = center + Vec(fan * 62, -14 - 20 * random(2))
            let up = (260 + 330 * random(3)) * power * (1 - 0.35 * abs(fan))
            let flight = 2 * up / Self.gravity + 0.06
            let target = (center.x + fan * (70 + 95 * random(4)) * power).clamped(to: span)
            let isStrand = index.isMultiple(of: 3)
            return Droplet(
                position: start,
                velocity: Vec((target - start.x) / flight, -up),
                radius: isStrand ? 7 + 4.5 * random(5) : 2.6 + 6 * random(5) * random(6),
                ground: 1 + 11 * random(7),
                root: isStrand ? center + Vec(fan * 56, -12) : nil,
                isInFront: abs(fan) > 0.5 && random(8) > 0.6
            )
        }
    }

    var isOver: Bool { age > 0.3 && droplets.allSatisfy { $0.landedAt.map { age - $0 > Self.splatLife } ?? false } }

    mutating func step(_ dt: Double) {
        age += dt
        for i in droplets.indices where droplets[i].landedAt == nil {
            droplets[i].velocity.y += Self.gravity * dt
            droplets[i].position += droplets[i].velocity * dt
            if droplets[i].velocity.y > 0, droplets[i].position.y >= droplets[i].ground {
                droplets[i].position.y = droplets[i].ground
                droplets[i].landedAt = age
            }
        }
    }

    // MARK: Drawing

    /// Small puddles that spread and dry out.
    func drawSplats(in context: GraphicsContext) {
        for droplet in droplets {
            guard let landedAt = droplet.landedAt else { continue }
            let time = age - landedAt
            let fade = 1 - smoothstep(Self.splatLife * 0.4...Self.splatLife, time)
            guard fade > 0 else { continue }
            let spread = 1 + 1.1 * (1 - exp(-time * 22))
            let (rx, ry) = (droplet.radius * spread, droplet.radius * (0.42 + 0.5 * exp(-time * 26)))
            var context = context
            context.opacity = fade
            let center = pt(droplet.position.x, droplet.position.y - ry * 0.4)
            let splat = Path(ellipseAt: center, rx, ry)
            context.fill(splat, from: tones.light.mixed(with: tones.base, 0.7).color, to: tones.deep.color, y: center.y - ry, center.y + ry * 1.3)
            context.fill(Path(ellipseAt: pt(center.x - rx * 0.35, center.y - ry * 0.35), rx * 0.28, ry * 0.2), with: .color(.white.opacity(0.85)))
        }
    }

    /// Airborne goo. Droplets close together fuse, and strands stay hooked to the body.
    func drawGoo(in context: GraphicsContext) {
        guard droplets.contains(where: { $0.landedAt == nil && !$0.isInFront }) else { return }
        context.drawLayer { layer in
            layer.clipToLayer { mask in
                mask.addFilter(.alphaThreshold(min: 0.5, color: .black))
                mask.addFilter(.blur(radius: 3.2))
                mask.drawLayer { blobs in
                    for droplet in droplets where droplet.landedAt == nil && !droplet.isInFront {
                        drawBlob(droplet, in: blobs)
                    }
                }
            }
            layer.fill(Path(CGRect(x: -400, y: -400, width: 800, height: 440)), with: .linearGradient(
                Gradient(colors: [tones.light.mixed(with: tones.base, 0.85).color, tones.base.color, tones.base.mixed(with: tones.deep, 0.7).color]), startPoint: pt(0, -110), endPoint: pt(0, 6)))
        }
        // One glint per lump: fused droplets are a single surface.
        var glints: [Droplet] = []
        for droplet in droplets.sorted(by: { $0.radius > $1.radius }) where droplet.landedAt == nil && !droplet.isInFront && droplet.radius > 3.5 {
            guard glints.allSatisfy({ ($0.position - droplet.position).length > $0.radius + droplet.radius }) else { continue }
            glints.append(droplet)
            drawShine(droplet, in: context)
        }
    }

    /// The few drops that fly between the viewer and the slimes.
    func drawFront(in context: GraphicsContext) {
        for droplet in droplets where droplet.landedAt == nil && droplet.isInFront {
            let radius = droplet.radius
            context.at(droplet.position.point, angle: atan2(droplet.velocity.y, droplet.velocity.x)) { context in
                let long = radius * (1 + min(droplet.velocity.length / 1400, 0.5))
                context.fill(Path(ellipseAt: .zero, long, radius * radius / long), with: .radialGradient(
                    tones.gooGradient, center: pt(0, 0), startRadius: 0, endRadius: long * 1.2))
            }
            drawShine(droplet, in: context)
        }
    }

    private func drawBlob(_ droplet: Droplet, in context: GraphicsContext) {
        let angle = atan2(droplet.velocity.y, droplet.velocity.x)
        let long = 1 + min(droplet.velocity.length / 1100, 0.6)
        context.at(droplet.position.point, angle: angle) {
            $0.fill(Path(ellipseAt: .zero, droplet.radius * long + 0.8, droplet.radius / long.squareRoot() + 0.8), with: .color(.black))
        }
        guard let root = droplet.root, age < Self.strandLife else { return }
        // Thins out in the middle until it snaps.
        let life = age / Self.strandLife
        for step in 0..<9 {
            let t = Double(step) / 9
            let neck = 1 - life * (0.45 + 0.9 * sin(t * .pi))
            let radius = mix(10, droplet.radius * 0.8, t) * neck
            guard radius > 1 else { continue }
            let sag = Vec(0, 10 * sin(t * .pi) * life)
            context.fill(Path(ellipseAt: (mix(root, droplet.position, t) + sag).point, radius, radius), with: .color(.black))
        }
    }

    private func drawShine(_ droplet: Droplet, in context: GraphicsContext) {
        let radius = droplet.radius
        context.fill(Path(ellipseAt: pt(droplet.position.x - radius * 0.3, droplet.position.y - radius * 0.35), radius * 0.28, radius * 0.24),
                     with: .color(.white.opacity(0.9)))
    }

    private static let splatLife = 0.75
}
