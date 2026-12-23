---
name: bug-inbox
description: Handle in-game bug reports (F1 screenshot plus note) sent from a running Godot prototype, and set up the in-game reporter in a prototype. Use when a <channel source="bug-channel"> event arrives, when the user runs /bug-inbox, or asks to add the bug reporter to a game.
---

# Bug inbox

Anthony plays a prototype, presses F1, marks the problem on the frozen frame, types a short note and
presses Send. The report lands in this session as a channel event, or waits in the project's
`.bug-inbox/` folder if no channel session is running. This skill covers both halves: fixing a
report, and adding the reporter to a prototype.

Parts:

- `godot-base/addons/bug_reporter/` is the Godot addon. It autoloads `BugReporter`, which frees
  itself in release builds.
- `tools/bug-channel/server.mjs` is the channel server. `.mcp.json` registers it as `bug-channel`.
  It has no npm dependencies and needs Node 18 or later.
- `tools/bug-channel/claude-bugs.cmd` starts Claude Code with the channel on.

## 1. Handling a report

A channel event looks like this:

```
<channel source="bug-channel" report_ids="delve-20261217-141502-311" project="Delve" count="1">
Bug report from the running game.
Report delve-20261217-141502-311
Note: this button's text overflows
...
Files:
  G:\Godot\Gamestorming\delve\.bug-inbox\delve-20261217-141502-311\shot.png
  ...
</channel>
```

For each report, in order:

1. Read `marked.png` if it exists, otherwise `shot.png`, with the Read tool. The red marks show where
   the problem is. Look at `shot.png` as well when the marks cover the detail.
2. Read `report.json`. It has the note, the project folder, the scene path, the camera, the viewport
   size and anything the game registered under `game_state` (seed, run state, save file name).
   Read `log.txt` when the bug could be a script error. It holds the last 200 lines of the Godot log.
3. Work in the project folder that `project_dir` names, and follow that project's CLAUDE.md as well as
   the repo one. A UI text fix still goes through the "A screen is not a narrator" rule and the
   `no-ai-tells` skill.
4. Find the cause and fix it. Start from the scene in `scene` and the nodes visible in the shot. If
   the note and picture do not pin it down, do not guess at a large change. Ask instead (step 6).
5. Check the fix the way the project's README says: its test script, or a run of the scene. Say which
   checks you skipped.
6. Call the `reply` tool from the `bug-channel` server with the `report_id` and one or two sentences:
   what changed and in which file. The game shows the reply on screen, so keep it short. Use
   `done: false` for a question, and the report stays open.

Batches arrive as one event with several ids. Fix them in order, one reply per report.

Git: do not commit. Anthony commits on the PC. The reply names the files so each fix can be
committed or reverted on its own.

Godot reloads changed GDScript in the running game when the editor's Debug > Synchronize Script
Changes option is on. Scene and C# changes need a restart. Say in the reply which one applies.

## 2. /bug-inbox with no channel

When the user runs `/bug-inbox`, or the channel was not on when the report was sent:

1. Find pending reports: every `*/.bug-inbox/*/report.json` under the repo whose folder has no
   `status.json` with `"state": "done"`. Also check `user://bug-inbox` for exported debug builds
   (on Windows, `%APPDATA%\Godot\app_userdata\<project name>\bug-inbox`).
2. Handle each one as in section 1, oldest first.
3. Without the channel there is no `reply` tool. Write the reply to `reply.md` in the report folder
   and write `status.json` as `{"state": "done"}` (or `"question"`), then list the replies in chat.

Report folders are ignored by git (`.bug-inbox/` in `.gitignore`). Delete old ones only when asked.

## 3. Adding the reporter to a prototype

Every prototype in the repo has it. These steps are for a new one.

1. Copy `godot-base/addons/bug_reporter/` into the project's `addons/` folder. Where a project links
   `addons/godot_base` with a junction instead of a copy (advance-party), link `addons/bug_reporter`
   the same way. After a change to the addon in godot-base, copy it again into each project.
2. Enable "Bug Reporter" in Project > Project Settings > Plugins. That adds the `BugReporter`
   autoload (`res://addons/bug_reporter/bug_reporter.tscn`).
3. If the game already uses F1, set `bug_reporter/hotkey` in project.godot to another key code.
   Other settings: `bug_reporter/enabled`, `bug_reporter/port` (8790), `bug_reporter/inbox_dir`
   (`res://.bug-inbox`), `bug_reporter/log_lines` (200).
4. Register repro state where the game owns it, so the report can say how to get back to the bug:

   ```gdscript
   func _ready() -> void:
       if has_node("/root/BugReporter"):
           get_node("/root/BugReporter").add_state_provider("run", _bug_state)

   func _bug_state() -> Dictionary:
       return {"seed": run_seed, "turn": turn, "save_file": "user://autosave.json"}
   ```

   A `save_file` key makes the reporter copy that file into the report. Use `get_node` with the
   path rather than the autoload name, so the game still parses when the plugin is off.
5. C# projects use the same addon. GDScript and C# can share an autoload, and C# code can call
   `GetNode("/root/BugReporter").Call("add_state_provider", "run", Callable.From(...))`.

Release safety: the autoload checks `OS.is_debug_build()` and frees itself, so the panel, the hotkey
and the HTTP polling never run in a release export. Export player builds with "Export With Debug"
off. The addon files still ship inside the pack, but they do nothing. Do not exclude them with an
export filter, because the autoload entry would then point at a missing scene.

## 4. Starting the channel session

On the PC, from the repo root:

```
tools\bug-channel\claude-bugs.cmd
```

That runs `claude --dangerously-load-development-channels server:bug-channel`. Channels are a
research preview, and a custom channel needs that flag. Claude Code asks to confirm "I am using this
for local development" once per start. A plain `claude` session still starts the server, so its
`reply` and `list_pending` tools work, but channel events are dropped and reports wait in the inbox.

Only one session can own port 8790. A second session logs "HTTP listener off" to the MCP log and
keeps running without the game link.

Permission prompts still appear in the terminal. If Claude stalls after a report, look at the
terminal for an approval prompt.

## 5. Ungilded: alerts to a project thread

Remote Control and SDK sessions ignore the channel flag, so Ungilded uses
`tools/bug-channel/listen.mjs` instead. The SessionStart and Stop hooks in
`.claude/settings.local.json` start it with `asyncRewake`. When a report arrives it exits with code 2,
which wakes the session and shows it the note and folder.

- `ungilded/.bug-inbox/listener.json` names the one session that listens (`session_id`). To move the
  alerts to another session, put that session's `CLAUDE_CODE_SESSION_ID` there.
- `ungilded/project.godot` sets `bug_reporter/port` to 8791, which only the listener uses. The game
  shows "Sent" only if the listener answers. While that session is busy or closed, the game shows
  "Saved to inbox. Channel offline." and the report is delivered when the listener next starts.
- `status.json` says `delivered` once the session has the report. Write `done` after the fix.
- The `reply` tool does not reach the game on this port. Reply in the project thread.
