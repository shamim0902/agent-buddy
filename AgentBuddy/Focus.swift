import Foundation
import AppKit
import os

private let log = Logger(subsystem: "com.hshamim.agentbuddy", category: "focus")

// MARK: - Alerts

/// How much a part of the project matters.
enum WatchLevel: String, Codable, CaseIterable {
    case critical   // pops out with a sound on any change
    case watch      // pops out quietly
    case quiet      // never pops out

    var rank: Int { self == .critical ? 2 : self == .watch ? 1 : 0 }
}

/// Something worth a look: shown in the speech bubble, and in Focus Mode it brings the buddy out.
struct FocusAlert: Equatable {
    enum Kind: String { case module, deletes, secrets, lockfile, manyFiles, permission, stuck, yourTurn }
    let kind: Kind
    let level: WatchLevel
    let title: String            // "Payments · critical"
    let detail: String           // "src/payments/charge.ts"
    var file: String? = nil      // full path, for "Open …"
    var module: String? = nil    // module name, for "Don't alert for … again"
    var project: String? = nil   // project root the rules came from
    var toolID: String? = nil    // the tool call that is waiting (permission alerts)
    var at = Date()

    var symbol: String {
        switch kind {
        case .yourTurn: "checkmark.circle.fill"
        case .permission: "hand.raised.fill"
        case .stuck: "arrow.triangle.2.circlepath"
        case .deletes: "trash.fill"
        case .secrets: "key.fill"
        default: level == .critical ? "exclamationmark.triangle.fill" : "eye.fill"
        }
    }
}

// MARK: - Watch rules (one JSON file per project, kept on this Mac)

/// The rules for one project: which folders matter and what else deserves a look.
/// Stored in ~/Library/Application Support/AgentBuddy/Watch Rules/<folder>-<id>.json, never inside the repo.
struct ProjectMap: Codable, Equatable {
    struct Module: Codable, Equatable {
        var name: String
        var paths: [String]
        var level: WatchLevel

        init(name: String, paths: [String], level: WatchLevel) {
            self.name = name; self.paths = paths; self.level = level
        }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Module"
            if let many = try? c.decode([String].self, forKey: .paths) { paths = many }
            else { paths = [try c.decodeIfPresent(String.self, forKey: .paths) ?? ""].filter { !$0.isEmpty } }
            let raw = (try? c.decodeIfPresent(String.self, forKey: .level)) ?? nil
            level = raw.flatMap { WatchLevel(rawValue: $0.lowercased()) } ?? .watch
        }
    }

    var help: String? = ProjectMap.helpText
    var project: String
    var modules: [Module]
    var alertOnDeletes = true
    var alertOnSecretFiles = true
    var alertOnLockfiles = false
    var alertWhenMoreFilesChangedThan = 10
    var alertWhenStuckAfterFailures = 3

    enum CodingKeys: String, CodingKey {
        case help = "_help", project, modules, alertOnDeletes, alertOnSecretFiles, alertOnLockfiles,
             alertWhenMoreFilesChangedThan, alertWhenStuckAfterFailures
    }

    init(project: String, modules: [Module]) {
        self.project = project
        self.modules = modules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        help = try c.decodeIfPresent(String.self, forKey: .help)
        project = try c.decodeIfPresent(String.self, forKey: .project) ?? ""
        modules = try c.decodeIfPresent([Module].self, forKey: .modules) ?? []
        alertOnDeletes = try c.decodeIfPresent(Bool.self, forKey: .alertOnDeletes) ?? true
        alertOnSecretFiles = try c.decodeIfPresent(Bool.self, forKey: .alertOnSecretFiles) ?? true
        alertOnLockfiles = try c.decodeIfPresent(Bool.self, forKey: .alertOnLockfiles) ?? false
        alertWhenMoreFilesChangedThan = try c.decodeIfPresent(Int.self, forKey: .alertWhenMoreFilesChangedThan) ?? 10
        alertWhenStuckAfterFailures = try c.decodeIfPresent(Int.self, forKey: .alertWhenStuckAfterFailures) ?? 3
    }

    static let helpText = """
        Agent Buddy watch rules for one project (kept on this Mac only). Each module has a name, \
        paths and a level: "critical" = pops out with a sound when an agent changes it, "watch" = pops out quietly, \
        "quiet" = never. Paths are relative to the project: "src/payments" or "src/payments/**" = that folder, \
        "*.sql" = any .sql file, "**/schema.*" = a schema file anywhere. The first module that matches a file wins. \
        Set alertWhenMoreFilesChangedThan or alertWhenStuckAfterFailures to 0 to turn those off. \
        Changes take effect as soon as you save.
        """

    /// A starter map, guessed from the project's folder names (no file contents are read).
    static func suggested(for root: String) -> ProjectMap {
        let critical: Set = ["migrations", "migration", "payments", "payment", "billing", "checkout", "stripe",
                             "auth", "authentication", "security", "crypto", "secrets", "credentials", "permissions"]
        let watch: Set = ["config", "configs", "configuration", "settings", "infra", "infrastructure", "deploy",
                          "deployment", "terraform", "k8s", "kubernetes", "docker", "database", "db", "schema", "workflows"]
        let quiet: Set = ["docs", "doc", "documentation", "examples", "example", "fixtures", "__snapshots__"]
        let skip: Set = ["node_modules", "vendor", "build", "dist", "deriveddata", "pods", "target", "out", "coverage",
                         "venv", "__pycache__", "tmp", "cache", "storage", "public", "assets"]

        var found: [(name: String, level: WatchLevel, path: String)] = []
        let base = URL(fileURLWithPath: root, isDirectory: true)
        if let walker = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.isDirectoryKey],
                                                       options: [.skipsPackageDescendants]) {
            var visited = 0
            for case let url as URL in walker {
                visited += 1
                if visited > 4000 || found.count >= 14 { break }
                guard (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { continue }
                let name = url.lastPathComponent
                let key = name.lowercased()
                if walker.level >= 4 || skip.contains(key) || (name.hasPrefix(".") && name != ".github") {
                    walker.skipDescendants()
                    if name != ".github" { continue }
                }
                let level: WatchLevel? = critical.contains(key) ? .critical : watch.contains(key) ? .watch
                    : quiet.contains(key) ? .quiet : nil
                guard let level else { continue }
                let rel = String(url.path.dropFirst(base.path.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                found.append((name.prefix(1).uppercased() + name.dropFirst(), level, rel + "/**"))
                walker.skipDescendants()
            }
        }
        // one module per name, most important first (the first match wins)
        var modules: [Module] = []
        for item in found.sorted(by: { $0.level.rank > $1.level.rank }) {
            if let i = modules.firstIndex(where: { $0.name.lowercased() == item.name.lowercased() }) {
                modules[i].paths.append(item.path)
            } else {
                modules.append(Module(name: item.name, paths: [item.path], level: item.level))
            }
        }
        return ProjectMap(project: root, modules: modules)
    }
}

/// A project map with its path patterns turned into regular expressions.
struct CompiledMap {
    let map: ProjectMap
    let root: String
    private let rules: [(module: ProjectMap.Module, patterns: [NSRegularExpression])]

    init(_ map: ProjectMap, root: String) {
        self.map = map
        self.root = root
        rules = map.modules.map { m in (m, m.paths.compactMap(CompiledMap.regex)) }
    }

    /// The first module whose paths match a project-relative path.
    func module(for relPath: String) -> ProjectMap.Module? {
        let range = NSRange(relPath.startIndex..., in: relPath)
        return rules.first { $0.patterns.contains { $0.firstMatch(in: relPath, range: range) != nil } }?.module
    }

    /// gitignore-style: "a/b" and "a/b/**" mean that folder, "*.sql" (no slash) matches at any depth.
    static func regex(_ raw: String) -> NSRegularExpression? {
        var p = raw.trimmingCharacters(in: .whitespaces)
        if p.hasPrefix("./") { p.removeFirst(2) }
        while p.hasPrefix("/") { p.removeFirst() }
        while p.hasSuffix("/") { p.removeLast() }
        guard !p.isEmpty else { return nil }
        let anchored = p.contains("/")
        var out = ""
        let chars = Array(p)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "*" {
                if i + 1 < chars.count, chars[i + 1] == "*" {
                    if i + 2 < chars.count, chars[i + 2] == "/" { out += "(?:.*/)?"; i += 3 } else { out += ".*"; i += 2 }
                    continue
                }
                out += "[^/]*"
            } else if c == "?" {
                out += "[^/]"
            } else {
                out += NSRegularExpression.escapedPattern(for: String(c))
            }
            i += 1
        }
        let pattern = (anchored ? "^" : "^(?:.*/)?") + out + "(?:/.*)?$"
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }
}

/// Loads, creates and saves the per-project watch rules. Safe to use from any thread.
final class ProjectMaps {
    static let shared = ProjectMaps()

    /// AGENTBUDDY_RULES_DIR lets tests keep their rules somewhere else.
    let folder: URL = ProcessInfo.processInfo.environment["AGENTBUDDY_RULES_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/AgentBuddy/Watch Rules", isDirectory: true)

    private struct Entry { let modified: Date; let compiled: CompiledMap? }
    private let lock = NSLock()
    private var cache: [String: Entry] = [:]
    private var roots: [String: String] = [:]
    /// Projects whose rules file couldn't be read (shown in the menu).
    private(set) var broken = Set<String>()

    /// The repository a working folder belongs to (nearest folder with .git), or the folder itself.
    func root(for cwd: String) -> String {
        lock.lock(); defer { lock.unlock() }
        if let r = roots[cwd] { return r }
        var url = URL(fileURLWithPath: cwd, isDirectory: true).standardizedFileURL
        var result = url.path
        for _ in 0..<8 {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent(".git").path) { result = url.path; break }
            let up = url.deletingLastPathComponent()
            if up.path == url.path { break }
            url = up
        }
        roots[cwd] = result
        return result
    }

    /// Only real project folders get rules (not your home folder, not "/").
    func isProject(_ root: String) -> Bool {
        var isDir: ObjCBool = false
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        return root.count > 1 && root != home && FileManager.default.fileExists(atPath: root, isDirectory: &isDir) && isDir.boolValue
    }

    func fileURL(for root: String) -> URL {
        // FNV-1a: a short stable id, so two projects with the same folder name get different files
        var h: UInt32 = 2166136261
        for b in root.utf8 { h = (h ^ UInt32(b)) &* 16777619 }
        let name = URL(fileURLWithPath: root).lastPathComponent.replacingOccurrences(of: "/", with: "-")
        return folder.appendingPathComponent("\(name)-\(String(format: "%06x", h & 0xFFFFFF)).json")
    }

    /// The rules for a project, creating a starter file from its folder names the first time.
    func rules(for root: String) -> CompiledMap? {
        guard isProject(root) else { return nil }
        let url = fileURL(for: root)
        if !FileManager.default.fileExists(atPath: url.path) { save(ProjectMap.suggested(for: root), to: url, root: root) }
        let modified = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? .distantPast
        lock.lock()
        if let e = cache[root], e.modified == modified { lock.unlock(); return e.compiled }
        lock.unlock()
        var compiled: CompiledMap?
        if let data = try? Data(contentsOf: url) {
            do {
                compiled = CompiledMap(try JSONDecoder().decode(ProjectMap.self, from: data), root: root)
            } catch {
                log.error("can't read watch rules \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        lock.lock()
        cache[root] = Entry(modified: modified, compiled: compiled)
        if compiled == nil { broken.insert(root) } else { broken.remove(root) }
        lock.unlock()
        return compiled
    }

    func isBroken(_ root: String) -> Bool { lock.lock(); defer { lock.unlock() }; return broken.contains(root) }

    /// Changes one module's level (e.g. "Don't alert for Payments again" sets it to quiet).
    func setLevel(_ level: WatchLevel, module: String, root: String) {
        guard var map = rules(for: root)?.map,
              let i = map.modules.firstIndex(where: { $0.name == module }) else { return }
        map.modules[i].level = level
        save(map, to: fileURL(for: root), root: root)
    }

    /// Opens a project's rules in your code editor (or the default app for JSON).
    func open(root: String) {
        guard isProject(root) else { return }
        _ = rules(for: root)   // creates the starter file if needed
        let url = fileURL(for: root)
        if let editor = AppLauncher.editors.first(where: AppLauncher.isInstalled), let app = AppLauncher.url(editor) {
            NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
        } else if let textEdit = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit") {
            NSWorkspace.shared.open([url], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    func revealFolder() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    private func save(_ map: ProjectMap, to url: URL, root: String) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? enc.encode(map) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        lock.lock(); cache[root] = nil; lock.unlock()
        log.notice("saved watch rules \(url.lastPathComponent, privacy: .public) (\(map.modules.count) modules)")
    }
}

// MARK: - Tracker (runs on the session watcher's queue)

/// Turns what the agents do into alerts: changes to watched modules, deleted files, secret files,
/// lockfiles, many files in one task, tool calls that seem to wait for your OK, and repeated failures.
final class FocusTracker {
    /// Called with each new alert, and when a waiting tool call finishes (its id).
    var onAlert: (AgentID, FocusAlert) -> Void = { _, _ in }
    var onResolved: (AgentID, String) -> Void = { _, _ in }

    private struct Pending {
        let agent: AgentID
        let since: Date
        let wait: TimeInterval
        let label: String
        var alerted = false
    }
    private struct TaskState {
        var files = Set<String>()
        var alerted = Set<String>()     // what this task already alerted about (once each)
        var failures = 0
    }
    private var pending: [String: Pending] = [:]
    private var tasks: [AgentID: TaskState] = [:]
    private let maps = ProjectMaps.shared

    /// You sent a new message: start afresh.
    func newTask(_ agent: AgentID) {
        tasks[agent] = TaskState()
        pending = pending.filter { $0.value.agent != agent }
    }

    /// A tool call started. `wait` is how long it may take before it probably waits for your OK (nil = never).
    func toolStarted(_ agent: AgentID, id: String?, wait: TimeInterval?, label: String) {
        guard let id, !id.isEmpty, let wait else { return }
        pending[id] = Pending(agent: agent, since: Date(), wait: wait, label: label)
    }

    func toolFinished(_ agent: AgentID, id: String?, failed: Bool, threshold: Int? = nil) {
        if let id, let p = pending.removeValue(forKey: id), p.alerted { onResolved(p.agent, id) }
        var t = tasks[agent] ?? TaskState()
        t.failures = failed ? t.failures + 1 : 0
        tasks[agent] = t
        let limit = threshold ?? 3
        if failed, limit > 0, t.failures == limit {
            onAlert(agent, FocusAlert(kind: .stuck, level: .watch, title: "Stuck?",
                                      detail: "\(limit) failures in a row"))
        }
    }

    /// Every poll: tool calls that have waited too long probably need your permission.
    func checkPending() {
        let now = Date()
        for (id, p) in pending {
            if now.timeIntervalSince(p.since) > 600 { pending[id] = nil; continue }
            guard !p.alerted, now.timeIntervalSince(p.since) > p.wait else { continue }
            pending[id]?.alerted = true
            onAlert(p.agent, FocusAlert(kind: .permission, level: .critical, title: "Waiting for OK",
                                        detail: p.label, toolID: id))
        }
    }

    /// The failure streak limit for a project (from its rules).
    func stuckLimit(cwd: String?) -> Int {
        guard let cwd, !cwd.isEmpty else { return 3 }
        return maps.rules(for: maps.root(for: cwd))?.map.alertWhenStuckAfterFailures ?? 3
    }

    /// Files an agent is changing (full paths, or relative to `cwd`).
    func changed(_ agent: AgentID, cwd: String?, files: [String], deleted: [String] = []) {
        guard let cwd, !cwd.isEmpty, !(files.isEmpty && deleted.isEmpty) else { return }
        let root = maps.root(for: cwd)
        guard let rules = maps.rules(for: root) else { return }
        let map = rules.map
        var t = tasks[agent] ?? TaskState()
        defer { tasks[agent] = t }

        func once(_ key: String, _ alert: @autoclosure () -> FocusAlert) {
            guard !t.alerted.contains(key) else { return }
            t.alerted.insert(key)
            onAlert(agent, alert())
        }

        for (raw, isDelete) in files.map({ ($0, false) }) + deleted.map({ ($0, true) }) {
            let full = raw.hasPrefix("/") ? raw : URL(fileURLWithPath: cwd).appendingPathComponent(raw).standardizedFileURL.path
            let name = URL(fileURLWithPath: full).lastPathComponent
            guard full.hasPrefix(root + "/") else {
                // outside the project: only secret files are worth a look
                if map.alertOnSecretFiles, Self.isSecret(name) {
                    once("secret:" + full, FocusAlert(kind: .secrets, level: .critical, title: "Secret file",
                                                      detail: Self.tilde(full), file: full, project: root))
                }
                continue
            }
            let rel = String(full.dropFirst(root.count + 1))
            t.files.insert(rel)
            let module = rules.module(for: rel)

            if map.alertOnSecretFiles, Self.isSecret(name) {
                once("secret:" + rel, FocusAlert(kind: .secrets, level: .critical, title: "Secret file",
                                                 detail: rel, file: full, project: root))
            }
            if isDelete, map.alertOnDeletes {
                let level: WatchLevel = module?.level == .critical ? .critical : .watch
                once("delete:" + rel, FocusAlert(kind: .deletes, level: level, title: "Deleting a file",
                                                 detail: rel, module: module?.name, project: root))
            }
            if map.alertOnLockfiles, Self.lockfiles.contains(name) {
                once("lockfile", FocusAlert(kind: .lockfile, level: .watch, title: "Dependencies changed",
                                            detail: rel, file: full, project: root))
            }
            if let module, module.level != .quiet {
                once("module:" + module.name, FocusAlert(kind: .module, level: module.level,
                                                         title: module.name,
                                                         detail: rel, file: full, module: module.name, project: root))
            }
        }
        let limit = map.alertWhenMoreFilesChangedThan
        if limit > 0, t.files.count > limit {
            once("many", FocusAlert(kind: .manyFiles, level: .watch, title: "Big change",
                                    detail: "\(t.files.count) files changed in this task", project: root))
        }
    }

    /// A shell command that deletes files (`rm`, `git rm`, `rmdir`, `unlink`).
    func commandRan(_ agent: AgentID, cwd: String?, command: String) {
        guard Self.deletes(command), let cwd, !cwd.isEmpty else { return }
        let root = maps.root(for: cwd)
        guard let map = maps.rules(for: root)?.map, map.alertOnDeletes else { return }
        var t = tasks[agent] ?? TaskState()
        let key = "rm:" + command
        guard !t.alerted.contains(key) else { return }
        t.alerted.insert(key)
        tasks[agent] = t
        let one = command.replacingOccurrences(of: "\n", with: " ")
        onAlert(agent, FocusAlert(kind: .deletes, level: .watch, title: "Deleting files",
                                  detail: one.count > 60 ? String(one.prefix(59)) + "…" : one, project: root))
    }

    // MARK: Helpers

    static let lockfiles: Set = ["package-lock.json", "yarn.lock", "pnpm-lock.yaml", "Podfile.lock", "Package.resolved",
                                 "composer.lock", "Cargo.lock", "Gemfile.lock", "poetry.lock", "go.sum", "bun.lockb", "uv.lock"]

    static func isSecret(_ name: String) -> Bool {
        let n = name.lowercased()
        if n == ".env.example" || n == ".env.sample" || n == ".env.template" { return false }
        return n == ".env" || n.hasPrefix(".env.") || n.hasSuffix(".pem") || n.hasSuffix(".key") || n.hasSuffix(".p12")
            || n.hasPrefix("id_rsa") || n.hasPrefix("id_ed25519") || n.hasPrefix("credentials") || n.hasPrefix("secrets.")
    }

    private static let deleteRegex = try? NSRegularExpression(
        pattern: #"(?:^|[;&|(\n"'])\s*(?:sudo\s+)?(?:git\s+rm|rm|rmdir|unlink)\s"#)

    static func deletes(_ command: String) -> Bool {
        let range = NSRange(command.startIndex..., in: command)
        return deleteRegex?.firstMatch(in: command, range: range) != nil
    }

    /// Files named in a Codex patch: (changed, deleted).
    static func patchFiles(_ patch: String) -> ([String], [String]) {
        var changed: [String] = [], deleted: [String] = []
        let text = patch.replacingOccurrences(of: "\\n", with: "\n")
        for line in text.components(separatedBy: "\n") {
            let l = line.trimmingCharacters(in: .whitespaces)
            for (prefix, isDelete) in [("*** Update File: ", false), ("*** Add File: ", false), ("*** Delete File: ", true), ("*** Move to: ", false)]
            where l.hasPrefix(prefix) {
                let path = String(l.dropFirst(prefix.count)).trimmingCharacters(in: CharacterSet(charactersIn: " \"\\"))
                if isDelete { deleted.append(path) } else { changed.append(path) }
            }
        }
        return (changed, deleted)
    }

    private static func tilde(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }
}
