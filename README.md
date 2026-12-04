# Agent Buddy

A little cat that sits at its desk on your Mac desktop and acts out what your Claude Code agent is doing, live.
It types on its laptop, puts on glasses to read, grabs a magnifying glass to research, wears a hard hat for builds,
sips coffee between tasks, celebrates with confetti when it's done, and falls asleep when nothing is happening.
The laptop screen shows what it's working on: code being typed, a terminal, a browser, a checklist, a build bar.

![All 17 cat poses](docs/poses.png)

Prefer a robot? Pick it from the menu bar (Avatar → Robot). Cat coats: Orange, Gray, Black, Cream.

![Robot poses](docs/robot-poses.png)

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
| Agent / Task | Calling a helper (a helper kitten appears at its own little desk) |
| AskUserQuestion | Needs your answer (hand up, `?`) |
| Failed tool | Oops (× eyes, sweat drop) |
| Final reply | All done! (jumping, confetti), then a coffee break, then sleep |

No Claude Code settings are changed, and nothing leaves your Mac.

## Use
- Drag the robot anywhere; its position is remembered.
- Menu bar icon: shows the current activity, **Show / Hide Buddy** (⌘B), **Move Buddy to Corner**, **Avatar** (Cat / Robot), **Cat Color**, **Quit**.
- **See every animation:** menu bar ▸ **▶ Play All Animations** (about 4 s per pose), or **Show Pose ▸** to pick one. **● Back to Live** returns to following Claude. You can also launch with `--demo`.
- **Sounds** (all synthesized in the app, no audio files): a ding and a little *mew* for a new task, a chime when done, a cartoon *bwomp* on errors,
  *boop-boop?* when it needs you, a purr and slurps on its coffee break, a lullaby when it falls asleep, plus keyboard clicks, hammer taps,
  pencil scratches and a paper-plane whoosh. Menu ▸ **Sounds**: Off / Key Moments (default) / Every Action, and ▸ **Volume**.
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
- `CatView.swift`: the cat, its desk and laptop, expressions, props and screen content
- `BuddyView.swift`: the robot, the speech bubble, and the helper layout
- `SoundEngine.swift`: the sound synthesizer and which sound plays for which activity
- `AgentBuddyApp.swift`: menu bar item, the floating always-on-top window, and when sounds play
