import SwiftUI
import AppKit

/// Mouse state shared between the floating window and the avatars.
final class Interaction: ObservableObject {
    /// The agent whose avatar is under the mouse, if any.
    @Published private(set) var hoverAgent: AgentID?
    /// Mouse x inside that avatar, 0 (left edge) ... 1 (right edge).
    @Published private(set) var hoverX: CGFloat = 0.5
    /// When each avatar was last clicked ("poked").
    @Published private(set) var pokes: [AgentID: Date] = [:]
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
        if hoverAgent != a { hoverAgent = a }
        if let f = frames[a] {
            let x = min(1, max(0, (p.x - f.minX) / max(f.width, 1)))
            if abs(x - hoverX) > 0.02 { hoverX = x }
        }
    }

    @discardableResult
    func poke(_ p: CGPoint) -> AgentID? {
        guard let a = agent(at: p) else { return nil }
        pokes[a] = Date()
        return a
    }

    func hoverX(for a: AgentID) -> CGFloat? { hoverAgent == a ? hoverX : nil }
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
