import AppKit
import Security
import os

/// Checks GitHub for a newer release (at launch and every 6 hours) and installs it in place:
/// download the DMG → copy the app out of it → verify it → swap it in → relaunch.
@MainActor
final class UpdateChecker: ObservableObject {
    struct Release: Equatable {
        let version: String
        let notes: String
        let page: URL
        let dmg: URL?
    }

    enum State: Equatable {
        case idle, checking, upToDate, available(Release), downloading, installing, failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var lastChecked: Date?

    static let repo = ProcessInfo.processInfo.environment["AGENTBUDDY_UPDATE_REPO"] ?? "shamim0902/agent-buddy"
    static let interval: TimeInterval = 6 * 3600
    private let defaults = UserDefaults.standard
    private let log = Logger(subsystem: "com.hshamim.agentbuddy", category: "update")
    private var timer: Timer?

    nonisolated init() {}

    /// Check every 6 hours by itself (menu: "Check for Updates Automatically").
    var automatic: Bool {
        get { defaults.object(forKey: "autoCheckUpdates") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "autoCheckUpdates"); objectWillChange.send() }
    }

    var currentVersion: String {
        ProcessInfo.processInfo.environment["AGENTBUDDY_FAKE_VERSION"]
            ?? Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    var available: Release? {
        if case .available(let r) = state { return r }
        return nil
    }

    var isBusy: Bool { [.checking, .downloading, .installing].contains(state) }

    // MARK: Schedule

    func start() {
        lastChecked = defaults.object(forKey: "lastUpdateCheck") as? Date
        // shortly after launch, then look every 30 minutes whether 6 hours have passed (survives sleep)
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.checkIfDue(atLaunch: true) }
        let t = Timer(timeInterval: 30 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkIfDue(atLaunch: false) }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func checkIfDue(atLaunch: Bool) {
        guard automatic, !isBusy else { return }
        if !atLaunch, let last = lastChecked, Date().timeIntervalSince(last) < Self.interval { return }
        Task { await check(userInitiated: false) }
    }

    // MARK: Check

    func check(userInitiated: Bool) async {
        guard !isBusy else { return }
        state = .checking
        do {
            let r = try await fetchLatest()
            lastChecked = Date()
            defaults.set(lastChecked, forKey: "lastUpdateCheck")
            if Self.isNewer(r.version, than: currentVersion) {
                state = .available(r)
                log.notice("update \(r.version, privacy: .public) available (have \(self.currentVersion, privacy: .public))")
                if userInitiated || shouldRemind(about: r.version) { promptToInstall(r) }
            } else {
                state = .upToDate
                if userInitiated {
                    alert("You're up to date", "Agent Buddy \(currentVersion) is the newest version.")
                }
            }
        } catch {
            state = .failed(error.localizedDescription)
            log.notice("update check failed: \(error.localizedDescription, privacy: .public)")
            if userInitiated { alert("Couldn't check for updates", error.localizedDescription) }
        }
    }

    /// Automatic checks remind at most once per 6 hours per version, and never for a skipped version.
    private func shouldRemind(about version: String) -> Bool {
        if defaults.string(forKey: "skippedUpdateVersion") == version { return false }
        if defaults.string(forKey: "remindedUpdateVersion") == version,
           let at = defaults.object(forKey: "remindedUpdateAt") as? Date,
           Date().timeIntervalSince(at) < Self.interval - 60 { return false }
        return true
    }

    private func fetchLatest() async throws -> Release {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("AgentBuddy-Updater", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw UpdateError(code == 404 ? "No releases published yet."
                              : code == 403 ? "GitHub is busy (rate limit). Try again in a while."
                              : "GitHub answered \(code).")
        }
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        struct Rel: Decodable { let tag_name: String; let body: String?; let html_url: URL; let assets: [Asset] }
        let rel = try JSONDecoder().decode(Rel.self, from: data)
        let dmg = rel.assets.first { $0.name == "AgentBuddy.dmg" } ?? rel.assets.first { $0.name.hasSuffix(".dmg") }
        return Release(version: rel.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV")),
                       notes: rel.body ?? "", page: rel.html_url, dmg: dmg?.browser_download_url)
    }

    /// "1.10" > "1.9", "v2" > "1.9.9".
    static func isNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int] {
            s.trimmingCharacters(in: CharacterSet(charactersIn: "vV")).split(separator: ".")
                .map { Int($0.prefix { $0.isNumber }) ?? 0 }
        }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    // MARK: Ask

    func promptToInstall(_ r: Release) {
        defaults.set(r.version, forKey: "remindedUpdateVersion")
        defaults.set(Date(), forKey: "remindedUpdateAt")
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "Agent Buddy \(r.version) is available"
        var notes = r.notes.replacingOccurrences(of: "```", with: "").replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if notes.count > 600 { notes = String(notes.prefix(600)) + "…" }
        a.informativeText = "You have \(currentVersion).\(notes.isEmpty ? "" : "\n\n" + notes)"
        a.addButton(withTitle: "Install and Relaunch")
        a.addButton(withTitle: "Later")
        a.addButton(withTitle: "Skip This Version")
        a.addButton(withTitle: "Release Notes")
        switch a.runModal() {
        case .alertFirstButtonReturn: Task { await install(r, interactive: true) }
        case .alertThirdButtonReturn: defaults.set(r.version, forKey: "skippedUpdateVersion")
        case NSApplication.ModalResponse(rawValue: NSApplication.ModalResponse.alertThirdButtonReturn.rawValue + 1):
            NSWorkspace.shared.open(r.page)
        default: break
        }
    }

    // MARK: Install

    /// Downloads the release and replaces this app with it, then relaunches.
    /// If this copy can't be replaced (no write access), the DMG is opened in the browser instead.
    func install(_ r: Release, interactive: Bool) async {
        guard let dmg = r.dmg else { NSWorkspace.shared.open(r.page); return }
        let app = Bundle.main.bundleURL
        let folder = app.deletingLastPathComponent()
        let fm = FileManager.default
        guard fm.isWritableFile(atPath: folder.path), fm.isWritableFile(atPath: app.path) else {
            NSWorkspace.shared.open(dmg)
            if interactive {
                alert("Downloading in your browser",
                      "Agent Buddy can't replace itself in \(folder.path). Open the downloaded AgentBuddy.dmg and drag the app into Applications.")
            }
            return
        }
        state = .downloading
        do {
            let (file, resp) = try await URLSession.shared.download(from: dmg)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError("The download failed.") }
            state = .installing
            let staged = try await Task.detached { try Self.stage(dmg: file, into: folder) }.value
            do {
                try verify(staged, expecting: r.version)
            } catch {
                try? fm.removeItem(at: staged)
                throw error
            }
            log.notice("installing \(r.version, privacy: .public) over \(app.path, privacy: .public)")
            relaunch(replacing: app, with: staged)
        } catch {
            state = .available(r)
            log.notice("update install failed: \(error.localizedDescription, privacy: .public)")
            if interactive { alert("Couldn't install the update", error.localizedDescription) }
        }
    }

    /// Mounts the DMG and copies the app next to the current one (same volume, so the swap is a rename).
    nonisolated private static func stage(dmg: URL, into folder: URL) throws -> URL {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("AgentBuddyUpdate-\(UUID().uuidString)")
        let mount = work.appendingPathComponent("mnt")
        try fm.createDirectory(at: mount, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }
        let image = work.appendingPathComponent("AgentBuddy.dmg")
        try fm.moveItem(at: dmg, to: image)
        try run("/usr/bin/hdiutil", ["attach", image.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path, "-quiet"])
        defer { _ = try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force", "-quiet"]) }
        guard let name = try fm.contentsOfDirectory(atPath: mount.path).first(where: { $0.hasSuffix(".app") }) else {
            throw UpdateError("The download doesn't contain the app.")
        }
        let staged = folder.appendingPathComponent(".AgentBuddy-update-\(UUID().uuidString).app")
        try run("/usr/bin/ditto", [mount.appendingPathComponent(name).path, staged.path])
        return staged
    }

    /// Same app, the expected version, a valid signature, and (if this copy is Developer ID signed) the same team.
    private func verify(_ staged: URL, expecting version: String) throws {
        guard let b = Bundle(url: staged), b.bundleIdentifier == Bundle.main.bundleIdentifier else {
            throw UpdateError("The download isn't Agent Buddy.")
        }
        let v = b.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        guard !Self.isNewer(version, than: v) else { throw UpdateError("The download is version \(v), expected \(version).") }
        do { try Self.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", staged.path]) }
        catch { throw UpdateError("The download's code signature is invalid.") }
        if let mine = Self.teamID(Bundle.main.bundleURL), Self.teamID(staged) != mine {
            throw UpdateError("The download is signed by someone else.")
        }
    }

    nonisolated private static func teamID(_ url: URL) -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return nil }
        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// A tiny script waits for this app to quit, swaps the bundles (rolling back on failure) and opens the new one.
    private func relaunch(replacing app: URL, with staged: URL) {
        let script = """
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        backup="$2.old-$$"
        if mv "$2" "$backup" && mv "$3" "$2"; then rm -rf "$backup"; else [ -e "$backup" ] && mv "$backup" "$2"; rm -rf "$3"; fi
        open "$2"
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), app.path, staged.path]
        do {
            try p.run()
            NSApp.terminate(nil)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: Command line: `AgentBuddy --update-now` checks and installs without asking.

    func updateNow() async {
        do {
            let r = try await fetchLatest()
            guard Self.isNewer(r.version, than: currentVersion) else {
                print("Agent Buddy \(currentVersion) is up to date (latest \(r.version)).")
                NSApp.terminate(nil)
                return
            }
            print("Updating \(currentVersion) → \(r.version)…")
            await install(r, interactive: false)
            print("Update failed.")
        } catch {
            print("Update check failed:", error.localizedDescription)
        }
        NSApp.terminate(nil)
    }

    // MARK: Helpers

    private func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    @discardableResult
    nonisolated private static func run(_ tool: String, _ args: [String]) throws -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw UpdateError("\(URL(fileURLWithPath: tool).lastPathComponent) failed (\(p.terminationStatus)).")
        }
        return p.terminationStatus
    }
}

struct UpdateError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
