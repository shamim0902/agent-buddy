# Agent Buddy

A little robot that floats on your Mac desktop and acts out what your Claude Code agent is doing, live.
It reads, researches, types code, runs commands, celebrates when a task is done, and falls asleep when nothing is happening.

![All 17 poses](docs/poses.png)

## How it works
Claude Code writes every step of a session to `~/.claude/projects/**/*.jsonl`.
Agent Buddy follows those files (read-only) and maps each step to an activity:

| Step in the log | Robot |
|---|---|
| Read, Grep, Glob | Reading (book, eyes scanning) |
| WebSearch, WebFetch, browser | Researching (globe + magnifier) |
| Edit, Write | Writing code (laptop, flying `{ }`) |
| Bash | Running a command (terminal), or Building & testing for build/test commands |
| Plan / task-list updates | Planning (clipboard) |
| Agent / Task | Calling a helper (a mini robot shows the helper's own activity) |
| AskUserQuestion | Needs your answer (hand up, `?`) |
| Failed tool | Oops (× eyes, sweat drop) |
| Final reply | All done! (jumping, confetti), then a coffee break, then sleep |

No Claude Code settings are changed, and nothing leaves your Mac.

## Use
- Drag the robot anywhere; its position is remembered.
- Menu bar icon: shows the current activity, **Show / Hide Buddy** (⌘B), **Move Buddy to Corner**, **Quit**.
- With several sessions open, the robot follows whichever one acted most recently; the bubble shows its project folder.

## Build
Open `AgentBuddy.xcodeproj` in Xcode and press Run, or:

```bash
xcodebuild -project AgentBuddy.xcodeproj -scheme AgentBuddy -derivedDataPath build build
open build/Build/Products/Debug/AgentBuddy.app
```

Developer helper: `AgentBuddy.app/Contents/MacOS/AgentBuddy --render-previews <folder>` saves a PNG of every pose.

## Code
- `Activity.swift`: activities, colours, and the tool-name → activity mapping
- `SessionWatcher.swift`: follows the session logs and publishes the current activity
- `BuddyView.swift`: the robot, its props and animations, and the speech bubble
- `AgentBuddyApp.swift`: menu bar item and the floating, always-on-top window
