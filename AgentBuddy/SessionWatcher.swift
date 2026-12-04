import Foundation
import Combine
import os

private let log = Logger(subsystem: "com.hshamim.agentbuddy", category: "watcher")

/// Watches Claude Code's session logs (~/.claude/projects/**.jsonl) and publishes
/// what the agent is doing. Read-only: it never changes any Claude Code setting.
final class SessionWatcher: ObservableObject {
    @Published private(set) var activity: Activity = .sleeping
    @Published private(set) var detail = "Waiting for Claude…"
    @Published private(set) var project = ""
    /// Activity of a helper (sub-agent), shown as a small second avatar.
    @Published private(set) var helperActivity: Activity?
    @Published private(set) var helperDetail = ""
    /// True while showing the demo or a chosen pose instead of live activity.
    @Published private(set) var isPreviewing = false
    private var demoTimer: Timer?

    private struct FileState {
        var offset: UInt64
        var partial = Data()
        let isSubagent: Bool
    }

    private let root = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/projects", isDirectory: true)
    private let queue = DispatchQueue(label: "agentbuddy.watcher", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var files: [URL: FileState] = [:]
    private var lastScan = Date.distantPast
    private let startedAt = Date()

    // main-thread bookkeeping for timeouts
    private var activitySince = Date()
    private var helperLastSeen = Date.distantPast

    func start() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(350))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    // MARK: - Polling (background queue)

    private func tick() {
        if Date().timeIntervalSince(lastScan) > 2 {
            scan()
            lastScan = Date()
        }
        for url in Array(files.keys) { readNew(url) }
        DispatchQueue.main.async { self.applyTimeouts() }
    }

    /// Finds session files. Files that existed before the app started are followed from
    /// their current end; files created later are read from the start.
    private func scan() {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .creationDateKey]
        guard let projects = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        for project in projects {
            guard let items = try? fm.contentsOfDirectory(at: project, includingPropertiesForKeys: keys) else { continue }
            for item in items {
                if item.pathExtension == "jsonl" {
                    track(item, isSubagent: false)
                } else if (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    let sub = item.appendingPathComponent("subagents", isDirectory: true)
                    for f in (try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: keys)) ?? []
                    where f.pathExtension == "jsonl" {
                        track(f, isSubagent: true)
                    }
                }
            }
        }
    }

    private func track(_ url: URL, isSubagent: Bool) {
        guard files[url] == nil else { return }
        let values = try? url.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
        let created = values?.creationDate ?? .distantPast
        let size = UInt64(values?.fileSize ?? 0)
        files[url] = FileState(offset: created > startedAt ? 0 : size, isSubagent: isSubagent)
    }

    private func readNew(_ url: URL) {
        // Ask the file system each time: URL resource values are cached and would go stale.
        guard var state = files[url],
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attrs[.size] as? NSNumber)?.uint64Value
        else { return }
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

        for line in lines where !line.isEmpty { parse(Data(line), isSubagent: state.isSubagent) }
    }

    // MARK: - Log line -> activity

    private func parse(_ line: Data, isSubagent: Bool) {
        guard let obj = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
              let type = obj["type"] as? String,
              type == "assistant" || type == "user"
        else { return }
        let cwd = obj["cwd"] as? String
        let message = obj["message"] as? [String: Any] ?? [:]

        if type == "assistant" {
            let stop = message["stop_reason"] as? String
            for block in message["content"] as? [[String: Any]] ?? [] {
                switch block["type"] as? String {
                case "tool_use":
                    let (a, d) = ToolMapper.map(tool: block["name"] as? String ?? "tool",
                                                input: block["input"] as? [String: Any] ?? [:])
                    emit(a, d, cwd: cwd, isSubagent: isSubagent)
                case "thinking":
                    emit(.thinking, "Working out the next step", cwd: cwd, isSubagent: isSubagent)
                case "text":
                    if stop == "end_turn" {
                        emit(.done, "Finished — your turn", cwd: cwd, isSubagent: isSubagent)
                    } else {
                        emit(.explaining, "Writing to you", cwd: cwd, isSubagent: isSubagent)
                    }
                default: break
                }
            }
        } else { // user
            if message["content"] is String {
                emit(.listening, "Reading your message", cwd: cwd, isSubagent: isSubagent)
            } else if let blocks = message["content"] as? [[String: Any]] {
                if blocks.contains(where: { $0["type"] as? String == "tool_result" && ($0["is_error"] as? Bool) == true }) {
                    emit(.oops, "That didn't work — trying again", cwd: cwd, isSubagent: isSubagent)
                } else if blocks.contains(where: { $0["type"] as? String == "text" }) {
                    emit(.listening, "Reading your message", cwd: cwd, isSubagent: isSubagent)
                }
            }
        }
    }

    private func emit(_ activity: Activity, _ detail: String, cwd: String?, isSubagent: Bool) {
        DispatchQueue.main.async {
            if self.isPreviewing { return } // demo / pose preview has the stage
            if isSubagent {
                if activity != self.helperActivity {
                    log.notice("helper=\(activity.rawValue, privacy: .public) detail=\(detail, privacy: .public)")
                }
                self.helperActivity = activity == .done ? .done : activity
                self.helperDetail = detail
                self.helperLastSeen = Date()
                return
            }
            if activity != self.activity || detail != self.detail {
                log.notice("activity=\(activity.rawValue, privacy: .public) detail=\(detail, privacy: .public)")
            }
            self.activity = activity
            self.detail = detail
            if let cwd { self.project = URL(fileURLWithPath: cwd).lastPathComponent }
            self.activitySince = Date()
        }
    }

    // MARK: - Timeouts (main thread)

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
            let a = order[index]
            self.present(a, detail: "Demo \(index + 1) of \(order.count)")
            index += 1
        }
        step()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { _ in step() }
    }

    func backToLive() {
        demoTimer?.invalidate()
        demoTimer = nil
        isPreviewing = false
        helperActivity = nil
        set(.idle, "Back to watching Claude")
    }

    private func present(_ a: Activity, detail: String) {
        isPreviewing = true
        activity = a
        self.detail = detail
        project = "Demo"
        // show the helper kitten while "Calling a helper"
        helperActivity = a == .delegating ? .coding : nil
        helperLastSeen = a == .delegating ? .distantFuture : .distantPast
        activitySince = Date()
    }

    private func applyTimeouts() {
        if isPreviewing { return }
        let idleFor = Date().timeIntervalSince(activitySince)
        switch activity {
        case .done where idleFor > 8:
            set(.idle, "Waiting for the next task")
        case .idle where idleFor > 180, .listening where idleFor > 300:
            set(.sleeping, "Wake me with a task")
        case _ where activity.isBusy && activity != .asking && idleFor > 600:
            // nothing new for 10 minutes: the session was probably closed
            set(.sleeping, "Wake me with a task")
        default: break
        }
        if helperActivity != nil, Date().timeIntervalSince(helperLastSeen) > 8 {
            helperActivity = nil
        }
    }

    private func set(_ a: Activity, _ d: String) {
        activity = a
        detail = d
        activitySince = Date()
    }
}
