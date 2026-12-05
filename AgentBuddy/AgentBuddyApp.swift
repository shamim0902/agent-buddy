import SwiftUI
import AppKit
import Combine

@main
struct AgentBuddyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(watcher: delegate.watcher, delegate: delegate)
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
    let delegate: AppDelegate
    @AppStorage("avatarStyle") private var avatar = AvatarKind.cat3d.rawValue
    @AppStorage("catColor") private var catColor = CatColor.orange.rawValue
    @AppStorage("soundMode") private var soundMode = SoundEngine.Mode.keyMoments.rawValue
    @AppStorage("soundLevel") private var soundLevel = SoundEngine.Level.normal.rawValue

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
        Divider()
        Picker("Avatar", selection: $avatar) {
            ForEach(AvatarKind.allCases) { Text($0.title).tag($0.rawValue) }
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
        Button("Quit Agent Buddy") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let watcher = SessionWatcher()
    let sounds = SoundEngine()
    private var panel: NSPanel?
    private var bag = Set<AnyCancellable>()
    /// Keeps macOS App Nap from freezing the buddy while it sits in the background.
    private var noNap: NSObjectProtocol?
    private var lastSoundAt = Date.distantPast
    private var lastSoundFor: [Activity: Date] = [:]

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
            .scan(([AgentKind: Activity](), [AgentKind: Activity]())) { ($0.1, $1) }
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
        if let i = args.firstIndex(of: "--render-previews"), i + 1 < args.count {
            renderPreviews(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        watcher.start()
        startSounds()
        noNap = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                                                      reason: "Agent Buddy shows live agent activity")
        // after sleep or screen lock, make sure the window catches up
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.watcher.refreshAfterWake() }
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
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false

        let host = DraggableHostingView(rootView: BuddyView(watcher: watcher))
        host.frame = NSRect(origin: .zero, size: size)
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
    }

    /// Developer helper: one picture per stick-figure gag, at a moment that shows it well.
    @MainActor private func renderGags(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for gag in Gag.allCases {
            let activity = Activity.allCases.first { Gag.options(for: $0).contains(gag) } ?? .working
            for (n, moment) in gag.previewMoments.enumerated() {
                let view = VStack(spacing: 2) {
                    Text("\(gag.rawValue) @\(String(format: "%.1f", moment))s").font(.system(size: 12, weight: .bold, design: .rounded))
                    StickScene(activity: activity, t: moment, forcedGag: gag)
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
        panel.isVisible ? panel.orderOut(nil) : panel.orderFrontRegardless()
    }

    func showBuddy() {
        panel?.orderFrontRegardless()
    }

    func resetPosition() {
        guard let panel else { return }
        place(panel)
        panel.orderFrontRegardless()
    }

    private func place(_ panel: NSPanel) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 20, y: screen.minY + 20))
    }
}

/// Lets you drag the buddy anywhere by grabbing it.
final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { true }
}
