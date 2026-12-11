import SwiftUI
import AppKit
import Combine
import os

@main
struct AgentBuddyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(watcher: delegate.watcher, updater: delegate.updater, brain: delegate.brain, delegate: delegate)
        } label: {
            MenuBarLabel(watcher: delegate.watcher)
        }
    }
}

struct MenuBarLabel: View {
    @ObservedObject var watcher: SessionWatcher
    var body: some View { Image(systemName: watcher.activity.symbol) }
}

struct MenuContent: View {
    @ObservedObject var watcher: SessionWatcher
    @ObservedObject var updater: UpdateChecker
    @ObservedObject var brain: StickBrain
    let delegate: AppDelegate
    @AppStorage("avatarStyle") private var avatar = AvatarKind.cat3d.rawValue
    @AppStorage("catColor") private var catColor = CatColor.orange.rawValue
    @AppStorage("buddySize") private var buddySize = BuddySize.medium.rawValue
    @AppStorage("soundMode") private var soundMode = SoundEngine.Mode.keyMoments.rawValue
    @AppStorage("soundLevel") private var soundLevel = SoundEngine.Level.normal.rawValue
    @AppStorage("autoDock") private var autoDock = true
    @AppStorage("focusMode") private var focusMode = false
    @AppStorage("aiDirector") private var aiDirector = true
    @AppStorage("aiBackend") private var aiBackend = AIBackend.auto.rawValue

    var body: some View {
        Text("\(watcher.activity.title): \(watcher.detail)")
        if !watcher.project.isEmpty { Text("Project: \(watcher.project)") }
        Divider()
        if watcher.isPreviewing {
            Button("● Back to Live") { watcher.backToLive() }
        }
        Button("▶ Play All Animations") { delegate.showBuddy(); watcher.playDemo() }
        Menu("Stick Shows") {
            ForEach(Gag.shows, id: \.self) { show in
                Button(show.showTitle) {
                    UserDefaults.standard.set(AvatarKind.stick.rawValue, forKey: "avatarStyle")
                    delegate.showBuddy()
                    watcher.showPose(.idle)
                    StickAnimator.request = show
                }
            }
        }
        Menu("Show Pose") {
            ForEach(Activity.allCases, id: \.self) { a in
                Button(a.title) { delegate.showBuddy(); watcher.showPose(a) }
            }
        }
        Divider()
        Button("Show / Hide Buddy") { delegate.toggleBuddy() }
            .keyboardShortcut("b")
        Button("Move Buddy to Corner") { delegate.resetPosition() }
        Toggle("Tuck Away When Asleep", isOn: $autoDock)
        Toggle("Focus Mode: Only Show When Needed", isOn: $focusMode)
        Menu("Watch Rules") {
            let cwd = watcher.agents[watcher.lead]?.cwd ?? ""
            if !cwd.isEmpty, ProjectMaps.shared.isProject(ProjectMaps.shared.root(for: cwd)) {
                let root = ProjectMaps.shared.root(for: cwd)
                Button("Edit Rules for \(URL(fileURLWithPath: root).lastPathComponent)…") { ProjectMaps.shared.open(root: root) }
                if ProjectMaps.shared.isBroken(root) { Text("⚠︎ Can't read that file: check the JSON") }
            }
            Button("Show Rules Folder") { ProjectMaps.shared.revealFolder() }
        }
        Toggle("Launch at Login", isOn: Binding(get: { LaunchAtLogin.isOn }, set: { LaunchAtLogin.set($0) }))
        Divider()
        Picker("Avatar", selection: $avatar) {
            ForEach(AvatarKind.allCases) { Text($0.title).tag($0.rawValue) }
        }
        Picker("Size", selection: $buddySize) {
            ForEach(BuddySize.allCases) { Text($0.title).tag($0.rawValue) }
        }
        Picker("Cat Color", selection: $catColor) {
            ForEach(CatColor.allCases) { Text($0.title).tag($0.rawValue) }
        }
        Divider()
        Picker("Sounds", selection: $soundMode) {
            ForEach(SoundEngine.Mode.allCases) { Text($0.title).tag($0.rawValue) }
        }
        Picker("Volume", selection: $soundLevel) {
            ForEach(SoundEngine.Level.allCases) { Text($0.title).tag($0.rawValue) }
        }
        .onChange(of: soundLevel) { _, _ in delegate.applyVolume(); delegate.sounds.play(.mew) }
        Divider()
        // AI Director: an AI decides what the stick figure does, says and draws, in real time
        Toggle("AI Director (Stick Figure)", isOn: $aiDirector)
        if aiDirector {
            Picker("AI", selection: $aiBackend) {
                ForEach(AIBackend.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Text("AI: \(brain.status)")
            Button("Talk to the Stick Figure…") { delegate.talkToStick() }
        }
        Divider()
        if let r = updater.available {
            Button("⬆︎ Update to \(r.version)…") { updater.promptToInstall(r) }
        }
        switch updater.state {
        case .checking: Text("Checking for updates…")
        case .downloading: Text("Downloading the update…")
        case .installing: Text("Installing the update…")
        default: Button("Check for Updates…") { Task { await updater.check(userInitiated: true) } }
        }
        Toggle("Check for Updates Automatically", isOn: Binding(get: { updater.automatic }, set: { updater.automatic = $0 }))
        Text("Version \(updater.currentVersion)")
        Divider()
        Button("Quit Agent Buddy") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

private let focusLog = Logger(subsystem: "com.hshamim.agentbuddy", category: "focus")

final class AppDelegate: NSObject, NSApplicationDelegate {
    let watcher = SessionWatcher()
    let interaction = Interaction()
    let brain = StickBrain()
    let sounds = SoundEngine()
    let updater = UpdateChecker()
    private var panel: NSPanel?
    private var bag = Set<AnyCancellable>()
    /// Keeps macOS App Nap from freezing the buddy while it sits in the background.
    private var noNap: NSObjectProtocol?
    private var lastSoundAt = Date.distantPast
    private var lastSoundFor: [Activity: Date] = [:]
    // tucking away to the screen edge
    private var savedOrigin: NSPoint?
    private var dockedByUser = false
    private var calmFor = 0            // seconds the buddy has been asleep and not under the mouse
    private var dockTimer: Timer?
    private var autoDock: Bool { UserDefaults.standard.object(forKey: "autoDock") as? Bool ?? true }
    /// Focus Mode: stay tucked away until something needs you (a question, a finished task, an alert).
    private var focusMode: Bool { UserDefaults.standard.bool(forKey: "focusMode") }
    private var lastAttention = Set<String>()

    private var soundMode: SoundEngine.Mode {
        SoundEngine.Mode(rawValue: UserDefaults.standard.string(forKey: "soundMode") ?? "") ?? .keyMoments
    }

    func applyVolume() {
        let level = SoundEngine.Level(rawValue: UserDefaults.standard.string(forKey: "soundLevel") ?? "") ?? .normal
        sounds.volume = level.volume
    }

    /// Plays the sound for a new activity, unless sounds are off or it would be too noisy.
    private func soundFor(_ a: Activity) {
        let mode = soundMode
        guard mode != .off else { return }
        let now = Date()
        if !watcher.isPreviewing {
            if mode == .keyMoments && !SoundEngine.isKeyMoment(a) { return }
            if now.timeIntervalSince(lastSoundAt) < 0.35 { return }                          // overall gap
            if let last = lastSoundFor[a], now.timeIntervalSince(last) < 4 { return }         // same sound repeating
        }
        lastSoundAt = now
        lastSoundFor[a] = now
        sounds.playEntering(a)
    }

    private func startSounds() {
        applyVolume()
        // a sound whenever any agent starts a new activity
        watcher.$agents
            .map { $0.mapValues(\.activity) }
            .removeDuplicates()
            .scan(([AgentID: Activity](), [AgentID: Activity]())) { ($0.1, $1) }
            .dropFirst()
            .sink { [weak self] old, new in
                for (agent, a) in new where old[agent] != a { self?.soundFor(a) }
            }
            .store(in: &bag)
        // "pip-pip" when the helper kitten shows up
        watcher.$agents
            .map { $0.values.contains { $0.helperActivity != nil } }
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] _ in
                guard let self, self.soundMode != .off else { return }
                self.sounds.play(.pipPip)
            }
            .store(in: &bag)
    }

    /// The AI Director follows every agent's steps, but only thinks while the stick figure is on screen.
    private func startBrain() {
        brain.onStage = { [weak self] in
            guard let self, let panel = self.panel else { return false }
            return panel.isVisible && !self.interaction.docked
                && UserDefaults.standard.string(forKey: "avatarStyle") == AvatarKind.stick.rawValue
        }
        brain.start(watcher: watcher)
        watcher.$agents
            .sink { [weak self] agents in self?.brain.agentsChanged(agents) }
            .store(in: &bag)
    }

    /// Type something to the stick figure; the AI answers in its speech balloon and acts it out.
    func talkToStick(_ target: AgentID? = nil) {
        let agent = target ?? watcher.displayedAgents.agents.first ?? watcher.lead
        let alert = NSAlert()
        alert.messageText = "Talk to \(watcher.displayName(agent))'s stick figure"
        alert.informativeText = "It answers in a speech balloon and acts it out."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = "Say hi, ask how it's going, tell it a joke…"
        alert.accessoryView = field
        alert.addButton(withTitle: "Say It")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        UserDefaults.standard.set(AvatarKind.stick.rawValue, forKey: "avatarStyle")
        showBuddy()
        brain.chat(text, agent: agent)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Developer helper: `AgentBuddy --render-previews <folder>` saves a PNG of every pose and quits.
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--export-sounds"), i + 1 < args.count {
            sounds.export(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if let i = args.firstIndex(of: "--render-gags"), i + 1 < args.count {
            renderGags(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if let i = args.firstIndex(of: "--render-clip"), i + 2 < args.count {
            renderClip(script: URL(fileURLWithPath: args[i + 1]), to: URL(fileURLWithPath: args[i + 2]))
            NSApp.terminate(nil)
            return
        }
        if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
            renderIcon(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if let i = args.firstIndex(of: "--render-previews"), i + 1 < args.count {
            renderPreviews(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if args.contains("--update-now") {
            Task { await updater.updateNow() }
            return
        }
        watcher.start()
        startSounds()
        startBrain()
        updater.start()
        noNap = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                                                      reason: "Agent Buddy shows live agent activity")
        // after sleep or screen lock, make sure the window catches up
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.watcher.refreshAfterWake() }
        }
        if args.contains("--print-menu") { // developer self-test: avatar hit-testing + right-click menu
            let delay = Double(ProcessInfo.processInfo.environment["PRINT_MENU_DELAY"] ?? "") ?? 2
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
                print("visible:", watcher.visibleAgents.map { "\(watcher.displayName($0)) [\(watcher.agents[$0]?.project ?? "")] \(watcher.agents[$0]?.activity.rawValue ?? "-")" })
                print("avatar frames:", interaction.frames.map { "\(watcher.displayName($0.key)): \(NSStringFromRect($0.value))" })
                for id in watcher.recentSessions {
                    print("link:", watcher.displayName(id), "->", watcher.deepLink(for: id)?.absoluteString ?? "none",
                          "| title:", watcher.title(for: id) ?? "-")
                }
                if ProcessInfo.processInfo.environment["SELFTEST_REST"] != nil {
                    watcher.debugRestAll(except: ProcessInfo.processInfo.environment["SELFTEST_ONE_BUSY"] != nil
                                         ? watcher.visibleAgents.last : nil)
                    RunLoop.main.run(until: Date().addingTimeInterval(0.6))
                    print("compact:", watcher.displayedAgents.agents.map { watcher.displayName($0) }, "hidden:", watcher.displayedAgents.hidden)
                    if let chip = interaction.chipFrame {
                        interaction.hover(CGPoint(x: chip.midX, y: chip.midY))
                        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
                        print("hovering chip:", interaction.hoveringChip)
                    }
                }
                if let path = ProcessInfo.processInfo.environment["SELFTEST_SNAPSHOT"] {
                    let r = ImageRenderer(content: BuddyView(watcher: watcher, interaction: interaction).background(Color(white: 0.8)))
                    r.scale = 2
                    if let img = r.nsImage, let tiff = img.tiffRepresentation,
                       let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: path))
                    }
                }
                if let f = interaction.frames.values.first {
                    let center = CGPoint(x: f.midX, y: f.midY)
                    print("agent at avatar center:", interaction.agent(at: center)?.name ?? "none")
                    print("agent at top-left corner:", interaction.agent(at: CGPoint(x: 2, y: 2))?.name ?? "none")
                    func dump(_ m: NSMenu, _ indent: String) {
                        for item in m.items {
                            print(indent + (item.isSeparatorItem ? "----" : item.title) + (item.state == .on ? "  ✓" : ""))
                            if let sub = item.submenu, indent.isEmpty { dump(sub, indent + "    ") }
                        }
                    }
                    dump(contextMenu(at: center), "")
                }
                NSApp.terminate(nil)
            }
        }
        if args.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.watcher.playDemo() }
        }

        let size = NSSize(width: BuddyView.size.width, height: BuddyView.size.height)
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovableByWindowBackground = false   // dragging is handled by the view (so clicks work too)
        panel.acceptsMouseMovedEvents = true
        panel.hidesOnDeactivate = false

        let host = DraggableHostingView(rootView: BuddyView(watcher: watcher, interaction: interaction, brain: brain))
        host.frame = NSRect(origin: .zero, size: size)
        host.onHover = { [weak self] p in self?.hovered(p) }
        host.canDrag = { [weak self] in self?.interaction.docked != true }
        host.onClick = { [weak self] p, count in self?.handleClick(at: p, count: count) }
        host.onRightClick = { [weak self] p in self?.contextMenu(at: p) }
        host.onScroll = { [weak self] p in self?.tickled(at: p) }
        host.onDragBegan = { [weak self] in self?.interaction.dragBegan() }
        host.onDragMoved = { [weak self] dx in self?.interaction.dragMoved(dx) }
        host.onDragEnded = { [weak self] in self?.dropped() }
        panel.contentView = host

        if panel.setFrameUsingName("AgentBuddyPanel") {
            // keep the saved bottom-right corner if the window size changed between versions
            let old = panel.frame
            panel.setFrame(NSRect(x: old.maxX - size.width, y: old.minY, width: size.width, height: size.height), display: false)
        } else {
            place(panel)
        }
        panel.setFrameAutosaveName("AgentBuddyPanel")
        panel.orderFrontRegardless()
        self.panel = panel
        startDocking()
        if let shot = ProcessInfo.processInfo.environment["SELFTEST_DOCK"] {
            // a timer, not a dispatch block, so window animations and delayed work keep running during the test
            Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.dockSelfTest(shot) }
                NSApp.terminate(nil)
            }
        }
    }

    /// Developer self-test (SELFTEST_DOCK=<png>): tuck away, snapshot, then rest the mouse on the tab.
    @MainActor private func dockSelfTest(_ shot: String) {
        guard let panel else { return }
        let before = panel.frame.origin
        dock(byUser: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        print("docked:", interaction.docked, "edge:", interaction.dockEdge == .trailing ? "right" : "left",
              "origin:", NSStringFromPoint(before), "->", NSStringFromPoint(panel.frame.origin),
              "screen maxX:", panel.screen?.visibleFrame.maxX ?? 0, "tab:", interaction.tabFrame.map(NSStringFromRect) ?? "none")
        let r = ImageRenderer(content: BuddyView(watcher: watcher, interaction: interaction).background(Color(white: 0.8)))
        r.scale = 2
        if let img = r.nsImage, let tiff = img.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: shot))
        }
        for _ in 0..<7 { updateDock() }
        print("stays tucked:", interaction.docked)
        if let tab = interaction.tabFrame {
            hovered(CGPoint(x: tab.midX, y: tab.midY))
            RunLoop.main.run(until: Date().addingTimeInterval(0.8))
            print("after hovering the tab: docked:", interaction.docked, "origin:", NSStringFromPoint(panel.frame.origin))
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // remember where the buddy really lives, not the tucked-away spot
        if interaction.docked, let o = savedOrigin { panel?.setFrameOrigin(o) }
    }

    // MARK: Tucking away

    private func startDocking() {
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.updateDock() }
        RunLoop.main.add(t, forMode: .common)
        dockTimer = t
        // a new task (or, unless you tucked it away yourself, any work) brings it back out
        watcher.$agents
            .map { $0.mapValues(\.activity) }
            .removeDuplicates()
            .scan(([AgentID: Activity](), [AgentID: Activity]())) { ($0.1, $1) }
            .dropFirst()
            .sink { [weak self] old, new in
                guard let self, self.interaction.docked, !self.focusMode else { return }
                let newTask = new.contains { id, a in a == .listening && old[id] != .listening }
                let working = new.contains { id, a in a.isBusy && old[id] != a }
                if newTask { self.dockedByUser = false }
                if newTask || (working && !self.dockedByUser) { self.undock() }
            }
            .store(in: &bag)
        watcher.$isPreviewing.filter { $0 }.sink { [weak self] _ in
            self?.dockedByUser = false
            self?.undock()
        }
        .store(in: &bag)
        // a sound for each new alert (questions and finished tasks already have their own)
        watcher.$agents
            .map { $0.compactMapValues(\.alert) }
            .removeDuplicates()
            .scan(([AgentID: FocusAlert](), [AgentID: FocusAlert]())) { ($0.1, $1) }
            .dropFirst()
            .sink { [weak self] old, new in
                guard let self, self.soundMode != .off,
                      let fresh = new.values.filter({ a in !old.values.contains(a) }).max(by: { $0.level.rank < $1.level.rank })
                else { return }
                self.sounds.play(fresh.level == .critical ? .boop : .pop)
                self.checkAttention()
            }
            .store(in: &bag)
    }

    /// Sessions that need you, with what for (a new entry means something new happened).
    private func attentionKeys() -> Set<String> {
        Set(watcher.visibleAgents.filter(watcher.needsAttention).map { id in
            let s = watcher.agents[id] ?? AgentState()
            let asking = s.activity == .asking ? s.since.timeIntervalSince1970 : 0
            return "\(id.id)|\(s.alert?.at.timeIntervalSince1970 ?? 0)|\(s.finishedAt?.timeIntervalSince1970 ?? 0)|\(asking)"
        })
    }

    /// Focus Mode: something new needs you, so come out (even if you tucked it away yourself).
    private func checkAttention() {
        let now = attentionKeys()
        defer { lastAttention = now }
        guard focusMode, interaction.docked, panel?.isVisible == true, !now.isSubset(of: lastAttention) else { return }
        focusLog.notice("focus: coming out (\(now.count) session(s) need you)")
        dockedByUser = false
        undock()
    }

    /// Every second: tuck away once everyone has been asleep (or you tucked it away) and the mouse is elsewhere.
    private func updateDock() {
        checkAttention()
        guard let panel, panel.isVisible, !interaction.docked else { return }
        let asleep = !watcher.isPreviewing && watcher.displayedAgents.agents.allSatisfy {
            (watcher.agents[$0]?.activity ?? .sleeping) == .sleeping
        }
        let hovering = interaction.hoverAgent != nil || interaction.hoveringChip
        // Focus Mode tucks away whenever nothing needs you; otherwise only once everyone is asleep
        let calm = focusMode ? lastAttention.isEmpty && !watcher.isPreviewing : autoDock && asleep
        let wants = (dockedByUser || calm) && !hovering
        calmFor = wants ? calmFor + 1 : min(calmFor, 0)
        if calmFor >= 5 { dock() }
    }

    private func hovered(_ p: CGPoint?) {
        let before = interaction.hoverAgent
        interaction.hover(p)
        if let a = interaction.hoverAgent, a != before { brain.noticeMouse(a, "hovered the mouse over it", react: false) }
        // the mouse left the buddy: you've seen what it wanted to show you
        if before != nil, interaction.hoverAgent == nil { watcher.acknowledge(watcher.displayedAgents.agents) }
        guard interaction.docked, interaction.hoveringTab else { return }
        // open when the mouse rests on the tab for a moment (not when it just passes by)
        let t = Timer(timeInterval: 0.25, repeats: false) { [weak self] _ in
            guard let self, self.interaction.docked, self.interaction.hoveringTab else { return }
            self.undock()
        }
        RunLoop.main.add(t, forMode: .common)
    }

    func dock(byUser: Bool = false) {
        if byUser { dockedByUser = true }
        guard let panel, !interaction.docked, let screen = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        savedOrigin = panel.frame.origin
        focusLog.notice("tucked away")
        let trailing = panel.frame.midX >= screen.midX
        interaction.dockEdge = trailing ? .trailing : .leading
        interaction.docked = true
        interaction.hover(nil)
        let x = trailing ? screen.maxX - panel.frame.width : screen.minX
        panel.setFrameOrigin(NSPoint(x: x, y: panel.frame.minY))
    }

    func undock() {
        guard let panel, interaction.docked else { return }
        if let o = savedOrigin { panel.setFrameOrigin(o) }
        savedOrigin = nil
        interaction.docked = false
        calmFor = -4     // a few extra seconds to reach it with the mouse
    }

    /// Developer helper: one picture per stick-figure gag, at a moment that shows it well.
    @MainActor private func renderGags(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for gag in Gag.allCases {
            let activity = Activity.allCases.first { Gag.options(for: $0).contains(gag) } ?? .working
            for (n, moment) in gag.previewMoments.enumerated() {
                let view = VStack(spacing: 2) {
                    Text("\(gag.rawValue) @\(String(format: "%.1f", moment))s").font(.system(size: 12, weight: .bold, design: .rounded))
                    StickScene(activity: activity, t: moment, forcedGag: gag,
                               message: ProcessInfo.processInfo.environment["PREVIEW_MESSAGE"] ?? "")
                        .frame(width: StickScene.canvas.width, height: StickScene.canvas.height)
                }
                .frame(width: 350, height: 275)
                .background(Color(white: 0.78))
                let r = ImageRenderer(content: view)
                r.scale = 2
                if let img = r.nsImage, let tiff = img.tiffRepresentation,
                   let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                    try? png.write(to: folder.appendingPathComponent("\(gag.rawValue)-\(n).png"))
                }
            }
        }
    }

    /// Developer helper: `AgentBuddy --render-clip <script.json> <folder>` films the stick figure and its bubble
    /// frame by frame (transparent PNGs) following a script: {"fps":30,"scale":4,"duration":10,
    /// "events":[{"t":0,"activity":"sleeping","detail":"…","project":"…","gag":"sleep","message":"…","bubble":true}]}.
    /// Optional: "hour" pins sun or moon; an event's "at" jumps into its gag at that second; "avatar", "bare".
    @MainActor private func renderClip(script: URL, to folder: URL) {
        struct Event: Decodable {
            let t: Double; let activity: String
            var detail: String?; var project: String?; var gag: String?; var message: String?; var bubble: Bool?; var fur: String?
            var avatar: String?; var bare: Bool?
            var at: Double?    // jump into the gag at this many seconds (for cutting to the middle of a long show)
        }
        struct Script: Decodable { var fps: Double?; var scale: CGFloat?; var preroll: Double?; var hour: Int?; let duration: Double; let events: [Event] }
        guard let data = try? Data(contentsOf: script), let s = try? JSONDecoder().decode(Script.self, from: data) else {
            print("can't read the clip script"); return
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        StickScene.hourOverride = s.hour
        let fps = s.fps ?? 30, events = s.events.sorted { $0.t < $1.t }
        let animator = StickAnimator()
        let cat3d = Cat3DController()
        var current = -1
        // frames before 0 (the preroll) are acted out but not saved, so the clip starts settled in its first pose
        for frame in -Int(((s.preroll ?? 1) * fps).rounded())..<Int((s.duration * fps).rounded()) {
            let t = Double(frame) / fps
            let i = events.lastIndex { $0.t <= max(t, 0) + 0.0001 } ?? 0
            let e = events[i]
            let activity = Activity(rawValue: e.activity) ?? .working
            if i != current {
                current = i
                if let g = e.gag.flatMap(Gag.init(rawValue:)) { StickAnimator.request = g }
            }
            let view = ZStack(alignment: .topLeading) {
                if e.bubble ?? true {
                    SpeechBubble(activity: activity, detail: e.detail ?? "", project: e.project ?? "")
                        .frame(width: 240)
                        .frame(width: 240, height: 136, alignment: .bottom)
                        .offset(x: 100)
                }
                let fur = CatColor(rawValue: e.fur ?? "") ?? .orange
                switch AvatarKind(rawValue: e.avatar ?? "") ?? .stick {
                case .stick:
                    if let at = e.at, let g = e.gag.flatMap(Gag.init(rawValue:)) {
                        // a fresh animator per frame: the pose is exactly the gag's pose at that moment
                        StickScene(activity: activity, t: at + (t - e.t), fur: fur, forcedGag: g, message: e.message ?? "", bare: e.bare ?? false)
                            .frame(width: StickScene.canvas.width, height: StickScene.canvas.height)
                            .offset(y: 80)
                    } else {
                    StickScene(activity: activity, t: 1000 + t, fur: fur, message: e.message ?? "", driver: animator, bare: e.bare ?? false)
                        .frame(width: StickScene.canvas.width, height: StickScene.canvas.height)
                        .offset(y: 80)
                    }
                case .cat3d:
                    let _ = { cat3d.fur = fur; cat3d.activity = activity }()
                    Image(nsImage: cat3d.snapshot(size: CGSize(width: 480, height: 380), t: 1000 + t)).resizable()
                        .frame(width: 240, height: 190).offset(x: 100, y: 140)
                case .cat:
                    CatScene(activity: activity, t: 1000 + t, fur: fur).frame(width: 240, height: 190).offset(x: 100, y: 140)
                case .robot:
                    Robot(activity: activity, t: 1000 + t, scale: 1).frame(width: 240, height: 190).offset(x: 100, y: 140)
                }
            }
            .frame(width: 340, height: 330, alignment: .topLeading)
            let r = ImageRenderer(content: view)
            r.scale = s.scale ?? 4
            r.isOpaque = false
            let cg = r.cgImage   // always draw, so the animator advances during the preroll too
            if frame >= 0, let cg,
               let dest = CGImageDestinationCreateWithURL(folder.appendingPathComponent(String(format: "f%05d.png", frame)) as CFURL,
                                                          "public.png" as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, cg, nil)
                CGImageDestinationFinalize(dest)
            }
        }
        print("rendered \(Int((s.duration * fps).rounded())) frames")
    }

    /// Developer helper: `AgentBuddy --render-icon <file.png>` draws the 1024 × 1024 app icon.
    @MainActor private func renderIcon(to file: URL) {
        let cat = Cat3DController()
        cat.fur = .orange
        cat.activity = .coding
        let still = cat.snapshot(size: CGSize(width: 900, height: 712), t: 1000.3)
        let icon = ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 1.0, green: 0.86, blue: 0.6), Color(red: 0.98, green: 0.6, blue: 0.36)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: 185, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 6)
                )
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 18, y: 10)
            Image(nsImage: still).resizable().scaledToFit()
                .frame(width: 800)
                .offset(y: 40)
                .mask(RoundedRectangle(cornerRadius: 185, style: .continuous).frame(width: 824, height: 824))
        }
        .frame(width: 1024, height: 1024)
        let r = ImageRenderer(content: icon)
        r.scale = 1
        if let img = r.nsImage, let tiff = img.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: file)
        }
    }

    @MainActor private func renderPreviews(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let all: [Activity] = [.sleeping, .idle, .listening, .thinking, .reading, .researching, .coding,
                               .running, .building, .testing, .planning, .delegating, .asking,
                               .explaining, .done, .oops, .working]
        // the Claude + Codex side-by-side layout (3D)
        var duoImages: [AgentKind: NSImage] = [:]
        for (agent, act, coat) in [(AgentKind.claude, Activity.coding, CatColor.orange), (.codex, .reading, .black)] {
            let c = Cat3DController()
            c.fur = coat
            c.activity = act
            duoImages[agent] = c.snapshot(size: CGSize(width: 374, height: 296), t: 1000.3 + (agent == .codex ? 2.3 : 0))
        }
        let duo = HStack(alignment: .bottom, spacing: 8) {
            ForEach([(AgentKind.claude, Activity.coding, CatColor.orange), (.codex, .reading, .black)], id: \.0) { agent, act, coat in
                VStack(alignment: .leading, spacing: 4) {
                    SpeechBubble(activity: act, detail: agent == .claude ? "CatView.swift" : "Reading SKILL.md",
                                 project: "AgentBuddy", agentName: agent.name).frame(width: 187)
                    Image(nsImage: duoImages[agent] ?? NSImage()).resizable()
                        .frame(width: 187, height: 148)
                }
            }
        }
        .frame(width: 500, height: 310, alignment: .bottomTrailing)
        .background(Color(white: 0.85))
        let dr = ImageRenderer(content: duo)
        dr.scale = 2
        if let img = dr.nsImage, let tiff = img.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: folder.appendingPathComponent("duo.png"))
        }
        let kind = AvatarKind(rawValue: ProcessInfo.processInfo.environment["PREVIEW_AVATAR"]
            ?? UserDefaults.standard.string(forKey: "avatarStyle") ?? "") ?? .cat3d
        let fur = CatColor(rawValue: UserDefaults.standard.string(forKey: "catColor") ?? "") ?? .orange
        let time = Double(ProcessInfo.processInfo.environment["PREVIEW_T"] ?? "") ?? 1000.3
        let cat3d = Cat3DController()
        cat3d.fur = fur
        for a in all {
            var still: NSImage?
            if kind == .cat3d {
                cat3d.activity = a
                still = cat3d.snapshot(size: CGSize(width: 480, height: 380), t: time)
            }
            let view = VStack(spacing: 4) {
                SpeechBubble(activity: a, detail: "Preview detail text", project: "AgentBuddy")
                if let still {
                    Image(nsImage: still).resizable().frame(width: 240, height: 190)
                } else {
                    AvatarView(kind: kind, activity: a, t: time, fur: fur).frame(width: 240, height: 190)
                }
            }
            .frame(width: 250, height: 300, alignment: .bottom)
            .background(Color(white: 0.85))
            let r = ImageRenderer(content: view)
            r.scale = 2
            if let img = r.nsImage, let tiff = img.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: folder.appendingPathComponent("\(a.rawValue).png"))
            }
        }
    }

    func toggleBuddy() {
        guard let panel else { return }
        if interaction.docked { dockedByUser = false; undock(); panel.orderFrontRegardless(); return }
        panel.isVisible ? panel.orderOut(nil) : panel.orderFrontRegardless()
    }

    func showBuddy() {
        dockedByUser = false
        undock()
        panel?.orderFrontRegardless()
    }

    func resetPosition() {
        guard let panel else { return }
        dockedByUser = false
        undock()
        savedOrigin = nil
        place(panel)
        panel.orderFrontRegardless()
    }

    // MARK: - Mouse

    /// Click pokes the avatar (it reacts); double-click opens that agent's app.
    private func handleClick(at p: CGPoint, count: Int) {
        if interaction.docked {
            if interaction.isOnTab(p) { dockedByUser = false; undock() }
            return
        }
        if let closing = interaction.closeTarget(at: p) {
            // the last character on stage tucks away instead of disappearing
            if watcher.displayedAgents.agents.count <= 1 { dock(byUser: true) } else { watcher.dismiss(closing) }
            return
        }
        if interaction.isOnChip(p) {
            if watcher.displayedAgents.hidden > 0 { watcher.showAll() } else { watcher.collapse() }
            return
        }
        guard let agent = interaction.poke(p) else { return }
        if count >= 2 {
            openSession(agent)
            return
        }
        let streak = interaction.pokeStreaks[agent] ?? 1
        brain.noticeMouse(agent, streak >= 4 ? "poked it over and over" : "poked it with a click", react: true)
        guard soundMode != .off else { return }
        switch UserDefaults.standard.string(forKey: "avatarStyle") ?? AvatarKind.cat3d.rawValue {
        case AvatarKind.stick.rawValue: sounds.play([.bonk, .bloop, .whoosh][Int(Date().timeIntervalSince1970 * 10) % 3])
        case AvatarKind.robot.rawValue: sounds.play(.pipPip)
        default: sounds.play(.mew)
        }
    }

    private var isStick: Bool { UserDefaults.standard.string(forKey: "avatarStyle") == AvatarKind.stick.rawValue }
    private var lastTickleSound = Date.distantPast

    /// Scrolling over a character tickles it (the stick figure giggles).
    private func tickled(at p: CGPoint) {
        guard let agent = interaction.tickle(p) else { return }
        brain.noticeMouse(agent, "tickled it by scrolling over it", react: true)
        guard isStick, soundMode != .off, Date().timeIntervalSince(lastTickleSound) > 1.2 else { return }
        lastTickleSound = Date()
        sounds.play(.boop)
    }

    /// Let go after dragging the window: a wild ride leaves the stick figure dizzy.
    private func dropped() {
        interaction.dragEnded()
        let hard = interaction.droppedHard
        for agent in watcher.displayedAgents.agents {
            brain.noticeMouse(agent, hard ? "shook its whole window around wildly" : "moved its window", react: hard)
        }
        guard isStick, soundMode != .off, interaction.droppedHard else { return }
        sounds.play(.bonk)
    }

    /// Opens that exact session (Claude desktop / ChatGPT-Codex), or just its app if there's no link.
    private func openSession(_ agent: AgentID) {
        if let link = watcher.deepLink(for: agent) {
            NSWorkspace.shared.open(link)
        } else {
            AppLauncher.open(AppLauncher.app(for: agent.kind))
        }
    }

    /// Right-click menu: open apps, open the agent's project, and the buddy's own settings.
    private func contextMenu(at p: CGPoint) -> NSMenu {
        let menu = NSMenu()
        calmFor = -10    // don't tuck away under an open menu
        let agent = interaction.agent(at: p) ?? watcher.lead
        let state = watcher.agents[agent] ?? AgentState()
        menu.addHeader("\(watcher.displayName(agent)) · \(state.activity.title)")
        if agent != .placeholder && agent != .demo {
            menu.addItem(ActionItem(watcher.deepLink(for: agent) != nil ? "Go to This Session" : "Open \(agent.name)",
                                    symbol: "arrow.up.forward.app") { [weak self] in self?.openSession(agent) })
            menu.addItem(ActionItem("Close This Character", symbol: "xmark.circle") { [weak self] in self?.watcher.dismiss(agent) })
        }
        if let alert = watcher.lastAlert(agent) {
            menu.addItem(.separator())
            menu.addHeader(alert.module != nil ? "\(alert.title) (\(alert.level.rawValue)): \(alert.detail)" : "\(alert.title): \(alert.detail)")
            if let file = alert.file, FileManager.default.fileExists(atPath: file) {
                let url = URL(fileURLWithPath: file)
                if let editor = AppLauncher.editors.first(where: AppLauncher.isInstalled) {
                    menu.addItem(ActionItem("Open \(url.lastPathComponent) in \(editor.title)", symbol: editor.symbol) {
                        AppLauncher.open(url, with: editor)
                    })
                } else {
                    menu.addItem(ActionItem("Open \(url.lastPathComponent)", symbol: "doc.text") { NSWorkspace.shared.open(url) })
                }
            }
            if let module = alert.module, let root = alert.project, alert.level != .quiet {
                menu.addItem(ActionItem("Don't Alert for \(module) Again", symbol: "bell.slash") { [weak self] in
                    ProjectMaps.shared.setLevel(.quiet, module: module, root: root)
                    self?.watcher.clearAlert(agent)
                })
            }
            menu.addItem(ActionItem("Got It", symbol: "checkmark") { [weak self] in self?.watcher.clearAlert(agent) })
        }
        let sessions = watcher.recentSessions
        if sessions.count > 1 {
            menu.addSubmenu("Sessions", symbol: "rectangle.stack") { sub in
                for id in sessions {
                    let st = watcher.agents[id] ?? AgentState()
                    let label = "\(id.name) · \(watcher.title(for: id) ?? st.project) — \(st.activity.title)"
                    sub.addItem(ActionItem(label, symbol: st.activity.symbol) { [weak self] in self?.openSession(id) })
                }
                sub.addItem(.separator())
                sub.addItem(ActionItem("Show All Characters", symbol: "rectangle.stack.badge.plus") { [weak self] in self?.watcher.showAll() })
            }
        }
        menu.addItem(ActionItem("Compact When All Done", checked: watcher.compactWhenIdle) { [weak self] in
            UserDefaults.standard.set(!(self?.watcher.compactWhenIdle ?? true), forKey: "compactWhenIdle")
            self?.watcher.objectWillChange.send()
        })
        menu.addItem(.separator())

        // apps
        var apps: [AppLauncher.App] = [AppLauncher.claude]
        if AppLauncher.url(AppLauncher.chatGPT) == AppLauncher.url(AppLauncher.codex) {
            apps.append(AppLauncher.App(title: "ChatGPT / Codex", ids: AppLauncher.codex.ids, symbol: AppLauncher.chatGPT.symbol))
        } else {
            apps += [AppLauncher.chatGPT, AppLauncher.codex]
        }
        for app in apps where AppLauncher.isInstalled(app) {
            menu.addItem(ActionItem("Open \(app.title)", symbol: app.symbol) { AppLauncher.open(app) })
        }

        // the agent's project folder
        if !state.cwd.isEmpty {
            let folder = URL(fileURLWithPath: state.cwd, isDirectory: true)
            menu.addItem(.separator())
            menu.addHeader("Project: \(folder.lastPathComponent)")
            menu.addItem(ActionItem("Show in Finder", symbol: "folder") { NSWorkspace.shared.open(folder) })
            for app in AppLauncher.editors + AppLauncher.terminals where AppLauncher.isInstalled(app) {
                menu.addItem(ActionItem("Open in \(app.title)", symbol: app.symbol) { AppLauncher.open(folder, with: app) })
            }
            menu.addItem(ActionItem("Copy Path", symbol: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(folder.path, forType: .string)
            })
            let root = ProjectMaps.shared.root(for: state.cwd)
            if ProjectMaps.shared.isProject(root) {
                menu.addItem(ActionItem("Edit Watch Rules…", symbol: "bell.badge") { ProjectMaps.shared.open(root: root) })
            }
        }

        // the buddy itself
        menu.addItem(.separator())
        let defaults = UserDefaults.standard
        if watcher.isPreviewing {
            menu.addItem(ActionItem("Back to Live", symbol: "dot.radiowaves.left.and.right") { [weak self] in self?.watcher.backToLive() })
        }
        menu.addItem(ActionItem("Play All Animations", symbol: "play.fill") { [weak self] in self?.watcher.playDemo() })
        menu.addSubmenu("Stick Shows", symbol: "figure.martial.arts") { sub in
            for show in Gag.shows {
                sub.addItem(ActionItem(show.showTitle) { [weak self] in
                    defaults.set(AvatarKind.stick.rawValue, forKey: "avatarStyle")
                    self?.watcher.showPose(.idle)
                    StickAnimator.request = show
                })
            }
        }
        menu.addSubmenu("Show Pose", symbol: "figure.wave") { sub in
            for a in Activity.allCases {
                sub.addItem(ActionItem(a.title, symbol: a.symbol) { [weak self] in self?.watcher.showPose(a) })
            }
        }
        let avatar = defaults.string(forKey: "avatarStyle") ?? AvatarKind.cat3d.rawValue
        menu.addSubmenu("Avatar", symbol: "person.crop.circle") { sub in
            for k in AvatarKind.allCases {
                sub.addItem(ActionItem(k.title, checked: k.rawValue == avatar) { defaults.set(k.rawValue, forKey: "avatarStyle") })
            }
        }
        if avatar == AvatarKind.stick.rawValue {
            let ai = brain.enabled
            if ai {
                menu.addItem(ActionItem("Talk to the Stick Figure…", symbol: "bubble.left.and.text.bubble.right") { [weak self] in
                    self?.talkToStick(agent)
                })
            }
            menu.addItem(ActionItem("AI Director", symbol: "sparkles", checked: ai) { defaults.set(!ai, forKey: "aiDirector") })
        }
        let coat = defaults.string(forKey: "catColor") ?? CatColor.orange.rawValue
        let size = defaults.string(forKey: "buddySize") ?? BuddySize.medium.rawValue
        menu.addSubmenu("Size", symbol: "arrow.up.left.and.arrow.down.right") { sub in
            for z in BuddySize.allCases {
                sub.addItem(ActionItem(z.title, checked: z.rawValue == size) { defaults.set(z.rawValue, forKey: "buddySize") })
            }
        }
        menu.addSubmenu("Cat Color", symbol: "paintpalette") { sub in
            for c in CatColor.allCases {
                sub.addItem(ActionItem(c.title, checked: c.rawValue == coat) { defaults.set(c.rawValue, forKey: "catColor") })
            }
        }
        let mode = soundMode
        menu.addSubmenu("Sounds", symbol: "speaker.wave.2") { sub in
            for m in SoundEngine.Mode.allCases {
                sub.addItem(ActionItem(m.title, checked: m == mode) { defaults.set(m.rawValue, forKey: "soundMode") })
            }
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem("Launch at Login", symbol: "power.circle", checked: LaunchAtLogin.isOn) {
            LaunchAtLogin.set(!LaunchAtLogin.isOn)
        })
        menu.addItem(ActionItem("Move to Corner", symbol: "arrow.down.right.square") { [weak self] in self?.resetPosition() })
        if let r = MainActor.assumeIsolated({ updater.available }) {
            menu.addItem(ActionItem("Update to \(r.version)…", symbol: "arrow.down.circle") { [weak self] in
                Task { @MainActor in self?.updater.promptToInstall(r) }
            })
        } else {
            menu.addItem(ActionItem("Check for Updates…", symbol: "arrow.triangle.2.circlepath") { [weak self] in
                Task { await self?.updater.check(userInitiated: true) }
            })
        }
        if !interaction.docked {
            menu.addItem(ActionItem("Tuck Away to the Edge", symbol: "sidebar.right") { [weak self] in self?.dock(byUser: true) })
        }
        menu.addItem(ActionItem("Tuck Away When Asleep", checked: autoDock) { [weak self] in
            guard let self else { return }
            UserDefaults.standard.set(!self.autoDock, forKey: "autoDock")
        })
        menu.addItem(ActionItem("Focus Mode: Only Show When Needed", symbol: "scope", checked: focusMode) { [weak self] in
            guard let self else { return }
            UserDefaults.standard.set(!self.focusMode, forKey: "focusMode")
        })
        menu.addItem(ActionItem("Hide Buddy", symbol: "eye.slash") { [weak self] in self?.toggleBuddy() })
        menu.addItem(ActionItem("Quit Agent Buddy", symbol: "power") { NSApp.terminate(nil) })
        return menu
    }

    private func place(_ panel: NSPanel) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 20, y: screen.minY + 20))
    }
}

/// Hosts the buddy: drag to move the window, click / double-click / right-click / hover to interact.
final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    var onHover: ((CGPoint?) -> Void)?
    var onClick: ((CGPoint, Int) -> Void)?
    var onRightClick: ((CGPoint) -> NSMenu?)?
    var onScroll: ((CGPoint) -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragMoved: ((CGFloat) -> Void)?
    var onDragEnded: (() -> Void)?
    var canDrag: () -> Bool = { true }
    private var tracking: NSTrackingArea?
    // the press being tracked: where the mouse and the window were, and the original event (for the click)
    private var press: (mouse: NSPoint, origin: NSPoint, event: NSEvent)?
    private var dragged = false
    private var lastWindowX: CGFloat = 0

    override var mouseDownCanMoveWindow: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    /// Event location in top-left-origin view coordinates (matches SwiftUI).
    private func point(_ e: NSEvent) -> CGPoint {
        let p = convert(e.locationInWindow, from: nil)
        return CGPoint(x: p.x, y: isFlipped ? p.y : bounds.height - p.y)
    }

    override func mouseMoved(with e: NSEvent) { onHover?(point(e)) }
    override func mouseExited(with e: NSEvent) { onHover?(nil) }

    // A press that moves drags the window, otherwise it's a click. Tracked with ordinary
    // dragged / up events (not a nested event loop) so the characters keep animating mid-drag.
    override func mouseDown(with e: NSEvent) {
        guard let window else { return }
        press = (NSEvent.mouseLocation, window.frame.origin, e)
        dragged = false
    }

    override func mouseDragged(with e: NSEvent) {
        guard let window, let press else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - press.mouse.x, dy = now.y - press.mouse.y
        guard dragged || (hypot(dx, dy) > 3 && canDrag()) else { return }
        if !dragged {
            dragged = true
            lastWindowX = window.frame.origin.x
            onDragBegan?()
        }
        window.setFrameOrigin(NSPoint(x: press.origin.x + dx, y: press.origin.y + dy))
        onDragMoved?(window.frame.origin.x - lastWindowX)
        lastWindowX = window.frame.origin.x
    }

    override func mouseUp(with e: NSEvent) {
        guard let press else { return }
        self.press = nil
        if dragged {
            dragged = false
            onDragEnded?()
        } else {
            onClick?(point(press.event), press.event.clickCount)
        }
    }

    override func scrollWheel(with e: NSEvent) {
        guard abs(e.scrollingDeltaX) + abs(e.scrollingDeltaY) > 0.5 else { return }
        onScroll?(point(e))
    }

    override func rightMouseDown(with e: NSEvent) {
        guard let menu = onRightClick?(point(e)) else { return }
        NSMenu.popUpContextMenu(menu, with: e, for: self)
    }
}
