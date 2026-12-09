import SwiftUI
import AppKit

/// Mouse state shared between the floating window and the avatars.
final class Interaction: ObservableObject {
    /// The agent whose avatar is under the mouse, if any.
    @Published private(set) var hoverAgent: AgentID?
    /// Mouse x inside that avatar, 0 (left edge) ... 1 (right edge).
    @Published private(set) var hoverX: CGFloat = 0.5
    /// Mouse y inside that avatar, 0 (top) ... 1 (bottom); below 0 over its speech bubble.
    @Published private(set) var hoverY: CGFloat = 0.5
    /// When the mouse arrived over the current avatar.
    private(set) var hoverSince = Date()
    /// When each avatar was last clicked ("poked").
    @Published private(set) var pokes: [AgentID: Date] = [:]
    /// Where on the avatar each click landed (0...1 both ways), and how many quick clicks in a row.
    private(set) var pokeSpots: [AgentID: CGPoint] = [:]
    private(set) var pokeStreaks: [AgentID: Int] = [:]
    /// Scrolling over an avatar tickles it: when the current tickling started and when it last moved.
    @Published private(set) var tickles: [AgentID: Date] = [:]
    private(set) var tickleStarts: [AgentID: Date] = [:]
    /// Dragging the whole window around (every character feels it).
    @Published private(set) var dragging = false
    private(set) var dragSince = Date.distantPast
    private(set) var dragTilt: CGFloat = 0          // recent horizontal drag speed, + = to the right
    private(set) var lastDragMove = Date.distantPast
    private var dragShake: CGFloat = 0              // how wild the drag was
    @Published private(set) var droppedAt: Date?
    private(set) var droppedHard = false
    /// Frames in window coordinates (top-left origin), reported by the views.
    var frames: [AgentID: CGRect] = [:]          // the characters
    var columnFrames: [AgentID: CGRect] = [:]    // character + speech bubble
    var closeFrames: [AgentID: CGRect] = [:]     // the little × on a bubble
    var chipFrame: CGRect?                       // the "+N" / collapse chip
    /// The mouse is over the "+N" chip (shows the list of tucked-away sessions).
    @Published private(set) var hoveringChip = false
    /// Tucked away: only a small tab at the screen edge is shown.
    @Published var docked = false
    @Published var dockEdge: HorizontalEdge = .trailing
    @Published private(set) var hoveringTab = false
    var tabFrame: CGRect?

    func agent(at p: CGPoint) -> AgentID? {
        columnFrames.first { $0.value.contains(p) }?.key ?? frames.first { $0.value.contains(p) }?.key
    }

    func closeTarget(at p: CGPoint) -> AgentID? {
        closeFrames.first { $0.value.insetBy(dx: -3, dy: -3).contains(p) }?.key
    }

    func isOnChip(_ p: CGPoint) -> Bool { chipFrame?.insetBy(dx: -3, dy: -3).contains(p) ?? false }

    func isOnTab(_ p: CGPoint) -> Bool { docked && (tabFrame?.insetBy(dx: -4, dy: -4).contains(p) ?? false) }

    func hover(_ p: CGPoint?) {
        let onChip = p.map(isOnChip) ?? false
        if onChip != hoveringChip { hoveringChip = onChip }
        let onTab = p.map(isOnTab) ?? false
        if onTab != hoveringTab { hoveringTab = onTab }
        if docked {
            if hoverAgent != nil { hoverAgent = nil }
            return
        }
        guard let p, let a = agent(at: p) else {
            if hoverAgent != nil { hoverAgent = nil }
            return
        }
        if hoverAgent != a { hoverAgent = a; hoverSince = Date() }
        if let f = frames[a] {
            let x = min(1, max(0, (p.x - f.minX) / max(f.width, 1)))
            if abs(x - hoverX) > 0.02 { hoverX = x }
            let y = min(1.2, max(-2, (p.y - f.minY) / max(f.height, 1)))
            if abs(y - hoverY) > 0.02 { hoverY = y }
        }
    }

    @discardableResult
    func poke(_ p: CGPoint) -> AgentID? {
        guard let a = agent(at: p) else { return nil }
        let now = Date()
        // clicks a little apart (slower than a double-click) still count as "in a row"
        if let last = pokes[a], now.timeIntervalSince(last) < 1.8 {
            pokeStreaks[a, default: 1] += 1
        } else {
            pokeStreaks[a] = 1
        }
        if let f = frames[a] {
            pokeSpots[a] = CGPoint(x: (p.x - f.minX) / max(f.width, 1), y: (p.y - f.minY) / max(f.height, 1))
        }
        pokes[a] = now
        return a
    }

    /// Scroll wheel / trackpad scrolling over a character.
    @discardableResult
    func tickle(_ p: CGPoint) -> AgentID? {
        guard !docked, let a = frames.first(where: { $0.value.contains(p) })?.key else { return nil }
        let now = Date()
        if now.timeIntervalSince(tickles[a] ?? .distantPast) > 0.9 { tickleStarts[a] = now }
        // published a few times a second at most, the scene redraws by itself anyway
        if now.timeIntervalSince(tickles[a] ?? .distantPast) > 0.2 { tickles[a] = now }
        return a
    }

    func dragBegan() {
        dragging = true
        dragSince = Date()
        dragTilt = 0
        dragShake = 0
    }

    /// dx: how far the window moved this event, in points (+ = right).
    func dragMoved(_ dx: CGFloat) {
        let before = dragTilt
        dragTilt = dragTilt * 0.7 + dx * 0.3
        if (before > 2 && dragTilt < -2) || (before < -2 && dragTilt > 2) { dragShake += 1 }  // changed direction
        dragShake += abs(dx) / 400
        lastDragMove = Date()
    }

    func dragEnded() {
        dragging = false
        droppedHard = dragShake > 3
        droppedAt = Date()
    }

    func hoverX(for a: AgentID) -> CGFloat? { hoverAgent == a ? hoverX : nil }

    /// Everything the stick figure needs to know about the mouse.
    func stickMouse(for a: AgentID) -> StickMouse {
        var m = StickMouse()
        if hoverAgent == a {
            m.hover = CGPoint(x: hoverX, y: hoverY)
            m.hoverSince = hoverSince
        }
        m.pokedAt = pokes[a]
        m.pokeSpot = pokeSpots[a]
        m.pokeStreak = pokeStreaks[a] ?? 1
        m.tickledAt = tickles[a]
        m.tickleStart = tickleStarts[a]
        m.dragging = dragging
        m.dragSince = dragSince
        // a drag that pauses with the button held fades the lean out
        let still = Date().timeIntervalSince(lastDragMove)
        m.dragTilt = Double(dragTilt) * exp(-max(0, still) * 5)
        m.droppedAt = droppedAt
        m.droppedHard = droppedHard
        return m
    }
}

struct ColumnFramesKey: PreferenceKey {
    static var defaultValue: [AgentID: CGRect] = [:]
    static func reduce(value: inout [AgentID: CGRect], nextValue: () -> [AgentID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

struct CloseFramesKey: PreferenceKey {
    static var defaultValue: [AgentID: CGRect] = [:]
    static func reduce(value: inout [AgentID: CGRect], nextValue: () -> [AgentID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

struct ChipFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

struct DockTabFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

struct AvatarFramesKey: PreferenceKey {
    static var defaultValue: [AgentID: CGRect] = [:]
    static func reduce(value: inout [AgentID: CGRect], nextValue: () -> [AgentID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

// MARK: - Opening apps and folders

enum AppLauncher {
    struct App: Hashable {
        let title: String
        let ids: [String]      // bundle identifiers to try, in order
        let symbol: String
    }

    static let claude = App(title: "Claude", ids: ["com.anthropic.claudefordesktop"], symbol: "sparkle")
    static let chatGPT = App(title: "ChatGPT", ids: ["com.openai.chat", "com.openai.codex"], symbol: "bubble.left.and.bubble.right")
    static let codex = App(title: "Codex", ids: ["com.openai.codex", "com.openai.chat"], symbol: "chevron.left.forwardslash.chevron.right")
    static let editors = [
        App(title: "VS Code", ids: ["com.microsoft.VSCode"], symbol: "curlybraces"),
        App(title: "Cursor", ids: ["com.todesktop.230313mzl4w4u92"], symbol: "cursorarrow.rays"),
        App(title: "Zed", ids: ["dev.zed.Zed"], symbol: "z.square"),
    ]
    static let terminals = [
        App(title: "Terminal", ids: ["com.apple.Terminal"], symbol: "terminal"),
        App(title: "iTerm", ids: ["com.googlecode.iterm2"], symbol: "terminal.fill"),
        App(title: "Warp", ids: ["dev.warp.Warp-Stable"], symbol: "bolt.horizontal"),
    ]

    static func url(_ app: App) -> URL? {
        app.ids.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }

    static func isInstalled(_ app: App) -> Bool { url(app) != nil }

    static func open(_ app: App) {
        guard let u = url(app) else { return }
        NSWorkspace.shared.openApplication(at: u, configuration: NSWorkspace.OpenConfiguration())
    }

    static func open(_ folder: URL, with app: App) {
        guard let u = url(app) else { return }
        NSWorkspace.shared.open([folder], withApplicationAt: u, configuration: NSWorkspace.OpenConfiguration())
    }

    /// The app that belongs to an agent (double-click opens it).
    static func app(for agent: AgentKind) -> App {
        agent == .claude ? claude : codex
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, symbol: String? = nil, checked: Bool = false, _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
        state = checked ? .on : .off
        if let symbol { image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func run() { handler() }
}

extension NSMenu {
    func addHeader(_ title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        addItem(item)
    }

    func addSubmenu(_ title: String, symbol: String? = nil, _ build: (NSMenu) -> Void) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        if let symbol { item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        let sub = NSMenu(title: title)
        build(sub)
        item.submenu = sub
        addItem(item)
    }
}
