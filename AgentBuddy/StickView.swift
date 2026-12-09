import SwiftUI

// An original stick-figure avatar drawn on a little "paper" stage, in the energetic
// style of classic stick animation. Limbs use two-bone IK: each pose only says where
// the hips, hands and feet go, and elbows / knees follow.
//
// Every activity has several "gags" (routines). The figure switches to another gag
// every few seconds, so it rarely repeats itself.

// MARK: - Gags

enum Gag: String, CaseIterable {
    case typing, furiousTyping, reading, magnifier, sprint, hamsterWheel, hammer, phone, bugSwat
    case whiteboard, pacing, lightbulb, meditate, planeThrow, megaphone, waveAsk, knockScreen
    case explain, startled, backflip, moonwalk, dab, coffee, juggle, pushups, dance, kickups
    case sleep, dazed, bananaSlip, tableFlip, anvil, working
    // longer "shows"
    case fight, pingPong, duet, escapeTop, tearOut
    // quick reactions to the mouse (hover / click / scroll / dragging the window)
    case hiWave, pokedFall, pokedBoing, pokedSpin
    case reachCursor, highFive, pokedHead, pokedPaper, pokedAngry, tickled, dragged, dizzy, landed
    // a new message arrives as a letter
    case mailDelivery

    var isInterrupt: Bool {
        [.hiWave, .pokedFall, .pokedBoing, .pokedSpin, .reachCursor, .highFive, .pokedHead, .pokedPaper,
         .pokedAngry, .tickled, .dragged, .dizzy, .landed].contains(self)
    }

    /// How long a click reaction plays before the normal gags resume.
    var reactionLength: Double {
        switch self {
        case .pokedPaper: 2.8
        case .pokedAngry: 3.0
        case .highFive, .pokedHead: 1.7
        default: 1.8
        }
    }

    static func options(for a: Activity) -> [Gag] {
        switch a {
        case .coding: [.typing, .furiousTyping]
        case .working: [.working]
        case .reading: [.reading]
        case .researching: [.magnifier]
        case .running: [.sprint, .hamsterWheel]
        case .building: [.hammer]
        case .testing: [.phone, .bugSwat]
        case .planning: [.whiteboard]
        case .thinking: [.pacing, .lightbulb, .meditate]
        case .delegating: [.planeThrow, .megaphone]
        case .asking: [.waveAsk, .knockScreen]
        case .explaining: [.explain]
        case .listening: [.mailDelivery]
        case .done: [.backflip, .moonwalk, .dab]
        case .idle: [.coffee, .fight, .juggle, .escapeTop, .pushups, .pingPong, .dance, .tearOut, .kickups, .duet]
        case .sleeping: [.sleep]
        case .oops: [.dazed, .bananaSlip, .tableFlip, .anvil]
        }
    }

    /// Animations the AI Director may pick: the activity's own, plus playful extras on a break.
    static func directable(for a: Activity) -> [Gag] {
        switch a {
        case .listening, .sleeping:
            return []
        case .idle, .done:
            return [.coffee, .juggle, .pushups, .dance, .kickups, .backflip, .moonwalk, .dab, .lightbulb, .meditate,
                    .startled, .explain, .pacing, .fight, .pingPong, .duet, .escapeTop, .tearOut]
        default:
            return options(for: a) + [.lightbulb, .startled]
        }
    }

    /// The longer shows, offered in the menu.
    static let shows: [Gag] = [.fight, .pingPong, .duet, .escapeTop, .tearOut]

    var showTitle: String {
        switch self {
        case .fight: "Kung-fu Fight"
        case .pingPong: "Ping-Pong Match"
        case .duet: "Karaoke Duet"
        case .escapeTop: "Climb Out of the Paper"
        case .tearOut: "Tear Through the Paper"
        default: rawValue
        }
    }

    /// How long the gag plays before the next one.
    var duration: Double {
        switch self {
        case .fight: 16
        case .pingPong: 15
        case .duet: 14
        case .escapeTop: 12
        case .tearOut: 13.5
        default: 9
        }
    }

    var hasFriend: Bool { [.fight, .pingPong, .duet].contains(self) }
    /// Shows where a figure goes outside the paper (drawn without clipping).
    var leavesPaper: Bool { [.fight, .escapeTop, .tearOut, .mailDelivery].contains(self) }

    /// Moments (seconds into the gag) that show it well, for preview pictures.
    var previewMoments: [Double] {
        switch self {
        case .bananaSlip: [1.15]
        case .tableFlip: [2.2]
        case .anvil: [1.6]
        case .lightbulb: [3.4]
        case .knockScreen: [1.4]
        case .bugSwat: [1.0]
        case .backflip: [0.95]
        case .moonwalk: [1.5]
        case .pushups: [0.7]
        case .kickups: [0.0]
        case .hiWave: [0.4]
        case .mailDelivery: [0.22, 0.5, 0.8, 1.6, 2.5, 3.2, 4.4, 5.8, 8.4]
        case .pokedFall: [0.2, 0.8]
        case .pokedBoing: [0.5]
        case .pokedSpin: [0.3]
        case .reachCursor: [0.6]
        case .highFive: [0.1, 0.5, 1.1]
        case .pokedHead: [0.1, 0.6]
        case .pokedPaper: [0.2, 0.9, 1.8, 2.4]
        case .pokedAngry: [0.4, 1.3, 2.4]
        case .tickled: [0.3, 0.7]
        case .dragged: [0.3]
        case .dizzy: [0.1, 0.9]
        case .landed: [0.15]
        case .sprint: [1.0, 1.0875, 1.175, 1.2625, 1.35, 1.4375, 1.525, 1.6125]
        case .fight: [1.9, 6.75, 12.1, 14.2]
        case .pingPong: [2.2, 7.1, 10.4]
        case .duet: [2.6, 7.5, 13.1]
        case .escapeTop: [2.6, 6.0, 9.5]
        case .tearOut: [2.4, 3.6, 6.6, 11.6]
        default: [1.3]
        }
    }
}

// MARK: - Mouse

/// What the mouse is doing to one stick figure. Previews and clips leave it empty.
struct StickMouse {
    var hover: CGPoint? = nil          // pointer over the paper, 0...1 both ways (y < 0: over the speech bubble)
    var hoverSince: Date? = nil
    var pokedAt: Date? = nil
    var pokeSpot: CGPoint? = nil       // where the last click landed, 0...1 over the paper
    var pokeStreak = 1                 // clicks in quick succession
    var tickledAt: Date? = nil         // last scroll over it
    var tickleStart: Date? = nil
    var dragging = false               // the window is being dragged around
    var dragSince: Date? = nil
    var dragTilt: Double = 0           // recent drag speed (points per move, + = to the right)
    var droppedAt: Date? = nil
    var droppedHard = false            // a wild drag: lands dizzy
}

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
    var scale: Double = 1                        // > 1 = closer to the viewer
    var squash: Double = 1                       // < 1 = squashed flat (cartoon style)

    static func lerp(_ a: StickPose, _ b: StickPose, _ k: Double) -> StickPose {
        func l(_ x: Double, _ y: Double) -> Double { x + (y - x) * k }
        func p(_ x: CGPoint, _ y: CGPoint) -> CGPoint { CGPoint(x: l(x.x, y.x), y: l(x.y, y.y)) }
        func v(_ x: CGVector, _ y: CGVector) -> CGVector { CGVector(dx: l(x.dx, y.dx), dy: l(x.dy, y.dy)) }
        var r = StickPose()
        r.hip = p(a.hip, b.hip); r.torso = l(a.torso, b.torso); r.head = l(a.head, b.head)
        r.handBack = v(a.handBack, b.handBack); r.handFront = v(a.handFront, b.handFront)
        r.footBack = v(a.footBack, b.footBack); r.footFront = v(a.footFront, b.footFront)
        r.rotation = l(a.rotation, b.rotation); r.facing = l(a.facing, b.facing)
        r.scale = l(a.scale, b.scale); r.squash = l(a.squash, b.squash)
        return r
    }
}

/// Picks the gag for the current activity and blends between poses.
final class StickAnimator {
    /// Set from the menu to start a particular show right away.
    static var request: Gag?

    private var activity: Activity?
    private var index = 0
    private(set) var gag: Gag = .sleep
    private(set) var gagStart = 0.0
    private var blendFrom = StickPose()
    private var last = StickPose()
    private var hasPose = false

    private func pick(_ g: Gag, _ t: Double) {
        gag = g
        gagStart = t
        blendFrom = last
    }

    /// A random gag when the activity starts, then the next one when its time is up.
    var lastHip: CGPoint { last.hip }
    var lastPose: StickPose { last }

    /// The reaction to the latest click, decided once per click (where it landed, what was going on).
    private var pokeKey: Date?
    private(set) var pokeGag: Gag = .pokedFall
    private(set) var pokeTarget = CGPoint(x: 120, y: 120)   // the clicked point on the paper
    private(set) var pokeFromX: CGFloat = 110               // where the figure stood at the time

    func reaction(for poked: Date, decide: () -> (Gag, CGPoint)) -> Gag {
        if pokeKey != poked {
            pokeKey = poked
            let (g, spot) = decide()
            pokeGag = g
            pokeTarget = spot
            pokeFromX = last.hip.x
        }
        return pokeGag
    }

    /// The AI Director's latest pick (each decision plays once), and where its ground doodle stands.
    private var directedKey: UUID?
    private var doodleKey: UUID?
    private(set) var doodleX: CGFloat = 192

    func doodleSpot(for id: UUID) -> CGFloat {
        if doodleKey != id {
            doodleKey = id
            doodleX = last.hip.x < 120 ? 194 : 46   // on the side away from the figure
        }
        return doodleX
    }

    func update(_ a: Activity, t: Double, forced: Gag?, interrupt: Gag? = nil, interruptStart: Double? = nil,
                directed: Gag? = nil, directedKey key: UUID? = nil) {
        if let forced {
            if gag != forced || !hasPose { gag = forced; gagStart = 0; blendFrom = last }
            return
        }
        let options = Gag.options(for: a)
        if a != activity {
            activity = a
            index = Int.random(in: 0..<1000)
            pick(options[index % options.count], t)
        }
        // a mouse reaction takes over for a moment, then the normal gags resume
        if let interrupt {
            // a new click restarts the reaction even when it's the same one again
            let restart = interruptStart.map { abs($0 - gagStart) > 0.08 } ?? false
            if gag != interrupt || restart { pick(interrupt, interruptStart ?? t) }
            return
        }
        if gag.isInterrupt { pick(options[index % options.count], t) }
        if let d = directed, let key, key != directedKey {
            directedKey = key
            if let i = options.firstIndex(of: d) { index = i }
            if d != gag { pick(d, t) }
        }
        if let r = Self.request, let i = options.firstIndex(of: r) {
            Self.request = nil
            index = i
            pick(r, t)
        }
        // (a picked animation from outside the activity's own set also ends after its time)
        if t - gagStart > gag.duration && (options.count > 1 || !options.contains(gag)) {
            index += 1
            pick(options[index % options.count], t)
        }
    }

    func pose(t: Double, target: StickPose) -> StickPose {
        if !hasPose { hasPose = true; last = target; return target }
        let k = min(1, max(0, (t - (gagStart == 0 ? t : gagStart)) / 0.4))
        let e = k * k * (3 - 2 * k)
        last = StickPose.lerp(blendFrom, target, e)
        return last
    }
}

// MARK: - Scene

struct StickScene: View {
    let activity: Activity
    let t: Double
    var fur: CatColor = .orange
    /// Previews can pin a gag; live it rotates by itself.
    var forcedGag: Gag? = nil
    /// What the mouse is doing to it: hovering, clicks, scrolling, dragging the window.
    var mouse = StickMouse()
    /// The AI Director's latest decision for this figure, if it's on.
    var direction: StickDirection? = nil
    /// Start of the newest message, shown on the letter during "new task".
    var message: String = ""
    /// Clip rendering passes one animator for all frames, so poses blend from frame to frame.
    var driver: StickAnimator? = nil
    /// Clip rendering: only the figure, its props and effects (no paper, no scenery).
    var bare = false
    /// Clip rendering: pin the hour (sun or moon on the page) instead of using the real clock.
    static var hourOverride: Int?
    /// Pin the month (seasonal scenery) instead of using the real date.
    static var monthOverride: Int?
    static var month: Int { monthOverride ?? Calendar.current.component(.month, from: Date()) }
    static var isWinter: Bool { [12, 1, 2].contains(month) }
    @State private var ownAnimator = StickAnimator()
    private var animator: StickAnimator { driver ?? ownAnimator }

    private static let ground: CGFloat = 176
    /// Whole drawing area, and where the 240 × 190 paper sits inside it.
    static let canvas = CGSize(width: 340, height: 250)
    static let paperOrigin = CGPoint(x: 100, y: 60)
    private let friendInk = Color(red: 0.86, green: 0.24, blue: 0.32)
    private let paperColor = Color(red: 0.99, green: 0.98, blue: 0.95)
    private let torsoLen: CGFloat = 38, headR: CGFloat = 11
    private let upperArm: CGFloat = 22, foreArm: CGFloat = 21
    private let thigh: CGFloat = 26, shin: CGFloat = 26

    private var ink: Color {
        switch fur {
        case .orange: Color(red: 0.13, green: 0.13, blue: 0.16)
        case .black: Color(red: 0.16, green: 0.38, blue: 0.86)
        case .gray: Color(red: 0.45, green: 0.47, blue: 0.53)
        case .cream: Color(red: 0.62, green: 0.38, blue: 0.2)
        }
    }
    private var accent: Color { activity.color }
    private let wood = Color(red: 0.55, green: 0.38, blue: 0.25)

    var body: some View {
        // The canvas is larger than the paper (extra room above and to the left)
        // so the figure can climb out of it.
        Canvas { ctx, size in
            let s = min(size.width / Self.canvas.width, size.height / Self.canvas.height)
            ctx.translateBy(x: size.width - Self.canvas.width * s, y: size.height - Self.canvas.height * s)
            ctx.scaleBy(x: s, y: s)
            ctx.translateBy(x: Self.paperOrigin.x, y: Self.paperOrigin.y)
            draw(&ctx)
        }
    }

    // MARK: frame

    private func draw(_ ctx: inout GraphicsContext) {
        let G = Self.ground
        var interrupt: Gag?, interruptStart: Double?
        if forcedGag == nil, let r = mouseReaction() {
            interrupt = r.gag
            interruptStart = r.start
        }
        var directed: Gag?
        if let d = direction, let g = d.gag, Date().timeIntervalSince(d.at) < 20, Gag.directable(for: activity).contains(g) {
            directed = g
        }
        animator.update(activity, t: t, forced: forcedGag, interrupt: interrupt, interruptStart: interruptStart,
                        directed: directed, directedKey: direction?.id)
        let gag = animator.gag
        let lt = forcedGag != nil ? t : t - animator.gagStart   // time into this gag

        // the paper
        let card = Path(roundedRect: CGRect(x: 4, y: 8, width: 232, height: 178), cornerRadius: 18)
        var paper = ctx
        if !bare {
            var shadow = ctx
            shadow.addFilter(.shadow(color: .black.opacity(0.25), radius: 6, y: 3))
            shadow.fill(card, with: .color(paperColor))
            ctx.stroke(card, with: .color(.black.opacity(0.06)), lineWidth: 1)
            paper.clip(to: card)
            drawEnvironment(&paper)
            var groundLine = Path()
            groundLine.move(to: CGPoint(x: 16, y: G)); groundLine.addLine(to: CGPoint(x: 224, y: G))
            paper.stroke(groundLine, with: .color(.black.opacity(0.18)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        drawSet(&paper, gag, lt)
        if let d = direction, !bare { drawDoodle(&paper, d, head: nil) }
        if gag == .tearOut { drawTear(&ctx, lt) }

        // figures: inside the paper, or free to leave it during some shows
        var stage = gag.leavesPaper ? ctx : paper
        let pose = animator.pose(t: t, target: target(gag, lt))
        let show = gag.hasFriend ? friendShow(gag, lt) : nil
        if let f = show?.friend {
            figureShadow(&stage, f)
            drawFigure(&stage, f, gag, lt, ink: friendInk, reveal: show?.reveal ?? 1, friend: true)
        }
        figureShadow(&stage, pose)
        drawFigure(&stage, pose, gag, lt)
        if !bare { drawFlyer(&paper) }
        drawEffects(&stage, pose, gag, lt)
        if let d = direction, !bare {
            let head = world(skeleton(pose).head, pose)
            drawDoodle(&stage, d, head: head)
            drawSay(&ctx, d, head: head)
        }
    }

    // MARK: mouse

    /// The mouse pointer in paper coordinates, while it's over this figure.
    private var cursor: CGPoint? { mouse.hover.map { CGPoint(x: $0.x * 240, y: $0.y * 190) } }

    /// A reaction to the mouse that takes over for a moment, and when (in t) it started.
    private func mouseReaction() -> (gag: Gag, start: Double?)? {
        let now = Date(), m = mouse
        func age(_ d: Date?) -> Double { now.timeIntervalSince(d ?? now) }
        if m.dragging { return (.dragged, t - age(m.dragSince)) }
        if let d = m.droppedAt, age(d) < (m.droppedHard ? 2.4 : 0.6) {
            let g: Gag = m.droppedHard ? .dizzy : .landed
            return (g, t - age(d))
        }
        if let poked = m.pokedAt, age(poked) < 4 {
            let g = animator.reaction(for: poked) { decidePoke(m) }
            if age(poked) < g.reactionLength { return (g, t - age(poked)) }
        }
        if let last = m.tickledAt, age(last) < 0.9 {
            return (.tickled, t - age(m.tickleStart ?? last))
        }
        // on a break, it says hi to the mouse; stay a while and it reaches for a high five
        // (but it never interrupts a show)
        if m.hover != nil, [.idle, .sleeping, .done].contains(activity), !Gag.shows.contains(animator.gag) {
            let hovered = age(m.hoverSince)
            if hovered > 2.2 { return (.reachCursor, t - (hovered - 2.2)) }
            return (.hiWave, nil)
        }
        return nil
    }

    /// What a click does depends on where it lands and what was going on.
    private func decidePoke(_ m: StickMouse) -> (Gag, CGPoint) {
        let pose = animator.lastPose
        let spot = m.pokeSpot.map { CGPoint(x: $0.x * 240, y: $0.y * 190) } ?? pose.hip
        if m.pokeStreak >= 4 { return (.pokedAngry, spot) }                 // enough poking!
        if animator.gag == .reachCursor { return (.highFive, spot) }        // it was waiting for this
        let head = world(skeleton(pose).head, pose)
        if hypot(spot.x - head.x, spot.y - head.y) < headR * pose.scale + 7 { return (.pokedHead, spot) }
        let onPaper = spot.x > 14 && spot.x < 226 && spot.y > 24 && spot.y < Self.ground + 6
        if onPaper && abs(spot.x - pose.hip.x) > 44 { return (.pokedPaper, spot) }
        // the AI Director may have decided how it takes the next poke
        if let d = direction, let g = d.nextPoke, Date().timeIntervalSince(d.at) < 180 { return (g, spot) }
        let pick = [Gag.pokedFall, .pokedBoing, .pokedSpin][Int((m.pokedAt ?? Date()).timeIntervalSince1970 * 10) % 3]
        return (pick, spot)
    }

    /// Which way the eyes look (in the figure's own frame): at the mouse, or at a passing butterfly.
    private func gaze(_ p: StickPose, _ sk: Skeleton) -> CGVector {
        guard let target = cursor ?? butterfly()?.pos else { return .zero }
        let head = world(sk.head, p)
        let wx = target.x - head.x, wy = target.y - head.y
        let r = -p.rotation * .pi / 180
        var dx = wx * cos(r) - wy * sin(r)
        let dy = wx * sin(r) + wy * cos(r)
        if p.facing < 0 { dx = -dx }
        let d = max(hypot(dx, dy), 1)
        return CGVector(dx: dx / d * 2.2, dy: dy / d * 2)
    }

    // MARK: AI Director

    /// What it says, in a speech balloon above its head (typed out letter by letter), or "•••" while thinking.
    private func drawSay(_ ctx: inout GraphicsContext, _ d: StickDirection, head: CGPoint) {
        let age = Date().timeIntervalSince(d.at)
        let font = Font.system(size: 9.5, weight: .semibold, design: .rounded)
        let full: String, shown: String
        if d.thinking {
            full = "•••"
            shown = String(repeating: "•", count: Int(t * 3) % 3 + 1)
        } else {
            guard !d.line.isEmpty, age < d.hold else { return }
            full = d.line
            shown = String(d.line.prefix(min(d.line.count, Int(age * 30) + 1)))
        }
        let pop = min(1, age / 0.15)
        let fade = d.thinking ? 1 : min(1, (d.hold - age) / 0.4)
        // sized for the whole line, so the balloon doesn't grow while it types
        let size = ctx.resolve(Text(full).font(font)).measure(in: CGSize(width: 130, height: 90))
        var box = CGRect(x: head.x - size.width / 2 - 7, y: head.y - 30 - size.height - 8,
                         width: size.width + 14, height: size.height + 8)
        box.origin.x = min(max(box.minX, -92), 236 - box.width)
        box.origin.y = max(box.minY, -56)
        var g = ctx
        g.opacity = fade
        g.translateBy(x: box.midX, y: box.maxY)
        g.scaleBy(x: pop, y: pop)
        g.translateBy(x: -box.midX, y: -box.maxY)
        var tail = Path()
        let tx = min(max(head.x, box.minX + 10), box.maxX - 10)
        tail.move(to: CGPoint(x: tx - 5, y: box.maxY - 1))
        tail.addLine(to: CGPoint(x: head.x, y: head.y - 15))
        tail.addLine(to: CGPoint(x: tx + 5, y: box.maxY - 1))
        let balloon = Path(roundedRect: box, cornerRadius: 8)
        g.fill(tail, with: .color(.white))
        g.stroke(tail, with: .color(ink.opacity(0.45)), lineWidth: 1.2)
        g.fill(balloon, with: .color(.white))
        g.stroke(balloon, with: .color(ink.opacity(0.45)), lineWidth: 1.2)
        var cover = Path() // hides the balloon outline where the tail joins it
        cover.move(to: CGPoint(x: tx - 4, y: box.maxY - 0.6)); cover.addLine(to: CGPoint(x: tx + 4, y: box.maxY - 0.6))
        g.stroke(cover, with: .color(.white), lineWidth: 2)
        g.draw(Text(shown).font(font).foregroundColor(Color(white: 0.15)), in: box.insetBy(dx: 7, dy: 4))
    }

    /// Props the AI draws on the paper. Ground ones stand beside the figure (drawn behind it),
    /// floating ones hover over its head (drawn in front).
    private func drawDoodle(_ ctx: inout GraphicsContext, _ d: StickDirection, head: CGPoint?) {
        guard let kind = d.doodle, kind.floats == (head != nil) else { return }
        let age = Date().timeIntervalSince(d.at)
        let life = max(d.hold, 6) + 3
        guard age < life else { return }
        let G = Self.ground
        let pop = age < 0.3 ? smooth(age / 0.3) * 1.15 : age < 0.45 ? 1.15 - 0.15 * smooth((age - 0.3) / 0.15) : 1
        let bob = CGFloat(sin(t * 3)) * 2
        var g = ctx
        g.opacity = min(1, (life - age) / 0.6)
        /// A context moved to `c` and popped in from there.
        func at(_ c: CGPoint) -> GraphicsContext {
            var h = g
            h.translateBy(x: c.x, y: c.y)
            h.scaleBy(x: max(0.01, pop), y: max(0.01, pop))
            return h
        }
        let x = head == nil ? animator.doodleSpot(for: d.id) : 0
        let line = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
        switch kind {
        case .sign:
            let h = at(CGPoint(x: x, y: G))
            var post = Path(); post.move(to: .zero); post.addLine(to: CGPoint(x: 0, y: -32))
            h.stroke(post, with: .color(wood), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let board = CGRect(x: -28, y: -54, width: 56, height: 22)
            h.fill(Path(roundedRect: board, cornerRadius: 3), with: .color(Color(red: 0.95, green: 0.85, blue: 0.62)))
            h.stroke(Path(roundedRect: board, cornerRadius: 3), with: .color(wood), lineWidth: 1.8)
            h.draw(Text(d.signText.uppercased()).font(.system(size: d.signText.count > 9 ? 6.5 : 8, weight: .heavy, design: .rounded))
                .foregroundColor(Color(red: 0.35, green: 0.22, blue: 0.12)), at: CGPoint(x: 0, y: board.midY))
        case .trophy:
            let h = at(CGPoint(x: x, y: G))
            let gold = Color(red: 0.98, green: 0.76, blue: 0.2)
            for side in [CGFloat(-1), 1] {
                h.stroke(Path(ellipseIn: CGRect(x: side * 9 - 4, y: -35, width: 8, height: 9)), with: .color(gold), lineWidth: 2)
            }
            h.fill(Path(roundedRect: CGRect(x: -9, y: -38, width: 18, height: 15), cornerRadius: 6), with: .color(gold))
            h.fill(Path(CGRect(x: -2, y: -24, width: 4, height: 10)), with: .color(gold))
            h.fill(Path(roundedRect: CGRect(x: -9, y: -15, width: 18, height: 5), cornerRadius: 1.5), with: .color(wood))
            let tw = abs(sin(t * 4))
            h.draw(Text("✦").font(.system(size: 6 + 4 * tw)).foregroundColor(.yellow), at: CGPoint(x: 11, y: -42))
        case .flower:
            let h = at(CGPoint(x: x, y: G))
            let sway = CGFloat(sin(t * 1.6)) * 3
            var stem = Path(); stem.move(to: .zero)
            stem.addQuadCurve(to: CGPoint(x: sway, y: -28), control: CGPoint(x: -4, y: -14))
            h.stroke(stem, with: .color(Color(red: 0.3, green: 0.6, blue: 0.3)), style: line)
            for i in 0..<5 {
                let a = Double(i) * 2 * .pi / 5 + t * 0.3
                let c = CGPoint(x: sway + CGFloat(cos(a)) * 5, y: -32 + CGFloat(sin(a)) * 5)
                h.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(Color(red: 0.98, green: 0.55, blue: 0.7)))
            }
            h.fill(Path(ellipseIn: CGRect(x: sway - 3, y: -35, width: 6, height: 6)), with: .color(.yellow))
        case .bug:
            let bx = x + CGFloat(sin(age * 1.4)) * 18
            let h = at(CGPoint(x: bx, y: G - 4))
            let wiggle = CGFloat(sin(t * 30))
            var legs = Path()
            for i in -1...1 {
                legs.move(to: CGPoint(x: CGFloat(i) * 3, y: 0)); legs.addLine(to: CGPoint(x: CGFloat(i) * 3 - 2 + wiggle, y: 4))
            }
            h.stroke(legs, with: .color(.black.opacity(0.7)), lineWidth: 1.2)
            h.fill(Path(ellipseIn: CGRect(x: -6, y: -4, width: 12, height: 7)), with: .color(Color(red: 0.7, green: 0.15, blue: 0.15)))
            var ant = Path(); ant.move(to: CGPoint(x: 5, y: -2)); ant.addLine(to: CGPoint(x: 9, y: -6))
            h.stroke(ant, with: .color(.black.opacity(0.7)), lineWidth: 1)
        case .fire:
            let h = at(CGPoint(x: x, y: G))
            for (i, fx) in [CGFloat(-8), 0, 8].enumerated() {
                let tall = CGFloat(18 + (i == 1 ? 8 : 0)) + CGFloat(sin(t * 11 + Double(i) * 2)) * 4
                for (scale, color) in [(CGFloat(1), Color.orange), (CGFloat(0.55), Color.yellow)] {
                    var f = Path()
                    f.move(to: CGPoint(x: fx, y: 0))
                    f.addQuadCurve(to: CGPoint(x: fx, y: -tall * scale), control: CGPoint(x: fx - 8 * scale, y: -tall * scale * 0.4))
                    f.addQuadCurve(to: CGPoint(x: fx, y: 0), control: CGPoint(x: fx + 8 * scale, y: -tall * scale * 0.4))
                    h.fill(f, with: .color(color.opacity(0.85)))
                }
            }
        case .rocket:
            let lift = CGFloat(max(0, age - 1.2) * max(0, age - 1.2) * 30)   // sits a moment, then launches
            let h = at(CGPoint(x: x, y: G - 2 - lift))
            if age > 1.0 {
                let flick = CGFloat(abs(sin(t * 25))) * 5
                var flame = Path()
                flame.move(to: CGPoint(x: -4, y: 0)); flame.addLine(to: CGPoint(x: 0, y: 10 + flick)); flame.addLine(to: CGPoint(x: 4, y: 0))
                h.fill(flame, with: .color(.orange))
            }
            h.fill(Path(roundedRect: CGRect(x: -5, y: -22, width: 10, height: 22), cornerRadius: 3), with: .color(.white))
            h.stroke(Path(roundedRect: CGRect(x: -5, y: -22, width: 10, height: 22), cornerRadius: 3), with: .color(ink), lineWidth: 1.5)
            var nose = Path()
            nose.move(to: CGPoint(x: -5, y: -20)); nose.addLine(to: CGPoint(x: 0, y: -30)); nose.addLine(to: CGPoint(x: 5, y: -20)); nose.closeSubpath()
            h.fill(nose, with: .color(.red))
            h.fill(Path(ellipseIn: CGRect(x: -2.5, y: -15, width: 5, height: 5)), with: .color(.cyan))
            for side in [CGFloat(-1), 1] {
                var fin = Path()
                fin.move(to: CGPoint(x: side * 5, y: -6)); fin.addLine(to: CGPoint(x: side * 10, y: 1)); fin.addLine(to: CGPoint(x: side * 5, y: 0)); fin.closeSubpath()
                h.fill(fin, with: .color(.red))
            }
        case .checkmark:
            let h = at(CGPoint(x: x, y: G - 30))
            var tick = Path()
            tick.move(to: CGPoint(x: -14, y: -2)); tick.addLine(to: CGPoint(x: -4, y: 10)); tick.addLine(to: CGPoint(x: 16, y: -18))
            h.stroke(tick.trimmedPath(from: 0, to: min(1, age / 0.5)), with: .color(.green), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        case .heart:
            guard let hd = head else { return }
            let beat = 1 + 0.12 * abs(sin(t * 6))
            var h = at(CGPoint(x: hd.x + 18, y: hd.y - 28 + bob))
            h.scaleBy(x: beat, y: beat)
            let red = Color(red: 0.92, green: 0.25, blue: 0.35)
            h.fill(Path(ellipseIn: CGRect(x: -7.5, y: -6, width: 8, height: 8)), with: .color(red))
            h.fill(Path(ellipseIn: CGRect(x: -0.5, y: -6, width: 8, height: 8)), with: .color(red))
            var tip = Path()
            tip.move(to: CGPoint(x: -7.2, y: -0.5)); tip.addLine(to: CGPoint(x: 7.2, y: -0.5)); tip.addLine(to: CGPoint(x: 0, y: 8)); tip.closeSubpath()
            h.fill(tip, with: .color(red))
        case .rainCloud:
            guard let hd = head else { return }
            let h = at(CGPoint(x: hd.x, y: hd.y - 36))
            for i in 0..<4 { // rain falling on its head
                let ph = fract(t * 1.8 + Double(i) / 4)
                let rx = CGFloat(-9 + i * 6)
                var drop = Path(); drop.move(to: CGPoint(x: rx, y: 4 + CGFloat(ph) * 16)); drop.addLine(to: CGPoint(x: rx - 1, y: 8 + CGFloat(ph) * 16))
                h.stroke(drop, with: .color(Color(red: 0.4, green: 0.6, blue: 0.95).opacity(1 - ph)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            for (cx, cy, r) in [(CGFloat(-8), CGFloat(0), CGFloat(6)), (0, -4, 8), (9, 0, 6)] {
                h.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Color(white: 0.6)))
            }
        case .question:
            guard let hd = head else { return }
            let h = at(CGPoint(x: hd.x + 18, y: hd.y - 30 + bob))
            h.draw(Text("?").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundColor(accent), at: .zero)
        case .arrow:
            guard let hd = head else { return }
            let h = at(CGPoint(x: hd.x, y: hd.y - 20 + bob))
            var arrow = Path()
            arrow.move(to: CGPoint(x: 0, y: -34)); arrow.addLine(to: CGPoint(x: 0, y: -4))
            arrow.move(to: CGPoint(x: -6, y: -11)); arrow.addLine(to: CGPoint(x: 0, y: -4)); arrow.addLine(to: CGPoint(x: 6, y: -11))
            h.stroke(arrow, with: .color(.red), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            h.draw(Text("me!").font(.system(size: 8, weight: .heavy, design: .rounded)).foregroundColor(.red), at: CGPoint(x: 0, y: -40))
        }
    }

    // MARK: visitors

    /// Now and then a butterfly (a little bird in winter) drifts across the page during a break.
    private func butterfly() -> (pos: CGPoint, flap: Double)? {
        guard forcedGag == nil, !bare, [.idle, .done].contains(activity) else { return nil }
        let cycle = 34.0, life = 13.0
        let c = t - floor(t / cycle) * cycle
        guard c < life else { return nil }
        let k = c / life
        let x = -14 + 268 * k + sin(t * 1.3) * 14
        let y = 64 + sin(t * 0.9) * 24 + sin(t * 3.4) * 5
        return (CGPoint(x: x, y: y), t * 24)
    }

    private func drawFlyer(_ ctx: inout GraphicsContext) {
        guard let b = butterfly() else { return }
        let c = b.pos
        let w = abs(sin(b.flap))
        if Self.isWinter {
            var bird = Path()
            let tipY = c.y - 5 * w + 2
            bird.move(to: CGPoint(x: c.x - 8, y: tipY))
            bird.addQuadCurve(to: c, control: CGPoint(x: c.x - 3, y: c.y - 6 * w))
            bird.addQuadCurve(to: CGPoint(x: c.x + 8, y: tipY), control: CGPoint(x: c.x + 3, y: c.y - 6 * w))
            ctx.stroke(bird, with: .color(ink.opacity(0.7)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            return
        }
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.scaleBy(x: max(0.15, w), y: 1)
        let upper = Color(red: 0.95, green: 0.55, blue: 0.75), lower = Color(red: 0.7, green: 0.5, blue: 0.95)
        for left in [true, false] {
            g.fill(Path(ellipseIn: CGRect(x: left ? -8 : 0, y: -7, width: 8, height: 8)), with: .color(upper.opacity(0.85)))
            g.fill(Path(ellipseIn: CGRect(x: left ? -6 : 0, y: 0, width: 6, height: 6)), with: .color(lower.opacity(0.85)))
        }
        var body = Path(); body.move(to: CGPoint(x: 0, y: -5)); body.addLine(to: CGPoint(x: 0, y: 5))
        g.stroke(body, with: .color(Color(white: 0.25)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
    }

    private func figureShadow(_ ctx: inout GraphicsContext, _ p: StickPose) {
        let G = Self.ground
        let lift = max(0, G - 50 - p.hip.y)
        guard lift < 120 else { return }
        let w = max(14, (40 - lift * 0.5) * p.scale)
        ctx.fill(Path(ellipseIn: CGRect(x: p.hip.x - w / 2, y: G - 3, width: w, height: 6)),
                 with: .color(.black.opacity(max(0.04, 0.16 - Double(lift) * 0.003))))
    }

    // MARK: world (notebook page with doodles)

    private func drawEnvironment(_ ctx: inout GraphicsContext) {
        let G = Self.ground
        // ruled lines + margin
        var y: CGFloat = 32
        while y < G - 6 {
            var l = Path(); l.move(to: CGPoint(x: 6, y: y)); l.addLine(to: CGPoint(x: 234, y: y))
            ctx.stroke(l, with: .color(Color(red: 0.4, green: 0.6, blue: 0.95).opacity(0.13)), lineWidth: 1)
            y += 14
        }
        var margin = Path(); margin.move(to: CGPoint(x: 24, y: 8)); margin.addLine(to: CGPoint(x: 24, y: 186))
        ctx.stroke(margin, with: .color(.red.opacity(0.16)), lineWidth: 1)
        // spiral binding holes
        for i in 0..<12 {
            let x = 20 + CGFloat(i) * 18.5
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: 13, width: 6, height: 6)), with: .color(Color(white: 0.86)))
            ctx.stroke(Path(ellipseIn: CGRect(x: x - 3, y: 13, width: 6, height: 6)), with: .color(Color(white: 0.6)), lineWidth: 1)
        }
        // sun by day, moon and stars by night (your real clock)
        let hour = Self.hourOverride ?? Calendar.current.component(.hour, from: Date())
        let c = CGPoint(x: 198, y: 44)
        if (6..<18).contains(hour) {
            let sun = Color(red: 0.98, green: 0.7, blue: 0.2)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)), with: .color(sun.opacity(0.35)))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)), with: .color(sun.opacity(0.8)), lineWidth: 1.6)
            for i in 0..<8 {
                let a = t * 0.3 + Double(i) * .pi / 4
                var r = Path()
                r.move(to: CGPoint(x: c.x + cos(a) * 12, y: c.y + sin(a) * 12)); r.addLine(to: CGPoint(x: c.x + cos(a) * 17, y: c.y + sin(a) * 17))
                ctx.stroke(r, with: .color(sun.opacity(0.7)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        } else {
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)), with: .color(Color(red: 0.98, green: 0.9, blue: 0.55)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 12, width: 18, height: 18)), with: .color(paperColor))
            for (i, sp) in [CGPoint(x: 150, y: 34), CGPoint(x: 172, y: 62), CGPoint(x: 120, y: 48)].enumerated() {
                let tw = 0.4 + 0.6 * abs(sin(t * 1.5 + Double(i)))
                ctx.draw(Text("✦").font(.system(size: 8)).foregroundColor(Color(red: 0.95, green: 0.75, blue: 0.2).opacity(tw)), at: sp)
            }
        }
        // drifting clouds
        for (i, cy) in [CGFloat(38), CGFloat(62)].enumerated() {
            let x = CGFloat(fract(t * 0.01 + Double(i) * 0.55)) * 290 - 30
            for (dx, dy, r) in [(CGFloat(0), CGFloat(0), CGFloat(7)), (9, -4, 9), (19, 0, 7)] {
                ctx.stroke(Path(ellipseIn: CGRect(x: x + dx - r, y: cy + dy - r, width: r * 2, height: r * 2)),
                           with: .color(.gray.opacity(0.22)), lineWidth: 1.3)
            }
        }
        // hills
        var hills = Path()
        hills.move(to: CGPoint(x: 6, y: G - 8))
        hills.addQuadCurve(to: CGPoint(x: 92, y: G - 10), control: CGPoint(x: 48, y: G - 40))
        hills.addQuadCurve(to: CGPoint(x: 234, y: G - 6), control: CGPoint(x: 170, y: G - 46))
        ctx.stroke(hills, with: .color(Color(red: 0.3, green: 0.6, blue: 0.35).opacity(0.22)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        // little tree
        let sway = sin(t * 0.9) * 2
        var trunk = Path(); trunk.move(to: CGPoint(x: 32, y: G)); trunk.addLine(to: CGPoint(x: 32 + sway * 0.3, y: G - 24))
        ctx.stroke(trunk, with: .color(Color(red: 0.5, green: 0.35, blue: 0.2).opacity(0.5)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        for (dx, dy, r) in [(CGFloat(-6), CGFloat(-28), CGFloat(8)), (6, -30, 8), (0, -38, 9)] {
            ctx.stroke(Path(ellipseIn: CGRect(x: 32 + dx + sway - r, y: G + dy - r, width: r * 2, height: r * 2)),
                       with: .color(Color(red: 0.3, green: 0.62, blue: 0.35).opacity(0.5)), lineWidth: 1.6)
        }
        // grass tufts
        for i in 0..<10 {
            let x = 50 + CGFloat(i) * 19
            var g = Path()
            g.move(to: CGPoint(x: x - 3, y: G - 5)); g.addLine(to: CGPoint(x: x, y: G)); g.addLine(to: CGPoint(x: x + 3, y: G - 6))
            ctx.stroke(g, with: .color(Color(red: 0.3, green: 0.62, blue: 0.35).opacity(0.35)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
        }
        drawSeason(&ctx, night: !(6..<18).contains(hour), sway: sway)
    }

    /// The page follows the real calendar: snow in winter, petals in spring,
    /// fireflies on summer nights, falling leaves in autumn.
    private func drawSeason(_ ctx: inout GraphicsContext, night: Bool, sway: Double) {
        let G = Self.ground
        func drifting(_ n: Int, speed: Double, _ draw: (inout GraphicsContext, CGPoint, Double, Int) -> Void) {
            for i in 0..<n {
                let seed = Double(i) * 7.31 + 0.5
                let fall = fract(t * speed * (0.8 + 0.4 * fract(seed * 1.7)) + fract(seed * 3.7))
                let x = 10 + fract(seed * 1.93) * 220 + sin(t * 0.8 + seed) * 10
                let y = 14 + fall * Double(G - 16)
                draw(&ctx, CGPoint(x: x, y: y), seed, i)
            }
        }
        switch Self.month {
        case 12, 1, 2: // snow, drifts on the ground and a snowy tree top
            let snow = Color(red: 0.6, green: 0.72, blue: 0.92)
            drifting(16, speed: 0.06) { g, c, seed, _ in
                let r = 1.3 + fract(seed * 5.1) * 1.5
                g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(snow.opacity(0.6)))
            }
            for (cx, w) in [(CGFloat(52), CGFloat(40)), (118, 24), (196, 46)] {
                var drift = Path()
                drift.move(to: CGPoint(x: cx - w / 2, y: G + 1))
                drift.addQuadCurve(to: CGPoint(x: cx + w / 2, y: G + 1), control: CGPoint(x: cx, y: G - 11))
                drift.closeSubpath()
                ctx.fill(drift, with: .color(.white))
                ctx.stroke(drift, with: .color(snow.opacity(0.55)), lineWidth: 1.2)
            }
            var cap = Path()
            cap.addArc(center: CGPoint(x: 32 + sway, y: G - 38), radius: 9, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
            ctx.stroke(cap, with: .color(.white), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            ctx.stroke(cap, with: .color(snow.opacity(0.5)), lineWidth: 0.8)
        case 3, 4, 5: // cherry petals
            drifting(8, speed: 0.04) { g, c, seed, _ in
                var p = g
                p.translateBy(x: c.x, y: c.y)
                p.rotate(by: .radians(t * 1.5 + seed))
                p.fill(Path(ellipseIn: CGRect(x: -3.5, y: -2, width: 7, height: 4)), with: .color(Color(red: 0.98, green: 0.62, blue: 0.75).opacity(0.65)))
            }
        case 9, 10, 11: // autumn leaves, tumbling
            let colors = [Color.orange, Color(red: 0.85, green: 0.3, blue: 0.2), Color(red: 0.9, green: 0.7, blue: 0.15)]
            drifting(7, speed: 0.045) { g, c, seed, i in
                var p = g
                p.translateBy(x: c.x, y: c.y)
                p.rotate(by: .radians(sin(t * 2 + seed) * 1.4))
                p.fill(Path(ellipseIn: CGRect(x: -4.5, y: -2.2, width: 9, height: 4.4)), with: .color(colors[i % 3].opacity(0.6)))
                var vein = Path(); vein.move(to: CGPoint(x: -4, y: 0)); vein.addLine(to: CGPoint(x: 4, y: 0))
                p.stroke(vein, with: .color(.brown.opacity(0.4)), lineWidth: 0.6)
            }
        default: // summer nights: fireflies
            guard night else { return }
            for i in 0..<6 {
                let seed = Double(i) * 2.9 + 0.3
                let x = 40 + fract(seed * 1.3) * 170 + sin(t * 0.5 + seed) * 20
                let y = Double(G) - 30 - fract(seed * 2.1) * 60 + cos(t * 0.7 + seed) * 10
                let glow = max(0, sin(t * 1.7 + seed * 4))
                ctx.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)), with: .color(Color.yellow.opacity(0.2 * glow)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)),
                         with: .color(Color(red: 0.95, green: 0.82, blue: 0.2).opacity(0.3 + 0.7 * glow)))
            }
        }
    }

    private func cyc(_ lt: Double, _ period: Double) -> Double { (lt / period).truncatingRemainder(dividingBy: 1) }
    private func smooth(_ x: Double) -> Double { let c = min(1, max(0, x)); return c * c * (3 - 2 * c) }
    private func fract(_ x: Double) -> Double { x - floor(x) }

    // MARK: set pieces (behind the figure)

    private func drawSet(_ ctx: inout GraphicsContext, _ gag: Gag, _ lt: Double) {
        let G = Self.ground
        let line = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        switch gag {
        case .typing, .furiousTyping, .working, .reading:
            var stool = Path()
            stool.move(to: CGPoint(x: 92, y: 141)); stool.addLine(to: CGPoint(x: 126, y: 141))
            stool.move(to: CGPoint(x: 97, y: 141)); stool.addLine(to: CGPoint(x: 94, y: G))
            stool.move(to: CGPoint(x: 121, y: 141)); stool.addLine(to: CGPoint(x: 124, y: G))
            ctx.stroke(stool, with: .color(wood), style: line)
            drawDesk(&ctx, angle: 0, laptop: gag != .reading, lt: lt)
        case .tableFlip:
            let ph = cyc(lt, 4)
            let flip = ph < 0.38 ? 0 : ph < 0.7 ? smooth((ph - 0.38) / 0.32) : 1
            drawDesk(&ctx, angle: -100 * flip, laptop: flip < 0.05, lt: lt)
            if flip > 0.02 && flip < 1 { // laptop flying off
                let k = flip
                var g = ctx
                g.translateBy(x: 166 + k * 70, y: 130 - sin(k * .pi) * 80)
                g.rotate(by: .degrees(k * 540))
                g.stroke(Path(CGRect(x: -12, y: -2, width: 24, height: 4)), with: .color(Color(white: 0.5)), lineWidth: 3)
            }
        case .whiteboard:
            let board = CGRect(x: 150, y: 56, width: 74, height: 70)
            var legs = Path()
            legs.move(to: CGPoint(x: 160, y: board.maxY)); legs.addLine(to: CGPoint(x: 156, y: G))
            legs.move(to: CGPoint(x: 214, y: board.maxY)); legs.addLine(to: CGPoint(x: 218, y: G))
            ctx.stroke(legs, with: .color(.gray), style: line)
            ctx.fill(Path(roundedRect: board, cornerRadius: 4), with: .color(.white))
            ctx.stroke(Path(roundedRect: board, cornerRadius: 4), with: .color(.gray), lineWidth: 3)
            let done = Int(lt * 1.2) % 5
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
        case .hammer:
            ctx.fill(Path(roundedRect: CGRect(x: 150, y: G - 20, width: 40, height: 20), cornerRadius: 2), with: .color(wood.opacity(0.85)))
            let depth = CGFloat(min(1, cyc(lt, 1) / 0.55)) * 3
            var nail = Path(); nail.move(to: CGPoint(x: 168, y: G - 30 + depth)); nail.addLine(to: CGPoint(x: 168, y: G - 20 + depth))
            ctx.stroke(nail, with: .color(.gray), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ctx.stroke(Path(CGRect(x: 163, y: G - 31 + depth, width: 10, height: 1.5)), with: .color(.gray), lineWidth: 2)
        case .hamsterWheel:
            let c = CGPoint(x: 112, y: G - 62)
            var stand = Path()
            stand.move(to: c); stand.addLine(to: CGPoint(x: 78, y: G))
            stand.move(to: c); stand.addLine(to: CGPoint(x: 146, y: G))
            ctx.stroke(stand, with: .color(wood), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            let spin = lt * 5
            for i in 0..<8 {
                let a = spin + Double(i) * .pi / 4
                var s = Path(); s.move(to: c); s.addLine(to: CGPoint(x: c.x + cos(a) * 60, y: c.y + sin(a) * 60))
                ctx.stroke(s, with: .color(.gray.opacity(0.35)), lineWidth: 1.5)
            }
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 62, y: c.y - 62, width: 124, height: 124)), with: .color(Color(white: 0.55)), lineWidth: 4)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(Color(white: 0.4)))
        case .sleep:
            ctx.fill(Path(roundedRect: CGRect(x: 34, y: G - 14, width: 34, height: 14), cornerRadius: 7),
                     with: .color(Color(red: 0.78, green: 0.86, blue: 1)))
        case .bananaSlip:
            let ph = cyc(lt, 3.6)
            var bx: CGFloat = 108, by: CGFloat = G - 3, spin = 0.0
            if ph > 0.25 && ph < 0.6 {
                let k = (ph - 0.25) / 0.35
                bx += CGFloat(k) * 80; by -= CGFloat(sin(k * .pi)) * 50; spin = k * 720
            } else if ph >= 0.6 { bx = 188 }
            var g = ctx
            g.translateBy(x: bx, y: by)
            g.rotate(by: .degrees(spin))
            var peel = Path()
            peel.move(to: CGPoint(x: -9, y: 0)); peel.addQuadCurve(to: CGPoint(x: 9, y: 0), control: CGPoint(x: 0, y: -8))
            peel.move(to: CGPoint(x: -3, y: -3)); peel.addLine(to: CGPoint(x: -10, y: 2))
            peel.move(to: CGPoint(x: 3, y: -3)); peel.addLine(to: CGPoint(x: 10, y: 2))
            g.stroke(peel, with: .color(.yellow), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .bugSwat:
            let b = bugPosition(lt)
            let wiggle = sin(lt * 30)
            var legs = Path()
            for i in -1...1 {
                let x = b.x + CGFloat(i) * 3
                legs.move(to: CGPoint(x: x, y: b.y)); legs.addLine(to: CGPoint(x: x - 2 + CGFloat(wiggle), y: b.y + 4))
            }
            ctx.stroke(legs, with: .color(.black.opacity(0.7)), lineWidth: 1.2)
            ctx.fill(Path(ellipseIn: CGRect(x: b.x - 6, y: b.y - 4, width: 12, height: 7)), with: .color(Color(red: 0.7, green: 0.15, blue: 0.15)))
            var ant = Path(); ant.move(to: CGPoint(x: b.x + 5, y: b.y - 2)); ant.addLine(to: CGPoint(x: b.x + 9, y: b.y - 6))
            ctx.stroke(ant, with: .color(.black.opacity(0.7)), lineWidth: 1)
        case .pingPong:
            if lt > 3.2 {
                var table = Path(); table.move(to: CGPoint(x: 84, y: 140)); table.addLine(to: CGPoint(x: 156, y: 140))
                ctx.stroke(table, with: .color(Color(red: 0.2, green: 0.55, blue: 0.45)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                var legs = Path()
                legs.move(to: CGPoint(x: 92, y: 140)); legs.addLine(to: CGPoint(x: 92, y: G))
                legs.move(to: CGPoint(x: 148, y: 140)); legs.addLine(to: CGPoint(x: 148, y: G))
                ctx.stroke(legs, with: .color(wood), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                var net = Path(); net.move(to: CGPoint(x: 120, y: 140)); net.addLine(to: CGPoint(x: 120, y: 129))
                ctx.stroke(net, with: .color(.gray), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        case .duet:
            if lt > 3.6 { // spotlights
                for x in [CGFloat(92), 148] {
                    var cone = Path()
                    cone.move(to: CGPoint(x: x - 5, y: 8)); cone.addLine(to: CGPoint(x: x - 28, y: G)); cone.addLine(to: CGPoint(x: x + 28, y: G))
                    cone.addLine(to: CGPoint(x: x + 5, y: 8)); cone.closeSubpath()
                    ctx.fill(cone, with: .color(Color.yellow.opacity(0.14 + 0.04 * sin(t * 3))))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 28, y: G - 4, width: 56, height: 8)), with: .color(.yellow.opacity(0.2)))
                }
            }
        default:
            break
        }
    }

    private func drawDesk(_ ctx: inout GraphicsContext, angle: Double, laptop: Bool, lt: Double) {
        let G = Self.ground
        var g = ctx
        // rotates around the far bottom leg (for the table flip)
        g.translateBy(x: 220, y: G)
        g.rotate(by: .degrees(angle))
        g.translateBy(x: -220, y: -G)
        var desk = Path()
        desk.move(to: CGPoint(x: 136, y: 140)); desk.addLine(to: CGPoint(x: 226, y: 140))
        desk.move(to: CGPoint(x: 142, y: 140)); desk.addLine(to: CGPoint(x: 142, y: G))
        desk.move(to: CGPoint(x: 220, y: 140)); desk.addLine(to: CGPoint(x: 220, y: G))
        g.stroke(desk, with: .color(wood), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        guard laptop else { return }
        var deck = Path(); deck.move(to: CGPoint(x: 146, y: 137)); deck.addLine(to: CGPoint(x: 186, y: 137))
        g.stroke(deck, with: .color(Color(white: 0.55)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        var glow = g
        glow.addFilter(.blur(radius: 8))
        var beam = Path()
        beam.move(to: CGPoint(x: 178, y: 104)); beam.addLine(to: CGPoint(x: 186, y: 137)); beam.addLine(to: CGPoint(x: 150, y: 125)); beam.closeSubpath()
        glow.fill(beam, with: .color(accent.opacity(0.35)))
        var lid = Path(); lid.move(to: CGPoint(x: 186, y: 137)); lid.addLine(to: CGPoint(x: 178, y: 104))
        g.stroke(lid, with: .color(Color(white: 0.5)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }

    private func bugPosition(_ lt: Double) -> CGPoint {
        let ph = cyc(lt, 1.6)
        let hop = (ph > 0.58 && ph < 0.78) ? sin((ph - 0.58) / 0.2 * .pi) * 14 : 0
        return CGPoint(x: 120 + sin(lt * 1.7) * 52 + sin(lt * 4.1) * 6, y: Self.ground - 4 - hop)
    }

    // MARK: figure

    private func ik(_ root: CGPoint, _ target: CGPoint, _ l1: CGFloat, _ l2: CGFloat, bend: CGFloat) -> (CGPoint, CGPoint) {
        let dx = target.x - root.x, dy = target.y - root.y
        var d = hypot(dx, dy)
        d = min(max(d, abs(l1 - l2) + 0.5), l1 + l2 - 0.2)
        let base = atan2(dy, dx)
        let cosA = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        let a = base + bend * acos(min(1, max(-1, cosA)))
        return (CGPoint(x: root.x + cos(a) * l1, y: root.y + sin(a) * l1),
                CGPoint(x: root.x + cos(base) * d, y: root.y + sin(base) * d))
    }

    private struct Skeleton {
        var shoulder, neck, head, hip: CGPoint
        var elbowB, handB, elbowF, handF, kneeB, footB, kneeF, footF: CGPoint
    }

    private func skeleton(_ p: StickPose) -> Skeleton {
        let th = p.torso * .pi / 180
        let up = CGVector(dx: sin(th), dy: -cos(th))
        let shoulder = CGPoint(x: up.dx * (torsoLen - 4), y: up.dy * (torsoLen - 4))
        let neck = CGPoint(x: up.dx * torsoLen, y: up.dy * torsoLen)
        let hh = th + p.head * .pi / 180
        let head = CGPoint(x: neck.x + sin(hh) * (headR + 2), y: neck.y - cos(hh) * (headR + 2))
        func add(_ a: CGPoint, _ v: CGVector) -> CGPoint { CGPoint(x: a.x + v.dx, y: a.y + v.dy) }
        let (eB, hB) = ik(shoulder, add(shoulder, p.handBack), upperArm, foreArm, bend: 1)
        let (eF, hF) = ik(shoulder, add(shoulder, p.handFront), upperArm, foreArm, bend: 1)
        let (kB, fB) = ik(.zero, add(.zero, p.footBack), thigh, shin, bend: -1)
        let (kF, fF) = ik(.zero, add(.zero, p.footFront), thigh, shin, bend: -1)
        return Skeleton(shoulder: shoulder, neck: neck, head: head, hip: .zero,
                        elbowB: eB, handB: hB, elbowF: eF, handF: hF, kneeB: kB, footB: fB, kneeF: kF, footF: fF)
    }

    /// Local (figure) space -> stage space, including rotation, facing, scale and squash.
    private func world(_ local: CGPoint, _ p: StickPose) -> CGPoint {
        let G = Self.ground
        let r = p.rotation * .pi / 180
        let x = local.x * p.facing * p.scale, y = local.y * p.scale
        var w = CGPoint(x: p.hip.x + x * cos(r) - y * sin(r), y: p.hip.y + x * sin(r) + y * cos(r))
        let sx = 1 + (1 - p.squash) * 0.6
        w = CGPoint(x: p.hip.x + (w.x - p.hip.x) * sx, y: G + (w.y - G) * p.squash)
        return w
    }

    private func drawFigure(_ ctx: inout GraphicsContext, _ p: StickPose, _ gag: Gag, _ lt: Double,
                            ink inkColor: Color? = nil, reveal: Double = 1, friend: Bool = false) {
        let G = Self.ground
        let ink = inkColor ?? self.ink
        let sk = skeleton(p)
        var g = ctx
        g.translateBy(x: p.hip.x, y: G)
        g.scaleBy(x: 1 + (1 - p.squash) * 0.6, y: p.squash)
        g.translateBy(x: -p.hip.x, y: -G)
        g.translateBy(x: p.hip.x, y: p.hip.y)
        g.rotate(by: .degrees(p.rotation))
        let f = abs(p.facing) < 0.01 ? 0.01 : p.facing
        g.scaleBy(x: f * p.scale, y: p.scale)

        let limb = StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
        func chain(_ pts: [CGPoint]) -> Path { var path = Path(); path.addLines(pts); return path }
        // while being drawn with the pencil, each part appears in turn
        func part(_ i: Int) -> Double { min(1, max(0, reveal * 6 - Double(i))) }
        func stroke(_ path: Path, _ i: Int, _ color: Color) {
            let k = part(i)
            guard k > 0 else { return }
            g.stroke(k < 1 ? path.trimmedPath(from: 0, to: k) : path, with: .color(color), style: limb)
        }

        stroke(chain([sk.shoulder, sk.elbowB, sk.handB]), 5, ink.opacity(0.55))
        stroke(chain([.zero, sk.kneeB, sk.footB]), 3, ink.opacity(0.55))
        stroke(chain([.zero, sk.neck]), 1, ink)
        stroke(chain([.zero, sk.kneeF, sk.footF]), 2, ink)

        let headRect = CGRect(x: sk.head.x - headR, y: sk.head.y - headR, width: headR * 2, height: headR * 2)
        if part(0) >= 1 {
            g.fill(Path(ellipseIn: headRect), with: .color(ink))
            if reveal >= 1 {
                drawFace(&g, sk.head, friend ? friendEyes(gag, lt) : moodEyes(eyes(gag, lt)), look: friend ? .zero : gaze(p, sk))
            }
        } else if part(0) > 0 {
            g.stroke(Path(ellipseIn: headRect).trimmedPath(from: 0, to: part(0)), with: .color(ink), lineWidth: 3)
        }
        if !friend {
            switch gag {
            case .hammer: drawHardHat(&g, sk.head)
            case .reading, .magnifier: drawGlasses(&g, sk.head)
            case .moonwalk: drawFedora(&g, sk.head)
            default: break
            }
            if Self.isWinter && reveal >= 1 { drawScarf(&g, sk) }
        }
        stroke(chain([sk.shoulder, sk.elbowF, sk.handF]), 4, ink)
        if reveal >= 1 { drawHeld(&g, sk, gag, lt, friend: friend) }
    }

    private func friendEyes(_ gag: Gag, _ lt: Double) -> Eyes {
        if lt < 3.9 { return .wide }            // just came to life
        switch gag {
        case .fight: return .angry
        case .duet: return .happy
        default: return .dot
        }
    }

    private enum Eyes { case dot, closed, happy, cross, wide, angry }

    /// The AI's mood shows in the eyes, when the animation doesn't already set them.
    private func moodEyes(_ e: Eyes) -> Eyes {
        guard e == .dot, let d = direction, let mood = d.mood, Date().timeIntervalSince(d.at) < 45 else { return e }
        switch mood {
        case .happy, .excited, .proud: return .happy
        case .grumpy: return .angry
        case .worried: return .wide
        case .sleepy: return .closed
        case .focused: return .dot
        }
    }

    private func eyes(_ gag: Gag, _ lt: Double) -> Eyes {
        switch gag {
        case .sleep, .meditate: return .closed
        case .backflip, .dab, .moonwalk, .dance, .juggle, .kickups, .planeThrow: return .happy
        case .dazed: return .cross
        case .bananaSlip: return cyc(lt, 3.6) > 0.3 && cyc(lt, 3.6) < 0.85 ? .cross : .dot
        case .anvil: return cyc(lt, 3.4) > 0.3 && cyc(lt, 3.4) < 0.85 ? .cross : .wide
        case .startled, .waveAsk, .knockScreen, .bugSwat, .megaphone: return .wide
        case .lightbulb: return cyc(lt, 4.5) > 0.55 ? .happy : .dot
        case .furiousTyping, .tableFlip: return .angry
        case .hiWave, .pokedSpin: return .happy
        case .mailDelivery: return lt < 0.95 ? .wide : (lt > 2.2 && lt < 3.6) ? .happy : .dot
        case .pokedBoing: return .wide
        case .highFive, .tickled: return .happy
        case .reachCursor: return .dot
        case .pokedHead: return lt < 0.7 ? .cross : .dot
        case .pokedPaper: return lt < 0.4 ? .wide : .dot
        case .pokedAngry: return lt < 2.0 ? .angry : .closed
        case .dragged: return .wide
        case .dizzy: return .cross
        case .pokedFall: return lt > 0.4 && lt < 1.3 ? .cross : .wide
        case .fight: return lt < 3.6 ? .dot : .angry
        case .duet: return lt < 3.6 ? .dot : .happy
        case .escapeTop: return lt > 3.8 && lt < 9 ? .happy : lt >= 9 && lt < 10.4 ? .cross : .wide
        case .tearOut: return lt > 4.8 && lt < 9 ? .wide : lt > 2.9 && lt < 3.4 ? .angry : .dot
        default: return .dot
        }
    }

    private func drawFace(_ g: inout GraphicsContext, _ h: CGPoint, _ kind: Eyes, look: CGVector = .zero) {
        // open eyes glance toward whatever it's watching
        let eye = CGPoint(x: h.x + 4.5 + look.dx, y: h.y - 2 + look.dy)
        let white = Color.white
        let thin = StrokeStyle(lineWidth: 1.6, lineCap: .round)
        switch kind {
        case .closed:
            var e = Path(); e.move(to: CGPoint(x: eye.x - 3, y: eye.y)); e.addQuadCurve(to: CGPoint(x: eye.x + 3, y: eye.y), control: CGPoint(x: eye.x, y: eye.y + 3))
            g.stroke(e, with: .color(white), style: thin)
        case .happy:
            var e = Path(); e.move(to: CGPoint(x: eye.x - 3, y: eye.y + 1)); e.addQuadCurve(to: CGPoint(x: eye.x + 3, y: eye.y + 1), control: CGPoint(x: eye.x, y: eye.y - 3))
            g.stroke(e, with: .color(white), style: thin)
            var m = Path(); m.move(to: CGPoint(x: h.x + 1, y: h.y + 4)); m.addQuadCurve(to: CGPoint(x: h.x + 8, y: h.y + 4), control: CGPoint(x: h.x + 5, y: h.y + 8))
            g.stroke(m, with: .color(white), style: thin)
        case .cross:
            for d in [-2.2, 2.2] {
                var x = Path()
                x.move(to: CGPoint(x: eye.x - 2 + d, y: eye.y - 2)); x.addLine(to: CGPoint(x: eye.x + 2 + d, y: eye.y + 2))
                x.move(to: CGPoint(x: eye.x + 2 + d, y: eye.y - 2)); x.addLine(to: CGPoint(x: eye.x - 2 + d, y: eye.y + 2))
                g.stroke(x, with: .color(white), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
        case .wide:
            g.fill(Path(ellipseIn: CGRect(x: eye.x - 2.6, y: eye.y - 2.6, width: 5.2, height: 5.2)), with: .color(white))
            g.fill(Path(ellipseIn: CGRect(x: h.x + 3, y: h.y + 4, width: 4, height: 4)), with: .color(white))
        case .angry:
            var brow = Path(); brow.move(to: CGPoint(x: eye.x - 3, y: eye.y - 5)); brow.addLine(to: CGPoint(x: eye.x + 3.5, y: eye.y - 2.5))
            g.stroke(brow, with: .color(white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            g.fill(Path(ellipseIn: CGRect(x: eye.x - 1.6, y: eye.y - 1, width: 3.2, height: 3.2)), with: .color(white))
            var m = Path(); m.move(to: CGPoint(x: h.x + 2, y: h.y + 6)); m.addLine(to: CGPoint(x: h.x + 8, y: h.y + 5))
            g.stroke(m, with: .color(white), style: thin)
        case .dot:
            if t.truncatingRemainder(dividingBy: 3.7) < 0.12 {
                var e = Path(); e.move(to: CGPoint(x: eye.x - 2.5, y: eye.y)); e.addLine(to: CGPoint(x: eye.x + 2.5, y: eye.y))
                g.stroke(e, with: .color(white), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            } else {
                g.fill(Path(ellipseIn: CGRect(x: eye.x - 1.8, y: eye.y - 2.4, width: 3.6, height: 4.8)), with: .color(white))
            }
        }
    }

    /// Winter: a red scarf, its loose end flapping behind.
    private func drawScarf(_ g: inout GraphicsContext, _ sk: Skeleton) {
        let n = sk.neck
        let red = Color(red: 0.86, green: 0.22, blue: 0.26)
        var wrap = Path()
        wrap.move(to: CGPoint(x: n.x - 5, y: n.y + 1)); wrap.addLine(to: CGPoint(x: n.x + 5, y: n.y + 3))
        g.stroke(wrap, with: .color(red), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        let flap = CGFloat(sin(t * 7)) * 2.5
        var end = Path()
        end.move(to: CGPoint(x: n.x - 3, y: n.y + 2))
        end.addQuadCurve(to: CGPoint(x: n.x - 14, y: n.y + 8 + flap), control: CGPoint(x: n.x - 9, y: n.y + flap))
        g.stroke(end, with: .color(red), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        var stripe = Path()
        stripe.move(to: CGPoint(x: n.x - 11, y: n.y + 4 + flap)); stripe.addLine(to: CGPoint(x: n.x - 11, y: n.y + 8 + flap))
        g.stroke(stripe, with: .color(.white.opacity(0.8)), lineWidth: 1.2)
    }

    private func drawGlasses(_ g: inout GraphicsContext, _ h: CGPoint) {
        let c = CGPoint(x: h.x + 5, y: h.y - 2)
        g.stroke(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(Color(white: 0.85)), lineWidth: 1.6)
        var arm = Path(); arm.move(to: CGPoint(x: c.x - 4.5, y: c.y)); arm.addLine(to: CGPoint(x: h.x - 6, y: h.y - 3))
        g.stroke(arm, with: .color(Color(white: 0.85)), lineWidth: 1.4)
    }

    private func drawHardHat(_ g: inout GraphicsContext, _ h: CGPoint) {
        var dome = Path()
        dome.addArc(center: CGPoint(x: h.x, y: h.y - 3), radius: 12.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        dome.closeSubpath()
        g.fill(dome, with: .color(Color(red: 1, green: 0.78, blue: 0.1)))
        var brim = Path(); brim.move(to: CGPoint(x: h.x - 13, y: h.y - 3)); brim.addLine(to: CGPoint(x: h.x + 17, y: h.y - 3))
        g.stroke(brim, with: .color(Color(red: 0.95, green: 0.65, blue: 0.05)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    private func drawFedora(_ g: inout GraphicsContext, _ h: CGPoint) {
        g.fill(Path(roundedRect: CGRect(x: h.x - 8, y: h.y - 20, width: 16, height: 11), cornerRadius: 3), with: .color(Color(white: 0.12)))
        var brim = Path(); brim.move(to: CGPoint(x: h.x - 14, y: h.y - 9)); brim.addLine(to: CGPoint(x: h.x + 15, y: h.y - 9))
        g.stroke(brim, with: .color(Color(white: 0.12)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        g.fill(Path(CGRect(x: h.x - 8, y: h.y - 13, width: 16, height: 2.5)), with: .color(.white))
    }

    // MARK: held props (figure's local space)

    private func drawHeld(_ g: inout GraphicsContext, _ sk: Skeleton, _ gag: Gag, _ lt: Double, friend: Bool = false) {
        let h = sk.handF
        if gag.hasFriend {
            if !friend && lt > 0.6 && lt < 3.0 { // giant pencil
                let tip = CGPoint(x: h.x + 10, y: h.y + 24), back = CGPoint(x: h.x - 5, y: h.y - 12)
                var body = Path(); body.move(to: back); body.addLine(to: CGPoint(x: h.x + 8, y: h.y + 19))
                g.stroke(body, with: .color(Color(red: 1, green: 0.8, blue: 0.2)), style: StrokeStyle(lineWidth: 5, lineCap: .butt))
                var nib = Path(); nib.move(to: CGPoint(x: h.x + 8, y: h.y + 19)); nib.addLine(to: tip)
                g.stroke(nib, with: .color(Color(red: 0.9, green: 0.75, blue: 0.55)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                g.fill(Path(ellipseIn: CGRect(x: back.x - 3, y: back.y - 3, width: 6, height: 6)), with: .color(.pink))
            }
            guard lt > 3.6 else { return }
            if gag == .pingPong { // paddle
                g.fill(Path(ellipseIn: CGRect(x: h.x + 1, y: h.y - 11, width: 11, height: 12)), with: .color(friend ? .blue : .red))
                var handle = Path(); handle.move(to: h); handle.addLine(to: CGPoint(x: h.x + 4, y: h.y - 2))
                g.stroke(handle, with: .color(Color(red: 0.55, green: 0.35, blue: 0.2)), lineWidth: 3)
            } else if gag == .duet { // microphone
                var stick = Path(); stick.move(to: h); stick.addLine(to: CGPoint(x: h.x + 4, y: h.y - 9))
                g.stroke(stick, with: .color(Color(white: 0.25)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                g.fill(Path(ellipseIn: CGRect(x: h.x + 1, y: h.y - 15, width: 7, height: 7)), with: .color(Color(white: 0.55)))
            }
            return
        }
        if friend { return }
        func along(_ from: CGPoint, _ to: CGPoint, _ dist: CGFloat) -> (CGPoint, CGVector) {
            let dx = to.x - from.x, dy = to.y - from.y
            let len = max(hypot(dx, dy), 0.1)
            let u = CGVector(dx: dx / len, dy: dy / len)
            return (CGPoint(x: to.x + u.dx * dist, y: to.y + u.dy * dist), u)
        }
        switch gag {
        case .coffee:
            let mug = CGRect(x: h.x - 2, y: h.y - 12, width: 11, height: 12)
            g.fill(Path(roundedRect: mug, cornerRadius: 2), with: .color(.white))
            g.stroke(Path(roundedRect: mug, cornerRadius: 2), with: .color(ink), lineWidth: 2)
            var handle = Path(); handle.addArc(center: CGPoint(x: mug.maxX, y: mug.midY), radius: 3.5, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            g.stroke(handle, with: .color(ink), lineWidth: 2)
            if sk.handF.y > sk.shoulder.y {
                for i in 0..<2 {
                    let ph = (t * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                    var s = Path()
                    let x = mug.midX - 2 + CGFloat(i) * 4
                    s.move(to: CGPoint(x: x, y: mug.minY - 2 - ph * 3))
                    s.addQuadCurve(to: CGPoint(x: x, y: mug.minY - 11 - ph * 5), control: CGPoint(x: x + CGFloat(sin(t * 3 + Double(i))) * 4, y: mug.minY - 6 - ph * 4))
                    g.stroke(s, with: .color(.gray.opacity(0.6 * (1 - ph))), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                }
            }
        case .reading:
            let c = CGPoint(x: (sk.handF.x + sk.handB.x) / 2 + 2, y: (sk.handF.y + sk.handB.y) / 2 - 4)
            let flip = (t.truncatingRemainder(dividingBy: 3)) < 0.35
            var book = Path()
            book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x - 13, y: c.y - 2))
            book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x + 13, y: c.y - 2))
            if flip { book.move(to: CGPoint(x: c.x, y: c.y + 6)); book.addLine(to: CGPoint(x: c.x + 2, y: c.y - 9)) }
            g.stroke(book, with: .color(Color(red: 0.25, green: 0.45, blue: 0.85)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .magnifier:
            var handle = Path(); handle.move(to: h); handle.addLine(to: CGPoint(x: h.x + 7, y: h.y - 7))
            g.stroke(handle, with: .color(Color(red: 0.45, green: 0.3, blue: 0.18)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            let lens = CGRect(x: h.x + 4, y: h.y - 22, width: 16, height: 16)
            g.fill(Path(ellipseIn: lens), with: .color(.cyan.opacity(0.25)))
            g.stroke(Path(ellipseIn: lens), with: .color(Color(red: 0.85, green: 0.7, blue: 0.35)), lineWidth: 3)
        case .phone:
            let phone = CGRect(x: h.x - 1, y: h.y - 17, width: 10, height: 17)
            g.fill(Path(roundedRect: phone, cornerRadius: 2), with: .color(Color(white: 0.15)))
            g.fill(Path(roundedRect: phone.insetBy(dx: 1.5, dy: 2), cornerRadius: 1), with: .color(Int(t * 2) % 2 == 0 ? .green : accent))
        case .hammer:
            let (tip, u) = along(sk.elbowF, h, 24)
            var handle = Path(); handle.move(to: h); handle.addLine(to: tip)
            g.stroke(handle, with: .color(Color(red: 0.55, green: 0.35, blue: 0.2)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            var head = Path()
            head.move(to: CGPoint(x: tip.x - u.dy * 9, y: tip.y + u.dx * 9)); head.addLine(to: CGPoint(x: tip.x + u.dy * 9, y: tip.y - u.dx * 9))
            g.stroke(head, with: .color(Color(white: 0.45)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        case .bugSwat:
            let (tip, u) = along(sk.elbowF, h, 22)
            var handle = Path(); handle.move(to: h); handle.addLine(to: tip)
            g.stroke(handle, with: .color(.gray), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            var swatter = Path()
            let c = CGPoint(x: tip.x + u.dx * 7, y: tip.y + u.dy * 7)
            swatter.addRoundedRect(in: CGRect(x: c.x - 8, y: c.y - 8, width: 16, height: 16), cornerSize: CGSize(width: 3, height: 3))
            g.fill(swatter, with: .color(Color(red: 0.2, green: 0.7, blue: 0.4).opacity(0.85)))
        case .planeThrow:
            if cyc(lt, 2) < 0.45 { drawPlane(&g, at: CGPoint(x: h.x + 2, y: h.y - 4), angle: -10) }
        case .megaphone:
            let mouth = CGPoint(x: sk.head.x + 8, y: sk.head.y + 3)
            var cone = Path()
            cone.move(to: CGPoint(x: mouth.x, y: mouth.y - 3)); cone.addLine(to: CGPoint(x: mouth.x + 22, y: mouth.y - 11))
            cone.addLine(to: CGPoint(x: mouth.x + 22, y: mouth.y + 11)); cone.addLine(to: CGPoint(x: mouth.x, y: mouth.y + 3)); cone.closeSubpath()
            g.fill(cone, with: .color(Color(red: 0.95, green: 0.35, blue: 0.3)))
            g.stroke(cone, with: .color(.white), lineWidth: 1.5)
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

    private func target(_ gag: Gag, _ lt: Double) -> StickPose {
        var p = StickPose()
        let G = Self.ground
        let standY = G - 50

        func seated(_ speed: Double, lean: Double, headBob: Double = 0) {
            p.hip = CGPoint(x: 112, y: 139)
            p.torso = lean
            p.head = 8 + sin(lt * 30) * headBob
            p.footBack = CGVector(dx: 20, dy: 37); p.footFront = CGVector(dx: 27, dy: 37)
            p.handBack = CGVector(dx: 30, dy: 30 - abs(sin(lt * speed)) * 4)
            p.handFront = CGVector(dx: 40, dy: 27 - abs(sin(lt * speed + .pi / 2)) * 4)
        }
        func walk(_ speed: Double, stride: Double) {
            p.footFront = CGVector(dx: sin(lt * speed) * stride, dy: 49 - max(0, cos(lt * speed)) * 3)
            p.footBack = CGVector(dx: -sin(lt * speed) * stride, dy: 49 - max(0, -cos(lt * speed)) * 3)
        }
        func run(_ period: Double, stride A: Double = 14) {
            let ph = lt * 2 * .pi / period
            // stance (foot planted, sliding back under the hip) while it moves backwards;
            // swing (lifted, knee driving forward, heel kicking up) while it moves forwards
            func foot(_ a: Double) -> CGVector {
                let swing = max(0, cos(a))
                let heel = max(0, -sin(a)) * swing
                return CGVector(dx: A * sin(a) - 8 * heel, dy: 49 - 18 * swing - 8 * heel)
            }
            p.footFront = foot(ph); p.footBack = foot(ph + .pi)
            func hand(_ a: Double) -> CGVector { let s = sin(a); return CGVector(dx: 3 + 13 * s, dy: 17 - 7 * s) }
            p.handFront = hand(ph + .pi); p.handBack = hand(ph)   // arms opposite the legs
            p.torso = 16; p.head = -4
        }

        switch gag {
        case .typing: seated(16, lean: 14)
        case .working: seated(9, lean: 12)
        case .furiousTyping: seated(34, lean: 24, headBob: 3)
        case .reading:
            p.hip = CGPoint(x: 112, y: 139)
            p.torso = 6; p.head = 18 + sin(lt * 1.5) * 3
            p.footBack = CGVector(dx: 20, dy: 37); p.footFront = CGVector(dx: 27, dy: 37)
            p.handBack = CGVector(dx: 18, dy: 18); p.handFront = CGVector(dx: 26, dy: 16)
        case .magnifier:
            p.hip = CGPoint(x: 100 + sin(lt * 0.9) * 10, y: standY + 2)
            p.torso = 22; p.head = 10 + sin(lt * 1.8) * 6
            p.handBack = CGVector(dx: -14, dy: 22)
            p.handFront = CGVector(dx: 24 + sin(lt * 2.2) * 4, dy: -2 + cos(lt * 2.2) * 4)
            p.footBack = CGVector(dx: -12, dy: 48); p.footFront = CGVector(dx: 12, dy: 48)
        case .sprint: // runs forward across the page, out on the right, back in on the left
            let period = 0.72, A = 16.0
            let speed = A * 2 * .pi / period
            p.hip = CGPoint(x: -14 + CGFloat(fract(lt * speed / 270)) * 270,
                            y: standY + 1 - abs(sin(lt * 2 * .pi / period)) * 3)
            run(period, stride: A)
        case .hamsterWheel:
            p.hip = CGPoint(x: 112, y: G - 62 + 4 - abs(sin(lt * 2 * .pi / 0.42)) * 3)
            run(0.42, stride: 15)
            p.torso = 24
            p.footFront.dy -= 2; p.footBack.dy -= 2
        case .hammer:
            let ph = cyc(lt, 1)
            p.hip = CGPoint(x: 120, y: standY + 4)
            p.torso = ph < 0.5 ? -8 + 20 * smooth(ph / 0.5) : 12 - 20 * smooth((ph - 0.5) / 0.5)
            p.footBack = CGVector(dx: -14, dy: 46); p.footFront = CGVector(dx: 12, dy: 46)
            let up = CGVector(dx: -12, dy: -30), hit = CGVector(dx: 32, dy: 14)
            let k = ph < 0.4 ? smooth(ph / 0.4) : ph < 0.55 ? 1 - pow((ph - 0.4) / 0.15, 2) : 0
            p.handFront = CGVector(dx: hit.dx + (up.dx - hit.dx) * k, dy: hit.dy + (up.dy - hit.dy) * k)
            p.handBack = CGVector(dx: p.handFront.dx - 4, dy: p.handFront.dy + 4)
        case .phone:
            p.hip = CGPoint(x: 108, y: standY)
            p.head = 14
            p.handFront = CGVector(dx: 16, dy: 2 + sin(lt * 8))
            p.handBack = CGVector(dx: 10, dy: 8)
        case .bugSwat:
            let b = bugPosition(lt)
            let dir = cos(lt * 1.7)
            p.facing = max(-1, min(1, dir * 4))
            p.hip = CGPoint(x: min(196, max(44, b.x - 40 * p.facing)), y: standY + 2)
            walk(9, stride: 10)
            let ph = cyc(lt, 1.6)
            if ph < 0.55 {
                let k = smooth(ph / 0.55)
                p.handFront = CGVector(dx: 6 - 12 * k, dy: 10 - 40 * k)
            } else if ph < 0.62 {
                let k = smooth((ph - 0.55) / 0.07)
                p.handFront = CGVector(dx: -6 + 36 * k, dy: -30 + 60 * k)
            } else {
                p.handFront = CGVector(dx: 30, dy: 30)
            }
            p.torso = ph > 0.55 && ph < 0.85 ? 26 : 6
            p.handBack = CGVector(dx: -14, dy: 18)
        case .whiteboard:
            p.hip = CGPoint(x: 120, y: standY)
            p.torso = 4; p.head = -4
            let row = Double(Int(lt * 1.2) % 4)
            p.handFront = CGVector(dx: 38 + sin(lt * 9) * 3, dy: -36 + row * 12.6)
            p.handBack = CGVector(dx: -6, dy: 34)
        case .pacing:
            let dir = cos(lt * 0.8)
            p.hip = CGPoint(x: 112 + sin(lt * 0.8) * 40, y: standY - abs(sin(lt * 5)) * 1.5)
            p.facing = max(-1, min(1, dir * 5))
            p.head = -10
            let stride = abs(dir) * 12
            p.footFront = CGVector(dx: sin(lt * 5) * stride, dy: 49)
            p.footBack = CGVector(dx: -sin(lt * 5) * stride, dy: 49)
            p.handFront = CGVector(dx: 8, dy: -6)
            p.handBack = CGVector(dx: -12, dy: 26)
        case .lightbulb:
            let ph = cyc(lt, 4.5)
            p.hip = CGPoint(x: 110, y: standY)
            if ph < 0.55 { // scratching head
                p.handFront = CGVector(dx: 2, dy: -24 + sin(lt * 16) * 3)
                p.head = -6 + sin(lt * 3) * 6
                p.handBack = CGVector(dx: -8, dy: 30)
            } else { // eureka!
                let hop = ph < 0.66 ? sin((ph - 0.55) / 0.11 * .pi) * 12 : 0
                p.hip.y -= hop
                p.handFront = CGVector(dx: 8, dy: -40)
                p.handBack = CGVector(dx: -16, dy: 14)
                p.head = -14
            }
        case .meditate:
            p.hip = CGPoint(x: 112, y: standY - 4 + sin(lt * 1.6) * 4)
            p.footFront = CGVector(dx: 16, dy: 12); p.footBack = CGVector(dx: -16, dy: 12)
            p.handFront = CGVector(dx: 16, dy: 30); p.handBack = CGVector(dx: -16, dy: 30)
            p.head = -4
        case .planeThrow:
            let ph = cyc(lt, 2)
            p.hip = CGPoint(x: 100, y: standY)
            p.footBack = CGVector(dx: -14, dy: 48); p.footFront = CGVector(dx: 14, dy: 48)
            if ph < 0.45 {
                let k = smooth(ph / 0.45)
                p.torso = -10 * k
                p.handFront = CGVector(dx: 10 - 30 * k, dy: 10 - 30 * k)
            } else {
                let k = smooth((ph - 0.45) / 0.2)
                p.torso = -10 + 26 * k
                p.handFront = CGVector(dx: -20 + 52 * k, dy: -20 + 10 * k)
            }
            p.handBack = CGVector(dx: 16, dy: 22)
        case .megaphone:
            p.hip = CGPoint(x: 96, y: standY)
            p.torso = -8; p.head = sin(lt * 12) * 3
            p.handFront = CGVector(dx: 16, dy: -10); p.handBack = CGVector(dx: 10, dy: -4)
            p.footBack = CGVector(dx: -14, dy: 48); p.footFront = CGVector(dx: 12, dy: 48)
        case .waveAsk:
            let hop = abs(sin(lt * 6))
            p.hip = CGPoint(x: 110, y: standY - hop * 9)
            p.handFront = CGVector(dx: 14 + sin(lt * 12) * 6, dy: -36)
            p.handBack = CGVector(dx: -12 - sin(lt * 12) * 6, dy: -36)
            p.footFront = CGVector(dx: 8, dy: 48 - hop * 4); p.footBack = CGVector(dx: -8, dy: 48 - hop * 4)
            p.head = -8
        case .knockScreen: // walks up to the "glass" and knocks on your screen
            let ph = cyc(lt, 3.4)
            let near = ph < 0.2 ? smooth(ph / 0.2) : ph < 0.85 ? 1 : 1 - smooth((ph - 0.85) / 0.15)
            p.scale = 1 + 0.95 * near
            p.hip = CGPoint(x: 110 + 10 * near, y: standY + 58 * near)
            walk(10, stride: 10 * (1 - near))
            let knock = ph > 0.25 && ph < 0.85 ? abs(sin(lt * 11)) : 0
            p.handFront = CGVector(dx: 14 + 6 * knock, dy: -8 - 4 * knock)
            p.handBack = CGVector(dx: -8, dy: 26)
            p.head = -4
        case .explain:
            p.hip = CGPoint(x: 108, y: standY)
            p.head = sin(lt * 3) * 6
            p.handFront = CGVector(dx: 22 + sin(lt * 3) * 6, dy: 6 + sin(lt * 4.5) * 8)
            p.handBack = CGVector(dx: -10 + sin(lt * 2) * 4, dy: 20)
        case .startled:
            let ph = cyc(lt, 1.8)
            let jump = ph < 0.35 ? sin(ph / 0.35 * .pi) : 0
            p.hip = CGPoint(x: 108, y: standY - jump * 18)
            p.handFront = CGVector(dx: 24, dy: -12 - jump * 8)
            p.handBack = CGVector(dx: -24, dy: -12 - jump * 8)
            p.footFront = CGVector(dx: 12, dy: 48 - jump * 8); p.footBack = CGVector(dx: -12, dy: 48 - jump * 8)
            p.head = -6
        case .backflip:
            let ph = cyc(lt, 2.6)
            p.hip = CGPoint(x: 112, y: standY)
            if ph < 0.15 {
                let k = smooth(ph / 0.15)
                p.hip.y += 12 * k
                p.footBack = CGVector(dx: -10, dy: 50 - 12 * k); p.footFront = CGVector(dx: 10, dy: 50 - 12 * k)
                p.handFront = CGVector(dx: -18 * k, dy: 30); p.handBack = CGVector(dx: -22 * k, dy: 30)
                p.torso = 14 * k
            } else if ph < 0.62 {
                let k = (ph - 0.15) / 0.47
                p.hip.y += -sin(k * .pi) * 52 + 12 * (1 - k)
                p.rotation = -360 * smooth(k)
                p.footBack = CGVector(dx: 14, dy: 22); p.footFront = CGVector(dx: 18, dy: 24)
                p.handFront = CGVector(dx: 22, dy: 26); p.handBack = CGVector(dx: 18, dy: 28)
                p.torso = 18
            } else if ph < 0.74 {
                let k = smooth((ph - 0.62) / 0.12)
                p.hip.y += 12 * (1 - k)
                p.footBack = CGVector(dx: -10, dy: 38 + 12 * k); p.footFront = CGVector(dx: 10, dy: 38 + 12 * k)
                p.handFront = CGVector(dx: 20, dy: 10); p.handBack = CGVector(dx: -20, dy: 10)
            } else {
                p.hip.y -= abs(sin((ph - 0.74) * 20)) * 4
                p.handFront = CGVector(dx: 16, dy: -38); p.handBack = CGVector(dx: -16, dy: -38)
                p.footBack = CGVector(dx: -12, dy: 50); p.footFront = CGVector(dx: 12, dy: 50)
                p.head = -10
            }
        case .moonwalk: // glides backwards, then spins
            let ph = cyc(lt, 4)
            if ph < 0.85 {
                let k = ph / 0.85
                p.hip = CGPoint(x: 165 - k * 100, y: standY)
                let step = smooth(0.5 + 0.5 * sin(lt * 2 * .pi / 0.9))
                p.footFront = CGVector(dx: 8 - 14 * step, dy: 50 - 5 * (1 - step))
                p.footBack = CGVector(dx: -6 + 14 * step, dy: 50 - 5 * step)
                p.torso = -4; p.head = sin(lt * 7) * 4
            } else {
                let k = (ph - 0.85) / 0.15
                p.hip = CGPoint(x: 65 + k * 100, y: standY - sin(k * .pi) * 6)
                p.facing = cos(k * 2 * .pi)
                p.footFront = CGVector(dx: 2, dy: 50); p.footBack = CGVector(dx: -2, dy: 46)
            }
            p.handFront = CGVector(dx: 16, dy: 12); p.handBack = CGVector(dx: -12, dy: 26)
        case .dab:
            let side: Double = Int(lt / 0.8) % 2 == 0 ? 1 : -1
            let hop = abs(sin(lt * .pi / 0.8)) * 5
            p.facing = side
            p.hip = CGPoint(x: 110, y: standY - hop)
            p.handBack = CGVector(dx: -32, dy: -24)
            p.handFront = CGVector(dx: -8, dy: -14)
            p.head = -34
            p.torso = -6
            p.footBack = CGVector(dx: -10, dy: 50 - hop); p.footFront = CGVector(dx: 12, dy: 50 - hop)
        case .coffee:
            let ph = cyc(lt, 5)
            let up = ph < 0.12 ? ph / 0.12 : ph < 0.34 ? 1 : ph < 0.46 ? 1 - (ph - 0.34) / 0.12 : 0
            let k = smooth(up)
            p.hip = CGPoint(x: 104, y: standY + sin(lt * 1.4) * 0.8)
            p.handFront = CGVector(dx: 14 - 4 * k, dy: 24 - 36 * k)
            p.handBack = CGVector(dx: -8, dy: 30)
            p.head = -14 * k
            p.footBack = CGVector(dx: -8, dy: 50); p.footFront = CGVector(dx: 12, dy: 50)
        case .juggle:
            let beat = lt * 2 * .pi * 1.2
            p.hip = CGPoint(x: 108, y: standY)
            p.handFront = CGVector(dx: 18, dy: 16 + sin(beat) * 5)
            p.handBack = CGVector(dx: 2, dy: 16 + sin(beat + .pi) * 5)
            p.head = -18
        case .pushups:
            let k = 0.5 - 0.5 * cos(lt * 2 * .pi / 1.4)       // 0 = arms straight, 1 = down
            let r = 72 + 10 * k
            p.rotation = r
            p.hip = CGPoint(x: 112, y: G - 16 + 4 * k)
            let rr = r * .pi / 180
            let shoulderW = CGPoint(x: p.hip.x + 34 * sin(rr), y: p.hip.y - 34 * cos(rr))
            let toHand = CGVector(dx: 2, dy: G - 1 - shoulderW.y)
            // world -> local (undo the body rotation)
            let local = CGVector(dx: toHand.dx * cos(-rr) - toHand.dy * sin(-rr), dy: toHand.dx * sin(-rr) + toHand.dy * cos(-rr))
            p.handFront = local; p.handBack = CGVector(dx: local.dx - 1, dy: local.dy + 2)
            p.footFront = CGVector(dx: 0, dy: 52); p.footBack = CGVector(dx: 2, dy: 52)
            p.head = -20
        case .dance:
            let beat = cyc(lt, 1)
            let up = smooth(beat < 0.5 ? beat / 0.5 : 1 - (beat - 0.5) / 0.5)
            p.hip = CGPoint(x: 110 + sin(lt * 2 * .pi) * 7, y: standY + abs(sin(lt * 2 * .pi)) * 4)
            p.torso = sin(lt * 2 * .pi) * 8
            p.handFront = CGVector(dx: 18 - 26 * (1 - up), dy: -36 + 62 * (1 - up))
            p.handBack = CGVector(dx: -8, dy: 30)
            p.footFront = CGVector(dx: 12, dy: 48 - abs(sin(lt * 2 * .pi)) * 6)
            p.footBack = CGVector(dx: -10, dy: 50)
            p.head = sin(lt * 4 * .pi) * 8
        case .kickups:
            let kick = pow(max(0, cos(lt * 2 * .pi / 0.9)), 3)
            p.hip = CGPoint(x: 100, y: standY)
            p.footFront = CGVector(dx: 10 + 10 * kick, dy: 50 - 22 * kick)
            p.footBack = CGVector(dx: -8, dy: 50)
            p.handFront = CGVector(dx: 22, dy: 10); p.handBack = CGVector(dx: -22, dy: 10)
            p.head = 16
        case .sleep:
            p.hip = CGPoint(x: 98, y: G - 7 - sin(lt * 1.3) * 0.8)
            p.rotation = -90
            p.footBack = CGVector(dx: 16, dy: 46); p.footFront = CGVector(dx: 22, dy: 44)
            p.handFront = CGVector(dx: 14, dy: 16); p.handBack = CGVector(dx: 10, dy: 20)
        case .dazed:
            p.hip = CGPoint(x: 100, y: G - 6)
            p.torso = -18 + sin(lt * 2.5) * 6
            p.head = sin(lt * 3) * 10
            p.footFront = CGVector(dx: 44, dy: 4); p.footBack = CGVector(dx: 36, dy: 2)
            p.handBack = CGVector(dx: -18, dy: 34); p.handFront = CGVector(dx: -10, dy: 34)
        case .bananaSlip:
            let ph = cyc(lt, 3.6)
            if ph < 0.25 { // strolling
                p.hip = CGPoint(x: 58 + ph / 0.25 * 44, y: standY)
                walk(9, stride: 11)
                p.handFront = CGVector(dx: 6 + sin(lt * 9) * 8, dy: 34); p.handBack = CGVector(dx: -6 - sin(lt * 9) * 8, dy: 34)
            } else if ph < 0.36 { // whoops! feet fly up
                let k = smooth((ph - 0.25) / 0.11)
                p.hip = CGPoint(x: 104, y: standY - 14 * k)
                p.rotation = -55 * k
                p.footFront = CGVector(dx: 40 * k + 8, dy: 50 - 40 * k); p.footBack = CGVector(dx: 30 * k, dy: 50 - 34 * k)
                p.handFront = CGVector(dx: 20, dy: -30); p.handBack = CGVector(dx: -20, dy: -30)
            } else if ph < 0.46 { // thud
                let k = smooth((ph - 0.36) / 0.1)
                p.hip = CGPoint(x: 104, y: standY - 14 + (G - 7 - standY + 14) * k)
                p.rotation = -55 - 35 * k
                p.footFront = CGVector(dx: 18, dy: 46); p.footBack = CGVector(dx: 12, dy: 48)
                p.handFront = CGVector(dx: 20, dy: -20); p.handBack = CGVector(dx: -18, dy: -18)
            } else if ph < 0.85 { // lying there
                p.hip = CGPoint(x: 104, y: G - 7)
                p.rotation = -90
                p.footFront = CGVector(dx: 14 + sin(lt * 10) * 3, dy: 46); p.footBack = CGVector(dx: 10, dy: 48)
                p.handFront = CGVector(dx: 18, dy: 6); p.handBack = CGVector(dx: -16, dy: 8)
            } else { // gets up, walks back
                let k = smooth((ph - 0.85) / 0.15)
                p.hip = CGPoint(x: 104 - 46 * k, y: G - 7 - (G - 7 - standY) * k)
                p.rotation = -90 * (1 - k)
                p.facing = 1
                walk(9, stride: 8 * k)
            }
        case .tableFlip:
            let ph = cyc(lt, 4)
            p.hip = CGPoint(x: 110, y: standY)
            if ph < 0.3 { // fuming
                p.hip.x += sin(lt * 40) * 1.2
                p.handFront = CGVector(dx: 12, dy: 16); p.handBack = CGVector(dx: 4, dy: 18)
                p.head = 6
            } else if ph < 0.4 { // grabs the edge
                p.torso = 16
                p.handFront = CGVector(dx: 26, dy: 30); p.handBack = CGVector(dx: 22, dy: 32)
            } else { // (╯°□°)╯
                p.torso = -6
                p.handFront = CGVector(dx: 18, dy: -32); p.handBack = CGVector(dx: -10, dy: -34)
                p.head = -10
            }
            p.footBack = CGVector(dx: -12, dy: 49); p.footFront = CGVector(dx: 12, dy: 49)
        case .fight, .pingPong, .duet:
            p = friendShow(gag, lt).main
        case .mailDelivery:
            p = mailPose(lt)
        case .hiWave:
            let cursorX = cursor?.x ?? 120
            p.hip = CGPoint(x: min(210, max(30, animator.lastHip.x)), y: standY)
            p.facing = cursorX >= p.hip.x ? 1 : -1
            p.handFront = CGVector(dx: 16, dy: -34 + sin(lt * 14) * 5)
            p.handBack = CGVector(dx: -8, dy: 30)
            p.head = -8
        case .pokedFall:
            let x = min(200, max(60, animator.lastHip.x))
            if lt < 0.12 {
                p.hip = CGPoint(x: x, y: standY - 4); p.torso = -15
                p.handFront = CGVector(dx: 18, dy: -28); p.handBack = CGVector(dx: -18, dy: -28)
            } else if lt < 0.45 {
                let k = smooth((lt - 0.12) / 0.33)
                p.hip = CGPoint(x: x, y: standY + (G - 7 - standY) * k)
                p.rotation = -90 * k
                p.handFront = CGVector(dx: 20, dy: -26); p.handBack = CGVector(dx: -20, dy: -24)
            } else if lt < 1.3 {
                p.hip = CGPoint(x: x, y: G - 7)
                p.rotation = -90
                p.footFront = CGVector(dx: 12 + sin(lt * 20) * 3, dy: 46); p.footBack = CGVector(dx: 8, dy: 48)
                p.handFront = CGVector(dx: 18, dy: 6); p.handBack = CGVector(dx: -16, dy: 8)
            } else {
                let k = smooth((lt - 1.3) / 0.5)
                p.hip = CGPoint(x: x, y: G - 7 - (G - 7 - standY) * k)
                p.rotation = -90 * (1 - k)
            }
        case .pokedBoing:
            let x = min(210, max(30, animator.lastHip.x))
            let air = lt > 0.12 && lt < 0.95 ? sin((lt - 0.12) / 0.83 * .pi) : 0
            p.hip = CGPoint(x: x, y: standY - air * 46)
            if lt < 0.12 { p.squash = 1 - 0.3 * sin(lt / 0.12 * .pi) }
            if lt > 0.95 && lt < 1.15 { p.squash = 1 - 0.25 * sin((lt - 0.95) / 0.2 * .pi) }
            p.handFront = CGVector(dx: 16, dy: -36 * air); p.handBack = CGVector(dx: -16, dy: -36 * air)
            p.footFront = CGVector(dx: 8, dy: 50 - 12 * air); p.footBack = CGVector(dx: -8, dy: 50 - 10 * air)
        case .pokedSpin:
            let x = min(210, max(30, animator.lastHip.x))
            p.hip = CGPoint(x: x, y: standY - abs(sin(lt * 5)) * 8)
            p.facing = lt < 1.3 ? cos(lt * 14) : 1
            p.handFront = CGVector(dx: 26, dy: -6); p.handBack = CGVector(dx: -26, dy: -6)
            p.footFront = CGVector(dx: 6, dy: 49); p.footBack = CGVector(dx: -6, dy: 49)
        case .reachCursor: // walks under the mouse pointer and reaches up for it
            let c = cursor ?? CGPoint(x: 160, y: 70)
            let here = min(206, max(34, animator.lastHip.x))
            let goal = min(206, max(34, c.x - (c.x >= here ? 18 : -18)))
            let step = max(-1.8, min(1.8, goal - here))
            p.hip = CGPoint(x: here + step, y: standY)
            p.facing = c.x >= p.hip.x ? 1 : -1
            if abs(goal - here) > 3 {
                stepLegs(&p, lt, stride: 9)
            } else if c.y < 52 {
                p.hip.y -= CGFloat(abs(sin(lt * 7))) * 7      // too high: hops for it
            }
            p.head = -Double(max(-10, min(30, (standY - c.y) * 0.25)))
            p.handFront = reach(p, c)
            p.handBack = CGVector(dx: -10, dy: 28)
        case .highFive: // jumps up and slaps the pointer
            let x = min(206, max(34, animator.pokeFromX))
            let spot = animator.pokeTarget
            p.hip = CGPoint(x: x, y: standY)
            p.facing = spot.x >= x ? 1 : -1
            if lt < 0.15 {
                let k = smooth(lt / 0.15)
                p.hip.y += CGFloat(8 * k)
                p.footFront = CGVector(dx: 10, dy: 50 - 8 * k); p.footBack = CGVector(dx: -10, dy: 50 - 8 * k)
                p.handFront = CGVector(dx: 14, dy: -20); p.handBack = CGVector(dx: -12, dy: 20)
            } else if lt < 0.75 {
                p.hip.y -= CGFloat(sin((lt - 0.15) / 0.6 * .pi)) * 22
                p.handFront = reach(p, spot)
                p.handBack = CGVector(dx: -16, dy: 8)
                p.footFront = CGVector(dx: 6, dy: 42); p.footBack = CGVector(dx: -8, dy: 44)
                p.head = -16
            } else { // lands, fist pump
                let k = lt - 0.75
                p.hip.y -= CGFloat(abs(sin(k * 9)) * 4 * max(0, 1 - k))
                p.handFront = CGVector(dx: 8, dy: -38 + sin(k * 14) * 4)
                p.handBack = CGVector(dx: -10, dy: 26)
                p.head = -10
            }
        case .pokedHead: // bonked on the head: rubs the bump
            let x = min(206, max(34, animator.pokeFromX))
            p.hip = CGPoint(x: x, y: standY)
            if lt < 0.18 {
                let k = sin(lt / 0.18 * .pi)
                p.squash = 1 - 0.18 * k
                p.head = 26 * k
                p.handFront = CGVector(dx: 14, dy: 20); p.handBack = CGVector(dx: -12, dy: 20)
            } else {
                let rub = sin(lt * 16) * 3
                p.handFront = CGVector(dx: 3 + rub, dy: -30); p.handBack = CGVector(dx: -5 - rub, dy: -29)
                p.head = 10 + sin(lt * 3) * 4
                p.footFront = CGVector(dx: 12, dy: 49); p.footBack = CGVector(dx: -11, dy: 49)
            }
        case .pokedPaper: // a doodle star pops up where you clicked: runs over and pokes it
            let spot = animator.pokeTarget
            let from = min(206, max(34, animator.pokeFromX))
            let dir: CGFloat = spot.x >= from ? 1 : -1
            let dest = min(206, max(34, spot.x - 22 * dir))
            if lt < 0.35 { // "!"
                p.hip = CGPoint(x: from, y: standY - CGFloat(sin(lt / 0.35 * .pi)) * 6)
                p.handFront = CGVector(dx: 16, dy: -12); p.handBack = CGVector(dx: -14, dy: -10)
                p.head = -8
            } else if lt < 1.35 { // dashes over
                let k = smooth((lt - 0.35) / 1.0)
                run(0.5, stride: 12)
                p.hip = CGPoint(x: from + (dest - from) * CGFloat(k), y: standY + 1 - CGFloat(abs(sin(lt * 2 * .pi / 0.5))) * 3)
            } else { // crouches, inspects it, pokes it
                let c = lt - 1.35
                p.hip = CGPoint(x: dest, y: standY)
                p.torso = spot.y > standY - 6 ? 26 : 2
                let touch = c > 0.3 && c < 0.9 ? abs(sin((c - 0.3) * 10)) : 0
                p.handBack = CGVector(dx: -10, dy: 26)
                p.head = Double(max(-30, min(30, (spot.y - (standY - 50)) * 0.4)))
                p.facing = Double(dir)
                p.handFront = reach(p, CGPoint(x: spot.x - dir * 8 * CGFloat(1 - touch), y: spot.y))
            }
            p.facing = Double(dir)
        case .pokedAngry: // "HEY!": steps up to the glass shaking a fist, then sulks
            let x = min(200, max(40, animator.pokeFromX))
            p.hip = CGPoint(x: x, y: standY)
            p.footFront = CGVector(dx: 12, dy: 49); p.footBack = CGVector(dx: -12, dy: 49)
            if lt < 0.7 { // fuming, fists clenched
                p.hip.x += CGFloat(sin(lt * 50)) * 1.2
                p.handFront = CGVector(dx: 8, dy: 26); p.handBack = CGVector(dx: -8, dy: 26)
                p.head = 6; p.torso = 6
            } else if lt < 2.0 {
                let k = smooth((lt - 0.7) / 0.3) * (lt > 1.7 ? 1 - smooth((lt - 1.7) / 0.3) : 1)
                p.scale = 1 + 0.5 * k
                p.hip.y = standY + CGFloat(30 * k)
                p.handFront = CGVector(dx: 16, dy: -16 + sin(lt * 22) * 6)
                p.handBack = CGVector(dx: -6, dy: 22)
                p.torso = -4; p.head = -6
            } else { // arms crossed, turns away
                p.facing = -1
                p.handFront = CGVector(dx: -6, dy: 12); p.handBack = CGVector(dx: 14, dy: 10)
                p.head = -12
                p.footFront = CGVector(dx: 6, dy: 49); p.footBack = CGVector(dx: -8, dy: 49)
            }
        case .tickled: // giggles and squirms
            let wig = sin(lt * 24)
            p.hip = CGPoint(x: min(206, max(34, animator.lastHip.x)), y: standY + 3 - CGFloat(abs(sin(lt * 12))) * 4)
            p.torso = 10 + wig * 12
            p.head = -14 + sin(lt * 18) * 8
            p.handFront = CGVector(dx: 10, dy: 12); p.handBack = CGVector(dx: 4, dy: 14)   // hugging itself
            p.footFront = CGVector(dx: 6 + wig * 4, dy: 47); p.footBack = CGVector(dx: -6 + wig * 4, dy: 47)
        case .dragged: // the window is flying around: hangs on, flailing
            let lean = max(-1, min(1, mouse.dragTilt / 14))
            p.hip = CGPoint(x: min(206, max(34, animator.lastHip.x)), y: standY - 8 - CGFloat(abs(sin(lt * 9))) * 4)
            p.rotation = -lean * 24
            p.handFront = CGVector(dx: 16 + sin(lt * 17) * 10, dy: -26 + cos(lt * 13) * 10)
            p.handBack = CGVector(dx: -14 + sin(lt * 15 + 1) * 10, dy: -24 + cos(lt * 19) * 10)
            p.footFront = CGVector(dx: 6 + sin(lt * 20) * 10, dy: 42 + cos(lt * 20) * 5)
            p.footBack = CGVector(dx: -6 - sin(lt * 20) * 10, dy: 42 - cos(lt * 20) * 5)
            p.head = -10 + sin(lt * 11) * 8
        case .dizzy: // set down after a wild ride: wobbles, seeing stars
            p.hip = CGPoint(x: min(206, max(34, animator.lastHip.x)), y: standY + 2)
            if lt < 0.25 { p.squash = 1 - 0.25 * sin(lt / 0.25 * .pi) }
            p.torso = sin(lt * 4.5) * 16
            p.head = sin(lt * 3.5 + 1) * 18
            p.handFront = CGVector(dx: 24, dy: 6 + sin(lt * 5) * 8); p.handBack = CGVector(dx: -24, dy: 6 - sin(lt * 5) * 8)
            p.footFront = CGVector(dx: 14 + sin(lt * 4.5) * 4, dy: 49); p.footBack = CGVector(dx: -14 + sin(lt * 4.5) * 4, dy: 49)
        case .landed: // set down gently: a little squash
            p.hip = CGPoint(x: min(206, max(34, animator.lastHip.x)), y: standY)
            p.squash = 1 - 0.2 * sin(min(1, lt / 0.35) * .pi)
            p.handFront = CGVector(dx: 18, dy: 14); p.handBack = CGVector(dx: -16, dy: 14)
        case .escapeTop:
            p = escapeTop(lt)
        case .tearOut:
            p = tearOut(lt)
        case .anvil:
            let ph = cyc(lt, 3.4)
            p.hip = CGPoint(x: 112, y: standY)
            if ph < 0.3 {
                p.head = -26
                p.handFront = CGVector(dx: 10, dy: 30); p.handBack = CGVector(dx: -8, dy: 30)
            } else if ph < 0.75 {
                p.squash = 0.32
                p.handFront = CGVector(dx: 22, dy: 20); p.handBack = CGVector(dx: -22, dy: 20)
                p.footFront = CGVector(dx: 18, dy: 48); p.footBack = CGVector(dx: -18, dy: 48)
            } else if ph < 0.85 {
                let k = (ph - 0.75) / 0.1
                p.squash = 0.32 + (1.25 - 0.32) * smooth(k)
                p.handFront = CGVector(dx: 16, dy: -30); p.handBack = CGVector(dx: -16, dy: -30)
            } else {
                p.head = sin(lt * 6) * 10
                p.handFront = CGVector(dx: 6, dy: 32); p.handBack = CGVector(dx: -6, dy: 32)
            }
        }
        return p
    }

    // MARK: effects

    private func drawEffects(_ ctx: inout GraphicsContext, _ p: StickPose, _ gag: Gag, _ lt: Double) {
        let G = Self.ground
        let sk = skeleton(p)
        let head = world(sk.head, p)
        func text(_ s: String, _ at: CGPoint, size: CGFloat, color: Color, weight: Font.Weight = .heavy) {
            ctx.draw(Text(s).font(.system(size: size, weight: weight, design: .rounded)).foregroundColor(color), at: at)
        }
        func steam() {
            for i in 0..<3 {
                let ph = (t * 1.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                let r = 3 + ph * 5
                ctx.fill(Path(ellipseIn: CGRect(x: head.x - 6 + CGFloat(i) * 6 - r, y: head.y - 16 - ph * 26 - r, width: r * 2, height: r * 2)),
                         with: .color(.gray.opacity(0.45 * (1 - ph))))
            }
        }
        func notes() {
            for i in 0..<3 {
                let ph = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                text(["♪", "♫", "♪"][i], CGPoint(x: head.x + 16 + CGFloat(i) * 10 + CGFloat(sin(t * 3 + Double(i))) * 5, y: head.y - 10 - ph * 40),
                     size: 12, color: accent.opacity(1 - ph))
            }
        }
        func stars(around c: CGPoint) {
            for i in 0..<3 {
                let a = t * 4 + Double(i) * 2 * .pi / 3
                text("★", CGPoint(x: c.x + cos(a) * 16, y: c.y + sin(a) * 5), size: 9, color: .yellow)
            }
        }

        switch gag {
        case .typing:
            for i in 0..<4 {
                let ph = (t * 0.8 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                ctx.draw(Text(["{ }", "</>", "=>", ";"][i]).font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(accent.opacity(1 - ph)), at: CGPoint(x: 170 + CGFloat(i - 2) * 12, y: 100 - ph * 50))
            }
        case .furiousTyping:
            steam()
            for i in 0..<5 { // keys flying off the keyboard
                let ph = (t * 1.6 + Double(i) / 5).truncatingRemainder(dividingBy: 1)
                let dir = Double(i) - 2
                text(["#", "@", "%", "&", "!"][i], CGPoint(x: 162 + dir * 9 * ph * 4, y: 132 - sin(ph * .pi) * 44 + ph * 10),
                     size: 9, color: [Color.red, .orange, .purple, .blue, .pink][i].opacity(1 - ph), weight: .black)
            }
            text("💢", CGPoint(x: head.x + 12, y: head.y - 12), size: 10, color: .red)
        case .sprint:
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
                ctx.fill(Path(ellipseIn: CGRect(x: p.hip.x - 20 - ph * 30 - r, y: G - 4 - ph * 6 - r, width: r * 2, height: r * 2)),
                         with: .color(.gray.opacity(0.3 * (1 - ph))))
            }
        case .hamsterWheel:
            let drop = (t * 1.5).truncatingRemainder(dividingBy: 1)
            text("💦", CGPoint(x: head.x - 14 - drop * 8, y: head.y - 4 + drop * 10), size: 8, color: .cyan)
        case .hammer:
            let ph = cyc(lt, 1)
            if ph > 0.52 && ph < 0.7 {
                let k = (ph - 0.52) / 0.18
                for i in 0..<6 {
                    let a = -Double.pi / 2 + (Double(i) - 2.5) * 0.4
                    let c = CGPoint(x: 168, y: G - 30)
                    var s = Path()
                    s.move(to: CGPoint(x: c.x + cos(a) * 4 * k, y: c.y + sin(a) * 4 * k))
                    s.addLine(to: CGPoint(x: c.x + cos(a) * 14 * k, y: c.y + sin(a) * 14 * k))
                    ctx.stroke(s, with: .color(.orange.opacity(1 - k)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        case .bugSwat:
            let ph = cyc(lt, 1.6)
            if ph > 0.6 && ph < 0.9 {
                let hand = world(sk.handF, p)
                text("whiff!", CGPoint(x: hand.x + 4, y: G - 26 - (ph - 0.6) * 30), size: 11, color: .gray.opacity(1 - (ph - 0.6) / 0.3))
            }
        case .pacing:
            thoughtCloud(&ctx, head)
        case .lightbulb:
            let ph = cyc(lt, 4.5)
            if ph < 0.55 {
                text("?", CGPoint(x: head.x + 16, y: head.y - 18 + CGFloat(sin(t * 4)) * 2), size: 14, color: .gray)
            } else {
                let pop = min(1, (ph - 0.55) / 0.06)
                let c = CGPoint(x: head.x, y: head.y - 30)
                var glow = ctx
                glow.addFilter(.blur(radius: 6))
                glow.fill(Path(ellipseIn: CGRect(x: c.x - 14, y: c.y - 14, width: 28, height: 28)), with: .color(.yellow.opacity(0.6 * pop)))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 8 * pop, y: c.y - 9 * pop, width: 16 * pop, height: 16 * pop)), with: .color(.yellow))
                ctx.fill(Path(roundedRect: CGRect(x: c.x - 4, y: c.y + 6, width: 8, height: 5), cornerRadius: 1), with: .color(.gray))
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4
                    var ray = Path()
                    ray.move(to: CGPoint(x: c.x + cos(a) * 12, y: c.y + sin(a) * 12)); ray.addLine(to: CGPoint(x: c.x + cos(a) * 18 * pop, y: c.y + sin(a) * 18 * pop))
                    ctx.stroke(ray, with: .color(.orange.opacity(pop)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
                if ph < 0.75 { text("ding!", CGPoint(x: c.x + 30, y: c.y - 4), size: 11, color: .orange) }
            }
        case .meditate:
            let pulse = 0.5 + 0.5 * sin(t * 2)
            ctx.stroke(Path(ellipseIn: CGRect(x: p.hip.x - 34 - pulse * 4, y: p.hip.y - 60 - pulse * 4, width: 68 + pulse * 8, height: 84 + pulse * 8)),
                       with: .color(accent.opacity(0.25 + 0.2 * pulse)), lineWidth: 2)
            text("om", CGPoint(x: head.x + 22, y: head.y - 20 - CGFloat(pulse) * 4), size: 11, color: accent.opacity(0.8), weight: .semibold)
        case .planeThrow:
            let ph = cyc(lt, 2)
            if ph >= 0.5 {
                let k = (ph - 0.5) / 0.5
                let start = world(sk.handF, p)
                var g = ctx
                drawPlane(&g, at: CGPoint(x: start.x + k * 110, y: start.y - k * 60 + sin(k * 6) * 6), angle: -20 + sin(k * 6) * 10)
            }
        case .megaphone:
            let mouth = world(CGPoint(x: sk.head.x + 30, y: sk.head.y + 3), p)
            for i in 0..<3 {
                let ph = (t * 1.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                var arc = Path()
                arc.addArc(center: mouth, radius: 6 + ph * 34, startAngle: .degrees(-35), endAngle: .degrees(35), clockwise: false)
                ctx.stroke(arc, with: .color(accent.opacity(1 - ph)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            text(Int(t * 1.2) % 2 == 0 ? "GO GO!" : "HELP!", CGPoint(x: mouth.x + 40, y: mouth.y - 24), size: 12, color: .red)
        case .waveAsk:
            text("?", CGPoint(x: head.x + 22, y: head.y - 26 + CGFloat(sin(t * 5)) * 3), size: 26, color: accent)
        case .knockScreen:
            let ph = cyc(lt, 3.4)
            if ph > 0.25 && ph < 0.85 {
                let hand = world(sk.handF, p)
                let hit = abs(sin(lt * 11))
                if hit > 0.85 {
                    for i in 0..<5 { // little cracks on the "glass"
                        let a = Double(i) * 1.26 + 0.3
                        var c = Path()
                        c.move(to: CGPoint(x: hand.x + 10, y: hand.y))
                        c.addLine(to: CGPoint(x: hand.x + 10 + cos(a) * 14, y: hand.y + sin(a) * 14))
                        ctx.stroke(c, with: .color(.gray.opacity(0.7)), lineWidth: 1)
                    }
                }
                text(Int(lt * 2) % 2 == 0 ? "knock" : "knock!", CGPoint(x: hand.x + 34, y: hand.y - 18), size: 12, color: accent)
            }
        case .explain:
            for i in 0..<3 {
                var l = Path()
                let y = head.y - 8 + CGFloat(i) * 6
                let w = CGFloat([14, 10, 12][i]) * CGFloat(0.6 + 0.4 * abs(sin(t * 3 + Double(i))))
                l.move(to: CGPoint(x: head.x + 16, y: y)); l.addLine(to: CGPoint(x: head.x + 16 + w, y: y - 2))
                ctx.stroke(l, with: .color(accent.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        case .startled:
            text("!", CGPoint(x: head.x, y: head.y - 30 + CGFloat(sin(t * 6)) * 2), size: 26, color: .orange)
        case .backflip, .dab:
            confetti(&ctx)
            if gag == .dab { text("✨", CGPoint(x: head.x - 26 * p.facing, y: head.y - 26), size: 14, color: .yellow) }
        case .moonwalk, .dance:
            notes()
            if gag == .dance {
                for i in 0..<6 {
                    let a = t * 1.5 + Double(i)
                    ctx.fill(Path(ellipseIn: CGRect(x: 120 + cos(a) * 90, y: 60 + sin(a * 1.3) * 40, width: 5, height: 5)),
                             with: .color([Color.pink, .cyan, .yellow, .purple, .green, .orange][i].opacity(0.7)))
                }
            }
        case .juggle:
            let hb = world(sk.handB, p), hf = world(sk.handF, p)
            for i in 0..<3 {
                let ph = fract(t * 0.75 + Double(i) / 3)
                let pos: CGPoint
                if ph < 0.5 {
                    let k = ph / 0.5
                    pos = CGPoint(x: hb.x + (hf.x - hb.x) * k, y: hb.y + (hf.y - hb.y) * k - sin(k * .pi) * 58)
                } else {
                    let k = (ph - 0.5) / 0.5
                    pos = CGPoint(x: hf.x + (hb.x - hf.x) * k, y: hf.y + (hb.y - hf.y) * k - sin(k * .pi) * 16)
                }
                ctx.fill(Path(ellipseIn: CGRect(x: pos.x - 4.5, y: pos.y - 9, width: 9, height: 9)), with: .color([Color.red, .blue, .orange][i]))
            }
        case .pushups:
            let count = Int(lt / 1.4) + 1
            text("\(count)", CGPoint(x: 112, y: G - 70), size: 22, color: accent)
            text("💦", CGPoint(x: head.x + 6, y: head.y - 14), size: 8, color: .cyan)
        case .kickups:
            let foot = world(sk.footF, p)
            let bounce = abs(sin(lt * .pi / 0.9))
            let c = CGPoint(x: foot.x + 6, y: G - 26 - bounce * 46)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(.white))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(ink), lineWidth: 1.5)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.5, y: c.y - 2.5, width: 5, height: 5)), with: .color(ink))
        case .coffee:
            break
        case .sleep:
            for i in 0..<3 {
                let ph = (t * 0.33 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                text("z", CGPoint(x: head.x + 10 + ph * 26, y: head.y - 14 - ph * 40), size: 10 + ph * 10, color: .gray.opacity(1 - ph))
            }
            // snot bubble: grows, then pops
            let ph = cyc(lt, 3)
            let c = CGPoint(x: head.x + 3, y: head.y - 12)
            if ph < 0.85 {
                let r = 2 + ph / 0.85 * 8
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 2, width: r * 2, height: r * 2)), with: .color(.cyan.opacity(0.25)))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 2, width: r * 2, height: r * 2)), with: .color(.cyan.opacity(0.6)), lineWidth: 1)
            } else {
                text("pop", CGPoint(x: c.x + 8, y: c.y - 14), size: 9, color: .cyan)
            }
        case .dazed:
            stars(around: CGPoint(x: head.x, y: head.y - 14))
            let drop = (t * 1.2).truncatingRemainder(dividingBy: 1)
            text("💧", CGPoint(x: head.x - 14, y: head.y - 4 + drop * 10), size: 8, color: .cyan)
        case .bananaSlip:
            let ph = cyc(lt, 3.6)
            if ph > 0.25 && ph < 0.4 { text("whoa!", CGPoint(x: head.x + 18, y: head.y - 20), size: 11, color: .orange) }
            if ph > 0.44 && ph < 0.6 { text("THUD", CGPoint(x: p.hip.x + 10, y: G - 30), size: 13, color: .gray) }
            if ph > 0.46 && ph < 0.85 { stars(around: CGPoint(x: head.x, y: head.y - 10)) }
        case .tableFlip:
            let ph = cyc(lt, 4)
            if ph < 0.3 { steam() }
            if ph > 0.42 {
                text("(╯°□°)╯︵ ┻━┻", CGPoint(x: 120, y: 26), size: 13, color: .red.opacity(min(1, (ph - 0.42) / 0.1)), weight: .bold)
            }
        case .anvil:
            let ph = cyc(lt, 3.4)
            let headTop = CGPoint(x: p.hip.x, y: G - 50 - 38 - 24)
            if ph < 0.3 { // falling, with a growing shadow and a whistle
                let k = ph / 0.3
                let y = -30 + (headTop.y + 30) * k * k
                drawAnvil(&ctx, CGPoint(x: headTop.x, y: y))
                ctx.fill(Path(ellipseIn: CGRect(x: headTop.x - 10 - 12 * k, y: G - 3, width: 20 + 24 * k, height: 6)), with: .color(.black.opacity(0.1 + 0.15 * k)))
                text("!", CGPoint(x: head.x + 18, y: head.y - 16), size: 16, color: .orange)
            } else if ph < 0.75 { // squashed under it
                drawAnvil(&ctx, CGPoint(x: p.hip.x, y: G - 30))
                stars(around: CGPoint(x: p.hip.x, y: G - 44))
                if ph < 0.42 { text("BONK", CGPoint(x: p.hip.x + 40, y: G - 50), size: 14, color: .red) }
            } else if ph < 0.9 { // anvil falls off to the side
                let k = (ph - 0.75) / 0.15
                drawAnvil(&ctx, CGPoint(x: p.hip.x + 30 + k * 30, y: G - 30 + k * 18))
            } else {
                drawAnvil(&ctx, CGPoint(x: p.hip.x + 60, y: G - 12))
            }
        case .mailDelivery:
            drawMail(&ctx, p, lt)
            if lt > 0.32 && lt < 0.95 { text("!", CGPoint(x: head.x - 4, y: head.y - 28 + CGFloat(sin(t * 8)) * 2), size: 22, color: .orange) }
            if lt > 2.2 && lt < 2.8 {
                text("!!", CGPoint(x: head.x + 18, y: head.y - 30), size: 16, color: .orange)
                for i in 0..<5 {
                    let a = t * 3 + Double(i) * 1.26
                    text("✦", CGPoint(x: head.x + cos(a) * 30, y: head.y - 30 + sin(a) * 12), size: 8, color: .yellow)
                }
            }
            if lt > 2.85 && lt < 3.7 { text("On it!", CGPoint(x: head.x + 30, y: head.y - 18), size: 13, color: accent) }
            if lt >= 3.7 {
                let (phase, c) = readyPhase(lt - 3.6)
                switch phase {
                case .stretch:
                    if c > 0.2 { text("stretch!", CGPoint(x: head.x + 30, y: head.y - 26), size: 11, color: .gray) }
                case .knuckles:
                    if abs(sin(c * 5)) > 0.85 { text("crack!", CGPoint(x: head.x + 34, y: head.y + 4), size: 11, color: .orange) }
                case .pace:
                    thoughtCloud(&ctx, head)
                }
            }
        case .hiWave:
            text("hi!", CGPoint(x: head.x + 18 * p.facing, y: head.y - 22 + CGFloat(sin(t * 4)) * 2), size: 13, color: accent)
        case .pokedFall:
            if lt > 0.05 && lt < 0.8 { text("ow!", CGPoint(x: head.x + 16, y: head.y - 20), size: 13, color: .red) }
            if lt > 0.45 && lt < 1.3 { stars(around: CGPoint(x: head.x, y: head.y - 10)) }
        case .pokedBoing:
            if lt < 0.7 { text("boing!", CGPoint(x: head.x + 24, y: head.y - 14), size: 13, color: .orange) }
        case .pokedSpin:
            if lt < 1.3 { text("wheee!", CGPoint(x: head.x + 26, y: head.y - 16), size: 12, color: accent) }
        case .reachCursor:
            if let c = cursor {
                let hand = world(sk.handF, p)
                if hypot(hand.x - c.x, hand.y - c.y) < 16 { // fingertip touching the pointer
                    for i in 0..<4 {
                        let a = t * 5 + Double(i) * .pi / 2
                        text("✦", CGPoint(x: c.x + cos(a) * 9, y: c.y + sin(a) * 9), size: 7, color: .yellow)
                    }
                }
            }
            text("high five?", CGPoint(x: head.x + 34 * p.facing, y: head.y - 24 + CGFloat(sin(t * 4)) * 2), size: 11, color: accent)
        case .highFive:
            let hand = world(sk.handF, p)
            if lt > 0.42 && lt < 0.8 {
                burst(&ctx, hand, (lt - 0.42) / 0.38)
                text("SLAP!", CGPoint(x: hand.x, y: hand.y - 24), size: 14, color: .orange)
            }
            if lt > 0.8 {
                text("high five!", CGPoint(x: head.x + 34 * p.facing, y: head.y - 22), size: 12, color: accent)
                for i in 0..<5 {
                    let a = t * 3 + Double(i) * 1.26
                    text("✦", CGPoint(x: head.x + cos(a) * 26, y: head.y - 26 + sin(a) * 10), size: 8, color: .yellow)
                }
            }
        case .pokedHead:
            // a bump grows on top of the head
            let top = world(CGPoint(x: sk.head.x, y: sk.head.y - headR), p)
            let grow = min(1, lt / 0.25)
            ctx.fill(Path(ellipseIn: CGRect(x: top.x - 4 * grow, y: top.y - 6 * grow, width: 8 * grow, height: 7 * grow)),
                     with: .color(Color(red: 0.95, green: 0.5, blue: 0.55)))
            if lt < 1.0 { stars(around: CGPoint(x: head.x, y: head.y - 20)) }
            if lt > 0.1 && lt < 1.3 { text("ouch!", CGPoint(x: head.x + 24, y: head.y - 14), size: 12, color: .red) }
        case .pokedPaper:
            drawStar(&ctx, animator.pokeTarget, lt)
            if lt < 0.4 { text("!", CGPoint(x: head.x, y: head.y - 26), size: 18, color: .orange) }
            if lt > 1.45 && lt < 2.3 { text("ooh?", CGPoint(x: head.x - 22 * p.facing, y: head.y - 20), size: 11, color: accent) }
        case .pokedAngry:
            if lt < 2.0 {
                steam()
                text("💢", CGPoint(x: head.x + 12 * p.scale, y: head.y - 14 * p.scale), size: 10, color: .red)
            }
            if lt > 0.7 && lt < 2.0 {
                text("HEY!", CGPoint(x: head.x + 40, y: head.y - 26), size: 18 + CGFloat(sin(t * 20)), color: .red)
            }
            if lt >= 2.0 { text("hmph.", CGPoint(x: head.x - 28, y: head.y - 16), size: 12, color: .gray) }
        case .tickled:
            let laugh = ["hehe!", "haha!", "hihi!", "stop it!"][Int(lt / 0.7) % 4]
            text(laugh, CGPoint(x: head.x + 30, y: head.y - 18 + CGFloat(sin(t * 12)) * 2), size: 12, color: accent)
            for i in 0..<3 {
                let ph = fract(t * 1.2 + Double(i) / 3)
                text("ha", CGPoint(x: head.x - 12 + CGFloat(i) * 12, y: head.y - 16 - CGFloat(ph) * 26), size: 8 + CGFloat(ph) * 4,
                     color: accent.opacity(1 - ph), weight: .bold)
            }
        case .dragged:
            let lean = max(-1, min(1, mouse.dragTilt / 14))
            text(abs(lean) > 0.4 ? "wheee!" : "whoa!", CGPoint(x: head.x + 26, y: head.y - 24 + CGFloat(sin(t * 9)) * 2), size: 12, color: accent)
            if abs(lean) > 0.25 { // speed lines on the side it's coming from
                for i in 0..<4 {
                    let y = p.hip.y - 54 + CGFloat(i) * 16
                    let x = p.hip.x - CGFloat(lean) * (30 + CGFloat(i % 2) * 8)
                    var l = Path(); l.move(to: CGPoint(x: x, y: y)); l.addLine(to: CGPoint(x: x - CGFloat(lean) * 22, y: y))
                    ctx.stroke(l, with: .color(.gray.opacity(0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        case .dizzy:
            stars(around: CGPoint(x: head.x, y: head.y - 16))
            if lt > 0.3 { text("@_@", CGPoint(x: head.x + 26, y: head.y - 18), size: 11, color: .gray, weight: .bold) }
        case .landed:
            let k = min(1, lt / 0.6)
            for side in [CGFloat(-1), 1] { // dust puffs
                let r = 3 + CGFloat(k) * 5
                let x = p.hip.x + side * (14 + CGFloat(k) * 18)
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: G - 4 - CGFloat(k) * 4 - r, width: r * 2, height: r * 2)),
                         with: .color(.gray.opacity(0.35 * (1 - k))))
            }
        case .fight:
            guard lt > 3.6 else { break }
            let ft = lt - 3.6
            if ft < 8 {
                let e = Int(ft / 0.8), k = (ft / 0.8).truncatingRemainder(dividingBy: 1)
                if k > 0.38 && k < 0.66 {
                    let mid = CGPoint(x: 112, y: 96 - CGFloat(e % 3) * 8)
                    burst(&ctx, mid, (k - 0.38) / 0.28)
                    text(["POW!", "BAM!", "WHAM!", "BIFF!"][e % 4], CGPoint(x: mid.x, y: mid.y - 24), size: 15,
                         color: [Color.red, .orange, .purple, .blue][e % 4])
                }
            } else if ft < 9.6 {
                let k = (ft - 8) / 1.6
                if k > 0.36 && k < 0.72 {
                    burst(&ctx, CGPoint(x: 138, y: 104), (k - 0.36) / 0.36)
                    text("KAPOW!!", CGPoint(x: 150, y: 70), size: 18, color: .red)
                }
            } else if ft < 11.4 { // ...and the friend twinkles away in the sky
                let tw = abs(sin((ft - 9.6) * 9))
                text("✦", CGPoint(x: 214, y: 26), size: 10 + 8 * tw, color: .yellow)
            }
        case .pingPong:
            guard lt > 3.6 else { break }
            let (ball, s, r, miss) = pingBall(lt - 3.6)
            if let b = ball {
                ctx.fill(Path(ellipseIn: CGRect(x: b.x - 3.5, y: b.y - 3.5, width: 7, height: 7)), with: .color(.white))
                ctx.stroke(Path(ellipseIn: CGRect(x: b.x - 3.5, y: b.y - 3.5, width: 7, height: 7)), with: .color(.gray), lineWidth: 1)
            }
            let mine = r / 4 + (miss && s > 0.5 ? 1 : 0)
            text("\(mine) : \(r / 6)", CGPoint(x: 120, y: 34), size: 16, color: accent)
            if miss && s > 0.55 && s < 0.95 { text("ha!", CGPoint(x: head.x + 14, y: head.y - 18), size: 12, color: .orange) }
        case .duet:
            guard lt > 3.6 else { break }
            notes()
            for i in 0..<2 {
                let ph = (t * 0.6 + Double(i) / 2).truncatingRemainder(dividingBy: 1)
                text(["♫", "♪"][i], CGPoint(x: 160 + CGFloat(i) * 10, y: 70 - ph * 40), size: 12, color: friendInk.opacity(1 - ph))
            }
            let lyrics = ["♪ la la la ♪", "♫ we code all day ♫", "♪ the tests are green ♪", "♫ ship it, ship it! ♫"]
            text(lyrics[Int((lt - 3.6) / 1.6) % lyrics.count], CGPoint(x: 120, y: 34), size: 12, color: accent)
        case .escapeTop:
            if lt > 3.9 && lt < 5 { text("whoa!", CGPoint(x: head.x + 26, y: head.y - 14), size: 12, color: .orange) }
            if lt > 5 && lt < 7 { text("hi there!", CGPoint(x: head.x + 34, y: head.y - 12), size: 12, color: accent) }
            if lt > 9 && lt < 9.8 { text("oops!", CGPoint(x: head.x + 24, y: head.y - 10), size: 12, color: .red) }
            if lt > 10.2 && lt < 11 { text("oof", CGPoint(x: p.hip.x + 26, y: G - 32), size: 11, color: .gray) }
        case .tearOut:
            let k = ((lt - 1.5) / 0.5).truncatingRemainder(dividingBy: 1)
            if lt > 1.5 && lt < 3.0 && k > 0.4 && k < 0.75 { text("THUMP", CGPoint(x: 40, y: 92), size: 11, color: .gray) }
            if lt > 3.0 && lt < 3.7 { text("RRRIP!", CGPoint(x: 52, y: 78), size: 15, color: .red) }
            if lt > 5.6 && lt < 8.6 { text("so BIG out here!", CGPoint(x: head.x + 6, y: head.y - 26), size: 11, color: accent) }
            if lt > 8.6 && lt < 9.3 { text("!!", CGPoint(x: head.x, y: head.y - 24), size: 16, color: .red) }
            if lt > 11.6 && lt < 13 { text("fixed!", CGPoint(x: 64, y: 96), size: 11, color: .green) }
        default:
            break
        }
    }

    /// The doodle star that appears where you clicked the paper: pops in, gets poked, spins away in sparkles.
    private func drawStar(_ ctx: inout GraphicsContext, _ c: CGPoint, _ lt: Double) {
        if lt < 0.5 { // ink ripple from the click
            let k = CGFloat(lt / 0.5)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 4 - 16 * k, y: c.y - 4 - 16 * k, width: 8 + 32 * k, height: 8 + 32 * k)),
                       with: .color(accent.opacity(0.6 * Double(1 - k))), lineWidth: 2)
        }
        let pop = lt < 0.25 ? smooth(lt / 0.25) * 1.25 : lt < 0.4 ? 1.25 - 0.25 * smooth((lt - 0.25) / 0.15) : 1
        let gone = lt > 2.25 ? smooth((lt - 2.25) / 0.5) : 0
        guard gone < 1 else { return }
        let size = max(0.01, pop * (1 - gone * 0.6))
        var g = ctx
        g.translateBy(x: c.x, y: c.y - CGFloat(gone) * 30)
        g.rotate(by: .degrees(lt > 1.75 ? (lt - 1.75) * 720 : sin(lt * 3) * 8))
        g.scaleBy(x: size, y: size)
        var star = Path()
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * .pi / 5
            let r: Double = i % 2 == 0 ? 9 : 4
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
        }
        star.closeSubpath()
        g.fill(star, with: .color(Color(red: 1, green: 0.84, blue: 0.25).opacity(1 - gone)))
        g.stroke(star, with: .color(ink.opacity(0.8 * (1 - gone))), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        if gone > 0 {
            for i in 0..<5 {
                let a = Double(i) * 1.26 + lt * 3
                ctx.draw(Text("✦").font(.system(size: 7)).foregroundColor(.yellow.opacity(1 - gone)),
                         at: CGPoint(x: c.x + CGFloat(cos(a) * 18 * gone), y: c.y - CGFloat(gone) * 30 + CGFloat(sin(a) * 18 * gone)))
            }
        }
    }

    private func burst(_ ctx: inout GraphicsContext, _ c: CGPoint, _ k: Double) {
        for i in 0..<10 {
            let a = Double(i) * .pi / 5
            var l = Path()
            l.move(to: CGPoint(x: c.x + cos(a) * 6 * k, y: c.y + sin(a) * 6 * k))
            l.addLine(to: CGPoint(x: c.x + cos(a) * (12 + 10 * k), y: c.y + sin(a) * (12 + 10 * k)))
            ctx.stroke(l, with: .color(.orange.opacity(1 - k * 0.7)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
    }

    private func thoughtCloud(_ ctx: inout GraphicsContext, _ head: CGPoint) {
        let dots = Int(t * 3) % 4
        ctx.fill(Path(ellipseIn: CGRect(x: head.x + 12, y: head.y - 20, width: 5, height: 5)), with: .color(.gray.opacity(0.5)))
        let cloud = CGRect(x: head.x + 16, y: head.y - 44, width: 34, height: 20)
        ctx.fill(Path(roundedRect: cloud, cornerRadius: 10), with: .color(.white))
        ctx.stroke(Path(roundedRect: cloud, cornerRadius: 10), with: .color(.gray.opacity(0.5)), lineWidth: 1.5)
        for i in 0..<3 {
            ctx.fill(Path(ellipseIn: CGRect(x: cloud.minX + 7 + CGFloat(i) * 8, y: cloud.midY - 2.5, width: 5, height: 5)),
                     with: .color(accent.opacity(dots > i ? 1 : 0.25)))
        }
    }

    private func confetti(_ ctx: inout GraphicsContext) {
        for i in 0..<18 {
            let seed = Double(i) * 12.9898
            let ph = (t * 0.5 + fract(sin(seed) * 437.5)).truncatingRemainder(dividingBy: 1)
            var g = ctx
            g.translateBy(x: 14 + fract(sin(seed * 1.7) * 921.3) * 212, y: 12 + ph * 160)
            g.rotate(by: .degrees(ph * 720 + Double(i) * 40))
            g.fill(Path(CGRect(x: -2.5, y: -4, width: 5, height: 8)),
                   with: .color([Color.yellow, .pink, .cyan, .green, .orange][i % 5].opacity(1 - ph * 0.5)))
        }
    }

    private func drawAnvil(_ ctx: inout GraphicsContext, _ c: CGPoint) {
        var a = Path()
        a.move(to: CGPoint(x: c.x - 18, y: c.y - 12)); a.addLine(to: CGPoint(x: c.x + 20, y: c.y - 12))
        a.addLine(to: CGPoint(x: c.x + 12, y: c.y - 4)); a.addLine(to: CGPoint(x: c.x + 8, y: c.y - 4))
        a.addLine(to: CGPoint(x: c.x + 12, y: c.y + 10)); a.addLine(to: CGPoint(x: c.x - 12, y: c.y + 10))
        a.addLine(to: CGPoint(x: c.x - 8, y: c.y - 4)); a.addLine(to: CGPoint(x: c.x - 18, y: c.y - 6)); a.closeSubpath()
        ctx.fill(a, with: .color(Color(white: 0.3)))
        ctx.stroke(a, with: .color(Color(white: 0.15)), lineWidth: 1.5)
        ctx.draw(Text("1T").font(.system(size: 7, weight: .black)).foregroundColor(.white), at: CGPoint(x: c.x, y: c.y + 3))
    }

    // MARK: - Shows

    private struct Show {
        var main: StickPose
        var friend: StickPose?
        var reveal: Double = 1
    }

    private func stepLegs(_ p: inout StickPose, _ lt: Double, stride: Double) {
        p.footFront = CGVector(dx: sin(lt * 10) * stride, dy: 49 - max(0, cos(lt * 10)) * 3)
        p.footBack = CGVector(dx: -sin(lt * 10) * stride, dy: 49 - max(0, -cos(lt * 10)) * 3)
    }

    /// A point on the stage -> hand offset from the shoulder, in the figure's own frame.
    private func reach(_ p: StickPose, _ w: CGPoint) -> CGVector {
        let th = p.torso * .pi / 180
        let shoulder = world(CGPoint(x: sin(th) * (torsoLen - 4), y: -cos(th) * (torsoLen - 4)), p)
        let r = -p.rotation * .pi / 180
        let dx = w.x - shoulder.x, dy = w.y - shoulder.y
        let lx = dx * cos(r) - dy * sin(r), ly = dx * sin(r) + dy * cos(r)
        return CGVector(dx: lx / p.scale * (p.facing < 0 ? -1 : 1), dy: ly / p.scale)
    }

    private func pointAlong(_ pts: [CGPoint], _ f: Double) -> CGPoint {
        var lens: [CGFloat] = [], total: CGFloat = 0
        for i in 1..<pts.count {
            let l = hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
            lens.append(l); total += l
        }
        var d = CGFloat(f) * total
        for i in 1..<pts.count {
            if d <= lens[i - 1] || i == pts.count - 1 {
                let k = lens[i - 1] > 0 ? min(1, d / lens[i - 1]) : 0
                return CGPoint(x: pts[i - 1].x + (pts[i].x - pts[i - 1].x) * k, y: pts[i - 1].y + (pts[i].y - pts[i - 1].y) * k)
            }
            d -= lens[i - 1]
        }
        return pts.last ?? .zero
    }

    /// Where the pencil tip is while the friend is being drawn (reveal 0...1).
    private func drawTip(_ f: StickPose, _ reveal: Double) -> CGPoint {
        let sk = skeleton(f)
        func w(_ p: CGPoint) -> CGPoint { world(p, f) }
        let x = min(5.999, reveal * 6), i = Int(x), k = x - Double(i)
        switch i {
        case 0:
            let c = w(sk.head), a = k * 2 * .pi
            return CGPoint(x: c.x + cos(a) * headR, y: c.y + sin(a) * headR)
        case 1: return pointAlong([w(.zero), w(sk.neck)], k)
        case 2: return pointAlong([w(.zero), w(sk.kneeF), w(sk.footF)], k)
        case 3: return pointAlong([w(.zero), w(sk.kneeB), w(sk.footB)], k)
        case 4: return pointAlong([w(sk.shoulder), w(sk.elbowF), w(sk.handF)], k)
        default: return pointAlong([w(sk.shoulder), w(sk.elbowB), w(sk.handB)], k)
        }
    }

    /// The figure walks over, draws a friend with a giant pencil, then they play together.
    private func friendShow(_ gag: Gag, _ lt: Double) -> Show {
        let standY = Self.ground - 50
        let fx: CGFloat = gag == .fight ? 140 : gag == .pingPong ? 182 : 150
        let mx: CGFloat = gag == .fight ? 84 : gag == .pingPong ? 58 : 92
        var friend = StickPose()
        friend.hip = CGPoint(x: fx, y: standY)
        friend.facing = -1
        friend.handFront = CGVector(dx: 6, dy: 34); friend.handBack = CGVector(dx: -6, dy: 34)
        if lt < 3.6 {
            let reveal = min(1, max(0, (lt - 0.6) / 2.4))
            if lt > 3.1 { friend.hip.y -= CGFloat(sin((lt - 3.1) / 0.5 * .pi)) * 8 }   // hops to life
            var main = StickPose()
            let drawX = fx - 46
            main.hip = CGPoint(x: drawX, y: standY)
            main.handBack = CGVector(dx: -8, dy: 30)
            if lt < 0.6 {
                let k = smooth(lt / 0.6)
                main.hip.x = 66 + (drawX - 66) * k
                stepLegs(&main, lt, stride: 10 * (1 - k))
            } else if lt < 3.0 {
                main.torso = 8; main.head = 14
                let tip = drawTip(friend, reveal)
                main.handFront = reach(main, CGPoint(x: tip.x - 10, y: tip.y - 24))
            } else {
                let k = smooth((lt - 3.0) / 0.6)
                main.hip.x = drawX + (mx - drawX) * k
                stepLegs(&main, lt, stride: 10)
            }
            return Show(main: main, friend: friend, reveal: reveal)
        }
        let ft = lt - 3.6
        switch gag {
        case .fight: return fightShow(ft)
        case .pingPong: return pingPongShow(ft)
        default: return duetShow(ft)
        }
    }

    private func guardPose(_ x: CGFloat, facing: Double) -> StickPose {
        var p = StickPose()
        p.hip = CGPoint(x: x, y: Self.ground - 47)
        p.facing = facing; p.torso = 6
        p.handFront = CGVector(dx: 15, dy: 2); p.handBack = CGVector(dx: 9, dy: 8)
        p.footFront = CGVector(dx: 13, dy: 47); p.footBack = CGVector(dx: -12, dy: 47)
        return p
    }

    private func fightShow(_ ft: Double) -> Show {
        let G = Self.ground
        var main = guardPose(84, facing: 1), friend = guardPose(140, facing: -1)
        if ft < 8 { // trading punches and kicks
            let e = Int(ft / 0.8), k = (ft / 0.8).truncatingRemainder(dividingBy: 1)
            let hit = sin(k * .pi)
            let kick = e % 4 >= 2
            func attack(_ p: inout StickPose, _ dir: CGFloat) {
                p.hip.x += dir * 14 * hit
                if kick { p.footFront = CGVector(dx: 14 + 28 * hit, dy: 47 - 30 * hit); p.torso = 6 - 18 * hit }
                else { p.handFront = CGVector(dx: 15 + 24 * hit, dy: 2 - 4 * hit) }
            }
            func recoil(_ p: inout StickPose, _ dir: CGFloat) {
                let r = max(0, sin(min(1, max(0, (k - 0.35) / 0.65)) * .pi))
                p.hip.x -= dir * 10 * r; p.torso = 6 - 18 * r; p.head = -16 * r
            }
            if e % 2 == 0 { attack(&main, 1); recoil(&friend, -1) } else { attack(&friend, -1); recoil(&main, 1) }
            main.hip.y += abs(sin(ft * 6)) * 2; friend.hip.y += abs(sin(ft * 6 + 1)) * 2
            return Show(main: main, friend: friend)
        }
        if ft < 9.6 { // flying kick sends the friend out of the paper
            let k = (ft - 8) / 1.6
            let jk = min(1, k / 0.6)
            main.hip = CGPoint(x: 84 + 36 * smooth(jk), y: G - 47 - 38 * sin(jk * .pi))
            main.footFront = CGVector(dx: 42, dy: 8); main.footBack = CGVector(dx: -10, dy: 40); main.torso = -22
            main.handFront = CGVector(dx: -12, dy: -18); main.handBack = CGVector(dx: -26, dy: 2)
            if k > 0.4 {
                let f = (k - 0.4) / 0.6
                friend.hip = CGPoint(x: 140 + 160 * f, y: G - 47 - 280 * f)
                friend.rotation = 900 * f
                friend.handFront = CGVector(dx: 20, dy: -30); friend.handBack = CGVector(dx: -20, dy: -30)
                friend.footFront = CGVector(dx: 18, dy: 40); friend.footBack = CGVector(dx: -18, dy: 40)
            }
            return Show(main: main, friend: k < 0.95 ? friend : nil)
        }
        var p = StickPose() // dusts off its hands, takes a bow
        p.hip = CGPoint(x: 120, y: G - 50)
        let k = ft - 9.6
        if k < 1.4 {
            p.handFront = CGVector(dx: 12 + sin(k * 22) * 4, dy: 16); p.handBack = CGVector(dx: 6 - sin(k * 22) * 4, dy: 17)
        } else {
            p.torso = 42 * sin(min(1, (k - 1.4) / 1.4) * .pi)
            p.handFront = CGVector(dx: 6, dy: 32); p.handBack = CGVector(dx: -4, dy: 32)
        }
        return Show(main: p, friend: nil)
    }

    private func pingBall(_ ft: Double) -> (pos: CGPoint?, s: Double, rally: Int, miss: Bool) {
        let r = Int(ft / 1.2), s = (ft / 1.2).truncatingRemainder(dividingBy: 1)
        let miss = r % 4 == 3
        let pm = CGPoint(x: 82, y: 116), pf = CGPoint(x: 158, y: 116)
        let b1 = CGPoint(x: 134, y: 137), b2 = CGPoint(x: 106, y: 137)
        func arc(_ a: CGPoint, _ b: CGPoint, _ k: Double, _ h: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k - CGFloat(sin(k * .pi)) * h)
        }
        if s < 0.5 {
            let k = s / 0.5
            if k < 0.55 { return (arc(pm, b1, k / 0.55, 14), s, r, miss) }
            let end = miss ? CGPoint(x: pf.x + 70, y: pf.y + 44) : pf
            return (arc(b1, end, (k - 0.55) / 0.45, 18), s, r, miss)
        }
        if miss { return (nil, s, r, miss) }
        let k = (s - 0.5) / 0.5
        if k < 0.55 { return (arc(pf, b2, k / 0.55, 14), s, r, miss) }
        return (arc(b2, pm, (k - 0.55) / 0.45, 18), s, r, miss)
    }

    private func pingPongShow(_ ft: Double) -> Show {
        let y = Self.ground - 48
        var main = StickPose(), friend = StickPose()
        main.hip = CGPoint(x: 58, y: y); main.torso = 12
        friend.hip = CGPoint(x: 182, y: y); friend.torso = 12; friend.facing = -1
        main.footFront = CGVector(dx: 12, dy: 48); main.footBack = CGVector(dx: -12, dy: 48)
        friend.footFront = CGVector(dx: 12, dy: 48); friend.footBack = CGVector(dx: -12, dy: 48)
        let (ball, s, _, miss) = pingBall(ft)
        let mainY: CGFloat = (s > 0.8 || s < 0.15) ? (ball?.y ?? 116) : 124
        let friendY: CGFloat = (s > 0.35 && s < 0.65 && !miss) ? (ball?.y ?? 116) : 124
        main.handFront = reach(main, CGPoint(x: 80, y: mainY + 6))
        friend.handFront = reach(friend, CGPoint(x: 160, y: friendY + 6))
        main.handBack = CGVector(dx: -12, dy: 20); friend.handBack = CGVector(dx: -12, dy: 20)
        if miss && s > 0.5 { friend.head = 24; friend.torso = 24 }   // watching the ball fly past
        if ft > 9.6 { // bow to each other
            let bow = 34 * sin(min(1, (ft - 9.6) / 1.6) * .pi)
            main.torso = 12 + bow; friend.torso = 12 + bow
        }
        return Show(main: main, friend: friend)
    }

    private func duetShow(_ ft: Double) -> Show {
        let y = Self.ground - 50
        var main = StickPose(), friend = StickPose()
        let sway = sin(ft * 2.5)
        main.hip = CGPoint(x: 92 + sway * 3, y: y)
        friend.hip = CGPoint(x: 148 - sway * 3, y: y); friend.facing = -1
        main.torso = sway * 6; friend.torso = -sway * 6
        main.head = -8 + sway * 6; friend.head = -8 - sway * 6
        main.handFront = CGVector(dx: 12, dy: -4); friend.handFront = CGVector(dx: 12, dy: -4)
        main.handBack = CGVector(dx: -16, dy: 4 + sin(ft * 5) * 10)
        friend.handBack = CGVector(dx: -16, dy: 4 + sin(ft * 5 + 1) * 10)
        if ft > 8.6 { // take a bow together
            let bow = 46 * sin(min(1, (ft - 8.6) / 1.6) * .pi)
            main.torso = bow; friend.torso = bow
            main.handFront = CGVector(dx: 6, dy: 30); friend.handFront = CGVector(dx: 6, dy: 30)
        }
        return Show(main: main, friend: friend)
    }

    /// Jumps, grabs the top edge of the paper, climbs out and sits on it, then slips back in.
    private func escapeTop(_ lt: Double) -> StickPose {
        let standY = Self.ground - 50, top: CGFloat = 8
        var p = StickPose()
        if lt < 1.5 {
            let k = smooth(lt / 1.5)
            p.hip = CGPoint(x: 96 + 24 * k, y: standY)
            stepLegs(&p, lt, stride: 9 * (1 - k))
            p.head = -30 * k
            p.handFront = CGVector(dx: 8, dy: 30 - 66 * k)
        } else if lt < 2.3 {
            let k = smooth((lt - 1.5) / 0.8)
            p.hip = CGPoint(x: 120, y: standY - (standY - 92) * k)
            p.head = -20
            p.handFront = reach(p, CGPoint(x: 126, y: top)); p.handBack = reach(p, CGPoint(x: 114, y: top))
            p.footFront = CGVector(dx: 4, dy: 48); p.footBack = CGVector(dx: -4, dy: 49)
        } else if lt < 3.8 {
            let k = smooth((lt - 2.3) / 1.5)
            p.hip = CGPoint(x: 120, y: 92 - 88 * k)
            p.torso = 10 * k; p.head = -10
            p.handFront = reach(p, CGPoint(x: 128, y: top)); p.handBack = reach(p, CGPoint(x: 112, y: top))
            p.footFront = CGVector(dx: 6 + 8 * k, dy: 46 - 12 * k); p.footBack = CGVector(dx: -2 + 12 * k, dy: 48 - 14 * k)
        } else if lt < 9 {
            p.hip = CGPoint(x: 120, y: 4)
            let swing = sin(lt * 4)
            p.footFront = CGVector(dx: 14, dy: 34 + swing * 4); p.footBack = CGVector(dx: 10, dy: 34 - swing * 4)
            p.handBack = reach(p, CGPoint(x: 108, y: top + 1))
            p.handFront = lt > 5 && lt < 7 ? CGVector(dx: 16, dy: -34 + sin(lt * 14) * 4) : reach(p, CGPoint(x: 134, y: top + 1))
            p.head = sin(lt * 1.3) * 16
        } else if lt < 10.2 {
            let k = (lt - 9) / 1.2
            p.hip = CGPoint(x: 120, y: 4 + (standY - 4) * CGFloat(k * k))
            p.rotation = -360 * smooth(k)
            p.handFront = CGVector(dx: 20, dy: -30); p.handBack = CGVector(dx: -20, dy: -30)
        } else {
            let k = lt - 10.2
            p.hip = CGPoint(x: 120, y: standY + max(0, 6 - k * 12))
            p.head = sin(lt * 10) * 8 * max(0, 1 - k / 1.5)
        }
        return p
    }

    /// Punches a hole in the side of the paper, steps out onto your screen, panics, runs back, tapes it up.
    private func tearOut(_ lt: Double) -> StickPose {
        let standY = Self.ground - 50
        var p = StickPose()
        p.facing = -1
        if lt < 1.5 {
            let k = smooth(lt / 1.5)
            p.hip = CGPoint(x: 110 - 70 * k, y: standY)
            stepLegs(&p, lt, stride: 10 * (1 - k) + 2)
        } else if lt < 3.0 {
            let punch = sin(((lt - 1.5) / 0.5).truncatingRemainder(dividingBy: 1) * .pi)
            p.hip = CGPoint(x: 40, y: standY)
            p.torso = 10 * punch
            p.handFront = CGVector(dx: 14 + 20 * punch, dy: 4); p.handBack = CGVector(dx: 8, dy: 10)
            p.footFront = CGVector(dx: 12, dy: 48); p.footBack = CGVector(dx: -12, dy: 48)
        } else if lt < 5 {
            let k = smooth((lt - 3) / 2)
            p.hip = CGPoint(x: 40 - 95 * k, y: standY)
            stepLegs(&p, lt, stride: 10)
            p.handFront = CGVector(dx: 10, dy: 28); p.handBack = CGVector(dx: -6, dy: 30)
        } else if lt < 9 {
            p.hip = CGPoint(x: -55, y: standY)
            p.facing = max(-1, min(1, -cos((lt - 5) * 1.7) * 3))
            if lt > 6.3 && lt < 7.1 { p.hip.y -= CGFloat(sin((lt - 6.3) / 0.8 * .pi)) * 16 }
            p.handFront = CGVector(dx: 18, dy: -30); p.handBack = CGVector(dx: -18, dy: -30)
            p.head = -12
        } else if lt < 10.5 {
            let k = smooth((lt - 9) / 1.5)
            p.facing = 1
            p.hip = CGPoint(x: -55 + 97 * k, y: standY)
            stepLegs(&p, lt * 1.6, stride: 14)
            p.torso = 14
            p.handFront = CGVector(dx: 14 * sin(lt * 16), dy: 18); p.handBack = CGVector(dx: -14 * sin(lt * 16), dy: 18)
        } else {
            p.hip = CGPoint(x: 42, y: standY)
            let slap = lt > 10.8 && lt < 11.4 ? sin((lt - 10.8) / 0.6 * .pi) : 0
            p.handFront = CGVector(dx: 16 + 18 * slap, dy: -6); p.handBack = CGVector(dx: 6, dy: 12)
            if lt > 12.2 { p.handFront = CGVector(dx: 10, dy: 28); p.facing = 1 }
        }
        return p
    }

    private func tearAmount(_ lt: Double) -> Double {
        if lt < 3.0 { return 0 }
        if lt < 3.3 { return smooth((lt - 3.0) / 0.3) }
        if lt < 11 { return 1 }
        if lt < 12.4 { return 1 - smooth((lt - 11) / 1.4) }
        return 0
    }

    /// Cracks, a real hole through the paper (you can see the desktop), and a tape patch.
    private func drawTear(_ ctx: inout GraphicsContext, _ lt: Double) {
        let c = CGPoint(x: 6, y: 128)
        if lt > 1.6 && lt < 3.1 {
            let n = min(3, Int((lt - 1.5) / 0.5) + 1)
            for i in 0..<(n * 3) {
                let a = Double(i) * 0.9 - 1.3
                var cr = Path()
                cr.move(to: CGPoint(x: c.x + 4, y: c.y)); cr.addLine(to: CGPoint(x: c.x + 4 + cos(a) * 18, y: c.y + sin(a) * 24))
                ctx.stroke(cr, with: .color(.gray.opacity(0.7)), lineWidth: 1)
            }
        }
        let a = tearAmount(lt)
        if a > 0 {
            var hole = Path()
            for i in 0..<14 {
                let ang = Double(i) / 14 * 2 * .pi
                let jag = i % 2 == 0 ? 1.0 : 0.72
                let pt = CGPoint(x: c.x + cos(ang) * 24 * a * jag, y: c.y + sin(ang) * 46 * a * jag)
                if i == 0 { hole.move(to: pt) } else { hole.addLine(to: pt) }
            }
            hole.closeSubpath()
            var cut = ctx
            cut.blendMode = .destinationOut
            cut.fill(hole, with: .color(.black))
            ctx.stroke(hole, with: .color(Color(white: 0.55)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
        if lt > 11 {
            var g = ctx
            g.translateBy(x: c.x + 10, y: c.y)
            g.rotate(by: .degrees(-10))
            let tape = CGRect(x: -15, y: -40, width: 30, height: 80)
            g.fill(Path(tape), with: .color(Color(red: 1, green: 0.95, blue: 0.7).opacity(0.8)))
            g.stroke(Path(tape), with: .color(Color(red: 0.85, green: 0.78, blue: 0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
        }
    }

    // MARK: - New message: a letter arrives

    /// Catch the letter, unfold it, read it, get excited, salute — then keep reading.
    private func mailPose(_ lt: Double) -> StickPose {
        let standY = Self.ground - 50
        var p = StickPose()
        p.hip = CGPoint(x: 96, y: standY)
        p.footFront = CGVector(dx: 11, dy: 49); p.footBack = CGVector(dx: -10, dy: 49)
        let hold = (front: CGVector(dx: 24, dy: 18), back: CGVector(dx: 17, dy: 21))
        func reading(_ lt: Double) {
            p.handFront = hold.front; p.handBack = hold.back
            p.head = 16 + sin(lt * 4) * 3          // nodding along
            p.torso = 4
        }
        if lt < 0.4 {                                    // looks up, reaches for it
            let k = smooth(lt / 0.4)
            p.head = -26 * k
            p.handFront = CGVector(dx: 10 + 6 * k, dy: 30 - 58 * k)
            p.handBack = CGVector(dx: -6, dy: 30)
        } else if lt < 0.6 {                             // catch! little hop
            p.hip.y -= CGFloat(sin((lt - 0.4) / 0.2 * .pi)) * 7
            p.head = -22
            p.handFront = CGVector(dx: 16, dy: -28); p.handBack = CGVector(dx: 10, dy: -22)
        } else if lt < 1.0 {                             // brings it down and unfolds it
            let k = smooth((lt - 0.6) / 0.4)
            p.head = -22 + 38 * k
            p.handFront = CGVector(dx: 16 + (hold.front.dx - 16) * k, dy: -28 + (hold.front.dy + 28) * k)
            p.handBack = CGVector(dx: 10 + (hold.back.dx - 10) * k, dy: -22 + (hold.back.dy + 22) * k)
        } else if lt < 2.2 {
            reading(lt)
        } else if lt < 2.8 {                             // excited: holds it up high
            p.hip.y -= CGFloat(abs(sin((lt - 2.2) / 0.6 * 2 * .pi))) * 10
            p.handFront = CGVector(dx: 14, dy: -34); p.handBack = CGVector(dx: 6, dy: -36)
            p.head = -14
        } else if lt < 3.6 {                             // salute: "On it!"
            p.handFront = CGVector(dx: 9, dy: -21)
            p.handBack = CGVector(dx: -6, dy: 30)
            p.head = -4
            p.torso = -3
        } else {
            getReady(&p, lt - 3.6)
        }
        return p
    }

    /// While waiting for the agent's first real step: stretch, crack knuckles, pace re-reading the letter.
    private enum ReadyPhase { case stretch, knuckles, pace }

    private func readyPhase(_ u: Double) -> (ReadyPhase, Double) {
        let c = u.truncatingRemainder(dividingBy: 6.5)
        if c < 1.6 { return (.stretch, c) }
        if c < 3.0 { return (.knuckles, c - 1.6) }
        return (.pace, c - 3.0)
    }

    private func getReady(_ p: inout StickPose, _ u: Double) {
        let (phase, c) = readyPhase(u)
        switch phase {
        case .stretch: // arms overhead, bending side to side
            p.torso = sin(c * 4) * 16
            p.handFront = CGVector(dx: 6, dy: -38); p.handBack = CGVector(dx: -4, dy: -38)
            p.head = -10 + sin(c * 4) * 6
            p.footFront = CGVector(dx: 13, dy: 49); p.footBack = CGVector(dx: -13, dy: 49)
        case .knuckles: // hands together, pushing forward: crack!
            let push = abs(sin(c * 5))
            p.handFront = CGVector(dx: 16 + 10 * push, dy: 8); p.handBack = CGVector(dx: 12 + 10 * push, dy: 10)
            p.torso = 4; p.head = 8
        case .pace: // walks back and forth, glancing at the letter
            let w = c * 2.2
            p.hip.x = 96 + sin(w) * 34
            p.facing = max(-1, min(1, cos(w) * 5))
            stepLegs(&p, c, stride: abs(cos(w)) * 11)
            p.handFront = CGVector(dx: 16, dy: 12); p.handBack = CGVector(dx: -10, dy: 26)
            p.head = 14 + sin(c * 3) * 4
        }
    }

    /// The flying envelope, then the open letter showing the start of your message.
    private func drawMail(_ ctx: inout GraphicsContext, _ p: StickPose, _ lt: Double) {
        let sk = skeleton(p)
        let hf = world(sk.handF, p), hb = world(sk.handB, p)
        if lt < 0.6 { // envelope flying in from outside the paper, top right
            var at = hf, spin = 0.0
            if lt < 0.4 {
                let k = smooth(lt / 0.4)
                let s0 = CGPoint(x: 236, y: -52), c = CGPoint(x: 150, y: -64)
                let u = 1 - k
                at = CGPoint(x: u * u * s0.x + 2 * u * k * c.x + k * k * hf.x, y: u * u * s0.y + 2 * u * k * c.y + k * k * hf.y)
                spin = (1 - k) * 540
                // dashed trail
                var trail = Path()
                trail.move(to: s0); trail.addQuadCurve(to: at, control: CGPoint(x: (s0.x + c.x) / 2, y: (s0.y + c.y) / 2 - 4))
                ctx.stroke(trail, with: .color(.gray.opacity(0.45)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 4]))
            }
            var g = ctx
            g.translateBy(x: at.x, y: at.y - 6)
            g.rotate(by: .degrees(spin - 8))
            let env = CGRect(x: -10, y: -7, width: 20, height: 14)
            g.fill(Path(roundedRect: env, cornerRadius: 2), with: .color(.white))
            g.stroke(Path(roundedRect: env, cornerRadius: 2), with: .color(ink), lineWidth: 1.5)
            var flap = Path()
            flap.move(to: CGPoint(x: env.minX, y: env.minY)); flap.addLine(to: CGPoint(x: 0, y: 1)); flap.addLine(to: CGPoint(x: env.maxX, y: env.minY))
            g.stroke(flap, with: .color(ink), lineWidth: 1.2)
            g.fill(Path(ellipseIn: CGRect(x: -2.5, y: -1.5, width: 5, height: 5)), with: .color(.red))
            return
        }
        if lt >= 3.6 { // getting ready: only a small letter while pacing
            guard case (.pace, _) = readyPhase(lt - 3.6) else { return }
            var g = ctx
            g.translateBy(x: hf.x + 6 * p.facing, y: hf.y - 8)
            g.rotate(by: .degrees(-6 * p.facing))
            let small = CGRect(x: -11, y: -8, width: 22, height: 16)
            g.fill(Path(roundedRect: small, cornerRadius: 1.5), with: .color(.white))
            g.stroke(Path(roundedRect: small, cornerRadius: 1.5), with: .color(.gray.opacity(0.6)), lineWidth: 1)
            for i in 0..<3 {
                var l = Path(); l.move(to: CGPoint(x: -7, y: -3 + CGFloat(i) * 4)); l.addLine(to: CGPoint(x: [7, 4, 6][i], y: -3 + CGFloat(i) * 4))
                g.stroke(l, with: .color(.gray.opacity(0.5)), lineWidth: 1)
            }
            return
        }
        guard lt < 2.8 else { return }   // tucked away during the salute
        // the open letter, held in both hands
        let grow = lt < 1.0 ? smooth((lt - 0.6) / 0.4) : 1
        let mid = CGPoint(x: (hf.x + hb.x) / 2, y: (hf.y + hb.y) / 2)
        let w = 20 + 48 * grow, h = 14 + 30 * grow
        let center = lt > 2.2 && lt < 2.8 ? CGPoint(x: mid.x + 4 * p.facing, y: mid.y - h / 2 - 2)
                                          : CGPoint(x: mid.x + 12 * p.facing, y: mid.y - 4)
        var g = ctx
        g.translateBy(x: center.x, y: center.y)
        g.rotate(by: .degrees(-4))
        let sheet = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        var shadow = g
        shadow.addFilter(.shadow(color: .black.opacity(0.2), radius: 2, y: 1))
        shadow.fill(Path(roundedRect: sheet, cornerRadius: 2), with: .color(.white))
        g.stroke(Path(roundedRect: sheet, cornerRadius: 2), with: .color(.gray.opacity(0.6)), lineWidth: 1)
        guard grow > 0.85 else { return }
        let inner = sheet.insetBy(dx: 4, dy: 3)
        g.draw(Text("NEW TASK").font(.system(size: 5.5, weight: .heavy, design: .rounded)).foregroundColor(accent),
               in: CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: 8))
        let body = message.isEmpty ? "…" : "“\(message)”"
        g.draw(Text(body).font(.system(size: 6.2, weight: .medium, design: .rounded)).foregroundColor(Color(white: 0.2)),
               in: CGRect(x: inner.minX, y: inner.minY + 8, width: inner.width, height: inner.height - 8))
    }
}
