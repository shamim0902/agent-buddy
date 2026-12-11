import SwiftUI

/// How big each character block is.
enum BuddySize: String, CaseIterable, Identifiable {
    case small, medium, large
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var scale: CGFloat {
        switch self {
        case .small: 0.66
        case .medium: 0.82
        case .large: 1
        }
    }
}

enum AvatarKind: String, CaseIterable, Identifiable {
    case cat3d, cat, stick, robot
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cat3d: "3D Cat"
        case .cat: "Flat Cat"
        case .stick: "Stick Figure"
        case .robot: "Robot"
        }
    }
}

/// One avatar acting out an activity, in a 240 × 190 area.
struct AvatarView: View {
    let kind: AvatarKind
    let activity: Activity
    let t: Double
    var fur: CatColor = .orange
    var pokedAt: Date? = nil
    var hoverX: CGFloat? = nil
    var message: String = ""
    /// The stick figure gets the full picture of what the mouse is doing.
    var stickMouse: StickMouse? = nil
    /// …and the AI Director's latest decision.
    var stickDirection: StickDirection? = nil

    var body: some View {
        switch kind {
        case .cat3d:
            Cat3DView(activity: activity, fur: fur, timeOffset: t - Date().timeIntervalSinceReferenceDate,
                      pokedAt: pokedAt, hoverX: hoverX)
        case .cat:
            CatScene(activity: activity, t: t, fur: fur).modifier(PokeBounce(pokedAt: pokedAt, hovering: hoverX != nil))
        case .stick:
            // the stick canvas is bigger than its slot (room to climb out of the paper),
            // anchored to the bottom-right so the paper itself stays in place
            GeometryReader { geo in
                let w = geo.size.width * StickScene.canvas.width / 240
                let h = geo.size.height * StickScene.canvas.height / 190
                StickScene(activity: activity, t: t, fur: fur, mouse: stickMouse ?? StickMouse(pokedAt: pokedAt), direction: stickDirection, message: message)
                    .frame(width: w, height: h)
                    .position(x: geo.size.width - w / 2, y: geo.size.height - h / 2)
            }
        case .robot:
            Robot(activity: activity, t: t, scale: 1).frame(width: 240, height: 190)
                .modifier(PokeBounce(pokedAt: pokedAt, hovering: hoverX != nil))
        }
    }
}

/// Squash-and-bounce when clicked, a little lift while the mouse is over it.
struct PokeBounce: ViewModifier {
    let pokedAt: Date?
    let hovering: Bool

    func body(content: Content) -> some View {
        let age = pokedAt.map { Date().timeIntervalSince($0) } ?? 99
        let k = age < 0.9 ? 1 - age / 0.9 : 0
        let wobble = sin(age * 18) * k
        return content
            .scaleEffect(x: 1 + 0.08 * wobble, y: 1 - 0.1 * wobble, anchor: .bottom)
            .offset(y: -abs(sin(age * 9)) * 14 * k - (hovering ? 3 : 0))
            .animation(.spring(duration: 0.25), value: hovering)
    }
}

/// The floating buddy: speech bubble + avatar (+ a small helper when a sub-agent works).
struct BuddyView: View {
    @ObservedObject var watcher: SessionWatcher
    @ObservedObject var interaction: Interaction
    /// The AI Director (stick figure only); read every frame, so it needn't be observed.
    var brain: StickBrain? = nil
    @AppStorage("avatarStyle") private var avatar = AvatarKind.cat3d.rawValue
    @AppStorage("catColor") private var catColor = CatColor.orange.rawValue
    @AppStorage("buddySize") private var buddySize = BuddySize.medium.rawValue

    static let size = CGSize(width: 500, height: 310)

    private var kind: AvatarKind { AvatarKind(rawValue: avatar) ?? .cat3d }
    private var fur: CatColor { CatColor(rawValue: catColor) ?? .orange }

    /// Every character gets its own coat (for the stick figure: its own ink colour).
    /// The first Claude wears the chosen coat, the first Codex is black; others get the next free one.
    private func coats(for shown: [AgentID]) -> [AgentID: CatColor] {
        var used = Set<CatColor>(), result: [AgentID: CatColor] = [:]
        for id in shown {
            let preferred: CatColor = id.kind == .claude ? fur : (fur == .black ? .gray : .black)
            let coat = !used.contains(preferred) ? preferred
                : CatColor.allCases.first { !used.contains($0) } ?? CatColor.allCases[result.count % CatColor.allCases.count]
            used.insert(coat)
            result[id] = coat
        }
        return result
    }
    /// The helper kitten gets a coat different from its agent's.
    private func helperFur(_ coat: CatColor) -> CatColor {
        coat == .gray ? .cream : .gray
    }

    var body: some View {
        ZStack {
            if interaction.docked {
                dockTab.transition(.opacity.combined(with: .scale(scale: 0.6, anchor: interaction.dockEdge == .trailing ? .trailing : .leading)))
            } else {
                stage.transition(.opacity.combined(with: .scale(scale: 0.85, anchor: interaction.dockEdge == .trailing ? .bottomTrailing : .bottomLeading)))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .animation(.spring(duration: 0.35), value: interaction.docked)
    }

    /// Tucked away: a small tab on the screen edge showing what the lead agent is doing.
    private var dockTab: some View {
        let a = (watcher.agents[watcher.lead] ?? AgentState()).activity
        let count = watcher.visibleAgents.count
        let trailing = interaction.dockEdge == .trailing
        let hover = interaction.hoveringTab
        let r: CGFloat = 13
        return VStack(spacing: 5) {
            Image(systemName: a == .sleeping ? "moon.zzz.fill" : a.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(a == .sleeping ? Color(red: 0.72, green: 0.76, blue: 1) : a.color)
                .symbolEffect(.breathe, isActive: a == .sleeping)
            if count > 1 {
                Text("\(count)")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            Image(systemName: trailing ? "chevron.compact.left" : "chevron.compact.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white.opacity(hover ? 0.95 : 0.45))
        }
        .frame(width: 32, height: count > 1 ? 80 : 64)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: trailing ? r : 0, bottomLeadingRadius: trailing ? r : 0,
                                   bottomTrailingRadius: trailing ? 0 : r, topTrailingRadius: trailing ? 0 : r,
                                   style: .continuous)
                .fill(Color(white: hover ? 0.22 : 0.16).opacity(0.95))
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: trailing ? r : 0, bottomLeadingRadius: trailing ? r : 0,
                                           bottomTrailingRadius: trailing ? 0 : r, topTrailingRadius: trailing ? 0 : r,
                                           style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.3), radius: 5, x: trailing ? -1 : 1, y: 2)
        )
        .help("Agent Buddy: hover to open")
        .scaleEffect(hover ? 1.06 : 1, anchor: trailing ? .trailing : .leading)
        .animation(.easeOut(duration: 0.15), value: hover)
        .background(GeometryReader { geo in
            Color.clear.preference(key: DockTabFrameKey.self, value: geo.frame(in: .named("buddy")))
        })
        .padding(.bottom, 70)
        .frame(width: Self.size.width, height: Self.size.height, alignment: trailing ? .bottomTrailing : .bottomLeading)
        .coordinateSpace(name: "buddy")
        .onPreferenceChange(DockTabFrameKey.self) { interaction.tabFrame = $0 }
    }

    private var stage: some View {
        // the 3D cat animates itself; only the flat avatars need SwiftUI to redraw every frame
        TimelineView(.animation(minimumInterval: kind == .cat3d ? 1.0 : 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let display = watcher.displayedAgents
            let shown = display.agents
            let all = watcher.visibleAgents
            let canCollapse = watcher.showAllWhenIdle && all.count > 1 && !all.allSatisfy(watcher.isActive)
            let chip: String? = display.hidden > 0 ? "🗂 +\(display.hidden)" : canCollapse ? "collapse" : nil
            let coats = coats(for: all)
            let base = (BuddySize(rawValue: buddySize) ?? .medium).scale
            let scale: CGFloat = base * [1, 1, 0.82, 0.66, 0.54][min(shown.count, 4)]
            HStack(alignment: .bottom, spacing: shown.count > 2 ? 4 : 8) {
                ForEach(Array(shown.enumerated()), id: \.element) { index, agent in
                    column(agent, state: watcher.agents[agent] ?? AgentState(), t: t + Double(index) * 2.3, scale: scale,
                           coat: coats[agent] ?? fur,
                           name: all.count > 1 || agent.kind != .claude ? watcher.displayName(agent) : nil,
                           helpers: shown.count <= 2,
                           chip: index == 0 ? chip : nil,
                           tucked: index == 0 && interaction.hoveringChip ? all.filter { !shown.contains($0) } : [])
                }
            }
            .frame(width: Self.size.width, height: Self.size.height, alignment: .bottomTrailing)
            .coordinateSpace(name: "buddy")
            .onPreferenceChange(AvatarFramesKey.self) { interaction.frames = $0 }
            .onPreferenceChange(ColumnFramesKey.self) { interaction.columnFrames = $0 }
            .onPreferenceChange(CloseFramesKey.self) { interaction.closeFrames = $0 }
            .onPreferenceChange(ChipFrameKey.self) { interaction.chipFrame = $0 }
            .animation(.easeOut(duration: 0.15), value: interaction.hoverAgent)
            .animation(.easeOut(duration: 0.15), value: interaction.hoveringChip)
            .animation(.spring(duration: 0.35), value: shown)
            .animation(.spring(duration: 0.35), value: watcher.agents.mapValues { $0.helperActivity })
        }
    }

    private func column(_ agent: AgentID, state s: AgentState, t: Double, scale: CGFloat,
                        coat: CatColor, name: String?, helpers: Bool, chip: String?, tucked: [AgentID]) -> some View {
        let w = 240 * scale, h = 190 * scale
        let offset = 0.0 // each column already gets its own time offset, so they don't move in sync
        return VStack(alignment: .leading, spacing: 4) {
            SpeechBubble(activity: s.activity, detail: s.detail, project: watcher.title(for: agent) ?? s.project,
                         agentName: name, agent: agent, alert: watcher.visibleAlert(agent),
                         showClose: interaction.hoverAgent == agent && agent != .demo && agent != .placeholder,
                         chip: chip, textScale: min(1, max(0.72, w / 240)))
                .frame(width: w)
                .overlay(alignment: .topLeading) {
                    // to the left of the bubble, where the window has free room
                    if !tucked.isEmpty { tuckedList(tucked).offset(x: -238) }   // list is 230 wide
                }
            HStack(alignment: .bottom, spacing: 2) {
                AvatarView(kind: kind, activity: s.activity, t: t + offset, fur: coat,
                           pokedAt: interaction.pokes[agent], hoverX: interaction.hoverX(for: agent), message: s.message,
                           stickMouse: kind == .stick ? interaction.stickMouse(for: agent) : nil,
                           stickDirection: kind == .stick ? brain?.direction(for: agent) : nil)
                    .frame(width: w, height: h)
                    .background(GeometryReader { geo in
                        Color.clear.preference(key: AvatarFramesKey.self, value: [agent: geo.frame(in: .named("buddy"))])
                    })
                if helpers, let helper = s.helperActivity {
                    VStack(spacing: 3) {
                        Text("Helper: \(helper.title)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(helper.color.opacity(0.9)))
                        AvatarView(kind: kind, activity: helper, t: t + offset + 1.7, fur: helperFur(coat))
                            .frame(width: 96 * scale, height: 76 * scale)
                    }
                    .frame(width: 96 * scale)
                    .transition(.scale(scale: 0.3, anchor: .bottomLeading).combined(with: .opacity))
                }
            }
        }
        .background(GeometryReader { geo in
            Color.clear.preference(key: ColumnFramesKey.self, value: [agent: geo.frame(in: .named("buddy"))])
        })
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    /// Hovering the "+N" chip: which sessions are tucked away (click the chip to show them all).
    private func tuckedList(_ ids: [AgentID]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ids) { id in
                let st = watcher.agents[id] ?? AgentState()
                HStack(spacing: 5) {
                    Image(systemName: st.activity.symbol).foregroundStyle(st.activity.color)
                    Text(watcher.displayName(id)).font(.system(size: 10, weight: .heavy, design: .rounded))
                    Text(watcher.title(for: id) ?? st.project).font(.system(size: 10, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                }
            }
            Text("Click the chip to show all · double-click a character to open its session")
                .font(.system(size: 8.5, design: .rounded)).foregroundStyle(.white.opacity(0.5))
        }
        .foregroundStyle(.white)
        .padding(8)
        .frame(width: 230, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.black.opacity(0.85)))
        .fixedSize(horizontal: false, vertical: true)
        .transition(.opacity)
    }
}

// MARK: - Speech bubble

struct SpeechBubble: View {
    let activity: Activity
    let detail: String
    let project: String
    var agentName: String? = nil
    /// Live window only: which character this bubble belongs to (for the × and the chip).
    var agent: AgentID? = nil
    /// Why the buddy wants you to look (Focus Mode alerts).
    var alert: FocusAlert? = nil
    var showClose = false
    /// "🗂 +2" when sessions are tucked away, or "collapse" when they can be folded again.
    var chip: String? = nil
    /// Smaller blocks get smaller text (1 = full size).
    var textScale: CGFloat = 1

    var body: some View {
        let k = textScale
        VStack(alignment: .leading, spacing: 2 * k) {
            HStack(spacing: 5 * k) {
                Image(systemName: activity.symbol).foregroundStyle(activity.color)
                    .font(.system(size: 13 * k))
                Text(activity.title).font(.system(size: 13 * k, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            Text(detail)
                .font(.system(size: 11 * k, weight: .medium, design: .rounded))
                .lineLimit(k < 0.9 ? 1 : 2)
                .foregroundStyle(.white.opacity(0.85))
            if let alert {
                HStack(spacing: 4 * k) {
                    Image(systemName: alert.symbol)
                    Text(alert.title + ":").fontWeight(.heavy).lineLimit(1).fixedSize()
                    Text(alert.detail).lineLimit(1).truncationMode(.head)   // keep the file name, drop the folders
                }
                .font(.system(size: 10 * k, weight: .medium, design: .rounded))
                .foregroundStyle(alertColor(alert))
            }
            if !project.isEmpty || agentName != nil {
                HStack(spacing: 4) {
                    if !project.isEmpty {
                        Label(project, systemImage: "folder.fill")
                            .font(.system(size: 9.5 * k, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if let chip {
                        Text(chip)
                            .font(.system(size: 9 * k, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 1.5)
                            .background(Capsule().fill(activity.color.opacity(0.9)))
                            .background(GeometryReader { geo in
                                Color.clear.preference(key: ChipFrameKey.self, value: geo.frame(in: .named("buddy")))
                            })
                    }
                    if let agentName {
                        Text(agentName)
                            .font(.system(size: 9 * k, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .fixedSize()                       // never wrap the name; the folder name shrinks instead
                            .foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 6).padding(.vertical, 1.5)
                            .background(Capsule().fill(.white.opacity(0.85)))
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11 * k).padding(.vertical, 8 * k)
        .frame(maxWidth: 230, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14 * k, style: .continuous)
                .fill(Color.black.opacity(0.78))
                .overlay(RoundedRectangle(cornerRadius: 14 * k, style: .continuous)
                    .stroke(alert.map(alertColor) ?? activity.color.opacity(0.7), lineWidth: alert == nil ? 1.2 : 2))
        )
        .overlay(alignment: .bottom) {
            Triangle().fill(Color.black.opacity(0.78))
                .frame(width: 14, height: 8)
                .offset(y: 7)
        }
        .overlay(alignment: .topTrailing) {
            if showClose, let agent {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(.white, Color(white: 0.35))
                    .shadow(radius: 2)
                    .offset(x: 5, y: -5)
                    .background(GeometryReader { geo in
                        Color.clear.preference(key: CloseFramesKey.self, value: [agent: geo.frame(in: .named("buddy"))])
                    })
                    .transition(.opacity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension SpeechBubble {
    func alertColor(_ a: FocusAlert) -> Color {
        switch (a.kind, a.level) {
        case (.yourTurn, _): Color(red: 0.35, green: 0.9, blue: 0.5)
        case (_, .critical): Color(red: 1, green: 0.42, blue: 0.38)
        default: Color(red: 1, green: 0.78, blue: 0.3)
        }
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

// MARK: - Robot

struct Robot: View {
    let activity: Activity
    let t: Double
    let scale: CGFloat

    private var color: Color { activity.color }

    var body: some View {
        ZStack {
            // floor shadow
            Ellipse().fill(.black.opacity(0.22))
                .frame(width: 96 - jump * 1.5, height: 12)
                .offset(y: 72)

            behindEffects

            ZStack {
                arm(left: true)
                arm(left: false)
                antenna
                torso
                face
            }
            .offset(y: bob - jump)
            .rotationEffect(.degrees(tilt))

            prop
            frontEffects
        }
        .frame(width: 220, height: 180)
        .scaleEffect(scale)
    }

    // MARK: motion

    private var bob: CGFloat {
        switch activity {
        case .sleeping: CGFloat(sin(t * 1.2)) * 2
        case .coding: CGFloat(sin(t * 18)) * 1.2
        case .running, .building: CGFloat(sin(t * 7)) * 2.5
        case .asking, .listening: CGFloat(sin(t * 5)) * 3
        default: CGFloat(sin(t * 2.4)) * 3
        }
    }

    private var jump: CGFloat {
        activity == .done ? CGFloat(abs(sin(t * 5))) * 16 : 0
    }

    private var tilt: Double {
        switch activity {
        case .thinking: 6 * sin(t * 1.3)
        case .sleeping: 8
        case .oops: 4 * sin(t * 14)
        case .reading: 3 * sin(t * 1.5)
        default: 0
        }
    }

    // MARK: parts

    private var torso: some View {
        RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.95), color.mix(with: .black, by: 0.35)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.35), lineWidth: 1.5))
            .frame(width: 112, height: 102)
            .shadow(color: color.opacity(0.55), radius: 10)
    }

    private var antenna: some View {
        let glow = 0.6 + 0.4 * sin(t * (activity.isBusy ? 8 : 2))
        return ZStack {
            Capsule().fill(.white.opacity(0.7)).frame(width: 4, height: 18).offset(y: -58)
            Circle().fill(color.mix(with: .white, by: 0.4))
                .frame(width: 12, height: 12)
                .shadow(color: color, radius: 6 * glow)
                .opacity(0.5 + 0.5 * glow)
                .offset(y: -70)
        }
    }

    private func arm(left: Bool) -> some View {
        let s: Double = left ? 1 : -1
        var angle: Double = 18 * s // hanging, slightly out
        switch activity {
        case .coding:
            angle = (left ? -55 : 55) + 12 * sin(t * 22 + (left ? 0 : .pi))
        case .reading, .testing, .planning:
            angle = left ? -50 : 50
        case .asking:
            angle = left ? 20 : -150 + 25 * sin(t * 9)
        case .done:
            angle = (left ? 150 : -150) + 15 * sin(t * 10)
        case .building:
            angle = left ? 20 : -70 + 50 * sin(t * 7)
        case .running:
            angle = (left ? -40 : 40) + 8 * sin(t * 12)
        case .researching:
            angle = left ? -45 : -110 + 15 * sin(t * 2)
        case .thinking:
            angle = left ? 18 : -130
        case .oops:
            angle = (left ? 160 : -160) + 6 * sin(t * 20)
        case .sleeping, .idle:
            angle = left ? 8 : -8
        default: break
        }
        return Capsule()
            .fill(color.mix(with: .black, by: 0.2))
            .overlay(Capsule().stroke(.white.opacity(0.3), lineWidth: 1))
            .frame(width: 15, height: 42)
            .rotationEffect(.degrees(angle), anchor: .top)
            .offset(x: left ? -60 : 60, y: 2)
    }

    private var face: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(white: 0.07))
                .frame(width: 86, height: 58)
            HStack(spacing: 24) {
                eye(left: true)
                eye(left: false)
            }
            .offset(x: lookX, y: -6 + lookY)
            mouth.offset(x: lookX * 0.5, y: 14)
        }
        .offset(y: -8)
    }

    private var lookX: CGFloat {
        switch activity {
        case .reading: CGFloat(sin(t * 3)) * 7          // scanning lines
        case .researching: CGFloat(sin(t * 1.2)) * 6
        case .coding: 3
        case .thinking: -6
        default: CGFloat(sin(t * 0.5)) * 2
        }
    }

    private var lookY: CGFloat {
        switch activity {
        case .thinking: -5
        case .coding, .reading, .running, .building, .testing, .planning: 4
        default: 0
        }
    }

    private let eyeColor = Color(red: 0.6, green: 0.95, blue: 1.0)

    @ViewBuilder
    private func eye(left: Bool) -> some View {
        switch activity {
        case .sleeping:
            Capsule().fill(eyeColor.opacity(0.7)).frame(width: 14, height: 3)
        case .done:
            HappyEye().stroke(eyeColor, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .frame(width: 14, height: 8)
        case .oops:
            Text("×").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(eyeColor)
                .frame(width: 14, height: 16)
        case .listening, .asking:
            Circle().fill(eyeColor).frame(width: 15, height: 15)
                .overlay(Circle().fill(.white).frame(width: 5, height: 5).offset(x: 3, y: -3))
        default:
            // blink every ~4 s
            let phase = (t + (left ? 0 : 0.02)).truncatingRemainder(dividingBy: 4.2)
            let h: CGFloat = phase < 0.12 ? 2 : (activity == .idle ? 9 : 17)
            Capsule().fill(eyeColor).frame(width: 11, height: h)
                .shadow(color: eyeColor.opacity(0.8), radius: 4)
        }
    }

    @ViewBuilder
    private var mouth: some View {
        switch activity {
        case .done, .explaining:
            HappyEye().stroke(eyeColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 18, height: 7).rotationEffect(.degrees(180))
        case .listening, .asking:
            Circle().stroke(eyeColor, lineWidth: 2.5).frame(width: 8, height: 8)
        case .oops:
            Wave().stroke(eyeColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 18, height: 5)
        case .sleeping:
            Circle().stroke(eyeColor.opacity(0.6), lineWidth: 2)
                .frame(width: 5 + CGFloat(sin(t * 1.2) + 1) * 2, height: 5 + CGFloat(sin(t * 1.2) + 1) * 2)
        default:
            Capsule().fill(eyeColor.opacity(0.85)).frame(width: 14, height: 3)
        }
    }

    // MARK: props

    @ViewBuilder
    private var prop: some View {
        switch activity {
        case .coding:
            Image(systemName: "laptopcomputer")
                .font(.system(size: 64, weight: .regular))
                .foregroundStyle(.white, Color(white: 0.75))
                .shadow(color: color, radius: 8)
                .offset(y: 48)
        case .reading:
            Image(systemName: "book.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(sin(t * 1.5) * 4))
                .shadow(color: color, radius: 6)
                .offset(x: 0, y: 46)
        case .researching:
            ZStack {
                Image(systemName: "globe.americas.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(.white, color.mix(with: .white, by: 0.3))
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.yellow)
                    .offset(x: CGFloat(cos(t * 2)) * 14, y: CGFloat(sin(t * 2)) * 10)
            }
            .shadow(color: color, radius: 6)
            .offset(x: 72, y: -34)
        case .running:
            ZStack {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
                Text("_").font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundStyle(.green)
                    .opacity(sin(t * 8) > 0 ? 1 : 0)
                    .offset(x: 4, y: 4)
            }
            .shadow(color: color, radius: 6)
            .offset(y: 48)
        case .building:
            Image(systemName: "hammer.fill")
                .font(.system(size: 30))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(-40 + 45 * sin(t * 7)), anchor: .bottomLeading)
                .shadow(color: color, radius: 6)
                .offset(x: 82, y: -10)
        case .testing:
            Image(systemName: "iphone")
                .font(.system(size: 40))
                .foregroundStyle(.white)
                .overlay(Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.green).opacity(sin(t * 3) > 0 ? 1 : 0.2))
                .shadow(color: color, radius: 6)
                .offset(x: 0, y: 46)
        case .planning:
            Image(systemName: "list.bullet.clipboard.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white, color)
                .shadow(color: color, radius: 6)
                .offset(y: 46)
        case .idle:
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 24))
                .foregroundStyle(.white)
                .offset(x: -62, y: 44)
        case .delegating:
            Image(systemName: "paperplane.fill")
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .offset(x: 40 + CGFloat((t * 40).truncatingRemainder(dividingBy: 60)),
                        y: -30 - CGFloat((t * 25).truncatingRemainder(dividingBy: 40)))
                .opacity(1 - (t * 40).truncatingRemainder(dividingBy: 60) / 60)
        default:
            EmptyView()
        }
    }

    // MARK: effects

    @ViewBuilder
    private var behindEffects: some View {
        if activity == .done {
            ForEach(0..<18, id: \.self) { i in
                let seed = Double(i) * 12.9898
                let phase = (t * 0.55 + fract(sin(seed) * 437.5)).truncatingRemainder(dividingBy: 1)
                let x = (fract(sin(seed * 1.7) * 921.3) - 0.5) * 200
                Rectangle()
                    .fill([Color.yellow, .pink, .cyan, .green, .orange][i % 5])
                    .frame(width: 6, height: 9)
                    .rotationEffect(.degrees(phase * 720 + Double(i) * 40))
                    .offset(x: x, y: -95 + phase * 190)
                    .opacity(1 - phase * 0.6)
            }
        }
    }

    @ViewBuilder
    private var frontEffects: some View {
        switch activity {
        case .sleeping:
            ForEach(0..<3, id: \.self) { i in
                let phase = (t * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                Text("z")
                    .font(.system(size: 14 + phase * 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(1 - phase))
                    .offset(x: 50 + phase * 30, y: -60 - phase * 50)
            }
        case .thinking:
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle().fill(.white)
                        .frame(width: 8, height: 8)
                        .opacity(Int(t * 3) % 4 > i ? 1 : 0.25)
                }
            }
            .padding(8)
            .background(Capsule().fill(color.opacity(0.85)))
            .offset(x: 70, y: -72)
        case .coding:
            ForEach(0..<5, id: \.self) { i in
                let phase = (t * 0.9 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1)
                Text(["{ }", "</>", "=>", "( )", ";"][i])
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(color.mix(with: .white, by: 0.5))
                    .offset(x: CGFloat(i - 2) * 26 + CGFloat(sin(t * 2 + Double(i))) * 6,
                            y: 20 - phase * 110)
                    .opacity(phase < 0.15 ? phase / 0.15 : 1 - phase)
            }
        case .asking:
            Text("?")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: color, radius: 6)
                .offset(x: -64, y: -64 + CGFloat(sin(t * 5)) * 5)
        case .listening:
            Text("!")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.yellow)
                .offset(y: -96 + CGFloat(sin(t * 6)) * 3)
        case .oops:
            Image(systemName: "drop.fill")
                .font(.system(size: 14))
                .foregroundStyle(.cyan)
                .offset(x: 46, y: -40 + CGFloat((t * 30).truncatingRemainder(dividingBy: 30)))
        case .explaining:
            ForEach(0..<3, id: \.self) { i in
                Capsule().fill(.white.opacity(0.85))
                    .frame(width: [34, 26, 30][i] * CGFloat(0.6 + 0.4 * abs(sin(t * 3 + Double(i)))), height: 4)
                    .offset(x: 80, y: -70 + CGFloat(i) * 9)
            }
        case .working:
            Image(systemName: "gearshape.fill")
                .font(.system(size: 26))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(t * 120))
                .offset(x: 70, y: -60)
        default:
            EmptyView()
        }
    }

    private func fract(_ x: Double) -> Double { x - floor(x) }
}

struct HappyEye: Shape { // an upside-down "U": ^
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
        }
    }
}

struct Wave: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            let w = r.width / 4
            for i in 0..<4 {
                p.addQuadCurve(to: CGPoint(x: r.minX + w * CGFloat(i + 1), y: r.midY),
                               control: CGPoint(x: r.minX + w * (CGFloat(i) + 0.5), y: i.isMultiple(of: 2) ? r.minY : r.maxY))
            }
        }
    }
}
