import SwiftUI
import AppKit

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
    @AppStorage("avatar") private var avatar = AvatarKind.cat.rawValue
    @AppStorage("catColor") private var catColor = CatColor.orange.rawValue

    var body: some View {
        Text("\(watcher.activity.title): \(watcher.detail)")
        if !watcher.project.isEmpty { Text("Project: \(watcher.project)") }
        Divider()
        if watcher.isPreviewing {
            Button("● Back to Live") { watcher.backToLive() }
        }
        Button("▶ Play All Animations") { delegate.showBuddy(); watcher.playDemo() }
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
        Button("Quit Agent Buddy") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let watcher = SessionWatcher()
    private var panel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Developer helper: `AgentBuddy --render-previews <folder>` saves a PNG of every pose and quits.
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-previews"), i + 1 < args.count {
            renderPreviews(to: URL(fileURLWithPath: args[i + 1]))
            NSApp.terminate(nil)
            return
        }
        watcher.start()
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

        if !panel.setFrameUsingName("AgentBuddyPanel") { place(panel) }
        panel.setFrameAutosaveName("AgentBuddyPanel")
        panel.orderFrontRegardless()
        self.panel = panel
    }

    @MainActor private func renderPreviews(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let all: [Activity] = [.sleeping, .idle, .listening, .thinking, .reading, .researching, .coding,
                               .running, .building, .testing, .planning, .delegating, .asking,
                               .explaining, .done, .oops, .working]
        let kind = AvatarKind(rawValue: UserDefaults.standard.string(forKey: "avatar") ?? "") ?? .cat
        let fur = CatColor(rawValue: UserDefaults.standard.string(forKey: "catColor") ?? "") ?? .orange
        let time = Double(ProcessInfo.processInfo.environment["PREVIEW_T"] ?? "") ?? 1000.3
        for a in all {
            let view = VStack(spacing: 4) {
                SpeechBubble(activity: a, detail: "Preview detail text", project: "AgentBuddy")
                AvatarView(kind: kind, activity: a, t: time, fur: fur).frame(width: 240, height: 190)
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
