import SwiftUI

/// What the agent is doing right now, as the avatar acts it out.
enum Activity: String, CaseIterable {
    case sleeping, idle, listening, thinking
    case reading, researching, coding, running, building, testing
    case planning, delegating, asking, explaining, done, oops, working

    var title: String {
        switch self {
        case .sleeping: "Sleeping"
        case .idle: "Taking a break"
        case .listening: "Got a new task!"
        case .thinking: "Thinking…"
        case .reading: "Reading"
        case .researching: "Researching"
        case .coding: "Writing code"
        case .running: "Running a command"
        case .building: "Building & testing"
        case .testing: "Checking the app"
        case .planning: "Planning"
        case .delegating: "Calling a helper"
        case .asking: "Needs your answer"
        case .explaining: "Writing a reply"
        case .done: "All done!"
        case .oops: "Oops…"
        case .working: "Working"
        }
    }

    /// Symbol used in the menu bar and as the avatar's prop.
    var symbol: String {
        switch self {
        case .sleeping: "moon.zzz.fill"
        case .idle: "cup.and.saucer.fill"
        case .listening: "ear.fill"
        case .thinking: "brain.head.profile"
        case .reading: "book.fill"
        case .researching: "globe.americas.fill"
        case .coding: "laptopcomputer"
        case .running: "terminal.fill"
        case .building: "hammer.fill"
        case .testing: "iphone"
        case .planning: "list.bullet.clipboard.fill"
        case .delegating: "person.2.fill"
        case .asking: "hand.raised.fill"
        case .explaining: "text.bubble.fill"
        case .done: "checkmark.seal.fill"
        case .oops: "exclamationmark.triangle.fill"
        case .working: "gearshape.fill"
        }
    }

    var color: Color {
        switch self {
        case .sleeping: Color(red: 0.35, green: 0.38, blue: 0.48)
        case .idle: Color(red: 0.45, green: 0.55, blue: 0.70)
        case .listening: Color(red: 0.20, green: 0.75, blue: 0.85)
        case .thinking: Color(red: 0.45, green: 0.40, blue: 0.90)
        case .reading: Color(red: 0.25, green: 0.50, blue: 0.95)
        case .researching: Color(red: 0.10, green: 0.70, blue: 0.65)
        case .coding: Color(red: 0.62, green: 0.35, blue: 0.95)
        case .running: Color(red: 0.95, green: 0.55, blue: 0.20)
        case .building: Color(red: 0.92, green: 0.45, blue: 0.15)
        case .testing: Color(red: 0.25, green: 0.75, blue: 0.40)
        case .planning: Color(red: 0.95, green: 0.75, blue: 0.20)
        case .delegating: Color(red: 0.95, green: 0.40, blue: 0.65)
        case .asking: Color(red: 0.98, green: 0.35, blue: 0.30)
        case .explaining: Color(red: 0.30, green: 0.80, blue: 0.70)
        case .done: Color(red: 0.20, green: 0.80, blue: 0.40)
        case .oops: Color(red: 0.90, green: 0.25, blue: 0.25)
        case .working: Color(red: 0.50, green: 0.55, blue: 0.65)
        }
    }

    /// States where the agent is actively busy (used for idle timeouts).
    var isBusy: Bool {
        switch self {
        case .sleeping, .idle, .done: false
        default: true
        }
    }
}

/// Turns one tool call from the session log into an activity and a short description.
enum ToolMapper {
    static func map(tool rawName: String, input: [String: Any]) -> (Activity, String) {
        // MCP tools look like mcp__server__tool_name: keep only the tool part.
        let name = (rawName.components(separatedBy: "__").last ?? rawName).lowercased()
        let full = rawName.lowercased()

        func str(_ key: String) -> String? {
            (input[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func file(_ key: String = "file_path") -> String? {
            str(key).map { URL(fileURLWithPath: $0).lastPathComponent }
        }
        func short(_ s: String, _ n: Int = 46) -> String {
            let one = s.replacingOccurrences(of: "\n", with: " ")
            return one.count > n ? String(one.prefix(n - 1)) + "…" : one
        }

        switch name {
        case "read", "notebookread":
            return (.reading, file() ?? file("notebook_path") ?? "Reading a file")
        case "grep":
            return (.reading, str("pattern").map { "Searching for “\(short($0, 30))”" } ?? "Searching the code")
        case "glob", "ls":
            return (.reading, str("pattern").map { "Looking for \(short($0, 34))" } ?? "Browsing folders")
        case "websearch":
            return (.researching, str("query").map { "“\(short($0, 40))”" } ?? "Searching the web")
        case "webfetch", "navigate", "get_page_text", "read_page", "find":
            if let url = str("url"), let host = URL(string: url)?.host { return (.researching, "Reading \(host)") }
            return (.researching, "Reading a web page")
        case "edit", "multiedit", "write", "notebookedit", "str_replace":
            return (.coding, file() ?? file("notebook_path") ?? "Editing a file")
        case "bash", "run_in_terminal":
            let cmd = str("command") ?? ""
            let label = str("description") ?? short(cmd)
            let buildWords = ["xcodebuild", "build", "test", "pytest", "phpunit", "npm run", "swift build", "make"]
            let isBuild = buildWords.contains { cmd.contains($0) }
            return (isBuild ? .building : .running, short(label))
        case "todowrite", "update_plan", "enterplanmode", "exitplanmode", "taskcreate", "taskupdate":
            return (.planning, "Updating the plan")
        case "agent", "task", "workflow", "start_session":
            return (.delegating, str("description").map { short($0) } ?? "Sending work to a helper")
        case "askuserquestion":
            return (.asking, "Waiting for you to choose")
        case "subagenthandback", "sendmessage":
            return (.done, "Reporting back")
        case "wrap_up":
            return (.explaining, "Wrapping up")
        case "screenshot", "control", "computer", "zoom", "javascript_tool", "read_console_messages":
            return (.testing, "Looking at the screen")
        case "skill", "toolsearch", "guide", "read_me":
            return (.thinking, "Loading know-how")
        default:
            if full.contains("simulator") || full.contains("browser") { return (.testing, "Checking the app") }
            if name.hasPrefix("read") || name.hasPrefix("get") || name.hasPrefix("list") { return (.reading, short(name.replacingOccurrences(of: "_", with: " "))) }
            if name.hasPrefix("publish") || name.hasPrefix("edit") || name.hasPrefix("write") { return (.coding, short(name.replacingOccurrences(of: "_", with: " "))) }
            return (.working, short(rawName.components(separatedBy: "__").last ?? rawName))
        }
    }

    // MARK: - Codex

    private static func short(_ s: String, _ n: Int = 46) -> String {
        let one = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return one.count > n ? String(one.prefix(n - 1)) + "…" : one
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    /// Classifies a shell command: reading, researching, building or running.
    static func classify(command raw: String) -> (Activity, String) {
        let cmd = raw.replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\n", with: " ")
        // skip a leading `cd somewhere &&`
        let parts = cmd.components(separatedBy: "&&").map { $0.trimmingCharacters(in: .whitespaces) }
        let main = parts.first { !$0.hasPrefix("cd ") && !$0.isEmpty } ?? cmd
        let first = main.split(separator: " ").first.map(String.init) ?? ""
        let lower = main.lowercased()

        // read-only commands first, judged by the command word (not by words inside paths)
        if ["rg", "grep", "ag"].contains(first) {
            let pattern = firstMatch("(?:rg|grep|ag)\\s+(?:-\\S+\\s+)*['\"]?([^'\"\\s]+)", in: main)
            return (.reading, pattern.map { "Searching for “\(short($0, 28))”" } ?? short(main))
        }
        if ["cat", "sed", "nl", "head", "tail", "less", "wc", "jq", "awk", "bat"].contains(first) {
            let file = main.split(separator: " ").last { $0.contains(".") || $0.contains("/") }
            return (.reading, file.map { URL(fileURLWithPath: $0.trimmingCharacters(in: CharacterSet(charactersIn: "'\"`"))).lastPathComponent }.map { "Reading \($0)" } ?? short(main))
        }
        let buildWords = ["xcodebuild", "swift build", "swift test", "npm run", "npm test", "pnpm ", "yarn ",
                          "pytest", "phpunit", "artisan test", "composer test", "cargo build", "cargo test",
                          "go test", "go build", "gradle"]
        if first == "make" || buildWords.contains(where: { lower.contains($0) }) { return (.building, short(main)) }
        if ["curl", "wget", "http"].contains(first) { return (.researching, short(main)) }
        if ["ls", "find", "tree", "pwd", "fd"].contains(first) { return (.reading, "Looking around: \(short(main, 34))") }
        if first == "git" {
            if lower.contains("commit") || lower.contains("push") { return (.running, short(main)) }
            return (.reading, short(main))
        }
        return (.running, short(main))
    }

    /// Codex runs tools by writing a little code, e.g. `tools.exec_command({cmd:"rg foo"})`.
    static func mapCodexCode(_ input: String) -> (Activity, String) {
        if input.contains("apply_patch") || input.contains("*** Begin Patch") {
            let file = firstMatch("\\*\\*\\* (?:Update|Add) File: ([^\\n\\\\]+)", in: input)
            return (.coding, file.map { URL(fileURLWithPath: $0.trimmingCharacters(in: .whitespaces)).lastPathComponent } ?? "Editing files")
        }
        if input.contains("web__run") || input.contains("web.run") || input.contains("web_search") {
            let q = firstMatch("q\"?\\s*:\\s*\"([^\"]+)\"", in: input)
            return (.researching, q.map { "“\(short($0, 40))”" } ?? "Searching the web")
        }
        if input.contains("view_image") { return (.testing, "Looking at an image") }
        if input.contains("exec_command") {
            let cmd = firstMatch("cmd\"?\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"", in: input) ?? ""
            return cmd.isEmpty ? (.running, "Running a command") : classify(command: cmd)
        }
        if input.contains("write_stdin") { return (.running, "Answering a running command") }
        if input.contains("mcp__") { return (.working, short(firstMatch("(mcp__[A-Za-z0-9_]+)", in: input) ?? "Using a tool")) }
        return (.running, "Running code")
    }

    static func mapCodexFunction(_ name: String, arguments: String) -> (Activity, String) {
        switch name {
        case "spawn_agent": return (.delegating, "Sending work to a helper")
        case "request_user_input", "request_user_input_async": return (.asking, "Waiting for your answer")
        case "send_message": return (.explaining, "Messaging a helper")
        case "wait", "sleep", "list_agents": return (.thinking, "Waiting for helpers")
        case "apply_patch": return mapCodexCode("apply_patch " + arguments)
        case "js": return mapCodexCode(arguments)
        case "shell", "exec_command", "container.exec":
            if let data = arguments.data(using: .utf8),
               let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                if let cmd = obj["cmd"] as? String { return classify(command: cmd) }
                if let parts = obj["command"] as? [String] { return classify(command: parts.last ?? parts.joined(separator: " ")) }
            }
            return (.running, "Running a command")
        default:
            return (.working, short(name.replacingOccurrences(of: "_", with: " ")))
        }
    }
}
