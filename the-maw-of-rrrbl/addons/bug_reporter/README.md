# Bug Reporter

Dev-only in-game bug reports for Gamestorming prototypes.

Press F1 in a debug build. The game pauses on the current frame. Drag on the picture to mark the
problem, type a note, and press Send (Ctrl+Enter). Hold saves a report for later; Send held sends
all held reports as one batch. Esc closes the window. Claude's replies show at the top right.

Each report is a folder in `res://.bug-inbox/<id>/` with `shot.png`, `marked.png`, `report.json`,
`log.txt` and any save file the game registered. The addon posts the folder path to the bug channel
server on `127.0.0.1:8790` (`tools/bug-channel/server.mjs`).

Setup, game-state hooks, and how Claude handles reports: `.claude/skills/bug-inbox/SKILL.md`.
