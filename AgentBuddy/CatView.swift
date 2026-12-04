import SwiftUI

// MARK: - Fur colours

enum CatColor: String, CaseIterable, Identifiable {
    case orange, gray, black, cream
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var fur: Color {
        switch self {
        case .orange: Color(red: 0.97, green: 0.66, blue: 0.33)
        case .gray: Color(red: 0.62, green: 0.64, blue: 0.70)
        case .black: Color(red: 0.22, green: 0.22, blue: 0.26)
        case .cream: Color(red: 0.98, green: 0.92, blue: 0.82)
        }
    }
    var stripes: Color {
        switch self {
        case .orange: Color(red: 0.86, green: 0.45, blue: 0.17)
        case .gray: Color(red: 0.45, green: 0.47, blue: 0.53)
        case .black: Color(red: 0.12, green: 0.12, blue: 0.14)
        case .cream: Color(red: 0.88, green: 0.76, blue: 0.60)
        }
    }
    var belly: Color {
        switch self {
        case .black: Color(red: 0.32, green: 0.32, blue: 0.36)
        default: Color(red: 1.0, green: 0.95, blue: 0.86)
        }
    }
    var eye: Color {
        switch self {
        case .black: Color(red: 0.95, green: 0.85, blue: 0.30)
        default: Color(red: 0.13, green: 0.12, blue: 0.16)
        }
    }
    var line: Color { self == .black ? Color.white.opacity(0.75) : Color(red: 0.25, green: 0.18, blue: 0.16) }
}

// MARK: - Pose description

private enum EyeKind { case open, wide, focused, happy, sleep, content }
private enum MouthKind { case cat, open, talk, smile, worried }

private struct Pose {
    var eyes: EyeKind = .open
    var mouth: MouthKind = .cat
    var look = CGVector(dx: 3, dy: 2)          // pupil offset: + right / + down (towards the laptop)
    var headShift = CGVector(dx: 2, dy: 0)
    var headTilt: Double = 4                   // degrees, + towards the laptop
    var ear: Double = 0                        // + = flattened outwards
    var leftPaw = CGPoint(x: 82, y: 153)
    var rightPaw = CGPoint(x: 110, y: 153)
    var tailSpeed: Double = 1.6
    var tailAmp: Double = 10
    var tailPuff = false
    var glasses = false
    var hardHat = false
    var blush: Double = 0.3
    var bodyJump: CGFloat = 0
    var shake: CGFloat = 0
    var blinks = true
}

// MARK: - Cat at a desk

/// An original cat character that sits at a desk with a laptop and acts out the agent's activity.
/// Everything is drawn in a fixed 240 × 190 point canvas.
struct CatScene: View {
    let activity: Activity
    let t: Double
    var fur: CatColor = .orange

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 240, size.height / 190)
            ctx.translateBy(x: (size.width - 240 * s) / 2, y: (size.height - 190 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            draw(&ctx)
        }
    }

    private var accent: Color { activity.color }

    // MARK: pose per activity

    private var pose: Pose {
        var p = Pose()
        let breathe = CGFloat(sin(t * 2)) * 1.2
        p.bodyJump = breathe
        let lift: (Double) -> CGFloat = { phase in CGFloat(max(0, sin(phase))) * 6 }

        switch activity {
        case .coding, .working:
            p.eyes = .focused
            p.look = CGVector(dx: 4, dy: 3)
            p.leftPaw = CGPoint(x: 124, y: 150 - lift(t * 17))
            p.rightPaw = CGPoint(x: 156, y: 146 - lift(t * 17 + .pi))
            p.tailSpeed = 3; p.tailAmp = 8
        case .running:
            p.eyes = .wide
            p.look = CGVector(dx: 4, dy: 1)
            p.ear = -6
            p.rightPaw = CGPoint(x: 150, y: 149)
        case .building:
            p.eyes = .focused
            p.hardHat = true
            p.look = CGVector(dx: 4, dy: 2)
            let hit = CGFloat(abs(sin(t * 6))) * 14
            p.leftPaw = CGPoint(x: 52, y: 118 - hit)
            p.rightPaw = CGPoint(x: 160, y: 147 - lift(t * 14))
            p.tailSpeed = 4; p.tailAmp = 12
        case .testing:
            p.eyes = .open
            p.look = CGVector(dx: -3, dy: 1)
            p.headTilt = -4; p.headShift = CGVector(dx: -2, dy: 0)
            p.leftPaw = CGPoint(x: 56, y: 104)
            p.rightPaw = CGPoint(x: 112, y: 152)
        case .reading:
            p.eyes = .focused
            p.glasses = true
            p.look = CGVector(dx: 2 + CGFloat(sin(t * 3)) * 3, dy: 2)
            p.rightPaw = CGPoint(x: 150, y: 148)
            p.tailSpeed = 1.2
        case .researching:
            p.eyes = .wide
            p.glasses = true
            p.look = CGVector(dx: CGFloat(sin(t * 1.4)) * 3, dy: 0)
            p.leftPaw = CGPoint(x: 58 + CGFloat(sin(t * 1.4)) * 6, y: 98 + CGFloat(cos(t * 1.4)) * 4)
            p.headTilt = 0
        case .planning:
            p.eyes = .focused
            p.look = CGVector(dx: 4, dy: 3)
            p.rightPaw = CGPoint(x: 158, y: 147 - lift(t * 5))
            p.leftPaw = CGPoint(x: 84, y: 153)
        case .thinking:
            p.eyes = .open
            p.look = CGVector(dx: -3, dy: -4)
            p.headTilt = -8; p.headShift = CGVector(dx: -1, dy: 0)
            p.rightPaw = CGPoint(x: 104, y: 112)
            p.tailSpeed = 0.8; p.tailAmp = 14
            p.mouth = .cat
        case .delegating:
            p.eyes = .happy
            p.mouth = .smile
            p.look = .zero
            p.headTilt = 0
            p.rightPaw = CGPoint(x: 140, y: 92 + CGFloat(sin(t * 5)) * 4)
        case .asking:
            p.eyes = .wide
            p.mouth = .open
            p.look = .zero
            p.headTilt = -3; p.headShift = .zero
            p.ear = -8
            p.leftPaw = CGPoint(x: 40 + CGFloat(sin(t * 9)) * 6, y: 70)
            p.blush = 0.55
            p.bodyJump = CGFloat(abs(sin(t * 4))) * 4
        case .explaining:
            p.eyes = .open
            p.mouth = .talk
            p.look = CGVector(dx: 0, dy: 0)
            p.headTilt = 0; p.headShift = .zero
            p.rightPaw = CGPoint(x: 132, y: 112 + CGFloat(sin(t * 4)) * 8)
        case .listening:
            p.eyes = .wide
            p.mouth = .open
            p.look = .zero
            p.headTilt = 0; p.headShift = .zero
            p.ear = -10
            p.blush = 0.45
        case .done:
            p.eyes = .happy
            p.mouth = .smile
            p.look = .zero
            p.headTilt = 0; p.headShift = .zero
            let wiggle = CGFloat(sin(t * 10)) * 4
            p.leftPaw = CGPoint(x: 46 + wiggle, y: 60)
            p.rightPaw = CGPoint(x: 138 - wiggle, y: 60)
            p.bodyJump = CGFloat(abs(sin(t * 5))) * 10
            p.blush = 0.6
            p.tailSpeed = 5; p.tailAmp = 16
            p.blinks = false
        case .idle:
            p.eyes = .content
            p.mouth = .cat
            p.look = .zero
            p.headTilt = 0; p.headShift = .zero
            p.leftPaw = mugPosition
            p.tailSpeed = 0.9
            p.blinks = false
        case .sleeping:
            p.eyes = .sleep
            p.mouth = .cat
            p.look = .zero
            p.headTilt = -12; p.headShift = CGVector(dx: 2, dy: 18)
            p.ear = 22
            p.leftPaw = CGPoint(x: 78, y: 150)
            p.rightPaw = CGPoint(x: 108, y: 150)
            p.tailSpeed = 0.4; p.tailAmp = 4
            p.blinks = false
            p.bodyJump = CGFloat(sin(t * 1.3)) * 2
        case .oops:
            p.eyes = .wide
            p.mouth = .worried
            p.look = .zero
            p.headTilt = 0; p.headShift = .zero
            p.ear = 34
            p.leftPaw = CGPoint(x: 58, y: 84)
            p.rightPaw = CGPoint(x: 128, y: 84)
            p.tailPuff = true
            p.tailSpeed = 6; p.tailAmp = 5
            p.shake = CGFloat(sin(t * 40)) * 1.5
            p.blinks = false
        }
        return p
    }

    /// Coffee mug in the left paw: rests on the desk, lifted for a sip every 6 seconds.
    private var mugPosition: CGPoint {
        let phase = t.truncatingRemainder(dividingBy: 6) / 6
        let up: Double
        if phase < 0.12 { up = phase / 0.12 }
        else if phase < 0.32 { up = 1 }
        else if phase < 0.44 { up = 1 - (phase - 0.32) / 0.12 }
        else { up = 0 }
        let e = up * up * (3 - 2 * up) // smoothstep
        return CGPoint(x: 60 + 20 * e, y: 147 - 40 * e)
    }

    private var isSipping: Bool { activity == .idle && mugPosition.y < 120 }

    // MARK: drawing

    private func draw(_ ctx: inout GraphicsContext) {
        let p = pose
        let bob = -p.bodyJump
        ctx.translateBy(x: p.shake, y: 0)

        // screen glow on the wall behind
        if activity != .sleeping {
            var glow = ctx
            glow.addFilter(.blur(radius: 22))
            glow.fill(Path(ellipseIn: CGRect(x: 120, y: 70, width: 110, height: 80)),
                      with: .color(accent.opacity(0.35)))
        }

        drawTail(&ctx, p, bob: bob)

        // body
        let body = CGRect(x: 40, y: 100 + bob, width: 104, height: 84)
        ctx.fill(Path(ellipseIn: body), with: .color(fur.fur))
        ctx.fill(Path(ellipseIn: CGRect(x: 64, y: 118 + bob, width: 56, height: 50)), with: .color(fur.belly))

        drawHead(&ctx, p, bob: bob)

        drawDesk(&ctx)
        drawLaptop(&ctx)
        drawDeskItems(&ctx, p)

        drawArm(&ctx, from: CGPoint(x: 68, y: 124 + bob), to: p.leftPaw, left: true, p: p)
        drawArm(&ctx, from: CGPoint(x: 116, y: 124 + bob), to: p.rightPaw, left: false, p: p)

        drawEffects(&ctx, p, bob: bob)
    }

    private func drawTail(_ ctx: inout GraphicsContext, _ p: Pose, bob: CGFloat) {
        let sway = CGFloat(sin(t * p.tailSpeed)) * p.tailAmp
        var tail = Path()
        tail.move(to: CGPoint(x: 62, y: 158 + bob))
        tail.addCurve(to: CGPoint(x: 20 + sway, y: 92 + bob),
                      control1: CGPoint(x: 18, y: 160 + bob),
                      control2: CGPoint(x: 36 + sway * 0.6, y: 112 + bob))
        let width: CGFloat = p.tailPuff ? 22 : 13
        ctx.stroke(tail, with: .color(fur.fur), style: StrokeStyle(lineWidth: width, lineCap: .round))
        ctx.stroke(tail.trimmedPath(from: 0.78, to: 1), with: .color(fur.stripes),
                   style: StrokeStyle(lineWidth: width, lineCap: .round))
        if p.tailPuff { // spiky fur when scared
            for i in 0..<6 {
                let pt = tail.trimmedPath(from: 0, to: 0.3 + Double(i) * 0.12).currentPoint ?? .zero
                var spike = Path()
                spike.move(to: CGPoint(x: pt.x - 12, y: pt.y))
                spike.addLine(to: CGPoint(x: pt.x - 16, y: pt.y - 3))
                ctx.stroke(spike, with: .color(fur.fur), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
    }

    private func drawHead(_ ctx: inout GraphicsContext, _ p: Pose, bob: CGFloat) {
        var h = ctx
        h.translateBy(x: 92 + p.headShift.dx, y: 72 + p.headShift.dy + bob)
        h.rotate(by: .degrees(p.headTilt))

        // ears (with an occasional twitch)
        let twitch = t.truncatingRemainder(dividingBy: 7) < 0.18 ? 14.0 : 0
        drawEar(&h, left: true, angle: p.ear + twitch)
        drawEar(&h, left: false, angle: p.ear)

        // head + cheek fluff
        h.fill(Path(ellipseIn: CGRect(x: -51, y: -40, width: 102, height: 82)), with: .color(fur.fur))
        for sx in [-1.0, 1.0] {
            var fluff = Path()
            fluff.move(to: CGPoint(x: 44 * sx, y: 0))
            fluff.addLine(to: CGPoint(x: 56 * sx, y: 12))
            fluff.addLine(to: CGPoint(x: 42 * sx, y: 18))
            fluff.closeSubpath()
            h.fill(fluff, with: .color(fur.fur))
        }

        // tabby stripes
        for (x, len) in [(-9.0, 9.0), (0.0, 11.0), (9.0, 9.0)] {
            var s = Path()
            s.move(to: CGPoint(x: x, y: -38))
            s.addLine(to: CGPoint(x: x * 0.8, y: -38 + len))
            h.stroke(s, with: .color(fur.stripes), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }

        // muzzle
        h.fill(Path(ellipseIn: CGRect(x: -20, y: 2, width: 40, height: 26)), with: .color(fur.belly))

        // blush
        for sx in [-1.0, 1.0] {
            h.fill(Path(ellipseIn: CGRect(x: 28 * sx - 7, y: 9, width: 14, height: 8)),
                   with: .color(Color(red: 1, green: 0.45, blue: 0.55).opacity(p.blush)))
        }

        drawEyes(&h, p)

        // nose
        var nose = Path()
        nose.move(to: CGPoint(x: -4.5, y: 6))
        nose.addLine(to: CGPoint(x: 4.5, y: 6))
        nose.addLine(to: CGPoint(x: 0, y: 11))
        nose.closeSubpath()
        h.fill(nose, with: .color(Color(red: 0.95, green: 0.5, blue: 0.6)))

        drawMouth(&h, p)

        // whiskers
        for sx in [-1.0, 1.0] {
            for (dy, end) in [(-3.0, 0.0), (0.0, 6.0), (3.0, 12.0)] {
                var w = Path()
                w.move(to: CGPoint(x: 15 * sx, y: 14 + dy))
                w.addLine(to: CGPoint(x: 46 * sx, y: 8 + end))
                h.stroke(w, with: .color(fur.line.opacity(0.45)), lineWidth: 1)
            }
        }

        if p.glasses { drawGlasses(&h) }
        if p.hardHat { drawHardHat(&h) }
    }

    private func drawEar(_ ctx: inout GraphicsContext, left: Bool, angle: Double) {
        let sx: CGFloat = left ? -1 : 1
        var e = ctx
        e.translateBy(x: 30 * sx, y: -26)
        e.rotate(by: .degrees(angle * Double(sx)))
        var outer = Path()
        outer.move(to: CGPoint(x: -14 * sx, y: 4))
        outer.addQuadCurve(to: CGPoint(x: 6 * sx, y: -30), control: CGPoint(x: -8 * sx, y: -20))
        outer.addQuadCurve(to: CGPoint(x: 16 * sx, y: 6), control: CGPoint(x: 16 * sx, y: -14))
        outer.closeSubpath()
        e.fill(outer, with: .color(fur.fur))
        var inner = Path()
        inner.move(to: CGPoint(x: -7 * sx, y: 2))
        inner.addQuadCurve(to: CGPoint(x: 5 * sx, y: -20), control: CGPoint(x: -3 * sx, y: -12))
        inner.addQuadCurve(to: CGPoint(x: 10 * sx, y: 4), control: CGPoint(x: 10 * sx, y: -8))
        inner.closeSubpath()
        e.fill(inner, with: .color(Color(red: 1, green: 0.72, blue: 0.75)))
    }

    private func drawEyes(_ ctx: inout GraphicsContext, _ p: Pose) {
        let blinking = p.blinks && t.truncatingRemainder(dividingBy: 4.3) < 0.13
        for sx in [-1.0, 1.0] {
            let c = CGPoint(x: 19 * sx, y: -4)
            var kind = p.eyes
            if blinking, [.open, .wide, .focused].contains(kind) { kind = .sleep }
            switch kind {
            case .open, .wide:
                let w: CGFloat = kind == .wide ? 16 : 13
                let hgt: CGFloat = kind == .wide ? 19 : 16
                let e = CGRect(x: c.x - w / 2 + p.look.dx, y: c.y - hgt / 2 + p.look.dy, width: w, height: hgt)
                ctx.fill(Path(ellipseIn: e), with: .color(fur.eye))
                if fur == .black { // slit pupil on yellow eyes
                    ctx.fill(Path(ellipseIn: CGRect(x: e.midX - 2.5, y: e.minY + 2, width: 5, height: hgt - 4)),
                             with: .color(.black))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: e.minX + w * 0.5, y: e.minY + 2.5, width: 5, height: 5)), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: e.minX + 2.5, y: e.maxY - 6, width: 3, height: 3)), with: .color(.white.opacity(0.8)))
            case .focused:
                let e = CGRect(x: c.x - 7 + p.look.dx, y: c.y - 3 + p.look.dy, width: 14, height: 10)
                ctx.fill(Path(ellipseIn: e), with: .color(fur.eye))
                ctx.fill(Path(ellipseIn: CGRect(x: e.minX + 8, y: e.minY + 2, width: 3.5, height: 3.5)), with: .color(.white))
                var lid = Path()
                lid.move(to: CGPoint(x: e.minX - 1, y: e.minY + 1))
                lid.addLine(to: CGPoint(x: e.maxX + 1, y: e.minY + 1))
                ctx.stroke(lid, with: .color(fur.line), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            case .happy:
                var a = Path()
                a.move(to: CGPoint(x: c.x - 7, y: c.y + 3))
                a.addQuadCurve(to: CGPoint(x: c.x + 7, y: c.y + 3), control: CGPoint(x: c.x, y: c.y - 9))
                ctx.stroke(a, with: .color(fur.line), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            case .sleep, .content:
                var a = Path()
                a.move(to: CGPoint(x: c.x - 7, y: c.y))
                a.addQuadCurve(to: CGPoint(x: c.x + 7, y: c.y), control: CGPoint(x: c.x, y: c.y + (kind == .content ? 6 : 5)))
                ctx.stroke(a, with: .color(fur.line), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
    }

    private func drawMouth(_ ctx: inout GraphicsContext, _ p: Pose) {
        let line = fur.line
        switch p.mouth {
        case .cat:
            var m = Path()
            m.move(to: CGPoint(x: 0, y: 11))
            m.addQuadCurve(to: CGPoint(x: -7, y: 14), control: CGPoint(x: -2, y: 17))
            m.move(to: CGPoint(x: 0, y: 11))
            m.addQuadCurve(to: CGPoint(x: 7, y: 14), control: CGPoint(x: 2, y: 17))
            ctx.stroke(m, with: .color(line), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        case .open, .talk, .smile:
            let openness: CGFloat = switch p.mouth {
            case .talk: 3 + CGFloat(abs(sin(t * 11))) * 6
            case .smile: 8
            default: 7
            }
            let w: CGFloat = p.mouth == .smile ? 16 : 10
            var m = Path()
            m.move(to: CGPoint(x: -w / 2, y: 13))
            m.addQuadCurve(to: CGPoint(x: w / 2, y: 13), control: CGPoint(x: 0, y: 13 + openness * 1.6))
            m.closeSubpath()
            ctx.fill(m, with: .color(Color(red: 0.45, green: 0.12, blue: 0.18)))
            ctx.fill(Path(ellipseIn: CGRect(x: -3.5, y: 13 + openness * 0.45, width: 7, height: openness * 0.45 + 1)),
                     with: .color(Color(red: 1, green: 0.5, blue: 0.55)))
        case .worried:
            var m = Path()
            m.move(to: CGPoint(x: -8, y: 16))
            for i in 0..<4 {
                m.addQuadCurve(to: CGPoint(x: -8 + CGFloat(i + 1) * 4, y: 16),
                               control: CGPoint(x: -6 + CGFloat(i) * 4, y: i.isMultiple(of: 2) ? 13 : 19))
            }
            ctx.stroke(m, with: .color(line), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
    }

    private func drawGlasses(_ ctx: inout GraphicsContext) {
        let frame = Color(red: 0.2, green: 0.15, blue: 0.12)
        for sx in [-1.0, 1.0] {
            let r = CGRect(x: 19 * sx - 11, y: -15, width: 22, height: 22)
            ctx.fill(Path(ellipseIn: r), with: .color(.white.opacity(0.15)))
            ctx.stroke(Path(ellipseIn: r), with: .color(frame), lineWidth: 2.5)
        }
        var bridge = Path()
        bridge.move(to: CGPoint(x: -8, y: -5))
        bridge.addQuadCurve(to: CGPoint(x: 8, y: -5), control: CGPoint(x: 0, y: -9))
        ctx.stroke(bridge, with: .color(frame), lineWidth: 2.5)
    }

    private func drawHardHat(_ ctx: inout GraphicsContext) {
        var dome = Path()
        dome.addArc(center: CGPoint(x: 0, y: -26), radius: 34, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        dome.closeSubpath()
        ctx.fill(dome, with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.85, blue: 0.2), Color(red: 0.95, green: 0.65, blue: 0.05)]),
                                              startPoint: CGPoint(x: 0, y: -60), endPoint: CGPoint(x: 0, y: -26)))
        ctx.fill(Path(roundedRect: CGRect(x: -44, y: -30, width: 88, height: 8), cornerRadius: 4),
                 with: .color(Color(red: 0.95, green: 0.65, blue: 0.05)))
        ctx.fill(Path(roundedRect: CGRect(x: -4, y: -60, width: 8, height: 30), cornerRadius: 3),
                 with: .color(Color(red: 1, green: 0.92, blue: 0.5)))
    }

    private func drawArm(_ ctx: inout GraphicsContext, from shoulder: CGPoint, to paw: CGPoint, left: Bool, p: Pose) {
        var arm = Path()
        arm.move(to: shoulder)
        let mid = CGPoint(x: (shoulder.x + paw.x) / 2, y: max(shoulder.y, paw.y) - 4)
        arm.addQuadCurve(to: paw, control: mid)
        ctx.stroke(arm, with: .color(fur.fur), style: StrokeStyle(lineWidth: 17, lineCap: .round))
        // paw with toe beans line
        let pawRect = CGRect(x: paw.x - 11, y: paw.y - 8, width: 22, height: 16)
        ctx.fill(Path(ellipseIn: pawRect), with: .color(fur.belly))
        for dx in [-4.0, 0.0, 4.0] {
            var toe = Path()
            toe.move(to: CGPoint(x: paw.x + dx, y: paw.y + 2))
            toe.addLine(to: CGPoint(x: paw.x + dx, y: paw.y + 6))
            ctx.stroke(toe, with: .color(fur.line.opacity(0.35)), lineWidth: 1)
        }

        // things held in the left paw
        guard left else {
            if activity == .delegating { drawSymbol(&ctx, "paperplane.fill", at: CGPoint(x: paw.x + 14, y: paw.y - 14), size: 16, color: .white) }
            return
        }
        switch activity {
        case .researching:
            let lens = CGPoint(x: paw.x + 12, y: paw.y - 16)
            var handle = Path()
            handle.move(to: paw)
            handle.addLine(to: CGPoint(x: lens.x - 6, y: lens.y + 6))
            ctx.stroke(handle, with: .color(Color(red: 0.35, green: 0.22, blue: 0.12)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: lens.x - 11, y: lens.y - 11, width: 22, height: 22)), with: .color(.cyan.opacity(0.25)))
            ctx.stroke(Path(ellipseIn: CGRect(x: lens.x - 11, y: lens.y - 11, width: 22, height: 22)), with: .color(Color(white: 0.85)), lineWidth: 3)
        case .building:
            drawSymbol(&ctx, "wrench.adjustable.fill", at: CGPoint(x: paw.x - 4, y: paw.y - 14), size: 20, color: Color(white: 0.85))
        case .testing:
            let phone = CGRect(x: paw.x - 2, y: paw.y - 30, width: 18, height: 30)
            ctx.fill(Path(roundedRect: phone, cornerRadius: 4), with: .color(Color(white: 0.15)))
            ctx.fill(Path(roundedRect: phone.insetBy(dx: 2, dy: 3), cornerRadius: 2), with: .color(accent.opacity(0.85)))
            drawSymbol(&ctx, "checkmark", at: CGPoint(x: phone.midX, y: phone.midY), size: 9, color: .white)
        case .idle:
            drawMug(&ctx, at: paw)
        default: break
        }
    }

    private func drawMug(_ ctx: inout GraphicsContext, at paw: CGPoint) {
        let mug = CGRect(x: paw.x - 9, y: paw.y - 20, width: 18, height: 20)
        var handle = Path()
        handle.addArc(center: CGPoint(x: mug.minX, y: mug.midY), radius: 5, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        ctx.stroke(handle, with: .color(.white), lineWidth: 3)
        ctx.fill(Path(roundedRect: mug, cornerRadius: 4), with: .color(.white))
        ctx.fill(Path(roundedRect: CGRect(x: mug.minX, y: mug.minY + 6, width: mug.width, height: 5), cornerRadius: 1),
                 with: .color(accent.opacity(0.8)))
        if !isSipping { // steam
            for i in 0..<2 {
                let phase = (t * 0.7 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                var s = Path()
                let x = mug.midX - 3 + CGFloat(i) * 6
                s.move(to: CGPoint(x: x, y: mug.minY - 2 - phase * 4))
                s.addQuadCurve(to: CGPoint(x: x, y: mug.minY - 14 - phase * 6),
                               control: CGPoint(x: x + CGFloat(sin(t * 3 + Double(i))) * 5, y: mug.minY - 8 - phase * 5))
                ctx.stroke(s, with: .color(.white.opacity(0.7 * (1 - phase))), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }

    private func drawDesk(_ ctx: inout GraphicsContext) {
        let top = CGRect(x: 4, y: 150, width: 232, height: 40)
        ctx.fill(Path(roundedRect: top, cornerRadius: 8),
                 with: .linearGradient(Gradient(colors: [Color(red: 0.62, green: 0.42, blue: 0.27), Color(red: 0.42, green: 0.27, blue: 0.17)]),
                                       startPoint: CGPoint(x: 0, y: 150), endPoint: CGPoint(x: 0, y: 190)))
        ctx.fill(Path(roundedRect: CGRect(x: 4, y: 150, width: 232, height: 6), cornerRadius: 3),
                 with: .color(Color(red: 0.75, green: 0.55, blue: 0.38)))
        for y in [166.0, 178.0] { // wood grain
            var g = Path()
            g.move(to: CGPoint(x: 20, y: y))
            g.addQuadCurve(to: CGPoint(x: 220, y: y + 2), control: CGPoint(x: 120, y: y - 4))
            ctx.stroke(g, with: .color(.black.opacity(0.08)), lineWidth: 1.5)
        }
    }

    private func drawDeskItems(_ ctx: inout GraphicsContext, _ p: Pose) {
        // a little plant on the right edge
        let pot = CGRect(x: 216, y: 136, width: 16, height: 15)
        for (i, a) in [-30.0, 0.0, 30.0].enumerated() {
            var leaf = Path()
            leaf.addEllipse(in: CGRect(x: -3, y: -16, width: 6, height: 16))
            ctx.fill(leaf.applying(CGAffineTransform(rotationAngle: CGFloat(a + sin(t + Double(i)) * 4) * .pi / 180)
                .concatenating(CGAffineTransform(translationX: pot.midX, y: pot.minY))),
                     with: .color(Color(red: 0.3, green: 0.7, blue: 0.4)))
        }
        ctx.fill(Path(roundedRect: pot, cornerRadius: 3), with: .color(Color(red: 0.85, green: 0.45, blue: 0.35)))
    }

    // MARK: laptop

    private func drawLaptop(_ ctx: inout GraphicsContext) {
        let screen = [CGPoint(x: 138, y: 84), CGPoint(x: 212, y: 88), CGPoint(x: 208, y: 141), CGPoint(x: 142, y: 141)]
        let deck = [CGPoint(x: 132, y: 154), CGPoint(x: 222, y: 154), CGPoint(x: 212, y: 141), CGPoint(x: 140, y: 141)]
        let lid = polygon(screen)
        ctx.fill(lid, with: .color(Color(white: 0.18)))
        ctx.stroke(lid, with: .color(Color(white: 0.72)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))

        let inner = polygon([CGPoint(x: 143, y: 89), CGPoint(x: 207, y: 93), CGPoint(x: 204, y: 137), CGPoint(x: 146, y: 137)])
        var display = ctx
        display.clip(to: inner)
        drawScreenContent(&display, CGRect(x: 143, y: 89, width: 64, height: 48))
        // glass reflection
        var shine = Path()
        shine.move(to: CGPoint(x: 150, y: 89)); shine.addLine(to: CGPoint(x: 168, y: 90))
        shine.addLine(to: CGPoint(x: 150, y: 120)); shine.closeSubpath()
        display.fill(shine, with: .color(.white.opacity(0.06)))

        ctx.fill(polygon(deck), with: .linearGradient(Gradient(colors: [Color(white: 0.85), Color(white: 0.62)]),
                                                     startPoint: CGPoint(x: 0, y: 141), endPoint: CGPoint(x: 0, y: 154)))
        for row in 0..<2 { // keys
            let y = 144.5 + CGFloat(row) * 4
            var keys = Path()
            keys.move(to: CGPoint(x: 146 - CGFloat(row) * 2, y: y))
            keys.addLine(to: CGPoint(x: 206 + CGFloat(row) * 2, y: y))
            ctx.stroke(keys, with: .color(Color(white: 0.4)), style: StrokeStyle(lineWidth: 2, dash: [4, 1.5]))
        }
    }

    private func polygon(_ pts: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        return p
    }

    private func drawScreenContent(_ ctx: inout GraphicsContext, _ r: CGRect) {
        func bg(_ c: Color) { ctx.fill(Path(r), with: .color(c)) }
        func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ c: Color, h: CGFloat = 3) {
            ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 1.2), with: .color(c))
        }
        let codeColors: [Color] = [.purple, .cyan, .green, .orange, .pink, .yellow]

        switch activity {
        case .coding, .working:
            bg(Color(red: 0.11, green: 0.11, blue: 0.17))
            let total = 7.0
            let progress = (t * 1.1).truncatingRemainder(dividingBy: total + 2)
            for i in 0..<Int(total) {
                let indent = CGFloat([0, 6, 6, 12, 6, 0, 6][i])
                let full = CGFloat([30, 36, 24, 28, 40, 18, 26][i])
                let shown = min(1, max(0, progress - Double(i)))
                guard shown > 0 else { continue }
                bar(r.minX + 4 + indent, r.minY + 4 + CGFloat(i) * 6, full * CGFloat(shown) * 0.9, codeColors[i % codeColors.count].opacity(0.85))
                if shown < 1, sin(t * 10) > 0 {
                    bar(r.minX + 5 + indent + full * CGFloat(shown) * 0.9, r.minY + 3 + CGFloat(i) * 6, 2, .white, h: 5)
                }
            }
        case .running:
            bg(.black)
            let scroll = CGFloat((t * 10).truncatingRemainder(dividingBy: 6))
            for i in 0..<9 {
                let y = r.minY + 4 + CGFloat(i) * 6 - scroll
                bar(r.minX + 4, y, 3, .green)
                bar(r.minX + 9, y, CGFloat(14 + (i * 13) % 30), .green.opacity(0.7))
            }
        case .building:
            bg(Color(red: 0.12, green: 0.1, blue: 0.08))
            ctx.draw(Text("BUILD").font(.system(size: 7, weight: .heavy, design: .monospaced)).foregroundColor(.orange),
                     at: CGPoint(x: r.midX, y: r.minY + 12))
            let prog = CGFloat((t * 0.35).truncatingRemainder(dividingBy: 1))
            bar(r.minX + 8, r.midY, r.width - 16, .white.opacity(0.2), h: 6)
            bar(r.minX + 8, r.midY, (r.width - 16) * prog, .orange, h: 6)
            drawSymbol(&ctx, "gearshape.fill", at: CGPoint(x: r.midX, y: r.maxY - 10), size: 10, color: .orange, rotation: t * 3)
        case .testing:
            bg(Color(red: 0.1, green: 0.2, blue: 0.14))
            for i in 0..<4 {
                let y = r.minY + 8 + CGFloat(i) * 10
                let passed = Int(t * 2) % 5 > i
                drawSymbol(&ctx, passed ? "checkmark.circle.fill" : "circle", at: CGPoint(x: r.minX + 10, y: y), size: 7, color: passed ? .green : .white.opacity(0.4))
                bar(r.minX + 18, y - 1.5, 34, .white.opacity(0.5))
            }
        case .reading:
            bg(Color(white: 0.96))
            let hi = CGFloat((t * 0.6).truncatingRemainder(dividingBy: 1)) * 38
            bar(r.minX + 3, r.minY + 3 + hi, r.width - 6, .yellow.opacity(0.5), h: 6)
            for i in 0..<7 { bar(r.minX + 6, r.minY + 5 + CGFloat(i) * 6, CGFloat([48, 40, 50, 30, 46, 38, 24][i]), Color(white: 0.55)) }
        case .researching:
            bg(Color(white: 0.97))
            bar(r.minX, r.minY, r.width, Color(white: 0.85), h: 8)
            for i in 0..<3 { ctx.fill(Path(ellipseIn: CGRect(x: r.minX + 3 + CGFloat(i) * 4, y: r.minY + 2.5, width: 3, height: 3)), with: .color([Color.red, .yellow, .green][i])) }
            bar(r.minX + 18, r.minY + 2, 36, .white, h: 4)
            drawSymbol(&ctx, "globe.americas.fill", at: CGPoint(x: r.minX + 18, y: r.midY + 6), size: 18, color: .blue, rotation: 0)
            for i in 0..<3 { bar(r.minX + 32, r.minY + 16 + CGFloat(i) * 7, CGFloat([24, 18, 22][i]), Color(white: 0.6)) }
        case .planning:
            bg(Color(red: 0.99, green: 0.96, blue: 0.80))
            for i in 0..<4 {
                let y = r.minY + 8 + CGFloat(i) * 10
                let checked = Int(t * 1.5) % 6 > i
                ctx.stroke(Path(CGRect(x: r.minX + 6, y: y - 3, width: 6, height: 6)), with: .color(.gray), lineWidth: 1)
                if checked { drawSymbol(&ctx, "checkmark", at: CGPoint(x: r.minX + 9, y: y), size: 7, color: .green) }
                bar(r.minX + 16, y - 1.5, CGFloat([34, 26, 38, 22][i]), Color(white: 0.5))
            }
        case .thinking:
            bg(Color(red: 0.11, green: 0.11, blue: 0.17))
            for i in 0..<6 { bar(r.minX + 4, r.minY + 4 + CGFloat(i) * 6, CGFloat([30, 24, 36, 20, 28, 16][i]), .white.opacity(0.18)) }
        case .delegating:
            bg(Color(red: 0.98, green: 0.85, blue: 0.92))
            let x = r.minX + CGFloat((t * 30).truncatingRemainder(dividingBy: Double(r.width)))
            drawSymbol(&ctx, "paperplane.fill", at: CGPoint(x: x, y: r.midY - 4), size: 12, color: .pink)
            ctx.draw(Text("helper").font(.system(size: 6, weight: .bold, design: .rounded)).foregroundColor(.pink),
                     at: CGPoint(x: r.midX, y: r.maxY - 8))
        case .asking:
            bg(accent.opacity(0.9))
            ctx.draw(Text("?").font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundColor(.white),
                     at: CGPoint(x: r.midX, y: r.midY + CGFloat(sin(t * 5)) * 2))
        case .explaining:
            bg(Color(white: 0.95))
            for i in 0..<3 {
                let mine = i % 2 == 0
                let shown = Int(t * 1.5) % 4 > i
                guard shown else { continue }
                ctx.fill(Path(roundedRect: CGRect(x: mine ? r.minX + 4 : r.minX + 24, y: r.minY + 4 + CGFloat(i) * 14,
                                                  width: 36, height: 10), cornerRadius: 5),
                         with: .color(mine ? accent : Color(white: 0.8)))
            }
        case .listening:
            bg(accent.opacity(0.85))
            drawSymbol(&ctx, "envelope.fill", at: CGPoint(x: r.midX, y: r.midY - 4), size: 18, color: .white)
            ctx.draw(Text("new task").font(.system(size: 6, weight: .bold, design: .rounded)).foregroundColor(.white),
                     at: CGPoint(x: r.midX, y: r.maxY - 8))
        case .done:
            bg(Color(red: 0.15, green: 0.7, blue: 0.4))
            let pop = 1 + 0.12 * sin(t * 6)
            drawSymbol(&ctx, "checkmark.circle.fill", at: CGPoint(x: r.midX, y: r.midY), size: 24 * pop, color: .white)
        case .idle:
            bg(Color(red: 0.12, green: 0.25, blue: 0.45))
            for i in 0..<2 {
                let x = r.minX + CGFloat((t * 12 + Double(i) * 32).truncatingRemainder(dividingBy: Double(r.width + 16))) - 8
                drawSymbol(&ctx, "fish.fill", at: CGPoint(x: x, y: r.midY - 8 + CGFloat(i) * 16 + CGFloat(sin(t * 2 + Double(i))) * 3),
                           size: 11, color: [Color.orange, .cyan][i])
            }
        case .sleeping:
            bg(Color(white: 0.04))
        case .oops:
            bg(Color(red: 0.75, green: 0.12, blue: 0.15))
            drawSymbol(&ctx, "exclamationmark.triangle.fill", at: CGPoint(x: r.midX + CGFloat(sin(t * 30)), y: r.midY), size: 20, color: .yellow)
        }
    }

    private func drawSymbol(_ ctx: inout GraphicsContext, _ name: String, at p: CGPoint, size: CGFloat, color: Color, rotation: Double = 0) {
        var img = ctx.resolve(Image(systemName: name))
        img.shading = .color(color)
        var g = ctx
        g.translateBy(x: p.x, y: p.y)
        if rotation != 0 { g.rotate(by: .radians(rotation)) }
        let aspect = img.size.width / max(img.size.height, 1)
        let w = size * aspect, h = size
        g.draw(img, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    // MARK: effects

    private func drawEffects(_ ctx: inout GraphicsContext, _ p: Pose, bob: CGFloat) {
        let head = CGPoint(x: 92 + p.headShift.dx, y: 72 + p.headShift.dy + bob)
        switch activity {
        case .sleeping:
            for i in 0..<3 {
                let phase = (t * 0.33 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                ctx.draw(Text("z").font(.system(size: 11 + phase * 11, weight: .heavy, design: .rounded))
                    .foregroundColor(.white.opacity(1 - phase)),
                         at: CGPoint(x: head.x + 40 + phase * 26, y: head.y - 30 - phase * 44))
            }
        case .thinking:
            let dots = Int(t * 3) % 4
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - 46, y: head.y - 34, width: 6, height: 6)), with: .color(.white.opacity(0.8)))
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - 58, y: head.y - 48, width: 9, height: 9)), with: .color(.white.opacity(0.85)))
            let cloud = CGRect(x: head.x - 88, y: head.y - 72, width: 42, height: 24)
            ctx.fill(Path(roundedRect: cloud, cornerRadius: 12), with: .color(.white.opacity(0.92)))
            for i in 0..<3 {
                ctx.fill(Path(ellipseIn: CGRect(x: cloud.minX + 8 + CGFloat(i) * 9, y: cloud.midY - 2.5, width: 5, height: 5)),
                         with: .color(accent.opacity(dots > i ? 1 : 0.25)))
            }
        case .asking:
            ctx.draw(Text("?").font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundColor(.white),
                     at: CGPoint(x: head.x + 50, y: head.y - 50 + CGFloat(sin(t * 5)) * 4))
        case .listening:
            ctx.draw(Text("!").font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundColor(.yellow),
                     at: CGPoint(x: head.x, y: head.y - 72 + CGFloat(sin(t * 6)) * 3))
        case .oops:
            drawSymbol(&ctx, "drop.fill", at: CGPoint(x: head.x + 44, y: head.y - 26 + CGFloat((t * 22).truncatingRemainder(dividingBy: 22))),
                       size: 12, color: .cyan)
        case .coding:
            for i in 0..<4 {
                let phase = (t * 0.8 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                ctx.draw(Text(["{ }", "</>", "=>", ";"][i]).font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(accent.opacity(1 - phase)),
                         at: CGPoint(x: 160 + CGFloat(i - 2) * 16 + CGFloat(sin(t * 2 + Double(i))) * 5, y: 82 - phase * 60))
            }
        case .done:
            for i in 0..<20 {
                let seed = Double(i) * 12.9898
                let phase = (t * 0.5 + fract(sin(seed) * 437.5)).truncatingRemainder(dividingBy: 1)
                let x = fract(sin(seed * 1.7) * 921.3) * 230
                var g = ctx
                g.translateBy(x: x, y: -10 + phase * 170)
                g.rotate(by: .degrees(phase * 720 + Double(i) * 40))
                g.fill(Path(CGRect(x: -3, y: -4.5, width: 6, height: 9)),
                       with: .color([Color.yellow, .pink, .cyan, .green, .orange][i % 5].opacity(1 - phase * 0.5)))
            }
            for i in 0..<3 { // hearts
                let phase = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                drawSymbol(&ctx, "heart.fill", at: CGPoint(x: head.x - 30 + CGFloat(i) * 30, y: head.y - 50 - phase * 30),
                           size: 10 + phase * 4, color: .pink.opacity(1 - phase))
            }
        case .idle where isSipping:
            ctx.draw(Text("sip").font(.system(size: 10, weight: .bold, design: .rounded)).foregroundColor(.white.opacity(0.8)),
                     at: CGPoint(x: head.x + 44, y: head.y - 30))
        default: break
        }
    }

    private func fract(_ x: Double) -> Double { x - floor(x) }
}
