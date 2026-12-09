import Foundation
import AppKit
#if canImport(FoundationModels)
import FoundationModels
#endif

// "AI Director": an AI watches what the agent is doing and what you do with the mouse, and decides
// in real time what the stick figure does next: which animation, its mood, a line in a speech balloon,
// a doodle on the paper, and how it will react to the next poke. You can also talk to it.
//
// It runs on Apple's on-device model when the Mac has Apple Intelligence (free, nothing leaves the Mac),
// otherwise on your installed Claude Code CLI (Haiku, on your own Claude login). It never sees code:
// only the agent's one-line status, the project name, your mouse actions and what you type to it.
// On by default; menu ▸ AI Director turns it off.

/// Which AI drives the stick figure.
enum AIBackend: String, CaseIterable, Identifiable {
    case auto, apple, claude
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: "Automatic"
        case .apple: "Apple Intelligence (on this Mac)"
        case .claude: "Claude Code (Haiku)"
        }
    }
}

enum StickMood: String, CaseIterable {
    case happy, excited, focused, worried, grumpy, sleepy, proud
}

/// Props the AI can draw on the paper.
enum StickDoodle: String, CaseIterable {
    case sign, heart, rainCloud, trophy, arrow, bug, rocket, question, checkmark, fire, flower
    /// Drawn floating over the figure's head; the others stand on the ground beside it.
    var floats: Bool { [.heart, .rainCloud, .question, .arrow].contains(self) }
}

/// One decision by the AI: what the stick figure does, feels, says and draws next.
struct StickDirection: Equatable {
    var id = UUID()
    var at = Date()
    var gag: Gag? = nil
    var mood: StickMood? = nil
    var line = ""
    var hold: Double = 6              // seconds the line stays up
    var doodle: StickDoodle? = nil
    var signText = ""
    var nextPoke: Gag? = nil          // how it reacts to the next click
    var thinking = false              // waiting for an answer to what you typed
}

extension Gag {
    /// What the animation looks like, for the AI.
    var hint: String {
        switch self {
        case .typing: "types calmly on a laptop"
        case .furiousTyping: "types furiously, steaming"
        case .working: "works at the desk"
        case .reading: "reads a book"
        case .magnifier: "searches with a magnifying glass"
        case .sprint: "sprints across the page"
        case .hamsterWheel: "runs in a hamster wheel"
        case .hammer: "hammers a nail in a hard hat"
        case .phone: "checks something on a phone"
        case .bugSwat: "chases a bug with a swatter"
        case .whiteboard: "ticks off a to-do list on a whiteboard"
        case .pacing: "paces back and forth, thinking"
        case .lightbulb: "scratches its head, then has an idea"
        case .meditate: "meditates, floating"
        case .planeThrow: "throws paper planes"
        case .megaphone: "shouts through a megaphone"
        case .waveAsk: "jumps and waves for attention"
        case .knockScreen: "walks up and knocks on the screen"
        case .explain: "explains, gesturing"
        case .startled: "jumps, startled"
        case .backflip: "does a backflip"
        case .moonwalk: "moonwalks"
        case .dab: "dabs"
        case .coffee: "sips coffee"
        case .juggle: "juggles"
        case .pushups: "does push-ups"
        case .dance: "dances"
        case .kickups: "does football kick-ups"
        case .dazed: "sits dazed"
        case .bananaSlip: "slips on a banana peel"
        case .tableFlip: "flips the table in rage"
        case .anvil: "gets flattened by an anvil"
        case .fight: "draws a friend and has a kung-fu fight (long show)"
        case .pingPong: "draws a friend and plays ping-pong (long show)"
        case .duet: "draws a friend and sings karaoke (long show)"
        case .escapeTop: "climbs out of the top of the paper (long show)"
        case .tearOut: "tears through the paper onto the screen (long show)"
        default: rawValue
        }
    }
}

enum BrainError: Error { case unavailable, failed }

/// Apple's on-device language model (macOS 26 with Apple Intelligence turned on).
enum AppleModel {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    static func ask(instructions: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt)
            return response.content
        }
        #endif
        throw BrainError.unavailable
    }
}

/// All its state is touched on the main thread only (the AI is asked off it, the answer comes back on it).
final class StickBrain: ObservableObject, @unchecked Sendable {
    /// The latest decision for each character.
    @Published private(set) var directions: [AgentID: StickDirection] = [:]
    /// Shown in the menu: which AI is in use.
    @Published private(set) var status = ""

    var enabled: Bool { UserDefaults.standard.object(forKey: "aiDirector") as? Bool ?? true }
    var backendSetting: AIBackend { AIBackend(rawValue: UserDefaults.standard.string(forKey: "aiBackend") ?? "") ?? .auto }
    /// Set by the app: true while the stick figure is actually on screen (not hidden or tucked away).
    var onStage: () -> Bool = { true }

    private weak var watcher: SessionWatcher?
    private var timer: Timer?
    private var claudePath: String?
    private var lookingForClaude = false
    private var lookedForClaude = Date.distantPast
    private let startedAt = Date()
    private let folder: URL

    private enum Kind: Equatable { case director, improv, mouse, chat(String) }
    private struct Job { var agent: AgentID; var kind: Kind; var created: Date }
    private var jobs: [AgentID: Job] = [:]      // the latest pending job per character
    private var busy = false                    // one question at a time
    private var lastCall: [AgentID: Date] = [:]
    private var calls: [Date] = []              // for the hourly cap
    private var failures = 0
    private var pausedUntil = Date.distantPast
    private var seen: [AgentID: String] = [:]   // activity + status line, to notice changes
    private var mouseLog: [AgentID: [(at: Date, what: String)]] = [:]
    private var lastLine: [AgentID: String] = [:]

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        // the Claude CLI runs in here; the session watcher ignores this folder's sessions
        folder = support.appendingPathComponent("AgentBuddy/StickBrain", isDirectory: true)
    }

    func start(watcher: SessionWatcher) {
        self.watcher = watcher
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        findClaude()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        updateStatus()
    }

    func direction(for agent: AgentID) -> StickDirection? { enabled ? directions[agent] : nil }

    // MARK: - What happens

    /// Called whenever the session watcher publishes: a new step of an agent is worth a decision.
    func agentsChanged(_ agents: [AgentID: AgentState]) {
        guard enabled else { return }
        for (id, st) in agents where id != .placeholder {
            let key = "\(st.activity)|\(st.detail)"
            guard seen[id] != key else { continue }
            let first = seen[id] == nil
            seen[id] = key
            if first || st.activity == .sleeping || st.activity == .listening { continue }
            if let pending = jobs[id], pending.kind != .improv { continue }   // keeps its place; the prompt uses the latest state
            jobs[id] = Job(agent: id, kind: .director, created: Date())
        }
    }

    /// Something you did with the mouse. `react`: worth a follow-up from the AI (otherwise just remembered).
    func noticeMouse(_ agent: AgentID, _ what: String, react: Bool) {
        guard enabled else { return }
        let now = Date()
        var log = (mouseLog[agent] ?? []).filter { now.timeIntervalSince($0.at) < 180 }
        if let last = log.last, last.what == what, now.timeIntervalSince(last.at) < 1 { return }
        log.append((at: now, what: what))
        mouseLog[agent] = Array(log.suffix(20))
        guard react else { return }
        if let pending = jobs[agent], pending.kind == .mouse || isChat(pending) { return }
        jobs[agent] = Job(agent: agent, kind: .mouse, created: now)
    }

    /// You typed something to the stick figure.
    func chat(_ text: String, agent: AgentID) {
        guard enabled else {
            say(agent, "My AI is switched off (menu ▸ AI Director).", hold: 6)
            return
        }
        var d = StickDirection()
        d.thinking = true
        directions[agent] = d
        jobs[agent] = Job(agent: agent, kind: .chat(String(text.prefix(300))), created: Date())
        pump()
    }

    private func say(_ agent: AgentID, _ line: String, hold: Double) {
        var d = StickDirection()
        d.line = line
        d.hold = hold
        directions[agent] = d
    }

    private func isChat(_ job: Job) -> Bool {
        if case .chat = job.kind { return true }
        return false
    }

    private func tick() {
        updateStatus()
        guard enabled else {
            if !directions.isEmpty { directions = [:] }
            jobs = [:]
            return
        }
        if claudePath == nil && !lookingForClaude && Date().timeIntervalSince(lookedForClaude) > 600 { findClaude() }
        // the thinking balloon never outlives a lost question
        for (id, d) in directions where d.thinking && Date().timeIntervalSince(d.at) > 90 && jobs[id] == nil {
            say(id, "Hmm… I lost my train of thought.", hold: 5)
        }
        guard let watcher, onStage() else { return }
        // on a break it improvises something every minute or so
        for id in watcher.displayedAgents.agents {
            guard let st = watcher.agents[id], [.idle, .done].contains(st.activity), jobs[id] == nil,
                  Date().timeIntervalSince(lastCall[id] ?? startedAt) > 75 else { continue }
            jobs[id] = Job(agent: id, kind: .improv, created: Date())
        }
        pump()
    }

    // MARK: - Asking the AI

    private var resolvedBackend: AIBackend? {
        switch backendSetting {
        case .apple: return AppleModel.isAvailable ? .apple : nil
        case .claude: return claudePath != nil ? .claude : nil
        case .auto: return AppleModel.isAvailable ? .apple : claudePath != nil ? .claude : nil
        }
    }

    private func pump() {
        guard !busy, enabled else { return }
        let now = Date()
        func since(_ d: Date?) -> Double { now.timeIntervalSince(d ?? startedAt) }
        let ready = jobs.values.filter { job in
            switch job.kind {
            case .chat: return true
            case .mouse: return now.timeIntervalSince(job.created) > 1.8 && since(lastCall[job.agent]) > 12
            case .director: return now.timeIntervalSince(job.created) > 1.5 && since(lastCall[job.agent]) > 20
            case .improv: return true
            }
        }
        guard let job = ready.first(where: isChat) ?? ready.min(by: { $0.created < $1.created }) else { return }
        let chat = isChat(job)
        if !chat {
            // the director stays quiet while nobody can see it, after repeated errors, and past the hourly cap
            guard now > pausedUntil, onStage() else { return }
            calls = calls.filter { now.timeIntervalSince($0) < 3600 }
            guard calls.count < (resolvedBackend == .claude ? 40 : 240) else { return }
        }
        guard let backend = resolvedBackend else {
            jobs[job.agent] = nil
            if chat { say(job.agent, "I can't think right now: no AI here yet (Apple Intelligence or Claude Code).", hold: 8) }
            return
        }
        jobs[job.agent] = nil
        busy = true
        lastCall[job.agent] = now
        calls.append(now)
        let prompt = buildPrompt(job)
        let claude = claudePath, folder = folder
        Task.detached(priority: .utility) { [weak self] in
            var text: String?
            do {
                text = try await Self.ask(backend, prompt: prompt, claude: claude, folder: folder)
            } catch {
                text = nil
            }
            let reply = text.flatMap { Self.parse($0) }
            DispatchQueue.main.async { self?.finish(job, reply: reply, failed: text == nil) }
        }
    }

    private func finish(_ job: Job, reply: Reply?, failed: Bool) {
        busy = false
        defer { pump() }
        if failed {
            failures += 1
            if failures >= 3 { pausedUntil = Date().addingTimeInterval(120); failures = 0 }
        } else {
            failures = 0
        }
        guard enabled else { return }
        let chat = isChat(job)
        guard let r = reply else {
            if chat { say(job.agent, "Hmm… I lost my train of thought.", hold: 5) }
            return
        }
        let activity = watcher?.agents[job.agent]?.activity ?? .idle
        var d = StickDirection()
        // only animations that still fit what the agent is doing now
        if let g = Gag(rawValue: r.animation ?? ""), Gag.directable(for: activity).contains(g) { d.gag = g }
        d.mood = StickMood(rawValue: r.mood ?? "")
        d.line = Self.clean(r.say, max: chat ? 120 : 48)
        d.hold = chat ? 4 + Double(d.line.count) * 0.06 : 6
        d.doodle = StickDoodle(rawValue: r.doodle ?? "")
        d.signText = Self.clean(r.sign, max: 14)
        if d.doodle == .sign && d.signText.isEmpty { d.doodle = nil }
        d.nextPoke = Self.pokeGag(r.nextPoke)
        directions[job.agent] = d
        if !d.line.isEmpty { lastLine[job.agent] = d.line }
    }

    private static let instructions = """
    You direct a tiny stick figure that lives on a notebook page in the corner of a programmer's screen. \
    It acts out what their AI coding agent is doing and reacts to the person's mouse. Decide what it does next.
    Reply with ONLY one JSON object and nothing else, like:
    {"animation":"none","mood":"happy","say":"Tests are running, fingers crossed!","doodle":"none","sign":"","nextPoke":"boing"}
    - animation: one of the allowed animations listed in the message, or "none" to keep the current one.
    - mood: happy, excited, focused, worried, grumpy, sleepy, proud, or none.
    - say: a short line for its speech balloon, at most 8 words (up to 20 words when answering the person). \
    Playful and kind, in character, no emoji, never quote code or file contents. "" to stay silent.
    - doodle: a prop it draws on the paper, only now and then: sign, heart, rainCloud, trophy, arrow, bug, rocket, \
    question, checkmark, fire, flower, or none.
    - sign: when doodle is sign, 1 to 3 words written on it; otherwise "".
    - nextPoke: how it reacts if the person clicks it next: fall, boing, spin, angry, highFive, or none.
    Keep it varied and surprising; never repeat its last line.
    """

    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE HH:mm"
        return f
    }()

    private func buildPrompt(_ job: Job) -> String {
        let now = Date()
        let st = watcher?.agents[job.agent] ?? AgentState()
        let name = watcher?.displayName(job.agent) ?? "Claude"
        let project = Self.clean(watcher?.title(for: job.agent) ?? st.project, max: 40)
        var lines = ["Agent: \(name)" + (project.isEmpty ? "" : ", project \"\(project)\"")]
        let mins = Int(now.timeIntervalSince(st.since) / 60)
        lines.append("Right now: \(st.activity.title), \"\(Self.clean(st.detail, max: 80))\" (for \(mins < 1 ? "under a minute" : "\(mins) min"))")
        lines.append("Local time: \(Self.clock.string(from: now))")
        let log = (mouseLog[job.agent] ?? []).filter { now.timeIntervalSince($0.at) < 180 }
        if let latest = log.last {
            var counts: [String: Int] = [:]
            for e in log { counts[e.what, default: 0] += 1 }
            let summary = counts.map { $0.value > 1 ? "\($0.key) (\($0.value) times)" : $0.key }.joined(separator: ", ")
            lines.append("The person's mouse in the last 3 minutes: \(summary). Most recently: \(latest.what).")
        }
        if let last = lastLine[job.agent] { lines.append("Its last line was: \"\(last)\"") }
        let allowed = Gag.directable(for: st.activity)
        lines.append("Allowed animations: " + (allowed.isEmpty ? "none (use \"none\")"
                                                : allowed.map { "\($0.rawValue) (\($0.hint))" }.joined(separator: "; ")))
        switch job.kind {
        case .director: lines.append("Event: the agent just moved on to this step. React to it.")
        case .improv: lines.append("Event: nothing new is happening. Improvise something fun to pass the time.")
        case .mouse: lines.append("Event: the person just did something with the mouse (most recent above). React to it, and pick nextPoke.")
        case .chat(let text): lines.append("Event: the person types to the stick figure: \"\(text)\". Answer them in \"say\", in character, up to 20 words.")
        }
        return lines.joined(separator: "\n")
    }

    private static func ask(_ backend: AIBackend, prompt: String, claude: String?, folder: URL) async throws -> String {
        if backend == .apple { return try await AppleModel.ask(instructions: instructions, prompt: prompt) }
        guard let claude else { throw BrainError.unavailable }
        return try runClaude(claude, input: instructions + "\n\n" + prompt, folder: folder)
    }

    struct Reply: Decodable {
        var animation: String?
        var mood: String?
        var say: String?
        var doodle: String?
        var sign: String?
        var nextPoke: String?
    }

    /// The first {...} in the answer (models like to wrap JSON in prose or code fences).
    static func parse(_ text: String) -> Reply? {
        guard let a = text.firstIndex(of: "{"), let b = text.lastIndex(of: "}"), a < b else { return nil }
        return try? JSONDecoder().decode(Reply.self, from: Data(String(text[a...b]).utf8))
    }

    static func clean(_ s: String?, max limit: Int) -> String {
        var t = (s ?? "").replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”`"))
        if t.lowercased() == "none" { return "" }
        return t.count > limit ? String(t.prefix(limit - 1)) + "…" : t
    }

    static func pokeGag(_ s: String?) -> Gag? {
        switch s ?? "" {
        case "fall": return .pokedFall
        case "boing": return .pokedBoing
        case "spin": return .pokedSpin
        case "angry": return .pokedAngry
        case "highFive": return .highFive
        default: return nil
        }
    }

    // MARK: - Claude Code CLI

    private func findClaude() {
        lookingForClaude = true
        lookedForClaude = Date()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let found = Self.locateClaude()
            DispatchQueue.main.async {
                self?.claudePath = found
                self?.lookingForClaude = false
                self?.updateStatus()
            }
        }
    }

    static func locateClaude() -> String? {
        let home = NSHomeDirectory(), fm = FileManager.default
        let spots = ["\(home)/.local/bin/claude", "\(home)/.claude/local/claude", "/opt/homebrew/bin/claude",
                     "/usr/local/bin/claude", "\(home)/.npm-global/bin/claude", "\(home)/.bun/bin/claude",
                     "\(home)/.volta/bin/claude"]
        if let hit = spots.first(where: { fm.isExecutableFile(atPath: $0) }) { return hit }
        // ask the login shell, so PATH set up in .zprofile / .zshrc (nvm and friends) counts
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-ilc", "command -v claude"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: killer)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: { $0.isNewline }).map { String($0) }
        guard let path = lines.last(where: { $0.hasPrefix("/") }), fm.isExecutableFile(atPath: path) else { return nil }
        return path
    }

    /// `claude -p` with Haiku: one answer, no tools, from a folder of its own.
    static func runClaude(_ path: String, input: String, folder: URL) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = ["-p", "--model", "haiku", "--max-turns", "1", "--output-format", "text"]
        p.currentDirectoryURL = folder
        var env = ProcessInfo.processInfo.environment
        env["CLAUDECODE"] = nil
        let home = NSHomeDirectory()
        let dirs = [(path as NSString).deletingLastPathComponent, "\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"]
        env["PATH"] = (dirs + [env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"]).joined(separator: ":")
        p.environment = env
        let stdin = Pipe(), stdout = Pipe()
        p.standardInput = stdin
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        try p.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try? stdin.fileHandleForWriting.close()
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 60, execute: killer)
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        guard p.terminationStatus == 0 else { throw BrainError.failed }
        return String(decoding: data, as: UTF8.self)
    }

    private func updateStatus() {
        let s: String
        if !enabled {
            s = "Off"
        } else if let b = resolvedBackend {
            s = (b == .apple ? "Apple Intelligence" : "Claude Code (Haiku)") + (Date() < pausedUntil ? ", resting after errors" : "")
        } else if lookingForClaude {
            s = "Looking for an AI…"
        } else {
            s = backendSetting == .apple ? "Apple Intelligence isn't available" : "No AI found"
        }
        if status != s { status = s }
    }
}
