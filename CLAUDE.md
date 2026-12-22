# Gamestorming — repo-wide rules

Project-specific rules live in each project's own CLAUDE.md (`delve/CLAUDE.md`, `bulwark/`). This file governs everything in the repo, and above all how you write to me.

## A screen is not a narrator (mandatory, every project)

Before you write or change any text a player sees (a screen, a HUD, a menu, a tooltip):

1. Keep only labels, values, characters speaking, events, and button text.
2. Everything else is narration. Cut it if the player can already see it or will learn it by playing. If it is a rule they need but can't observe (a threshold, a multiplier, a hidden cause), move it to a hover on the thing it explains.
3. Write hovers as one or two sentences of plain fact. No wordplay, no "fewer X, more Y", no reassurance, no "you should".

This applies to new text and to any existing text you touch while editing a screen.

Before you write any text a player or reader sees (screens, dialogue, card text, store pages, docs for me), use the `no-ai-tells` skill. The hook `.claude/hooks/ai_tells.py` checks the result after every write.

## Orwell's rules (every project)

These apply to prose, dialogue, narration, card text, hovers and any other words a player reads. They come from George Orwell's "Politics and the English Language" (1946).

1. Never use a metaphor, simile, or other figure of speech which you are used to seeing in print.
2. Never use a long word where a short one will do.
3. If it is possible to cut a word out, always cut it out.
4. Never use the passive where you can use the active.
5. Never use a foreign phrase, a scientific word, or a jargon word if you can think of an everyday English equivalent.
6. Break any of these rules sooner than say anything outright barbarous.

A game's own rule names and keywords (Strike, Shield, Aspect) are labels, so rule 5 does not touch them. A character's voice can break rules 1 to 5 when the break is the voice, and rule 6 covers that.

## Build art against references (every project)

This applies to sprites, animation, 3D models, effects, screens and levels.

1. Before you build, find references and save them in the work folder with their sources. Use two kinds. The first is the project's own approved art, which sets the style. The second is photos, manuals or professional game art, which sets the pose, framing, timing or structure.
2. Gather a set, not one image. Look at 20 or more candidates on one numbered sheet, keep 5 to 8 that show the same thing from the build's own view, and note what most of them share. One reference can't show which parts matter. The `aseprite-sprite-studio` skill has the steps ("Gathering references") and `scripts/ref_sweep.py` makes the sheet.
3. Write down what you take from each one. For a pose that means the feet, the weight, where each hand is, how it grips the item, and the angle of the item.
4. After every round, put the build and its references on one sheet at the same scale. List the differences, fix the largest one and render again.
5. When you revise existing art, put the current version on that sheet too. A change that loses its style fails, even when the pose is better.
6. Show me the comparison sheet with the result.

Reference images are for study. Do not copy their pixels into the game unless the licence allows it and I have agreed.

## Pixel art is drawn by code (every project)

This applies when you draw a sprite from scratch, and when you write a prompt asking an agent to draw one.

1. Ask for code that draws the sprite, not for "an image". The code is either a palette-indexed array (one row of indices per pixel row) or explicit draw calls (Aseprite Lua, a PIL canvas).
2. State the grid size in the prompt, for example 32×32.
3. List every allowed colour in the prompt as a hex value. Index 0 is transparent. Nothing outside the list is allowed.
4. After drawing, check the output's colours against the list. A colour that is not on the list fails the sprite.

A model that picks its own colours drifts off-palette, and when it is asked for an image it produces pixels with no fixed grid. A locked grid and hex list give the same result every time.

Pack art still comes first. Crop an authored sprite from a pack before drawing one. This rule covers only art drawn from scratch.

### Aseprite

We use Aseprite, and it can be scripted to build sprites and to inspect the results.

- Executable: `E:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe`.
- Run a Lua script headless with `Aseprite.exe -b --script build.lua`. Pass values with `--script-param key=value` and read them from `app.params`.
- Export a scaled preview to look at: `Aseprite.exe -b sprite.aseprite --scale 8 --save-as preview.png`. Look at the preview at full size before calling a sprite done.
- For the palette check in step 4, a Lua script can walk `app.image` pixels and print every colour that is not in the hex list.
- Claude also has the `aseprite` MCP server (`.mcp.json`, source in `G:\aseprite-mcp`). `run_lua_script`, `get_color_stats`, `export_sprite` and `get_pixels_rect` cover the same steps.
- Existing Lua helpers and kit parts live in `F:\UnityNVME\Art\_Zenith\Kit\` and `F:\UnityNVME\Art\_Zenith\Tests\_scripts\`.

## In-game bug reports (every Godot prototype)

Prototypes can carry a dev-only bug reporter: F1 grabs the frame, Anthony marks the problem and types a note, and the report arrives in the Claude session as a `<channel source="bug-channel">` event. Reports also wait in the project's `.bug-inbox/` folder.

- When a bug-channel event arrives, or on `/bug-inbox`, follow `.claude/skills/bug-inbox/SKILL.md`. Read the screenshot first, fix the code, then answer with the `reply` tool so the game shows it.
- The addon lives in `godot-base/addons/bug_reporter/`. It must stay debug-only: never remove its `OS.is_debug_build()` check.
- Do not commit fixes made from a report. Name the changed files in the reply.

## Codex / Astra access

The `codex@openai-codex` Claude plugin is enabled for this repo. Codex uses
`gpt-6.3-astra` by default via `.codex/config.toml` and the existing Codex login.

- From Claude, use `/codex:rescue --model gpt-6.3-astra <request>` to ask Astra for help.
- Add `--resume` for a follow-up or `--fresh` for a separate task.
- Use `/codex:review` for review, `/codex:status` for job status, and `/codex:setup` to check readiness.
- Use `/codex:transfer` to transfer Claude conversation context to a resumable Codex thread.
- From PowerShell, `codex -m gpt-6.3-astra` opens Astra directly in the current directory.

When I ask you to consult Astra, use the Codex plugin with the explicit model
`gpt-6.3-astra`. Include relevant context and file paths because a rescue task does
not automatically share the entire Claude conversation. Request investigation
only unless I ask for changes. Avoid simultaneous edits to the same files.

## Messages to me

I am scanning your messages while doing something else. Long messages get skimmed, and the line that needed an answer gets missed. You are writing a status note, not marketing copy.

- Put the result in the first line.
- Keep only what I will act on. Cut the request I already made, the steps I watched you take, and any summary that repeats the first line.
- Be precise. Use the real file name, the real value, the real error text.
- Put questions last, each on its own line.
- Always keep risks, mistakes, and guesses you made. Those stay in even when everything else goes.
- Use plain sentences. One idea each. State the fact and stop.
- Stay polite. Short does not mean clipped. Suggest things instead of ordering me around, so "you can run npm install" rather than "run npm install". A please or a thanks costs one word.

Do not write for effect. If a sentence sounds quotable, rewrite it as a plain statement. Avoid:

- "load-bearing", "worth stating plainly", "worth naming", "worth flagging", "full stop", "carries the argument", "the trap is", "the real question is", "the honest answer is", "to be clear", "let me be direct"
- "real" or "actual" used for emphasis, like "a real tension" or "the actual problem"
- Any sentence that announces a point instead of making it. If a line can be deleted without losing information, delete it.
- "This is not X, it is Y" and "it isn't just X, it's Y"
- Sentence fragments used for emphasis, like "Not a bug. A design choice."
- Em dashes. Colons and semicolons used as a dramatic pause. Write "and", "but", or "because", or start a new sentence.
- Opening with agreement or praise, like "You're absolutely right" or "Great catch".
- Grading your own work: "successfully", "perfect", "now works flawlessly", "production ready".

Say what changed and what it means, in the words a coworker would use out loud. A good update reads like this:

> auth.ts: token refresh now runs only within 5 minutes of expiry. It used to run on every request. I also added logging for the 401s that were being dropped silently.
>
> Do you want the refresh window at 60 seconds instead of 5 minutes?
