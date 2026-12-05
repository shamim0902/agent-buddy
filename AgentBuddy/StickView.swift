import SwiftUI

// An original stick-figure avatar drawn on a little "paper" stage, in the energetic
// style of classic stick animation. Limbs use two-bone IK: each pose only says where
// the hips, hands and feet go, and elbows / knees follow.

// MARK: - Pose

struct StickPose {
    var hip = CGPoint(x: 110, y: 126)          // world position
    var torso: Double = 0                        // degrees, + leans forward
    var head: Double = 0                         // head tilt, degrees
    var handBack = CGVector(dx: -6, dy: 36)      // relative to the shoulder (facing right)
    var handFront = CGVector(dx: 8, dy: 36)
    var footBack = CGVector(dx: -9, dy: 50)      // relative to the hip
    var footFront = CGVector(dx: 9, dy: 50)
    var rotation: Double = 0                     // whole body, degrees, around the hip
    var facing: Double = 1                       // 1 right, -1 left (blends through 0 = turning)

    static func lerp(_ a: StickPose, _ b: StickPose, _ k: Double) -> StickPose {
        func l(_ x: Double, _ y: Double) -> Double { x + (y - x) * k }
        func p(_ x: CGPoint, _ y: CGPoint) -> CGPoint { CGPoint(x: l(x.x, y.x), y: l(x.y, y.y)) }
        func v(_ x: CGVector, _ y: CGVector) -> CGVector { CGVector(dx: l(x.dx, y.dx), dy: l(x.dy, y.dy)) }
        return StickPose(hip: p(a.hip, b.hip), torso: l(a.torso, b.torso), head: l(a.head, b.head),
                         handBack: v(a.handBack, b.handBack), handFront: v(a.handFront, b.handFront),
                         footBack: v(a.footBack, b.footBack), footFront: v(a.footFront, b.footFront),
                         rotation: l(a.rotation, b.rotation), facing: l(a.facing, b.facing))
    }
}

/// Remembers the last pose so a new activity blends in instead of snapping.
final class StickAnimator {
    private var activity: Activity?
    private var switchAt = 0.0
    private var from = StickPose()
    private var last = StickPose()

    func pose(_ a: Activity, t: Double, target: StickPose) -> StickPose {
        if activity == nil { activity = a; last = target }
        if a != activity {
            activity = a
            switchAt = t
            from = last
        }
        let k = min(1, max(0, (t - switchAt) / 0.4))
        let e = k * k * (3 - 2 * k)
        last = StickPose.lerp(from, target, e)
        return last
    }
}

// MARK: - Scene

struct StickScene: View {
    let activity: Activity
    let t: Double
    var fur: CatColor = .orange
    @State private var animator = StickAnimator()

    private static let ground: CGFloat = 176
    private let torsoLen: CGFloat = 38, headR: CGFloat = 11
    private let upperArm: CGFloat = 22, foreArm: CGFloat = 21
    private let thigh: CGFloat = 26, shin: CGFloat = 26

    /// Ink colour: Claude's coat picks dark ink, Codex (black coat) is blue, the helper gray.
    private var ink: Color {
        switch fur {
        case .orange: Color(red: 0.13, green: 0.13, blue: 0.16)
        case .black: Color(red: 0.16, green: 0.38, blue: 0.86)
        case .gray: Color(red: 0.45, green: 0.47, blue: 0.53)
        case .cream: Color(red: 0.62, green: 0.38, blue: 0.2)
        }
    }
    private var accent: Color { activity.color }

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 240, size.height / 190)
            ctx.translateBy(x: (size.width - 240 * s) / 2, y: (size.height - 190 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            draw(&ctx)
        }
    }

    // MARK: drawing

    private func draw(_ ctx: inout GraphicsContext) {
        let G = Self.ground
        // paper stage
        let card = Path(roundedRect: CGRect(x: 4, y: 8, width: 232, height: 178), cornerRadius: 18)
        var shadow = ctx
        shadow.addFilter(.shadow(color: .black.opacity(0.25), radius: 6, y: 3))
        shadow.fill(card, with: .color(Color(red: 0.99, green: 0.98, blue: 0.95)))
        ctx.stroke(card, with: .color(.black.opacity(0.06)), lineWidth: 1)
        var groundLine = Path()
        groundLine.move(to: CGPoint(x: 16, y: G)); groundLine.addLine(to: CGPoint(x: 224, y: G))
        ctx.stroke(groundLine, with: .color(.black.opacity(0.18)), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        drawSet(&ctx)

        let pose = animator.pose(activity, t: t, target: target())
        // soft shadow under the figure
        let lift = max(0, G - 50 - pose.hip.y)
        let shadowW = max(14, 40 - lift * 0.5)
        ctx.fill(Path(ellipseIn: CGRect(x: pose.hip.x - shadowW / 2, y: G - 3, width: shadowW, height: 6)),
                 with: .color(.black.opacity(max(0.05, 0.16 - Double(lift) * 0.003))))

        drawFigure(&ctx, pose)
        drawEffects(&ctx, pose)
    }

    /// Furniture and props that belong to the stage for this activity.
    private func drawSet(_ ctx: inout GraphicsContext) {
        let G = Self.ground
        let line = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        let wood = Color(red: 0.55, green: 0.38, blue: 0.25)
        switch activity {
        case .coding, .working, .reading:
            // stool
            var stool = Path()
            stool.move(to: CGPoint(x: 92, y: 141)); stool.addLine(to: CGPoint(x: 126, y: 141))
            stool.move(to: CGPoint(x: 97, y: 141)); stool.addLine(to: CGPoint(x: 94, y: G))
            stool.move(to: CGPoint(x: 121, y: 141)); stool.addLine(to: CGPoint(x: 124, y: G))
            ctx.stroke(stool, with: .color(wood), style: line)
            // desk
            var desk = Path()
            desk.move(to: CGPoint(x: 136, y: 140)); desk.addLine(to: CGPoint(x: 226, y: 140))
            desk.move(to: CGPoint(x: 142, y: 140)); desk.addLine(to: CGPoint(x: 142, y: G))
            desk.move(to: CGPoint(x: 220, y: 140)); desk.addLine(to: CGPoint(x: 220, y: G))
            ctx.stroke(desk, with: .color(wood), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            if activity != .reading { drawLaptop(&ctx) }
        case .planning:
            // whiteboard on a stand, ticking off items
            let board = CGRect(x: 150, y: 56, width: 74, height: 70)
            var legs = Path()
            legs.move(to: CGPoint(x: 160, y: board.maxY)); legs.addLine(to: CGPoint(x: 156, y: G))
            legs.move(to: CGPoint(x: 214, y: board.maxY)); legs.addLine(to: CGPoint(x: 218, y: G))
            ctx.stroke(legs, with: .color(.gray), style: line)
            ctx.fill(Path(roundedRect: board, cornerRadius: 4), with: .color(.white))
            ctx.stroke(Path(roundedRect: board, cornerRadius: 4), with: .color(.gray), lineWidth: 3)
            let done = Int(t * 1.2) % 5
            for i in 0..<4 {
                let y = board.minY + 14 + CGFloat(i) * 14
                ctx.stroke(Path(CGRect(x: board.minX + 8, y: y - 4, width: 8, height: 8)), with: .color(.gray), lineWidth: 1.5)
                var txt = Path(); txt.move(to: CGPoint(x: board.minX + 22, y: y)); txt.addLine(to: CGPoint(x: board.minX + [58, 46, 62, 40][i], y: y))
                ctx.stroke(txt, with: .color(.gray.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                if done > i {
                    var tick = Path()
                    tick.move(to: CGPoint(x: board.minX + 8, y: y)); tick.addLine(to: CGPoint(x: board.minX + 11, y: y + 3)); tick.addLine(to: CGPoint(x: board.minX + 18, y: y - 6))
                    ctx.stroke(tick, with: .color(.green), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
        case .building:
            // a block with a nail being hammered in
            ctx.fill(Path(roundedRect: CGRect(x: 150, y: G - 20, width: 40, height: 20), cornerRadius: 2), with: .color(wood.opacity(0.85)))
            let phase = (t * 1.0).truncatingRemainder(dividingBy: 1)
            let depth = CGFloat(min(1, phase / 0.55)) * 3
            var nail = Path(); nail.move(to: CGPoint(x: 168, y: G - 20 - 10 + depth)); nail.addLine(to: CGPoint(x: 168, y: G - 20 + depth))
            ctx.stroke(nail, with: .color(.gray), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ctx.stroke(Path(CGRect(x: 163, y: G - 31 + depth, width: 10, height: 1.5)), with: .color(.gray), lineWidth: 2)
        case .sleeping:
            // pillow
            ctx.fill(Path(roundedRect: CGRect(x: 34, y: G - 14, width: 34, height: 14), cornerRadius: 7),
                     with: .color(Color(red: 0.78, green: 0.86, blue: 1)))
        default:
            break
        }
    }

    private func drawLaptop(_ ctx: inout GraphicsContext) {
        // seen from the side: keyboard deck on the desk and the lid facing the figure
        var deck = Path(); deck.move(to: CGPoint(x: 146, y: 137)); deck.addLine(to: CGPoint(x: 186, y: 137))
        ctx.stroke(deck, with: .color(Color(white: 0.55)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        var lid = Path(); lid.move(to: CGPoint(x: 186, y: 137)); lid.addLine(to: CGPoint(x: 178, y: 104))
        // screen glow towards the figure
        var glow = ctx
        glow.addFilter(.blur(radius: 8))
        var beam = Path()
        beam.move(to: CGPoint(x: 178, y: 104)); beam.addLine(to: CGPoint(x: 186, y: 137)); beam.addLine(to: CGPoint(x: 150, y: 125)); beam.closeSubpath()
        glow.fill(beam, with: .color(accent.opacity(0.35)))
        ctx.stroke(lid, with: .color(Color(white: 0.5)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }

    // MARK: figure

    /// Two-bone IK: returns (elbow/knee, hand/foot).
    private func ik(_ root: CGPoint, _ target: CGPoint, _ l1: CGFloat, _ l2: CGFloat, bend: CGFloat) -> (CGPoint, CGPoint) {
        let dx = target.x - root.x, dy = target.y - root.y
        var d = hypot(dx, dy)
        d = min(max(d, abs(l1 - l2) + 0.5), l1 + l2 - 0.2)
        let base = atan2(dy, dx)
        let cosA = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        let a = base + bend * acos(min(1, max(-1, cosA)))
        let joint = CGPoint(x: root.x + cos(a) * l1, y: root.y + sin(a) * l1)
        let end = CGPoint(x: root.x + cos(base) * d, y: root.y + sin(base) * d)
        return (joint, end)
    }

    private struct Skeleton {
        var shoulder, neck, head, hip: CGPoint
        var elbowB, handB, elbowF, handF, kneeB, footB, kneeF, footF: CGPoint
    }

    /// Joint positions in the figure's local space (hip at origin, facing right).
    private func skeleton(_ p: StickPose) -> Skeleton {
        let th = p.torso * .pi / 180
        let up = CGVector(dx: sin(th), dy: -cos(th))
        let hip = CGPoint.zero
        let shoulder = CGPoint(x: up.dx * (torsoLen - 4), y: up.dy * (torsoLen - 4))
        let neck = CGPoint(x: up.dx * torsoLen, y: up.dy * torsoLen)
        let hh = th + p.head * .pi / 180
        let head = CGPoint(x: neck.x + sin(hh) * (headR + 2), y: neck.y - cos(hh) * (headR + 2))
        func add(_ a: CGPoint, _ v: CGVector) -> CGPoint { CGPoint(x: a.x + v.dx, y: a.y + v.dy) }
        let (eB, hB) = ik(shoulder, add(shoulder, p.handBack), upperArm, foreArm, bend: 1)
        let (eF, hF) = ik(shoulder, add(shoulder, p.handFront), upperArm, foreArm, bend: 1)
        let (kB, fB) = ik(hip, add(hip, p.footBack), thigh, shin, bend: -1)
        let (kF, fF) = ik(hip, add(hip, p.footFront), thigh, shin, bend: -1)
        return Skeleton(shoulder: shoulder, neck: neck, head: head, hip: hip,
                        elbowB: eB, handB: hB, elbowF: eF, handF: hF, kneeB: kB, footB: fB, kneeF: kF, footF: fF)
    }

    /// Local -> world.
    private func world(_ local: CGPoint, _ p: StickPose) -> CGPoint {
        let r = p.rotation * .pi / 180
        let x = local.x * p.facing, y = local.y
        return CGPoint(x: p.hip.x + x * cos(r) - y * sin(r), y: p.hip.y + x * sin(r) + y * cos(r))
    }

    private func drawFigure(_ ctx: inout GraphicsContext, _ p: StickPose) {
        let sk = skeleton(p)
        var g = ctx
        g.translateBy(x: p.hip.x, y: p.hip.y)
        g.rotate(by: .degrees(p.rotation))
        g.scaleBy(x: p.facing == 0 ? 0.01 : p.facing, y: 1)

        let limb = StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
        func chain(_ pts: [CGPoint]) -> Path { var path = Path(); path.addLines(pts); return path }

        // back limbs slightly lighter, for depth
        g.stroke(chain([sk.shoulder, sk.elbowB, sk.handB]), with: .color(ink.opacity(0.55)), style: limb)
        g.stroke(chain([sk.hip, sk.kneeB, sk.footB]), with: .color(ink.opacity(0.55)), style: limb)
        drawHeldBack(&g, sk)

        g.stroke(chain([sk.hip, sk.neck]), with: .color(ink), style: limb)
        g.stroke(chain([sk.hip, sk.kneeF, sk.footF]), with: .color(ink), style: limb)

        // head + face
        let headRect = CGRect(x: sk.head.x - headR, y: sk.head.y - headR, width: headR * 2, height: headR * 2)
        g.fill(Path(ellipseIn: headRect), with: .color(ink))
        drawFace(&g, sk.head, p)
        if activity == .building { drawHardHat(&g, sk.head, p) }
        if activity == .reading || activity == .researching { drawGlasses(&g, sk.head) }

        g.stroke(chain([sk.shoulder, sk.elbowF, sk.handF]), with: .color(ink), style: limb)
        drawHeldFront(&g, sk)
    }

    private func drawFace(_ g: inout GraphicsContext, _ h: CGPoint, _ p: StickPose) {
        let eye = CGPoint(x: h.x + 4.5, y: h.y - 2)
        let white = Color.white
        switch activity {
        case .sleeping:
            var e = Path(); e.move(to: CGPoint(x: eye.x - 3, y: eye.y)); e.addQuadCurve(to: CGPoint(x: eye.x + 3, y: eye.y), control: CGPoint(x: eye.x, y: eye.y + 3))
            g.stroke(e, with: .color(white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        case .done, .delegating:
            var e = Path(); e.move(to: CGPoint(x: eye.x - 3, y: eye.y + 1)); e.addQuadCurve(to: CGPoint(x: eye.x + 3, y: eye.y + 1), control: CGPoint(x: eye.x, y: eye.y - 3))
            g.stroke(e, with: .color(white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            var m = Path(); m.move(to: CGPoint(x: h.x + 1, y: h.y + 4)); m.addQuadCurve(to: CGPoint(x: h.x + 8, y: h.y + 4), control: CGPoint(x: h.x + 5, y: h.y + 8))
            g.stroke(m, with: .color(white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        case .oops:
            for d in [-2.2, 2.2] {
                var x = Path()
                x.move(to: CGPoint(x: eye.x - 2 + d, y: eye.y - 2)); x.addLine(to: CGPoint(x: eye.x + 2 + d, y: eye.y + 2))
                x.move(to: CGPoint(x: eye.x + 2 + d, y: eye.y - 2)); x.addLine(to: CGPoint(x: eye.x - 2 + d, y: eye.y + 2))
                g.stroke(x, with: .color(white), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
        case .listening, .asking:
            g.fill(Path(ellipseIn: CGRect(x: eye.x - 2.6, y: eye.y - 2.6, width: 5.2, height: 5.2)), with: .color(white))
            g.fill(Path(ellipseIn: CGRect(x: h.x + 3, y: h.y + 4, width: 4, height: 4)), with: .color(white))
        default:
            let blink = (t.truncatingRemainder(dividingBy: 3.7)) < 0.12
            if blink {
                var e = Path(); e.move(to: CGPoint(x: eye.x - 2.5, y: eye.y)); e.addLine(to: CGPoint(x: eye.x + 2.5, y: eye.y))
                g.stroke(e, with: .color(white), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            } else {
                g.fill(Path(ellipseIn: CGRect(x: eye.x - 1.8, y: eye.y - 2.4, width: 3.6, height: 4.8)), with: .color(white))
            }
        }
    }

    private func drawGlasses(_ g: inout GraphicsContext, _ h: CGPoint) {
        let c = CGPoint(x: h.x + 5, y: h.y - 2)
        g.stroke(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(Color(white: 0.85)), lineWidth: 1.6)
        var arm = Path(); arm.move(to: CGPoint(x: c.x - 4.5, y: c.y)); arm.addLine(to: CGPoint(x: h.x - 6, y: h.y - 3))
        g.stroke(arm, with: .color(Color(white: 0.85)), lineWidth: 1.4)
    }

    private func drawHardHat(_ g: inout GraphicsContext, _ h: CGPoint, _ p: StickPose) {
        var dome = Path()
        dome.addArc(center: CGPoint(x: h.x, y: h.y - 3), radius: 12.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        dome.closeSubpath()
        g.fill(dome, with: .color(Color(red: 1, green: 0.78, blue: 0.1)))
        var brim = Path(); brim.move(to: CGPoint(x: h.x - 13, y: h.y - 3)); brim.addLine(to: CGPoint(x: h.x + 17, y: h.y - 3))
        g.stroke(brim, with: .color(Color(red: 0.95, green: 0.65, blue: 0.05)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    // MARK: held props (drawn in the figure's local space)

    private func drawHeldBack(_ g: inout GraphicsContext, _ sk: Skeleton) {
        if activity == .researching { // hand behind the back: nothing to hold
            return
        }
    }

    private func drawHeldFront(_ g: inout GraphicsContext, _ sk: Skeleton) {
        let h = sk.handF
        switch activity {
        case .idle: // coffee mug
            let mug = CGRect(x: h.x - 2, y: h.y - 12, width: 11, height: 12)
            g.fill(Path(roundedRect: mug, cornerRadius: 2), with: .color(.white))
            g.stroke(Path(roundedRect: mug, cornerRadius: 2), with: .color(ink), lineWidth: 2)
            var handle = Path(); handle.addArc(center: CGPoint(x: mug.maxX, y: mug.midY), radius: 3.5, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            g.stroke(handle, with: .color(ink), lineWidth: 2)
            if sk.handF.y > sk.shoulder.y { // steam while not sipping
                for i in 0..<2 {
                    let ph = (t * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                    var s = Path()
                    let x = mug.midX - 2 + CGFloat(i) * 4
                    s.move(to: CGPoint(x: x, y: mug.minY - 2 - ph * 3))
                    s.addQuadCurve(to: CGPoint(x: x, y: mug.minY - 11 - ph * 5), control: CGPoint(x: x + CGFloat(sin(t * 3 + Double(i))) * 4, y: mug.minY - 6 - ph * 4))
                    g.stroke(s, with: .color(.gray.opacity(0.6 * (1 - ph))), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                }
            }
        case .reading: // open book held in both hands
            let c = CGPoint(x: (sk.handF.x + sk.handB.x) / 2 + 2, y: (sk.handF.y + sk.handB.y) / 2 - 4)
            let flip = (t.truncatingRemainder(dividingBy: 3)) < 0.35
            var book = Path()
            book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x - 13, y: c.y - 2))
            book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x + 13, y: c.y - 2))
            if flip { book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x + 2, y: c.y - 9)) }
            g.stroke(book, with: .color(Color(red: 0.25, green: 0.45, blue: 0.85)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .researching: // magnifying glass
            var handle = Path(); handle.move(to: h); handle.addLine(to: CGPoint(x: h.x + 7, y: h.y - 7))
            g.stroke(handle, with: .color(Color(red: 0.45, green: 0.3, blue: 0.18)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            let lens = CGRect(x: h.x + 4, y: h.y - 22, width: 16, height: 16)
            g.fill(Path(ellipseIn: lens), with: .color(.cyan.opacity(0.25)))
            g.stroke(Path(ellipseIn: lens), with: .color(Color(red: 0.85, green: 0.7, blue: 0.35)), lineWidth: 3)
        case .testing: // phone with ticks
            let phone = CGRect(x: h.x - 1, y: h.y - 17, width: 10, height: 17)
            g.fill(Path(roundedRect: phone, cornerRadius: 2), with: .color(Color(white: 0.15)))
            g.fill(Path(roundedRect: phone.insetBy(dx: 1.5, dy: 2), cornerRadius: 1), with: .color(Int(t * 2) % 2 == 0 ? .green : accent))
        case .building: // big hammer along the forearm direction
            let dir = CGVector(dx: h.x - sk.elbowF.x, dy: h.y - sk.elbowF.y)
            let len = max(hypot(dir.dx, dir.dy), 0.1)
            let u = CGVector(dx: dir.dx / len, dy: dir.dy / len)
            let tip = CGPoint(x: h.x + u.dx * 24, y: h.y + u.dy * 24)
            var handle = Path(); handle.move(to: h); handle.addLine(to: tip)
            g.stroke(handle, with: .color(Color(red: 0.55, green: 0.35, blue: 0.2)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            var head = Path()
            head.move(to: CGPoint(x: tip.x - u.dy * 9, y: tip.y + u.dx * 9)); head.addLine(to: CGPoint(x: tip.x + u.dy * 9, y: tip.y - u.dx * 9))
            g.stroke(head, with: .color(Color(white: 0.45)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        case .delegating: // paper plane in hand during the wind-up
            let ph = (t / 2).truncatingRemainder(dividingBy: 1)
            if ph < 0.45 { drawPlane(&g, at: CGPoint(x: h.x + 2, y: h.y - 4), angle: -10) }
        default:
            break
        }
    }

    private func drawPlane(_ g: inout GraphicsContext, at c: CGPoint, angle: Double) {
        var gg = g
        gg.translateBy(x: c.x, y: c.y)
        gg.rotate(by: .degrees(angle))
        var plane = Path()
        plane.move(to: CGPoint(x: 12, y: 0)); plane.addLine(to: CGPoint(x: -8, y: -6)); plane.addLine(to: CGPoint(x: -4, y: 0)); plane.addLine(to: CGPoint(x: -8, y: 6)); plane.closeSubpath()
        gg.fill(plane, with: .color(.white))
        gg.stroke(plane, with: .color(ink.opacity(0.8)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
    }

    // MARK: poses

    private func target() -> StickPose {
        var p = StickPose()
        let G = Self.ground
        let standY = G - 50
        func cyc(_ period: Double) -> Double { (t / period).truncatingRemainder(dividingBy: 1) }
        func smooth(_ x: Double) -> Double { let c = min(1, max(0, x)); return c * c * (3 - 2 * c) }

        switch activity {
        case .coding, .working:
            let fast = activity == .coding ? 16.0 : 9.0
            p.hip = CGPoint(x: 112, y: 139)
            p.torso = 14
            p.head = 8
            p.footBack = CGVector(dx: 20, dy: 37); p.footFront = CGVector(dx: 27, dy: 37)
            p.handBack = CGVector(dx: 30, dy: 30 - abs(sin(t * fast)) * 4)
            p.handFront = CGVector(dx: 40, dy: 27 - abs(sin(t * fast + .pi / 2)) * 4)
        case .reading:
            p.hip = CGPoint(x: 112, y: 139)
            p.torso = 6
            p.head = 18 + sin(t * 1.5) * 3
            p.footBack = CGVector(dx: 20, dy: 37); p.footFront = CGVector(dx: 27, dy: 37)
            p.handBack = CGVector(dx: 18, dy: 18); p.handFront = CGVector(dx: 26, dy: 16)
        case .researching:
            p.hip = CGPoint(x: 100 + sin(t * 0.9) * 10, y: standY + 2)
            p.torso = 22
            p.head = 10 + sin(t * 1.8) * 6
            p.handBack = CGVector(dx: -14, dy: 22)
            p.handFront = CGVector(dx: 24 + sin(t * 2.2) * 4, dy: -2 + cos(t * 2.2) * 4)
            p.footBack = CGVector(dx: -12, dy: 48); p.footFront = CGVector(dx: 12, dy: 48)
        case .running:
            let ph = t * 2 * .pi / 0.55
            p.hip = CGPoint(x: 105, y: standY - 2 - abs(sin(ph)) * 4)
            p.torso = 18
            p.head = -6
            func foot(_ a: Double) -> CGVector {
                CGVector(dx: cos(a) * 18 + 4, dy: 48 - max(0, sin(a)) * 16)
            }
            p.footFront = foot(ph); p.footBack = foot(ph + .pi)
            p.handFront = CGVector(dx: -cos(ph) * 16 + 6, dy: 18)
            p.handBack = CGVector(dx: cos(ph) * 16 + 6, dy: 18)
        case .building:
            let ph = cyc(1.0)
            p.hip = CGPoint(x: 120, y: standY + 4)
            p.torso = ph < 0.5 ? -8 + 20 * smooth(ph / 0.5) : 12 - 20 * smooth((ph - 0.5) / 0.5)
            p.footBack = CGVector(dx: -14, dy: 46); p.footFront = CGVector(dx: 12, dy: 46)
            // wind up overhead, then strike down onto the nail
            let up = CGVector(dx: -12, dy: -30), hit = CGVector(dx: 32, dy: 14)
            let k = ph < 0.4 ? smooth(ph / 0.4) : ph < 0.55 ? 1 - pow((ph - 0.4) / 0.15, 2) : 0
            p.handFront = CGVector(dx: hit.dx + (up.dx - hit.dx) * k, dy: hit.dy + (up.dy - hit.dy) * k)
            p.handBack = CGVector(dx: p.handFront.dx - 4, dy: p.handFront.dy + 4)
        case .testing:
            p.hip = CGPoint(x: 108, y: standY)
            p.head = 14
            p.handFront = CGVector(dx: 16, dy: 2 + sin(t * 8) * 1)
            p.handBack = CGVector(dx: 10, dy: 8)
        case .planning:
            p.hip = CGPoint(x: 120, y: standY)
            p.torso = 4
            p.head = -4
            let row = Double(Int(t * 1.2) % 4)
            p.handFront = CGVector(dx: 38 + sin(t * 9) * 3, dy: -36 + row * 14 * 0.9)
            p.handBack = CGVector(dx: -6, dy: 34)
        case .thinking:
            let walk = sin(t * 0.8)
            let dir = cos(t * 0.8)
            p.hip = CGPoint(x: 112 + walk * 40, y: standY - abs(sin(t * 5)) * 1.5)
            p.facing = max(-1, min(1, dir * 5))
            p.head = -10
            let stride = abs(dir) * 12
            p.footFront = CGVector(dx: sin(t * 5) * stride, dy: 49)
            p.footBack = CGVector(dx: -sin(t * 5) * stride, dy: 49)
            p.handFront = CGVector(dx: 8, dy: -6)    // hand on chin
            p.handBack = CGVector(dx: -12, dy: 26)   // hand behind the back
        case .delegating:
            let ph = cyc(2)
            p.hip = CGPoint(x: 100, y: standY)
            p.footBack = CGVector(dx: -14, dy: 48); p.footFront = CGVector(dx: 14, dy: 48)
            if ph < 0.45 { // wind up
                let k = smooth(ph / 0.45)
                p.torso = -10 * k
                p.handFront = CGVector(dx: 10 - 30 * k, dy: 10 - 30 * k)
            } else { // throw
                let k = smooth((ph - 0.45) / 0.2)
                p.torso = -10 + 26 * k
                p.handFront = CGVector(dx: -20 + 52 * k, dy: -20 + 10 * k)
            }
            p.handBack = CGVector(dx: 16, dy: 22)
        case .asking:
            let hop = abs(sin(t * 6))
            p.hip = CGPoint(x: 110, y: standY - hop * 9)
            p.handFront = CGVector(dx: 14 + sin(t * 12) * 6, dy: -36)
            p.handBack = CGVector(dx: -12 - sin(t * 12) * 6, dy: -36)
            p.footFront = CGVector(dx: 8, dy: 48 - hop * 4); p.footBack = CGVector(dx: -8, dy: 48 - hop * 4)
            p.head = -8
        case .explaining:
            p.hip = CGPoint(x: 108, y: standY)
            p.head = sin(t * 3) * 6
            p.handFront = CGVector(dx: 22 + sin(t * 3) * 6, dy: 6 + sin(t * 4.5) * 8)
            p.handBack = CGVector(dx: -10 + sin(t * 2) * 4, dy: 20)
        case .listening:
            let ph = cyc(1.8)
            let jump = ph < 0.35 ? sin(ph / 0.35 * .pi) : 0
            p.hip = CGPoint(x: 108, y: standY - jump * 18)
            p.handFront = CGVector(dx: 24, dy: -12 - jump * 8)
            p.handBack = CGVector(dx: -24, dy: -12 - jump * 8)
            p.footFront = CGVector(dx: 12, dy: 48 - jump * 8); p.footBack = CGVector(dx: -12, dy: 48 - jump * 8)
            p.head = -6
        case .done: // backflip, then celebrate
            let ph = cyc(2.6)
            p.hip = CGPoint(x: 112, y: standY)
            if ph < 0.15 { // crouch
                let k = smooth(ph / 0.15)
                p.hip.y += 12 * k
                p.footBack = CGVector(dx: -10, dy: 50 - 12 * k); p.footFront = CGVector(dx: 10, dy: 50 - 12 * k)
                p.handFront = CGVector(dx: -18 * k, dy: 30); p.handBack = CGVector(dx: -22 * k, dy: 30)
                p.torso = 14 * k
            } else if ph < 0.62 { // airborne, rotating backwards, tucked
                let k = (ph - 0.15) / 0.47
                p.hip.y += -sin(k * .pi) * 52 + 12 * (1 - k)
                p.rotation = -360 * smooth(k)
                p.footBack = CGVector(dx: 14, dy: 22); p.footFront = CGVector(dx: 18, dy: 24)
                p.handFront = CGVector(dx: 22, dy: 26); p.handBack = CGVector(dx: 18, dy: 28)
                p.torso = 18
            } else if ph < 0.74 { // land
                let k = smooth((ph - 0.62) / 0.12)
                p.hip.y += 12 * (1 - k)
                p.footBack = CGVector(dx: -10, dy: 38 + 12 * k); p.footFront = CGVector(dx: 10, dy: 38 + 12 * k)
                p.handFront = CGVector(dx: 20, dy: 10); p.handBack = CGVector(dx: -20, dy: 10)
            } else { // arms up, little bounces
                let b = abs(sin((ph - 0.74) * 20))
                p.hip.y -= b * 4
                p.handFront = CGVector(dx: 16, dy: -38); p.handBack = CGVector(dx: -16, dy: -38)
                p.footBack = CGVector(dx: -12, dy: 50); p.footFront = CGVector(dx: 12, dy: 50)
                p.head = -10
            }
        case .idle: // coffee break, sipping every 5 seconds
            let ph = cyc(5)
            let up = ph < 0.12 ? ph / 0.12 : ph < 0.34 ? 1 : ph < 0.46 ? 1 - (ph - 0.34) / 0.12 : 0
            let k = smooth(up)
            p.hip = CGPoint(x: 104, y: standY + sin(t * 1.4) * 0.8)
            p.handFront = CGVector(dx: 14 - 4 * k, dy: 24 - 36 * k)
            p.handBack = CGVector(dx: -8, dy: 30)     // hand on the hip
            p.head = -14 * k
            p.footBack = CGVector(dx: -8, dy: 50); p.footFront = CGVector(dx: 12, dy: 50)
        case .sleeping: // lying on the floor, head on the pillow
            p.hip = CGPoint(x: 98, y: G - 7 - sin(t * 1.3) * 0.8)
            p.rotation = -90
            p.head = 0
            p.footBack = CGVector(dx: 16, dy: 46); p.footFront = CGVector(dx: 22, dy: 44)
            p.handFront = CGVector(dx: 14, dy: 16); p.handBack = CGVector(dx: 10, dy: 20)
        case .oops: // knocked down, sitting dazed
            p.hip = CGPoint(x: 100, y: G - 6)
            p.torso = -18 + sin(t * 2.5) * 6
            p.head = sin(t * 3) * 10
            p.footFront = CGVector(dx: 44, dy: 4); p.footBack = CGVector(dx: 36, dy: 2)
            p.handBack = CGVector(dx: -18, dy: 34); p.handFront = CGVector(dx: -10, dy: 34)
        }
        return p
    }

    // MARK: effects

    private func drawEffects(_ ctx: inout GraphicsContext, _ p: StickPose) {
        let sk = skeleton(p)
        let head = world(sk.head, p)
        func text(_ s: String, _ at: CGPoint, size: CGFloat, color: Color) {
            ctx.draw(Text(s).font(.system(size: size, weight: .heavy, design: .rounded)).foregroundColor(color), at: at)
        }
        switch activity {
        case .coding:
            for i in 0..<4 {
                let ph = (t * 0.8 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                ctx.draw(Text(["{ }", "</>", "=>", ";"][i]).font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(accent.opacity(1 - ph)), at: CGPoint(x: 170 + CGFloat(i - 2) * 12, y: 100 - ph * 50))
            }
        case .running: // speed lines + dust
            for i in 0..<4 {
                let ph = (t * 3 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                var l = Path()
                let y = p.hip.y - 30 + CGFloat(i) * 14
                l.move(to: CGPoint(x: p.hip.x - 24 - ph * 50, y: y)); l.addLine(to: CGPoint(x: p.hip.x - 44 - ph * 50, y: y))
                ctx.stroke(l, with: .color(.gray.opacity(0.6 * (1 - ph))), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            for i in 0..<3 {
                let ph = (t * 2 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                let r = 3 + ph * 6
                ctx.fill(Path(ellipseIn: CGRect(x: p.hip.x - 20 - ph * 30 - r, y: Self.ground - 4 - ph * 6 - r, width: r * 2, height: r * 2)),
                         with: .color(.gray.opacity(0.3 * (1 - ph))))
            }
        case .building: // sparks at the moment of impact
            let ph = (t * 1.0).truncatingRemainder(dividingBy: 1)
            if ph > 0.52 && ph < 0.7 {
                let k = (ph - 0.52) / 0.18
                for i in 0..<6 {
                    let a = -Double.pi / 2 + (Double(i) - 2.5) * 0.4
                    let c = CGPoint(x: 168, y: Self.ground - 30)
                    var s = Path()
                    s.move(to: CGPoint(x: c.x + cos(a) * 4 * k, y: c.y + sin(a) * 4 * k))
                    s.addLine(to: CGPoint(x: c.x + cos(a) * 14 * k, y: c.y + sin(a) * 14 * k))
                    ctx.stroke(s, with: .color(.orange.opacity(1 - k)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        case .thinking:
            let dots = Int(t * 3) % 4
            ctx.fill(Path(ellipseIn: CGRect(x: head.x + 12, y: head.y - 20, width: 5, height: 5)), with: .color(.gray.opacity(0.5)))
            let cloud = CGRect(x: head.x + 16, y: head.y - 44, width: 34, height: 20)
            ctx.fill(Path(roundedRect: cloud, cornerRadius: 10), with: .color(.white))
            ctx.stroke(Path(roundedRect: cloud, cornerRadius: 10), with: .color(.gray.opacity(0.5)), lineWidth: 1.5)
            for i in 0..<3 {
                ctx.fill(Path(ellipseIn: CGRect(x: cloud.minX + 7 + CGFloat(i) * 8, y: cloud.midY - 2.5, width: 5, height: 5)),
                         with: .color(accent.opacity(dots > i ? 1 : 0.25)))
            }
        case .delegating: // plane flying off after the throw
            let ph = (t / 2).truncatingRemainder(dividingBy: 1)
            if ph >= 0.5 {
                let k = (ph - 0.5) / 0.5
                let start = world(sk.handF, p)
                var g = ctx
                drawPlane(&g, at: CGPoint(x: start.x + k * 110, y: start.y - k * 60 + sin(k * 6) * 6), angle: -20 + sin(k * 6) * 10)
            }
        case .asking:
            text("?", CGPoint(x: head.x + 22, y: head.y - 26 + CGFloat(sin(t * 5)) * 3), size: 26, color: accent)
        case .listening:
            text("!", CGPoint(x: head.x, y: head.y - 30 + CGFloat(sin(t * 6)) * 2), size: 26, color: .orange)
        case .explaining:
            for i in 0..<3 {
                var l = Path()
                let y = head.y - 8 + CGFloat(i) * 6
                let w = CGFloat([14, 10, 12][i]) * CGFloat(0.6 + 0.4 * abs(sin(t * 3 + Double(i))))
                l.move(to: CGPoint(x: head.x + 16, y: y)); l.addLine(to: CGPoint(x: head.x + 16 + w, y: y - 2))
                ctx.stroke(l, with: .color(accent.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        case .done:
            for i in 0..<18 {
                let seed = Double(i) * 12.9898
                let ph = (t * 0.5 + fract(sin(seed) * 437.5)).truncatingRemainder(dividingBy: 1)
                var g = ctx
                g.translateBy(x: 14 + fract(sin(seed * 1.7) * 921.3) * 212, y: 12 + ph * 160)
                g.rotate(by: .degrees(ph * 720 + Double(i) * 40))
                g.fill(Path(CGRect(x: -2.5, y: -4, width: 5, height: 8)),
                       with: .color([Color.yellow, .pink, .cyan, .green, .orange][i % 5].opacity(1 - ph * 0.5)))
            }
        case .sleeping:
            for i in 0..<3 {
                let ph = (t * 0.33 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                text("z", CGPoint(x: head.x + 10 + ph * 26, y: head.y - 14 - ph * 40), size: 10 + ph * 10, color: .gray.opacity(1 - ph))
            }
        case .oops: // stars circling the head + sweat drop
            for i in 0..<3 {
                let a = t * 4 + Double(i) * 2 * .pi / 3
                let c = CGPoint(x: head.x + cos(a) * 16, y: head.y - 14 + sin(a) * 5)
                text("★", c, size: 9, color: .yellow)
            }
            let drop = (t * 1.2).truncatingRemainder(dividingBy: 1)
            text("💧", CGPoint(x: head.x - 14, y: head.y - 4 + drop * 10), size: 8, color: .cyan)
        default:
            break
        }
    }

    private func fract(_ x: Double) -> Double { x - floor(x) }
}
