# Gemellion build plan

## Context

Gemellion (`designs/gemellion.md`) is a small turn-based match-3 duel set in Ungilded's Aurenthal. The goal is a bite-size game published on itch, then Steam. The design doc fixes the rules, the four launch classes, the greybox gates (section 9), the art direction and asset map (section 14), and a four-step build order (section 11): greybox, roster + art + juice, online, itch release. Each step needs the user's approval before it starts.

The user wants the build run by an orchestrator with parallel worker agents. Settled 2026-11-29:
- Orchestrator: the main session on Fable or Opus (the user picks with `/model`). It writes contracts and briefs, reviews, integrates, keeps the tracker and reports. It does not write game code.
- Workers: Sonnet for well-specified modules, data, UI and tools; Opus for judgement-heavy modules and for review. No Haiku.
- Waves: a mix. Agent calls from the main session for judgement-heavy waves (rules engine, AI, online). Workflow scripts for wide, well-specified waves (art import, widgets, menus, juice).
- Isolation: file ownership in the shared tree, no git.

Zenith (`zenith/`) supplies the patterns, written fresh: a pure RefCounted engine, `Referee.submit(seat, wire) -> String`, `SeatView`, `sim_for` determinised clones for a fair AI, events played one beat at a time, custom SceneTree test suites printing "N checks, M failures", Wilson-interval sim reports with `--shard=i/n`, and an ENet server with rooms, clock and rejoin. Nothing Zenith-specific carries over (keys, IP, certificate, itch target, card rules).

## Operating model

**Roles**
| Role | Model | Owns |
|---|---|---|
| Orchestrator | main session (Fable or Opus) | `docs/contracts.md`, `BUILD_TRACKER.md`, `gemellion/CLAUDE.md`, `project.godot`, the test list, every `--import` pass, user reports |
| Engineer | Opus agent | the turn and cascade engine, AI, sim metrics, net transport, server, reconnect |
| Builder | Sonnet agent | marks, economy, verbs and data, UI scenes, widgets, tools, menus, audio, release scripts |
| Reviewer | Opus agent, read-only plus test runs | review of the engine (end of wave 1B), the AI, and the online referee before they are accepted |

**Agent definitions** (created in Phase 0 under `.claude/agents/`): `gemellion-builder.md` (model sonnet), `gemellion-engineer.md` (model opus), `gemellion-reviewer.md` (model opus, no Write/Edit). Each carries the standing rules so briefs stay short:
- Edit and Write tools only, no sed or patch scripts, no git, UTF-8 without BOM.
- GDScript per root `AGENTS.md`: explicit types, no `:=` from Dictionary, Array or JSON reads, tabs, LF, snake_case files, one class per file, autoloads in `scripts/autoload/` without `class_name`.
- `core/` and `ai/` are RefCounted only (no Nodes, autoloads or scene access).
- Workers never add a new `class_name` file. The orchestrator creates every planned class as a stub (with its `class_name`) at the start of a wave and runs the one `--import`; workers fill the bodies. A private helper a worker needs is a `preload` constant. This keeps parallel headless test runs free of import races.
- Godot exe `G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe`. Windowed runs go off-screen with NO_FOCUS and never capture the mouse.
- Never change design numbers, skill text or lore. Propose the change in the report.
- Never run long simulations. Smoke sims only, at the size the brief gives.
- Report, don't edit the tracker.

**Task brief** (one per worker): goal, contract excerpt, owned files (create or edit), files to read, files not to touch, acceptance tests by name, commands, report format (files changed, test output, deviations, open questions).

**Wave loop**
1. Orchestrator freezes the contracts the wave needs, creates the wave's class stubs, runs `--import`, and writes the briefs.
2. Workers run in parallel, at most 4 per wave (CPU cap), each with its own files.
3. A worker that needs a contract change stops and reports. The orchestrator decides and re-briefs.
4. Wave end: orchestrator runs `--import` if scenes or assets were added, then every suite, then a mutation check on each module the wave finished (`tools/mutation/mutate.py`, at least 80% killed, every survivor classified as equivalent or as a missing test), reviews the diffs and the tests against `docs/testing.md`, updates `BUILD_TRACKER.md`, and reports to the user.
5. Workflow waves use a pipeline: each task's builder, then a verify agent that runs the suites and reads the diff against the brief; ten agents at most per workflow.

**Tracker** `gemellion/BUILD_TRACKER.md`, in the shape of `ungilded/ENGINEERING_TRACKER.md`: a rules block, a work queue table (ID, wave, target, model, status, owned files, depends on), one evidence section per ID (checklist, evidence, validation numbers, risks, remaining), and a dated verification block at each wave end. Status is Backlog, In progress, In review, Done or Blocked, and Done needs its acceptance checks passed.

**Test output**: every suite prints `N checks, M failures` and then `TEST RESULT: PASS` or `TEST RESULT: FAIL (n)` and exits 0 or 1, combining Zenith's and Kotodama's conventions so scripts can parse either line.

**Simulations**: one sim agent at a time, at most 6 shard processes. Smoke size (200 duels) runs freely. Gate-size runs (about 2,000 duels per pairing) run only after the user says yes, per the standing no-long-sims rule.

## Phase 0: Foundations (orchestrator, plus 2 Sonnet builders)

1. Rescue the art tools from the session scratchpad before it is cleared: `build_sheet.py`, `sapper_lineup2.py`, `palette_check.py`, `safe_unzip.py` into `gemellion/tools/art/`.
2. Project skeleton `gemellion/`: `project.godot` with `viewport_width=640`, `viewport_height=360`, `window/stretch/mode="viewport"`, `window/stretch/scale_mode="integer"`, `default_texture_filter=0` (nearest), `renderer/rendering_method="gl_compatibility"`, window size 1920x1080, Pixeloid as the theme font. No repo project uses a small viewport yet, so a one-screen probe checks the 3x scaling before anything else builds on it. Folders `core/`, `core/verbs/`, `ai/`, `data/classes/`, `scenes/`, `scripts/`, `tests/`, `tests/sim/`, `tools/`, `assets/`, `docs/`.
3. Orchestrator writes `gemellion/CLAUDE.md`, `docs/contracts.md` and `BUILD_TRACKER.md`. The contracts cover:
   - Purity and determinism: the same seed and commands give the same events.
   - Data: `Cell` (gem, mark, mark turns, fuse count), `Board` (8x8 from a `SIZE` constant, cells, per-board seeded refill stream, next-gem row), `Seat` (class, HP, guard, mana by colour, cooldowns, Ward, Riposte, Daze, Hex), `Duel` (two boards, two seats, active seat, turn number, Surge used this turn).
   - Commands `{type: swap, a, b}` and `{type: cast, skill, target}`. Each prompt lists the legal options and nothing else is accepted.
   - Event types: swapped, matched (cells, colour, size, wave), mana, damage (guarded part), refill, mark placed, cracked, expired, fuse tick, fuse blast, reshuffle, cast, blocked, reflected, surge, extra turn, turn end, duel over.
   - Referee API: `setup(classes, seed)`, `submit(seat, command) -> String`, `take_updates()`, `view_for(seat)` (hides the refill stream past the next row), `sim_for(seat, seed)`.
   - Class data `data/classes/<id>.json`: HP, affinity, pattern cells, passive, four skills with slot, cost, cooldown, target, steps (verb, area, params) and riders.
   - Verb resolvers `core/verbs/<verb>.gd`, one per keyword, each `static func apply(ctx, step) -> void` that appends events.
   - The turn sequence, written out step by step, because parallel modules disagree here first: start of turn, action, the resolve loop per wave (match, crack adjacent Stone, defuse, remove, mana and damage, gravity, refill), Surge check once per turn, passive, Extra turn decision (rule 9), then end-of-turn ticks for the active seat's marks, statuses and cooldowns.
   - Who scores what: own matches score for the owner, anything an enemy skill or a Fuse blast removes or matches scores for nobody (including the cascades it causes), Guard takes damage first, and the order of Ward, Riposte and Hex checks.
   - A rules-question list. Anything the doc leaves open (whether two Extra turn sources stack, whether L and T shapes count as one match, whether cascades caused by an enemy skill can Surge) goes to the user before Wave 1A starts.
4. Builder 0A (Sonnet): test harness `tests/run_core.gd` that discovers `tests/core/test_*.gd` (nobody edits the runner), a `TestCase` base with `check`/`eq`, the two result lines, exit code; `tools/test.ps1` running every suite; the 3x scaling probe scene.
5. The orchestrator writes the three agent definition files.
6. Rulings (from the Opus critique): `docs/rulings.md` lists every rule the doc leaves open, each with a proposed answer. The user approves it before the contracts freeze. Engineering calls the orchestrator makes itself: one refill stream per column so the next-gem row is honest, separate RNGs for reshuffles and cracks.
7. Engineer 0C (Opus), after the rulings: the stubs are the contract. Every public typed signature, frozen: `GameEvent {type, seat, board, cause, wave, data}` (cause = swap, skill id, surge, tick), `MatchRecord {cells, colour, size, wave, scorer}`, `ResolveCtx`, mark hooks (`can_swap`, `can_match`, `on_matched`, `on_adjacent_match`, `tick_owner_turn_end`, `reset_thaw`), `Economy.score(record)`, a verb registry (verbs carry no `class_name`). Frozen data classes `Cell`, `BoardData`, `SeatData`, the board DSL, and golden cross-module scenarios (DSL board + command + expected events) that stay pending until the engine passes them. Every helper and scene file the next wave needs is listed so the one `--import` covers it.
8. The turn pipeline goes into `docs/contracts.md` as pseudo-code (validate, pay, start cooldown, intercept, resolve, cascade, score, Surge, passive, Extra turn, end-of-turn ticks in a fixed order) with worked examples for Cooldown 2 and Lasts 3.
9. The Opus reviewer reads the contracts and stubs before Wave 1A starts.

Exit: the empty suites run green headless, the DSL round-trips a board, the 3x scaling probe looks right, the user has answered the rules questions and seen the contracts.

## Phase 1: Greybox (doc build step 1)

Goal: Mason vs Fencer, hot-seat and vs AI, coloured squares, and a headless AI-vs-AI report against section 9.

**Wave 1A** (agent calls, 4 in parallel, contracts only between them)
| Id | Model | Owns | Work |
|---|---|---|---|
| G1 | Opus | `core/board.gd`, `matcher.gd`, `refill.gd`, `marks.gd` | Swaps, matches of 3/4/5, cascade waves returning `MatchRecord`s, per-column refill through the next-gem row, legal-swap scan, reshuffle that keeps marks, and the marks (Stone, Lock, Fuse, Fog), because gravity and marks are the tightest coupling in the core |
| G3 | Sonnet | `core/seat.gd`, `economy.gd` | `Economy.score`: mana with affinity bonus and caps, Hex redirect; damage, Guard, Mend, owner-turn durations, cooldowns, Daze, win check, second player's start mana |
| G4a | Sonnet | `core/verbs/*.gd` | The verbs Mason and Fencer use (Convert, Harvest, Shatter, Strike, Guard, Extra turn, Daze, Riposte). Steal, Hex, Cleanse, Ward, Mend and Gain move to R1 and R2 |
| G4b | Sonnet | `core/riders.gd`, `areas.gd`, `core/class_loader.gd`, `data/classes/mason.json`, `fencer.json` | The 5 riders, Pattern anchors and edge clipping and the other areas, the class loader, Mason and Fencer data copied from doc section 7 |

Each ships its own tests built on the board DSL. G1 also owns `tests/support/gen.gd` and the first property tests. The verbs (G4a) call the other three modules, so their tests pend on those modules' `IMPLEMENTED` flags during the wave; G4a is resumed for a fix pass once G1, G3 and G4b land, and the wave is not done while any test pends on a delivered module.

**Wave 1B** (agent calls)
1. G5a (Opus): `core/duel.gd`, the turn engine. It joins G1, G3 and G4 through the contract's pipeline: swap or cast, Extra turns (one per turn, rule 9), Surge once per turn, passives, Ward and Riposte interception, end-of-turn ticks. It makes the golden scenarios pass.
2. G5b (Sonnet, once G5a's API is frozen): `core/referee.gd`, `seat_view.gd`, the legal-option list, `view_for`, `sim_for`, a determinism test, `ai/random_player.gd` behind the shared `choose(referee, seat)` interface, and a fuzz test of about 500 random duels with no errors and no stuck duels. Then the Opus reviewer reads the whole core against doc sections 3 to 5 and the rulings before anything builds on it.
3. Then three in parallel. G7 and G8 use the random player until G6 lands, so neither waits on the AI:
   - G6 (Opus): `ai/ai_player.gd` and per-class profile JSON. One-ply scorer on `sim_for` clones (at most 112 swaps, 64 targets per Pattern skill), about 3 samples seeded from the duel seed and turn number, an earned Extra turn scored on its own. Information-boundary test.
   - G7 (Sonnet): `scenes/greybox/duel_greybox.tscn` and its script. Coloured squares, next-gem row, numbers for HP, guard, mana and cooldowns, skill buttons with keyword hovers, click to swap, cast targeting, event log, hot-seat or vs AI (AI on `WorkerThreadPool`), restart with seed. One off-screen screenshot as evidence.
   - G8 (Sonnet): `tests/sim/sim_match.gd`, `sim_report.gd` (Wilson 95%), `tools/sim.ps1` with `--shard=i/n` and a merge step. Measures every section 9 gate, including the share of enemy-board changes from skills versus Surges, and flags stuck or 80-turn duels.

**Gate 1**: all suites green, determinism test green, smoke sim clean. With the user's OK, the gate sim. The orchestrator reports it against section 9 with any number changes as proposals. The user plays hot-seat. Approved number changes go into `data/classes/*.json` through a Sonnet builder.

## Phase 2: Roster, look and juice (doc build step 2)

**Wave 2A roster** (agent calls, Sonnet)
- R1 Sapper: Cleanse and Gain verbs, data, Plant and Short Fuse cases, passive (next Plant free), AI profile.
- R2 Thief: Steal, Hex, Ward and Mend verbs, data, passive (Steal 2 of the largest), AI profile.
- R3: four-class round-robin smoke sim; the gate-size run on the user's OK. Section 9 for all four classes.

**Wave 2B look** (Workflow script, runs beside 2A because the files don't overlap)
- A1 (Sonnet): `tools/art/import_art.py`, built from the rescued `build_sheet.py`. It crops every asset in doc section 14 into `assets/` and runs the crop audit and palette check against the Raven sheets. Per-folder `SOURCES.md`.
- A2 (Sonnet): a Godot Theme `.tres` (Kenney panel-border-015 tinted, 9-slice margin 4, palette fills, Pixeloid 9 and Alagard 16) and widget scenes `scenes/ui/` (mana bar, HP bar, skill button with three states, hover panel, portrait frame, board cell).
- A3 (Sonnet, after A1 and A2): `scenes/duel/duel.tscn` laid out as the mock, plus a presenter that plays referee updates one beat per event, as in Zenith's `duel_view.gd`.
- A4 (Sonnet): title, mode select, class pick, results, settings (volume, fullscreen). Text follows "a screen is not a narrator" and passes the ai_tells hook.

**Wave 2C juice** (Workflow script)
- J1 (Sonnet): swap, pop, fall and cascade animation, pitch rising per wave, damage floaters, mark place, crack and blast.
- J2 (Sonnet): audio buses, the SFX map from the doc, music, volume settings.
- J3 (Sonnet, the only render agent at that time): match pop, sparkle and Fuse blast sheets from the PolyBlocks pixel renderer, palette-checked.
- J4 (Sonnet): portrait expression swaps for hit and cast, where a pack has frames.

**Gate 2**: four-class gates met, palette check clean on every shipped image, screenshots at 3x, the user plays the full look. An adversarial UI review on request.

## Phase 3: Online (doc build step 3, agent calls)

| Id | Model | Work |
|---|---|---|
| N1 | Opus | `Net` autoload, ENet with DTLS behind a transport class, `PROTOCOL` constant, rules fingerprint, wire forms from the core's `to_dict` |
| N2 | Opus | `--server` entry, rooms with 5-character codes, one host per room running the same referee, Linux server export preset |
| N3 | Sonnet | Host and join lobby, connection states and errors |
| N4 | Sonnet | Pure clock with a time bank. A timeout loses. Clock plate on the duel screen |
| N5 | Opus | Rejoin token, grace window, `catch_up(seat)` |
| N6 | Sonnet | Casual FIFO queue |
| N7 | Sonnet | Fresh `deploy.ps1` and `install.sh` for a new host and service name. The user runs the deploy |

Tests: a headless two-client network suite, and the Opus reviewer on N1, N2 and N5.
Gate 3: two local clients finish a duel, a live duel with the user, and the protocol doc matches the code.

## Phase 4: itch release (doc build step 4)

- L1 (user and orchestrator): confirm the terms for the six packs without licence files (Raven, Captainskeleto, 2D Medieval Backgrounds, Echoes, EffectBlocks, Alagard). `CREDITS.md` lists each folder's `SOURCES.md`.
- L2 (Sonnet): export presets (Windows client, Linux server), `config/version`, `tools/release.ps1` that runs every suite and exports. The user runs `butler push`.
- L3 (Sonnet): `store/itch/` page, description, cover and screenshots from a `--dev-screenshot` flag. Copy passes `no-ai-tells`.
- L4 (Sonnet, optional): F8 feedback form with a new relay and key.
- L5 (orchestrator): exported build smoke test in a clean folder, all suites green.

Steam gets its own plan after the itch release.

## Decisions and when they are needed

- Gate 1: number changes from the sims, and 7x7 or 8x8 (the board size is a constant, so the sim can test both).
- Before A4: in-world words for mana, HP and skills.
- Before Phase 3: which server host.
- Before Phase 4: licence answers, itch page name and price.
- Blind pick waits for the alternates after launch.

## Risks

- Lower-tier workers drift from the contracts. Small tasks, frozen contracts, tests in every brief and a review at each wave end hold this.
- Godot import races between parallel workers. Workers add no `class_name` files; the orchestrator stubs each wave's classes and runs the only `--import`.
- The scratchpad art tools can vanish at any time, so Phase 0 rescues them first.
- Section 9 gates need long sims, which the standing rule forbids without the user's OK. Each gate run is asked for.
- G1 and G5a hold most of the rules risk. Both go to Opus, and the reviewer reads the contracts before 1A and the core after 1B.
- A half-written file with a parse error breaks every script that names its class. Frozen data classes, one test file per module, and verbs without `class_name` limit the damage.

## Verification

- Each task: its own tests through `& $godot --headless --path gemellion -s tests/run_core.gd` (or its suite), output in the report.
- Each wave: the orchestrator runs `tools/test.ps1` (every suite), the determinism test, and reads every diff against its brief.
- Each phase: the gate above, then the user's approval before the next phase starts.
- Visual checks: off-screen windowed runs at 1920x1080 (3x), screenshots under 1900 px, sent with SendUserFile.
