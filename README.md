# Agent Buddy

**[Website, download and setup guide → shamim0902.github.io/agent-buddy](https://shamim0902.github.io/agent-buddy/)** · [Download the latest DMG](https://github.com/shamim0902/agent-buddy/releases/latest/download/AgentBuddy.dmg)

[![Watch the 49-second tour](docs/promo-poster.jpg)](https://shamim0902.github.io/agent-buddy/promo.mp4)

*Click to watch the 49-second tour (with sound).*

A little **3D cat** that sits at its desk on your Mac desktop and acts out what your AI coding agents are doing, live: **Claude Code** and **Codex**.
It types on its laptop, puts on glasses to read, grabs a magnifying glass to research, wears a hard hat for builds,
sips coffee between tasks, celebrates with confetti when it's done, and falls asleep when nothing is happening.
The laptop screen shows what it's working on: code being typed, a terminal, a browser, a checklist, a build bar.

![All 17 poses of the 3D cat](docs/poses.png)

The cat is a real 3D scene (SceneKit): soft lighting and shadows, glossy eyes, extruded 3D `?` `!` `Z`, spinning confetti and hearts,
and every move eases smoothly into the next. Prefer the original flat style? Menu ▸ **Avatar ▸ Flat Cat**.

![Flat cat poses](docs/flat-poses.png)

**Stick Figure** (Avatar ▸ Stick Figure): an original stick figure in classic stick-animation style on a paper stage.
It sprints in place while commands run, swings a hammer for builds, paces while thinking, does a **backflip** when done,
gets knocked down dazed on errors, and sleeps on a pillow. Limbs use two-bone IK, and every pose blends into the next.
Claude draws in dark ink, Codex in blue.

![Stick figure poses](docs/stick-poses.png)

It also has **33 gags** and switches to another one every ~9 seconds, so it rarely repeats: on a coffee break it might juggle,
do push-ups, dance or do kick-ups; on errors it slips on a banana peel, flips the table (╯°□°)╯︵ ┻━┻ or gets flattened by an anvil;
when done it backflips, moonwalks or dabs; while thinking a lightbulb goes *ding* or it meditates in mid-air; commands run in a
hamster wheel; when it needs you it walks up and knocks on your screen.

![All stick figure gags](docs/stick-gags.png)

**Shows** (on coffee breaks, or menu ▸ **Stick Shows**): the figure lives on a notebook page (sun by day, moon by night,
drifting clouds, a butterfly passing by, and the real season: snow and a scarf in winter, petals in spring, fireflies on
summer nights, falling leaves in autumn) and sometimes breaks out of it. It **draws a friend with a giant pencil** and they have a **kung-fu fight**
(the friend gets kicked right out of the paper), a **ping-pong match** with a scoreboard, or a **karaoke duet** under
spotlights. It also **climbs out over the top of the page** to sit on the edge and wave at you, or **punches a hole through
the paper**, steps out onto your desktop ("so BIG out here!"), then runs back and tapes the hole shut.
When a command runs it now sprints forward across the page with a proper run cycle.

![Stick figure shows](docs/stick-shows.png)

Prefer a robot? Pick it from the menu bar (Avatar ▸ Robot). Cat coats: Orange, Gray, Black, Cream.

![Robot poses](docs/robot-poses.png)

## Several agents at once
Every running session gets its own character: each Claude Code session and each Codex session, up to 4 side by side.
Each has its own colour and a name tag ("Claude", "Claude 2", "Codex"), its own project in the bubble, and its own
helper for sub-agents. A session leaves the stage after 10 quiet minutes. Background probes from usage monitors
(such as CodexBar) are ignored.

![Three sessions at once](docs/multi-agents.png)

- **Double-click** a character or its bubble to jump to **that exact session**: Claude Code sessions open in the Claude app
  (`claude://code/continue?session=…`), Codex threads in the ChatGPT / Codex app (`codex://threads/…`).
- Bubbles show the **session's title** (from Claude's own session list) when there is one.
- Hover a character to get a **×** on its bubble: click it to close that character (it comes back if the session gets busy again).
- **Only working sessions are on stage:** sessions that are resting fold into a **🗂 +N** chip on the first character
  (a session that just finished stays a few seconds to celebrate). If nothing is working, the most recent session stays.
  Hover the chip to see who's tucked away, click it to show everyone (it stays that way until you click "collapse").
  Right-click ▸ **Sessions** lists them all to jump straight in; turn compacting off with **Compact When All Done**.

![Compact: one character, the rest tucked behind a chip](docs/compact.png)

![Claude and Codex side by side](docs/duo.png)

## New messages
When you send Claude or Codex a message, the speech bubble shows its first words. The stick figure gets a letter:
it flies in from outside the paper, the figure catches it, unfolds it and reads **your actual message**, holds it up
excitedly, then salutes: "On it!" While waiting for the agent's first step it stretches, cracks its knuckles and paces re-reading the letter. (The text stays on your Mac; it's read from the same local logs.)

![A new message arrives as a letter](docs/stick-new-message.png)

## Mouse
- **Hover** over a character: the stick figure's eyes follow your cursor; on a break it turns to face you and waves "hi!",
  and if you stay a couple of seconds it walks over and reaches up for a **high five** (click to give it one).
  The 3D cat looks at your cursor with its ears up.
- **Click** to poke it: the stick figure falls over ("ow!"), bounces ("boing!") or spins ("wheee!"); click its **head** and it
  rubs a bump ("ouch!"); click an **empty spot on the paper** and a doodle star pops up there that it runs over to poke;
  keep poking (four clicks in a row) and it gets cross ("HEY!", then sulks). The cats blush and float hearts with a *mew*.
- **Scroll** over the stick figure to tickle it ("hehe!").
- **Double-click** opens that agent's app (Claude for the Claude cat, Codex for the Codex cat).
- **Drag** to move the buddy anywhere. The stick figure hangs on and flails ("wheee!"); shake it around and it comes out dizzy.
- **Right-click** for a menu: open Claude or ChatGPT / Codex; open the agent's project folder in Finder, VS Code, Cursor,
  Terminal, iTerm or Warp (only apps you have installed), copy its path; plus shows, poses, avatar, colour, sounds, hide and quit.

## Focus Mode: only show when needed
Menu ▸ **Focus Mode: Only Show When Needed** keeps the buddy tucked into its edge tab while agents work, and brings it
out (even if you tucked it away yourself) only when something needs you:
- the agent **asks you a question**, or **finished** and it's your turn;
- a tool call seems to be **waiting for your OK** (an edit that hangs for 6 s, a command for 30 s; builds and tests are expected to take a while);
- it **edits a module you watch** (see below), **deletes files**, touches a **secret file** (`.env`, `*.pem`, `*.key`…),
  changes **more than 10 files** in one task, or **fails 3 times in a row**.

The bubble says why (in red for critical, amber for watch, green for "your turn"). Move the mouse off the buddy and it
counts as seen, and the buddy tucks itself away again. Right-click for **Open charge.ts in VS Code**, **Don't Alert for
Payments Again** or **Got It**. Sending the agent a new message clears everything.

**Watch rules** are kept on this Mac, one JSON file per project, in
`~/Library/Application Support/AgentBuddy/Watch Rules/` (never inside your repo). The first time a project is seen,
a starter file is made from its folder names (e.g. `payments`, `auth`, `migrations` → critical; `config`, `database`,
`infra` → watch; `docs` → quiet). Edit it from right-click ▸ **Edit Watch Rules…** or menu ▸ **Watch Rules**; changes apply when you save:

```json
{
  "modules": [
    { "name": "Payments", "paths": ["src/payments/**"], "level": "critical" },
    { "name": "Database", "paths": ["migrations/**", "**/schema.*"], "level": "watch" },
    { "name": "Docs", "paths": ["docs/**", "*.md"], "level": "quiet" }
  ],
  "alertOnDeletes": true, "alertOnSecretFiles": true, "alertOnLockfiles": false,
  "alertWhenMoreFilesChangedThan": 10, "alertWhenStuckAfterFailures": 3
}
```
`critical` pops out with a sound, `watch` pops out quietly, `quiet` never; the first module that matches a file wins.
Only file paths are looked at, never file contents.

## AI Director (stick figure)
An AI decides, in real time, what the stick figure does next:
- **Live director:** when the agent moves to a new step it picks a fitting animation, a mood (shown in the eyes) and a
  short line in a speech balloon ("Tests running, fingers crossed!"). On breaks it improvises every minute or so.
- **Doodles:** now and then it draws a prop on the paper: a sign with a word on it, a trophy, a rocket that takes off,
  a bug, a campfire, a flower, a big check mark, or a heart / rain cloud / question mark / arrow over its head.
- **Mouse-aware:** it remembers what you've been doing with the mouse (poking, tickling, shaking the window) and reacts,
  and it decides how it will take the next poke (fall, boing, spin, get cross, or go for a high five).
- **Talk to it:** right-click ▸ **Talk to the Stick Figure…** (or the menu-bar menu), type anything; it answers in its
  balloon and acts it out.

It uses Apple's on-device model when the Mac has Apple Intelligence (macOS 26; free, nothing leaves the Mac), otherwise
your installed Claude Code CLI with Haiku on your own Claude login (at most 40 calls an hour, only while the stick
figure is on screen). Pick one under **AI** in the menu-bar menu. The AI only sees the agent's one-line status, the
project name, your mouse actions and what you type to it, never code. It's on by default: turn it off with
**AI Director** in the menu-bar menu or the right-click menu.

## How it works
Claude Code writes every step of a session to `~/.claude/projects/**/*.jsonl`, and Codex to `~/.codex/sessions/YYYY/MM/DD/*.jsonl`.
Agent Buddy follows those files (read-only) and maps each step to an activity. For Codex, shell commands are sorted by what they do:
`cat`/`sed`/`rg` → reading, builds and tests → building, `curl` → researching, `apply_patch` → writing code. For Claude:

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

No Claude Code or Codex settings are changed, and nothing about your work leaves your Mac. The only network request
is the update check (GitHub's public "latest release" API), which can be turned off.

## Install
1. Download [`AgentBuddy.dmg`](https://github.com/shamim0902/agent-buddy/releases/latest/download/AgentBuddy.dmg) from the latest release.
2. Open it and drag **AgentBuddy** onto **Applications**.
3. Open it from Applications. It lives in the menu bar (no Dock icon); the buddy appears in the bottom-right corner.
4. Optional: menu bar ▸ **Launch at Login**.

Needs macOS 15 or later (Apple silicon or Intel) and Claude Code and/or Codex on the same Mac.
If macOS says it "could not verify" the app (a build that isn't notarized yet), open System Settings ▸ Privacy & Security
and click **Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/AgentBuddy.app` once.

## Use
- Drag the buddy anywhere; its position is remembered.
- **Launch at Login:** from the right-click or menu-bar menu.
- **Tucks away when asleep:** once every character has been asleep for a few seconds, the buddy slides into a small tab
  on the nearest screen edge (a moon while asleep, or the activity's icon). Rest the mouse on the tab or click it to
  bring it back; a new task brings it back by itself. The **×** on the last character tucks it away too (with several
  characters, × closes that one). Turn it off with **Tuck Away When Asleep**.
- **Updates:** Agent Buddy checks GitHub for a newer release at launch and every 6 hours and asks before installing
  (Install and Relaunch / Later / Skip This Version). It downloads the DMG, checks the app inside (same bundle ID, valid
  signature, same signing team), swaps itself and relaunches. Menu ▸ **Check for Updates…** checks now;
  **Check for Updates Automatically** turns the 6-hour check off. From a terminal: `AgentBuddy --update-now`.
- **Size:** Small, Medium (default) or Large, from the right-click or menu-bar menu.
- Menu bar icon: shows the current activity, **Show / Hide Buddy** (⌘B), **Move Buddy to Corner**, **Avatar** (Cat / Robot), **Cat Color**, **Quit**.
- **See every animation:** menu bar ▸ **▶ Play All Animations** (about 4 s per pose), or **Show Pose ▸** to pick one. **● Back to Live** returns to following Claude (any real agent activity also ends the demo right away). You can also launch with `--demo`.
- **Sounds** (all synthesized in the app, no audio files): a ding and a little *mew* for a new task, a chime when done, a cartoon *bwomp* on errors,
  *boop-boop?* when it needs you, a lullaby when it falls asleep (the coffee break is quiet), plus keyboard clicks, hammer taps,
  pencil scratches and a paper-plane whoosh. Menu ▸ **Sounds**: Off / Key Moments (default) / Every Action, and ▸ **Volume**.
- With several sessions open, the robot follows whichever one acted most recently; the bubble shows its project folder.

## Build
Open `AgentBuddy.xcodeproj` in Xcode and press Run, or:

```bash
xcodebuild -project AgentBuddy.xcodeproj -scheme AgentBuddy -derivedDataPath build build
open build/Build/Products/Debug/AgentBuddy.app
```

Developer helpers: `AgentBuddy.app/Contents/MacOS/AgentBuddy --render-previews <folder>` saves a PNG of every pose;
`--render-icon <file.png>` draws the 1024 × 1024 app icon.
`--render-clip <script.json> <folder>` films the stick figure and its bubble frame by frame as transparent PNGs,
following a script of timed activities (used to make the promo video).

## Releasing (outside the App Store)
Agent Buddy reads `~/.claude` and `~/.codex`, so it isn't sandboxed and is shared as a download, not through the Mac App Store.

```bash
scripts/release.sh 1.1
```

builds a universal (Apple silicon + Intel) Release app with Hardened Runtime, signs it, and makes `dist/AgentBuddy-1.1.dmg`.

One-time setup for a release other Macs open without warnings:
1. Join the [Apple Developer Program](https://developer.apple.com/programs/) and create a **Developer ID Application**
   certificate (Xcode ▸ Settings ▸ Accounts ▸ Manage Certificates ▸ +). The script picks it up automatically;
   without it the app is signed ad-hoc (fine for testing).
2. Save notarization credentials once, using an [app-specific password](https://account.apple.com):
   `xcrun notarytool store-credentials agentbuddy --apple-id <your Apple ID> --team-id <TEAM ID>`
3. Release with `NOTARY_PROFILE=agentbuddy scripts/release.sh 1.1`: it notarizes and staples the DMG.

Then publish it: `gh release create v1.1 dist/AgentBuddy.dmg --title "Agent Buddy 1.1" --notes "What's new…"`.
The website's download button always points at the newest release's DMG, and installed copies find it within 6 hours
(the release notes appear in the update prompt). Keep the asset named `AgentBuddy.dmg` and the tag `v<version>`.

The website is `docs/index.html`, served by GitHub Pages from the `docs/` folder on `main`.

## Code
- `Activity.swift`: activities, colours, and the tool/command → activity mapping for Claude and Codex
- `SessionWatcher.swift`: follows the Claude and Codex session logs and publishes what each agent is doing
- `Cat3D.swift`: the 3D cat scene: model, lighting, expressions, props, effects and smooth pose blending
- `StickView.swift`: the stick figure: IK rig, pose blending, animations, props and effects
- `CatView.swift`: the flat cat, plus the animated laptop-screen art (also used as the 3D laptop's screen)
- `BuddyView.swift`: the robot, the speech bubble, and the helper layout
- `SoundEngine.swift`: the sound synthesizer and which sound plays for which activity
- `Interaction.swift`: mouse state (hover / pokes), opening apps and folders, menu helpers
- `StickBrain.swift`: the AI Director (Apple on-device model or Claude Code CLI): prompts, throttling, chat
- `AgentBuddyApp.swift`: menu bar item, the floating window (drag, click, right-click menu), and when sounds play
- `LaunchAtLogin.swift`: the Launch at Login switch (a macOS login item)
- `UpdateChecker.swift`: checks GitHub releases every 6 hours, downloads, verifies and installs updates
- `scripts/release.sh`: Release build, signing, DMG and notarization
