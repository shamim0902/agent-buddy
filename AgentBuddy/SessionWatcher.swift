import Foundation
import Combine
import os

private let log = Logger(subsystem: "com.hshamim.agentbuddy", category: "watcher")

/// The coding agents Agent Buddy can follow.
enum AgentKind: String, CaseIterable, Identifiable {
    case claude, codex
    var id: String { rawValue }
    var name: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        }
    }
}

/// One running agent session (each Claude Code / Codex session gets its own character).
struct AgentID: Hashable, Identifiable {
    let kind: AgentKind
    let session: String
    var id: String { kind.rawValue + ":" + session }
    var name: String { kind.name }

    static let demo = AgentID(kind: .claude, session: "demo")
    static let placeholder = AgentID(kind: .claude, session: "waiting")
}

/// What one agent is doing right now.
struct AgentState: Equatable {
    var firstSeen = Date()              // keeps the characters in a stable order
    var events = 0                      // sessions with only a ping or two are not shown
    var activity: Activity = .sleeping
    var detail = "Waiting for a task…"
    var project = ""
    var cwd = ""                        // full path of the project folder
    var message = ""                    // start of the newest message you sent
    var since = Date()                  // when `activity` started
    var lastEvent = Date.distantPast    // last real event from the logs
    var helperActivity: Activity?       // a sub-agent's activity, shown as a helper kitten
    var helperDetail = ""
    var helperLastSeen = Date.distantPast
    var alert: FocusAlert?              // the latest thing worth a look (Focus Mode)
    var heldAlert: FocusAlert?          // put aside while a tool call waits for your OK
    var finishedAt: Date?               // finished and waiting for you since
    var acknowledged = Date.distantPast // you looked at the buddy (moved the mouse off it) at
}

/// Follows the session logs of Claude Code (~/.claude/projects/**.jsonl) and
/// Codex (~/.codex/sessions/YYYY/MM/DD/*.jsonl) and publishes what each agent is doing.
/// Read-only: it never changes any setting of either tool.
final class SessionWatcher: ObservableObject {
    @Published private(set) var agents: [AgentID: AgentState] = [:]
    /// True while showing the demo or a chosen pose instead of live activity.
    @Published private(set) var isPreviewing = false
    /// Characters you closed, and when (they come back on new activity).
    @Published private(set) var dismissed: [AgentID: Date] = [:]
    /// You expanded the compact view; reset when work starts again.
    @Published private(set) var showAllWhenIdle = false
    /// Claude desktop's own record of each Code session, by Claude Code session id.
    @Published private(set) var desktopSessions: [String: (local: String, title: String)] = [:]
    private var lastDesktopScan = Date.distantPast

    var compactWhenIdle: Bool { UserDefaults.standard.object(forKey: "compactWhenIdle") as? Bool ?? true }
    private var demoTimer: Timer?

    /// The agent that acted most recently (used for the menu bar).
    var lead: AgentID {
        agents.max { $0.value.lastEvent < $1.value.lastEvent }?.key ?? .placeholder
    }
    var activity: Activity { agents[lead]?.activity ?? .sleeping }
    var detail: String { agents[lead]?.detail ?? "" }
    var project: String { agents[lead]?.project ?? "" }

    /// Characters to draw: sessions active in the last 10 minutes (up to 4), oldest first.
    var visibleAgents: [AgentID] {
        if isPreviewing { return [.demo] }
        let now = Date()
        let recent = agents
            .filter { $0.key != .demo && $0.value.events >= 3 && now.timeIntervalSince($0.value.lastEvent) < 10 * 60 }
            .filter { entry in dismissed[entry.key].map { entry.value.lastEvent > $0 } ?? true }
            .sorted { $0.value.lastEvent > $1.value.lastEvent }
            .prefix(4)
            .sorted { $0.value.firstSeen < $1.value.firstSeen }
            .map(\.key)
        return recent.isEmpty ? [lead] : recent
    }

    /// A session is on stage while it's working, and for a few seconds after it finishes (to celebrate).
    func isActive(_ id: AgentID) -> Bool {
        guard let s = agents[id] else { return false }
        return s.activity.isBusy || s.activity == .done || needsAttention(id)
    }

    // MARK: - Attention (Focus Mode)

    static let finishedDetail = "Finished — your turn"

    /// Something about this session you haven't looked at yet: a question, a finished task, or an alert.
    func needsAttention(_ id: AgentID) -> Bool {
        guard id != .demo, !isPreviewing, let s = agents[id] else { return false }
        if let a = s.alert, a.at > s.acknowledged { return true }
        if s.activity == .asking, s.since > s.acknowledged { return true }
        if let f = s.finishedAt, f > s.acknowledged, Date().timeIntervalSince(f) < 600 { return true }
        return false
    }

    /// What the bubble shows as the reason to look, if anything.
    func visibleAlert(_ id: AgentID) -> FocusAlert? {
        guard id != .demo, let s = agents[id] else { return nil }
        if let a = s.alert, a.at > s.acknowledged { return a }
        if let f = s.finishedAt, f > s.acknowledged, s.activity != .done, Date().timeIntervalSince(f) < 600 {
            return FocusAlert(kind: .yourTurn, level: .watch, title: "Finished", detail: "your turn", at: f)
        }
        return nil
    }

    /// The latest alert, even after you looked (for the right-click menu).
    func lastAlert(_ id: AgentID) -> FocusAlert? { agents[id]?.alert }

    /// You looked: these sessions stop asking for attention until something new happens.
    func acknowledge(_ ids: [AgentID]) {
        let now = Date()
        for id in ids where needsAttention(id) { agents[id]?.acknowledged = now }
    }

    func clearAlert(_ id: AgentID) { agents[id]?.alert = nil; agents[id]?.heldAlert = nil }

    private func raise(_ id: AgentID, _ alert: FocusAlert) {
        guard var s = agents[id] else { return }
        // a fresh, unseen critical alert isn't replaced by a lesser one
        if let old = s.alert, old.at > s.acknowledged, old.level.rank > alert.level.rank { return }
        if alert.kind == .permission, let old = s.alert, old.kind != .permission { s.heldAlert = old }
        s.alert = alert
        agents[id] = s
        log.notice("\(id.kind.rawValue, privacy: .public) alert=\(alert.kind.rawValue, privacy: .public) level=\(alert.level.rawValue, privacy: .public) \(alert.title, privacy: .public): \(alert.detail, privacy: .public)")
    }

    private func resolve(_ id: AgentID, toolID: String) {
        guard var s = agents[id], s.alert?.toolID == toolID else { return }
        // the waiting is over: back to what it showed before
        s.alert = s.heldAlert
        s.heldAlert = nil
        agents[id] = s
    }

    /// What is actually drawn: only the sessions that are working (resting ones are tucked behind
    /// the "+N" chip); if none is working, just the most recent one. "Show all" shows everyone.
    var displayedAgents: (agents: [AgentID], hidden: Int) {
        let all = visibleAgents
        guard compactWhenIdle, !showAllWhenIdle, !isPreviewing, all.count > 1 else { return (all, 0) }
        let active = all.filter(isActive)
        if !active.isEmpty { return (active, all.count - active.count) }
        let newest = all.max { (agents[$0]?.lastEvent ?? .distantPast) < (agents[$1]?.lastEvent ?? .distantPast) } ?? all[0]
        return ([newest], all.count - 1)
    }

    /// Recent sessions for the menu (including closed ones), newest first.
    var recentSessions: [AgentID] {
        let now = Date()
        return agents.filter { $0.key != .demo && $0.value.events >= 3 && now.timeIntervalSince($0.value.lastEvent) < 3600 }
            .sorted { $0.value.lastEvent > $1.value.lastEvent }.map(\.key)
    }

    func title(for id: AgentID) -> String? {
        guard id.kind == .claude, let t = desktopSessions[id.session]?.title, !t.isEmpty else { return nil }
        return t
    }

    /// A link that opens this exact session in its app.
    func deepLink(for id: AgentID) -> URL? {
        switch id.kind {
        case .claude:
            guard let local = desktopSessions[id.session]?.local else { return nil }
            return URL(string: "claude://code/continue?session=\(local)")
        case .codex:
            let thread = String(id.session.suffix(36))  // rollout-<time>-<thread id>
            guard thread.count == 36, thread.filter({ $0 == "-" }).count == 4 else { return nil }
            return URL(string: "codex://threads/\(thread)")
        }
    }

    func dismiss(_ id: AgentID) { dismissed[id] = Date() }

    func showAll() {
        showAllWhenIdle = true
        dismissed.removeAll()
    }

    func collapse() { showAllWhenIdle = false }

    /// Developer self-test only: pretend every session has finished.
    func debugRestAll(except busy: AgentID? = nil) {
        for (id, var st) in agents {
            if id == busy { st.activity = .building; st.detail = "Running the tests" }
            else { st.activity = .idle; st.detail = "Waiting for the next task" }
            agents[id] = st
        }
    }

    /// "Claude", "Claude 2", "Codex", ... in the order the characters are shown.
    func displayName(_ id: AgentID) -> String {
        let same = visibleAgents.filter { $0.kind == id.kind }
        guard same.count > 1, let i = same.firstIndex(of: id) else { return id.name }
        return i == 0 ? id.name : "\(id.name) \(i + 1)"
    }

    private struct FileState {
        var offset: UInt64
        var partial = Data()
        let agent: AgentKind
        let isSubagent: Bool
        let session: String
        var project: String?
    }

    private let home = FileManager.default.homeDirectoryForCurrentUser
    // AGENTBUDDY_CLAUDE_ROOT / AGENTBUDDY_CODEX_ROOT let tests point the watcher at other folders.
    private var claudeRoot: URL {
        ProcessInfo.processInfo.environment["AGENTBUDDY_CLAUDE_ROOT"].map { URL(fileURLWithPath: $0) }
            ?? home.appendingPathComponent(".claude/projects", isDirectory: true)
    }
    private var codexRoot: URL {
        ProcessInfo.processInfo.environment["AGENTBUDDY_CODEX_ROOT"].map { URL(fileURLWithPath: $0) }
            ?? home.appendingPathComponent(".codex/sessions", isDirectory: true)
    }
    private let queue = DispatchQueue(label: "agentbuddy.watcher", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var files: [URL: FileState] = [:]
    /// Files changed recently: the only ones polled for new lines.
    private var hot = Set<URL>()
    private let hotWindow: TimeInterval = 10 * 60
    private var lastScan = Date.distantPast
    private let startedAt = Date()
    /// Turns file changes, deletes, waiting tool calls and failures into alerts (watcher queue only).
    private let focus = FocusTracker()

    func start() {
        focus.onAlert = { [weak self] id, alert in DispatchQueue.main.async { self?.raise(id, alert) } }
        focus.onResolved = { [weak self] id, tool in DispatchQueue.main.async { self?.resolve(id, toolID: tool) } }
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(350))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    // MARK: - Polling (background queue)

    private func tick() {
        if Date().timeIntervalSince(lastScan) > 3 {
            scanClaude()
            scanCodex()
            lastScan = Date()
        }
        if Date().timeIntervalSince(lastDesktopScan) > 15 {
            lastDesktopScan = Date()
            scanDesktopSessions()
        }
        for url in hot { readNew(url) }
        focus.checkPending()
        DispatchQueue.main.async { self.applyTimeouts() }
    }

    private func scanClaude() {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey]
        let recent = Date().addingTimeInterval(-hotWindow)
        guard let projects = try? fm.contentsOfDirectory(at: claudeRoot, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        for project in projects {
            // a project folder whose contents haven't changed recently can be skipped
            let projectDate = (try? project.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantFuture
            guard let items = try? fm.contentsOfDirectory(at: project, includingPropertiesForKeys: keys) else { continue }
            for item in items {
                let values = try? item.resourceValues(forKeys: Set(keys))
                if item.pathExtension == "jsonl" {
                    track(item, agent: .claude, isSubagent: false, modified: values?.contentModificationDate)
                } else if values?.isDirectory == true, (values?.contentModificationDate ?? .distantFuture) > recent || projectDate > recent {
                    let sub = item.appendingPathComponent("subagents", isDirectory: true)
                    for f in (try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
                    where f.pathExtension == "jsonl" {
                        let m = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                        track(f, agent: .claude, isSubagent: true, modified: m)
                    }
                }
            }
        }
    }

    /// Reads Claude desktop's session records (claude-code-sessions/**/local_*.json): only the
    /// desktop id, the Claude Code session id and the title are kept.
    private func scanDesktopSessions() {
        let root = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions", isDirectory: true)
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        var map: [String: (local: String, title: String)] = [:]
        for case let url as URL in walker where url.lastPathComponent.hasPrefix("local_") && url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let cli = obj["cliSessionId"] as? String, let local = obj["sessionId"] as? String
            else { continue }
            map[cli] = (local, (obj["title"] as? String) ?? "")
        }
        DispatchQueue.main.async { self.desktopSessions = map }
    }

    /// Codex keeps one folder per day; only today's and yesterday's need watching.
    private func scanCodex() {
        let cal = Calendar.current
        for daysAgo in 0...1 {
            guard let day = cal.date(byAdding: .day, value: -daysAgo, to: Date()) else { continue }
            let c = cal.dateComponents([.year, .month, .day], from: day)
            let dir = codexRoot.appendingPathComponent(String(format: "%04d/%02d/%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
            for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            where f.pathExtension == "jsonl" {
                let m = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                track(f, agent: .codex, isSubagent: false, modified: m)
            }
        }
    }

    /// Files that existed before the app started are followed from their current end;
    /// files created later are read from the start.
    private func track(_ url: URL, agent: AgentKind, isSubagent: Bool, modified: Date?) {
        // background probes from menu-bar usage monitors are not real work sessions
        if url.path.contains("ClaudeProbe") || url.path.contains("CodexBar") { return }
        // nor are the stick figure's own "AI Director" questions to the Claude CLI
        if url.path.contains("AgentBuddy-StickBrain") { return }
        // only recently changed files are polled; others just keep their place
        if (modified ?? .distantPast) > Date().addingTimeInterval(-hotWindow) { hot.insert(url) } else { hot.remove(url) }
        guard files[url] == nil else { return }
        let values = try? url.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
        let created = values?.creationDate ?? .distantPast
        let size = UInt64(values?.fileSize ?? 0)
        // a sub-agent's log lives in <session>/subagents/, so it belongs to that session
        let session = isSubagent
            ? url.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
            : url.deletingPathExtension().lastPathComponent
        var state = FileState(offset: created > startedAt ? 0 : size, agent: agent, isSubagent: isSubagent, session: session)
        if agent == .codex { state.project = codexProject(in: url) }
        files[url] = state
    }

    /// The working folder is in Codex's first log line (session_meta).
    private func codexProject(in url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        let head = (try? h.read(upToCount: 256 * 1024)) ?? Data()
        guard let nl = head.firstIndex(of: 0x0A),
              let obj = (try? JSONSerialization.jsonObject(with: head[..<nl])) as? [String: Any],
              let payload = obj["payload"] as? [String: Any],
              let cwd = payload["cwd"] as? String
        else { return nil }
        return cwd
    }

    private func readNew(_ url: URL) {
        // A plain stat() each time: cheap, and never stale (URL resource values are cached).
        var st = stat()
        guard var state = files[url], stat(url.path, &st) == 0 else { return }
        let size = UInt64(st.st_size)
        if size < state.offset { state.offset = size; state.partial = Data() } // file was replaced
        guard size > state.offset, let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        try? handle.seek(toOffset: state.offset)
        let chunk = (try? handle.readToEnd()) ?? Data()
        state.offset += UInt64(chunk.count)

        var buffer = state.partial + chunk
        var lines: [Data] = []
        while let nl = buffer.firstIndex(of: 0x0A) {
            lines.append(buffer[buffer.startIndex..<nl])
            buffer = buffer[(nl + 1)...]
        }
        state.partial = Data(buffer)
        files[url] = state

        for line in lines where !line.isEmpty {
            switch state.agent {
            case .claude: parseClaude(Data(line), isSubagent: state.isSubagent, session: state.session)
            case .codex: parseCodex(Data(line), url: url)
            }
        }
    }

    // MARK: - Claude Code log line -> activity

    private func parseClaude(_ line: Data, isSubagent: Bool, session: String) {
        let id = AgentID(kind: .claude, session: session)
        guard let obj = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
              let type = obj["type"] as? String,
              type == "assistant" || type == "user"
        else { return }
        let cwd = obj["cwd"] as? String
        let message = obj["message"] as? [String: Any] ?? [:]
        let emit = { (a: Activity, d: String) in self.emit(id, a, d, project: cwd, isSubagent: isSubagent) }

        if type == "assistant" {
            let stop = message["stop_reason"] as? String
            for block in message["content"] as? [[String: Any]] ?? [] {
                switch block["type"] as? String {
                case "tool_use":
                    let name = block["name"] as? String ?? "tool"
                    let input = block["input"] as? [String: Any] ?? [:]
                    let (a, d) = ToolMapper.map(tool: name, input: input)
                    emit(a, d)
                    noteClaudeTool(id, name: name, input: input, callID: block["id"] as? String, activity: a, detail: d, cwd: cwd)
                case "thinking":
                    emit(.thinking, "Working out the next step")
                case "text":
                    emit(stop == "end_turn" ? .done : .explaining, stop == "end_turn" ? Self.finishedDetail : "Writing to you")
                default: break
                }
            }
        } else { // user
            if let text = message["content"] as? String {
                guard (obj["isMeta"] as? Bool) != true else { return }
                if !isSubagent { focus.newTask(id) }
                let snippet = Self.snippet(text)
                self.emit(id, .listening, snippet.isEmpty ? "Reading your message" : "“\(Self.short(snippet, 38))”",
                          project: cwd, isSubagent: isSubagent, message: snippet)
            } else if let blocks = message["content"] as? [[String: Any]] {
                let results = blocks.filter { $0["type"] as? String == "tool_result" }
                if !results.isEmpty {
                    let limit = focus.stuckLimit(cwd: cwd)
                    for r in results {
                        focus.toolFinished(id, id: r["tool_use_id"] as? String, failed: (r["is_error"] as? Bool) == true, threshold: limit)
                    }
                }
                if blocks.contains(where: { $0["type"] as? String == "tool_result" && ($0["is_error"] as? Bool) == true }) {
                    emit(.oops, "That didn't work — trying again")
                } else if blocks.contains(where: { $0["type"] as? String == "text" }) {
                    guard (obj["isMeta"] as? Bool) != true else { return }
                    if !isSubagent { focus.newTask(id) }
                    let text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined(separator: " ")
                    let snippet = Self.snippet(text)
                    self.emit(id, .listening, snippet.isEmpty ? "Reading your message" : "“\(Self.short(snippet, 38))”",
                              project: cwd, isSubagent: isSubagent, message: snippet)
                }
            }
        }
    }

    // MARK: - Codex log line -> activity

    private func parseCodex(_ line: Data, url: URL) {
        guard let obj = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
              let payload = obj["payload"] as? [String: Any],
              let ptype = payload["type"] as? String
        else { return }
        let project = files[url]?.project
        let id = AgentID(kind: .codex, session: files[url]?.session ?? url.lastPathComponent)
        let emit = { (a: Activity, d: String) in self.emit(id, a, d, project: project, isSubagent: false) }

        switch (obj["type"] as? String, ptype) {
        case ("event_msg", "task_started"):
            focus.newTask(id)
            emit(.listening, "Got a new task")
        case ("event_msg", "item_completed"):
            guard let item = payload["item"] as? [String: Any], item["type"] as? String == "UserMessage" else { break }
            let text = (item["content"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined(separator: " ")
            let snippet = Self.snippet(text)
            guard !snippet.isEmpty else { break }
            focus.newTask(id)
            self.emit(id, .listening, "“\(Self.short(snippet, 38))”", project: project, isSubagent: false, message: snippet)
        case ("event_msg", "task_complete"):
            emit(.done, Self.finishedDetail)
        case ("response_item", "reasoning"):
            emit(.thinking, "Working out the next step")
        case ("response_item", "message") where payload["role"] as? String == "assistant":
            emit(.explaining, "Writing to you")
        case ("response_item", "custom_tool_call"):
            let input = payload["input"] as? String ?? ""
            let (a, d) = ToolMapper.mapCodexCode(input)
            emit(a, d)
            noteCodexTool(id, text: input, isPatch: input.contains("apply_patch") || input.contains("*** Begin Patch")
                            || payload["name"] as? String == "apply_patch", callID: payload["call_id"] as? String,
                          activity: a, detail: d, cwd: project)
        case ("response_item", "function_call"):
            let name = payload["name"] as? String ?? ""
            let args = payload["arguments"] as? String ?? ""
            let (a, d) = ToolMapper.mapCodexFunction(name, arguments: args)
            emit(a, d)
            noteCodexTool(id, text: args, isPatch: name == "apply_patch" || (name == "js" && args.contains("apply_patch")),
                          callID: payload["call_id"] as? String, activity: a, detail: d, cwd: project)
        case ("response_item", "function_call_output"), ("response_item", "custom_tool_call_output"):
            focus.toolFinished(id, id: payload["call_id"] as? String, failed: false)
        default:
            break
        }
    }

    // MARK: - Focus hooks (watcher queue)

    /// Edits are instant once allowed, so an edit that hangs is waiting for your OK; commands get longer.
    private static let editWait: TimeInterval = 6
    private static let commandWait: TimeInterval = 30

    private func noteClaudeTool(_ id: AgentID, name rawName: String, input: [String: Any], callID: String?,
                                activity: Activity, detail: String, cwd: String?) {
        let name = (rawName.components(separatedBy: "__").last ?? rawName).lowercased()
        switch name {
        case "edit", "multiedit", "write", "notebookedit":
            let files = ["file_path", "notebook_path"].compactMap { input[$0] as? String }
            focus.changed(id, cwd: cwd, files: files)
            focus.toolStarted(id, id: callID, wait: Self.editWait, label: "Edit \(detail)")
        case "bash":
            let command = input["command"] as? String ?? ""
            focus.commandRan(id, cwd: cwd, command: command)
            // builds and tests are expected to take a while
            focus.toolStarted(id, id: callID, wait: activity == .building ? nil : Self.commandWait, label: detail)
        default:
            break
        }
    }

    private func noteCodexTool(_ id: AgentID, text: String, isPatch: Bool, callID: String?,
                               activity: Activity, detail: String, cwd: String?) {
        if isPatch {
            let (changed, deleted) = FocusTracker.patchFiles(text)
            focus.changed(id, cwd: cwd, files: changed, deleted: deleted)
            focus.toolStarted(id, id: callID, wait: Self.editWait, label: "Edit \(detail)")
        } else if activity == .running || activity == .building || activity == .reading {
            focus.commandRan(id, cwd: cwd, command: text)
            focus.toolStarted(id, id: callID, wait: activity == .building ? nil : Self.commandWait, label: detail)
        }
    }

    /// The readable start of a message: skips tag lines like <command-name>, squeezes whitespace.
    static func snippet(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("<") && !$0.hasPrefix("[") }
        let joined = lines.joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return short(joined, 120)
    }

    static func short(_ s: String, _ n: Int) -> String {
        s.count > n ? String(s.prefix(n - 1)).trimmingCharacters(in: .whitespaces) + "…" : s
    }

    // MARK: - Publishing (main thread)

    private func emit(_ agent: AgentID, _ activity: Activity, _ detail: String, project: String?, isSubagent: Bool,
                      message: String? = nil) {
        DispatchQueue.main.async {
            // real work always wins: a live event ends the demo / pose preview
            if self.isPreviewing { self.stopPreview() }
            var s = self.agents[agent] ?? AgentState()
            let now = Date()
            if isSubagent {
                if activity != s.helperActivity {
                    log.notice("\(agent.kind.rawValue, privacy: .public) helper=\(activity.rawValue, privacy: .public) detail=\(detail, privacy: .public)")
                }
                s.helperActivity = activity
                s.helperDetail = detail
                s.helperLastSeen = now
            } else {
                if activity != s.activity || detail != s.detail {
                    log.notice("\(agent.kind.rawValue, privacy: .public) activity=\(activity.rawValue, privacy: .public) detail=\(detail, privacy: .public)")
                }
                if activity != s.activity { s.since = now }
                if activity == .done && detail == Self.finishedDetail { s.finishedAt = now }
                if activity == .listening {
                    // you sent a new message: you've seen everything up to now
                    s.finishedAt = nil
                    s.alert = nil
                    s.heldAlert = nil
                    s.acknowledged = now
                }
                if let message, !message.isEmpty { s.message = message }
                s.activity = activity
                s.detail = detail
                if let project, !project.isEmpty {
                    s.cwd = project
                    s.project = URL(fileURLWithPath: project).lastPathComponent
                }
            }
            s.lastEvent = now
            s.events += 1
            self.agents[agent] = s
        }
    }

    // MARK: - Demo & pose preview (main thread)

    /// Shows one pose until `backToLive()` is called.
    func showPose(_ a: Activity) {
        demoTimer?.invalidate()
        demoTimer = nil
        present(a, detail: "Pose preview · menu bar ▸ Back to Live")
    }

    /// Plays every activity in turn, about 4 seconds each, then returns to live.
    func playDemo() {
        demoTimer?.invalidate()
        let order: [Activity] = [.sleeping, .listening, .thinking, .planning, .reading, .researching,
                                 .coding, .running, .building, .testing, .oops, .delegating,
                                 .asking, .explaining, .done, .idle, .working]
        var index = 0
        let step = { [weak self] in
            guard let self else { return }
            guard index < order.count else { self.backToLive(); return }
            self.present(order[index], detail: "Demo \(index + 1) of \(order.count)")
            index += 1
        }
        step()
        let timer = Timer(timeInterval: 4, repeats: true) { _ in step() }
        RunLoop.main.add(timer, forMode: .common) // keeps going even while a menu is open
        demoTimer = timer
    }

    /// Ends the demo / preview without touching the agents' live state.
    private func stopPreview() {
        demoTimer?.invalidate()
        demoTimer = nil
        isPreviewing = false
        agents[.demo] = nil
        log.notice("preview ended by live activity")
    }

    /// Nudges the UI after the Mac wakes up, and drops a demo left over from before the sleep.
    func refreshAfterWake() {
        if isPreviewing, demoTimer == nil || !(demoTimer?.isValid ?? false) { backToLive() }
        objectWillChange.send()
    }

    func backToLive() {
        demoTimer?.invalidate()
        demoTimer = nil
        isPreviewing = false
        agents[.demo] = nil
    }

    private func present(_ a: Activity, detail: String) {
        log.notice("preview \(a.rawValue, privacy: .public) \(detail, privacy: .public)")
        isPreviewing = true
        var s = agents[.demo] ?? AgentState()
        s.activity = a
        s.detail = detail
        s.project = "Demo"
        s.since = Date()
        // show the helper kitten while "Calling a helper"
        s.helperActivity = a == .delegating ? .coding : nil
        s.helperLastSeen = a == .delegating ? .distantFuture : .distantPast
        s.lastEvent = Date()
        agents[.demo] = s
    }

    // MARK: - Timeouts (main thread)

    private func applyTimeouts() {
        if isPreviewing { return }
        let now = Date()
        for (agent, s) in agents where now.timeIntervalSince(s.lastEvent) > 3600 { agents[agent] = nil }
        for (agent, var s) in agents {
            let idleFor = now.timeIntervalSince(s.since)
            var changed = false
            switch s.activity {
            case .done where idleFor > 8:
                s.activity = .idle; s.detail = "Waiting for the next task"; changed = true
            case .idle where idleFor > 180, .listening where idleFor > 300:
                s.activity = .sleeping; s.detail = "Wake me with a task"; changed = true
            case _ where s.activity.isBusy && s.activity != .asking && idleFor > 600:
                // nothing new for 10 minutes: the session was probably closed
                s.activity = .sleeping; s.detail = "Wake me with a task"; changed = true
            default: break
            }
            if changed { s.since = now }
            if s.helperActivity != nil, now.timeIntervalSince(s.helperLastSeen) > 8 {
                s.helperActivity = nil; changed = true
            }
            if changed { agents[agent] = s }
        }
    }
}
