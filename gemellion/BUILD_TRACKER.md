# Gemellion build tracker

The plan is `docs/build_plan.md`, the contracts are `docs/contracts.md`, and the rulings are `docs/rulings.md`.

## Rules

- Status is Backlog, In progress, In review, Done or Blocked. A task is Done only when its acceptance checks pass and the orchestrator has read the diff.
- Workers own the files their task lists and report back. Only the orchestrator edits this tracker, the contracts, the rulings and `project.godot`.
- Each phase starts on the user's approval. Gate-size simulations run only on the user's say-so.
- At most 4 workers and 6 Godot processes at once.

## Work queue

| ID | Wave | Target | Model | Status | Owned files | Depends on |
|---|---|---|---|---|---|---|
| 0.1 | 0 | Skeleton, `project.godot`, rescued art tools, fonts | orchestrator | Done | `project.godot`, `tools/art/`, `assets/fonts/` | |
| 0.2 | 0 | `CLAUDE.md`, agent definitions | orchestrator | Done | `CLAUDE.md`, `../.claude/agents/gemellion-*.md` | |
| 0A | 0 | Test harness, `test.ps1`, 3x scale probe | Sonnet | Done | `tests/run_core.gd`, `tests/support/test_case.gd`, `tools/test.ps1`, `scenes/dev/scale_probe.tscn` | 0.1 |
| 0A2 | 0 | Runner fails a test on a script error or zero checks | Sonnet | Done | `tests/run_core.gd`, `tests/support/error_trap.gd` | 0A |
| 0.3 | 0 | Rulings | orchestrator + user | Done (user ruled M2, M5, T1, E4; the rest stay open to change until Wave 1A) | `docs/rulings.md` | |
| 0.4 | 0 | Contracts | orchestrator | Done (frozen; `docs/api.md` wins on names) | `docs/contracts.md` | 0.3 |
| 0C | 0 | Typed stubs, frozen data classes, board DSL, golden scenarios, verb registry, `docs/api.md` | Opus | In review (0R) | `core/*.gd`, `core/verbs/`, `ai/random_player.gd`, `tests/support/board_dsl.gd`, `tests/core/test_golden.gd`, `test_data.gd`, `test_dsl.gd`, `data/rules.json`, `docs/api.md` | 0.3, 0.4, 0A2 |
| T0 | 0 | Testing standard, from published test practice | orchestrator | Done | `docs/testing.md`, agent definitions, `CLAUDE.md` | |
| T2 | 0 | Mutation-check tool with a fixture and self-test | Sonnet | Done | `tools/mutation/` | T0 |
| T1 | 0 | Test folders by level (`unit`, `integration`, `property`), runner `--suite=` | Sonnet | Done | `tests/run_core.gd`, test file moves | 0C |
| 0R | 0 | Review of contracts, stubs and the 0C tests against `docs/testing.md`; re-derive the golden scenarios; mutation runs on the finished code | Opus reviewer | Done (accept with fixes) | none | 0C, T1, T2 |
| 0F1 | 0 | Unit test fix pass: fluff out, named gaps in, `expect_errors` in the harness, mutation tool argument and README fixes, logic and default scores reported apart | Sonnet | Done (unit level 198 checks, 0 pending; selftest PASS; scores not re-measured with the split) | `tests/unit/`, `tests/support/test_case.gd`, `tests/run_core.gd`, `tools/mutation/` | 0R |
| 0F2 | 0 | Stub fix pass: rulings into stubs and `docs/api.md`, `sim_for` seed leak contract, class-file validation table, stricter class parsing | Opus | Done (204 checks, 0 failures, 38 pending) | doc comments in `core/`, `docs/api.md` | 0R |
| 0F3 | 1B | Golden additions the review asked for: E17a removal check, Edge, M9 (two), Mason's passive on turns in a row, a blast-made match | Opus | Done (43 goldens pending on `Duel`; the five new ones are not independently re-derived) | `tests/integration/test_golden.gd` | 0F2 |
| G1 | 1A | Board, matcher, refill, marks, `gen.gd`, board property tests | Opus | In review (follow-up: a failed reshuffle is quiet, ruling M9a) | `core/board.gd`, `matcher.gd`, `refill.gd`, `marks.gd`, their tests | 0F2 |
| G3 | 1A | Economy and statuses | Sonnet | In review | `core/economy.gd`, `statuses.gd`, their tests | 0F2 |
| G4a | 1A | Verbs for Mason and Fencer | Sonnet | In review (fix pass running: one wrong test expectation, 27 tests newly live) | `core/verbs/*.gd`, `tests/unit/test_verbs.gd` | 0F2 |
| G4b | 1A | Riders, areas, class loader, Mason and Fencer data | Sonnet | In review | `core/riders.gd`, `areas.gd`, `class_loader.gd`, `data/classes/`, their tests | 0F2 |
| G5a | 1B | Turn engine, pass command (M9a), duel property test | Opus | Done (all 44 goldens pass unedited; 1270 checks, 0 failures, 0 pending) | `core/duel.gd`, `tests/unit/test_duel.gd`, `tests/property/test_duel_props.gd` | G1, G3, G4a, G4b |
| G1b | 1B | Speed: `legal_swaps` rebuilt a board array per candidate | Opus (G1 resumed) | Done (6.77 ms to 0.40 ms per call on 8x8; same swaps, same order) | `core/board.gd` | G5a |
| G5b | 1B | Referee (real duel hidden), view, random player, no-leak tests, 20-duel fuzz with a pacing summary | Sonnet | Done (1338 checks, 0 failures, 0 pending) | `core/referee.gd`, `seat_view.gd`, `ai/random_player.gd`, their tests, `tests/property/test_fuzz_duels.gd` | G5a |
| G5R | 1B | Review of the core for rule errors (ran beside G6, G7, G8) | Opus reviewer | Done (sound; no rule errors; class files match the design) | none | G5b |
| G6 | 1B | AI: one-ply evaluator on `sim_for` clones, profiles as data | Opus | Done (12 of 12 against the random player; about 20 ms per choice; suite 1415 checks, 0 failures) | `ai/ai_player.gd`, `ai/ai_valuation.gd`, `ai/ai_board_scan.gd`, `data/ai/`, its tests | G5b |
| Gate 1 | 1 | Greybox gates, user playtest, number changes | orchestrator + user | In review (user) | `data/classes/*.json`, `data/rules.json` on the user's say | G6, G7, G8, G5R |
| G7 | 1B | Greybox duel screen, playable hot-seat and against a computer seat | Sonnet | In review (user playtest; shots read by the orchestrator; set as the main scene) | `scenes/greybox/`, `scripts/greybox/`, `data/keywords.json`, `tests/scenes/` | G5b |
| G8 | 1B | Simulation harness and gate report | Sonnet | Done (200 random duels in 56 s, or 23 s on 4 shards with an identical report) | `tests/sim/`, `tools/sim.ps1`, `tests/unit/test_sim_report.gd` | G5b |

| A1 | 2B | Art import from the packs: gems, marks, icons, borders, portraits, backdrop, title font, palette, the mock rebuilt as a pixel target | Sonnet | Done (53 files, audits pass; mock target read by the orchestrator and matches the approved mock) | `tools/art/import_art.py`, `assets/` | G7 |
| A2 | 2B | Theme and widgets: panels, bars, skill button, hover panel, portrait frame, board view, gallery page | Sonnet | Done (gallery read by the orchestrator beside the mock; widgets match apart from the asked corrections; hover and press signals not exercised by a test) | `tools/art/build_ui.py`, `assets/ui/`, `scenes/ui/`, `scripts/ui/`, `scenes/dev/ui_gallery.tscn` | A1 |
| A3 | 2B | The real duel screen, laid out as the approved mock, on the greybox's proven input logic and tests; pause panel, event log, last-move outline, end panel | Sonnet | In review (user); follow-up running: hover placement, chip hovers, turn label, setup hover, title-to-duel flow test | `scenes/duel/`, `scripts/duel/`, `tests/scenes/duel_smoke.*`, `flow_smoke.*` | A2 |
| A4 | 2B | Title, duel setup (class and player per seat, seed), settings | Sonnet | In review (user) | `scenes/menu/`, `scripts/menu/`, `tests/scenes/menu_smoke.*` | A2 |
| I1 | 2B | Information display redesign: skill card (header, card text with live numbers, outcome chips, keyword rules on held Alt), cost shortfall on buttons, icon event feed, keyword icons | Opus | In review (user; shots sent) | `scripts/ui/skill_card.*`, `event_feed.*`, `skill_button`, `hover_panel`, `scripts/duel/hovers.gd`, parts of `duel_screen.gd`, `scenes/dev/info_gallery.tscn` | A3 |
| J1a | 2C | Animation presenter: display model that replays events exactly, beat list, board view animation support, sandbox with contact sheets | Opus | Done (display equals the view after each of 2998 commands in 20 duels; cascade sheet read by the orchestrator) | `scripts/duel/presenter.gd`, `scripts/duel/anim/`, `scripts/ui/board_view.gd`, `scenes/dev/presenter_sandbox.tscn`, `tests/scenes/presenter_smoke.*` | A3 |
| J1b | 2C | Wire the presenter into the duel screen: play each update, lock input while it plays, floats on the HP row, chips for Surge and Extra turn, button flash for a cast, portrait expressions, skip, an Animation setting | Sonnet | In review (user) | `scripts/duel/duel_screen.gd` | I1, J1a |
| J2 | 2C | Audio: import the Kenney packs and the music, buses, the SFX map from the design doc in `data/audio.json`, volume settings | Sonnet | In review (user must listen; nothing was heard during the task) | `assets/audio/`, `scripts/duel/audio.gd` | J1b |
| J3 | 2C | Juice pass: shards on a match, bigger 4s and 5s, a wave multiplier, mana motes flying to the bars with a bar pulse and count-up, skulls flying to the portrait with an HP ghost band, mark effects, the active board lit | Opus (the J1a engineer, resumed) | In review (user): both phases done and in the real duel screen | `scripts/duel/presenter.gd`, `anim/`, `scripts/duel/fx/`, `board_view`, `seat_panel`, `mana_bar` | J1b |
| Tune | 1 | HP and Mason tuning pass (sim overrides, six variants of 200 duels) | Sonnet + orchestrator | Parked until the user asks | `tests/sim/` | Gate 1 |

Phase 2 started on 2026-11-30 at the user's word ("functionally its working but its really hard to read in greybox form ... move ahead with the next round of buildout to make it more presentable"). Wave 2A (Sapper and Thief) and Wave 2C (juice) are in `docs/build_plan.md` and follow the look. Phases 3 and 4 join this table later.

## Evidence

### 0.1 Skeleton

- [x] `project.godot`: 640x360 viewport, stretch mode viewport, integer scale, nearest filter, GL Compatibility, Pixeloid Sans 9 as the theme font.
- [x] Art tools copied from the session scratchpad to `tools/art/` (12 scripts, among them `build_sheet.py`, `palette_check.py`, `safe_unzip.py`).
- Deviation from the plan: the default window is 1280x720 (2x) so it fits a 1080p desktop with a title bar. 1920x1080 gives 3x.

### 0A Test harness and scale probe

- [x] `tests/run_core.gd` finds `tests/core/test_*.gd`; `--only=<name>`; an unknown flag exits 1.
- [x] `tools/test.ps1` exits 0 on a clean tree and 1 on a failing one (worker's check).
- [x] Probe at 1920x1080: viewport 640x360, integer stretch, each Label holds exactly 2 colours. Shot: `tools/shots/scale_probe.png`.
- Validation (orchestrator run, 2026-11-29): `6 checks, 0 failures, 1 pending`, `TEST RESULT: PASS`, exit 0. Shot read: text edges hard, squares exact.
- Font import: `antialiasing=0`, `hinting=0`, `subpixel_positioning=0`, `oversampling=1.0` in both `.ttf.import` files.
- Remaining: a script error inside a test method counted as ok, and so did a method with no checks. Task 0A2 closes both.
- Risk: non-integer window sizes such as 1600x900 are unchecked.

### 0A2 Runner error capture

- [x] A script error inside a test method fails that method (`error_trap.gd`, a `Logger` registered with `OS.add_logger`).
- [x] A method with no checks fails with `no checks ran`. A file that fails to load fails the suite.
- [x] Warnings do not fail a test; `push_error` does.
- Validation (orchestrator, 2026-11-29): a temp test with a null call and an empty method printed `1 checks, 2 failures`, `TEST RESULT: FAIL (2)`, exit 1. Clean tree: `6 checks, 0 failures, 1 pending`, PASS, exit 0.
- Risk: an uncaught error directly in a `SceneTree._init` hangs the process before `quit()`. The runner calls tests one level down, so it is safe. A new `-s` script could hang this way.

### 0.3 Rulings

- User, 2026-11-29: M2 longest line, M5 any wave grants the Extra turn, T1 counts tick once per run, E4 Guard keeps the larger.
- Follow-up for the design doc: keyword hovers say "turns" where the rule now counts runs. The wording gets its pass with the menus (task A4).

### 0C Stubs, data classes, golden scenarios

- [x] Data classes complete and tested; 33 files in `core/`, 9 verb stubs, `ai/duel_player.gd` and `random_player.gd`. Every logic stub has full typed signatures, a doc comment with ruling ids, and `const IMPLEMENTED: bool = false`.
- [x] `docs/api.md`: class list, signatures, step vocabulary for class files, the joins, files and tests per task, differences from the contracts.
- [x] 58 data tests, 11 DSL tests, 39 golden scenarios (38 pending on `Duel`, one live check that the fixtures parse). A test loads every script under `core/`, `core/verbs/` and `ai/`, and another scans them for Node, `Time`, `OS` and global-RNG calls.
- Validation (orchestrator, 2026-11-29): `154 checks, 0 failures, 39 pending`, `TEST RESULT: PASS`.
- The engineer checked that the smoke tests can fail: a `randi()` call planted in a verb failed the purity test, and a parse error failed the load.
- Readings the engineer had to choose are now rows in `docs/rulings.md` ("Readings fixed in task 0C").
- Risks: the golden expectations are one engineer's hand cascades, so review 0R re-derives a sample; a module owner who forgets to set `IMPLEMENTED` leaves dependent tests pending, so each wave end checks that nothing pends on a delivered module; class files must use the step vocabulary in `docs/api.md` section 3.

### 0R Review of Phase 0

Verdict: accept with fixes. The reviewer edited nothing.

- Golden scenarios: all 38 re-derived by hand from the design doc and rulings. No wrong expectation.
- Determinism: no hazard in the finished code. Project rules: no untyped `:=`, no class or skill names in code.
- Must fix before Wave 1A:
  - [x] Mason's Pattern had two readings. User, 2026-11-29: the picked cell and the two above it (ruling P1).
  - [x] Contracts END OF RUN step 3 disagreed with the stubs and goldens. Now two passes: tick every mark, then blast (ruling K7a).
- Must fix before G5b: `sim_for` kept the real `seed_value` in the clone, from which every refill could be rebuilt. Task 0F2 fixes the stub contract; G5b's no-leak test checks it.
- Test fluff found: 2 harness tests, 3 data tests, 4 reseed tests to merge into 2, 1 DSL test, a few repeated checks. Task 0F1 removes them.
- Test gaps found: `equals` on streams, boards and events; board helpers at the edges; `ResolveCtx` for seat 1; hash avalanche and two-element shuffle; `GameRules.validate` on the accepting side. Task 0F1 adds them. Goldens to add: Edge, M9, Mason's passive on turns in a row, a blast-made match, the E17a removal check. Task 0F2 adds them.
- Mutation scores with equivalent mutants set aside: `seed_mix` 80%, `gem_stream` 84%, `match_record` 100%, `commands` 100%, `game_rules` 85%, `class_def` 80%; below target: `board_data` 61%, `cell` 40%, `skill_def` 71%, `resolve_ctx` 75%, `game_event` 33%. `seat_data` and `duel_state` scored 0 of 10 because only later modules exercise them. Task 0F1 reruns three batches after its new tests.
- Harness gap: a test could not expect an error, so no error path in `core/` was testable. Task 0F1 adds `expect_errors`.
- Plan change: the verbs (G4a) call four modules built in the same wave, so their tests pend until the wave ends. G4a still starts in parallel and is resumed for a fix pass once G1, G3 and G4b land.
- Left for later: helpers nothing calls yet (`ClassDef.has_affinity`, `GameRules.weight_of`) are deleted at Gate 1 if still unused; Fog is hidden nowhere yet and waits for the Seer.
- User, 2026-11-29: stop and show the end state of Phase 0 before any Phase 1 work starts. Later the same day: "are we overfocusing on test shit here? I want to build the game". Test tooling work stopped there, the golden additions moved to task 0F3, and Wave 1A started as soon as the stub fixes passed.
- Open from 0F2, for the G5 briefs: `Referee.duel` is a public field, so a player object handed the referee could read the real duel; hide it before the AI task. The stricter class parsing has no tests of its own yet (G4b's class-loader tests cover the same refusals through the loader).

### Wave 1A (G1, G3, G4a, G4b)

- All four reported on 2026-11-29. Worker-reported suite at the end: `946 checks, 3 failures, 43 pending`. The 3 failures are one verbs test whose expectation was wrong (a row Shatter that expected a gem to survive); the verbs worker is fixing the test.
- G1: board creation, swaps, removal, gravity and refill, reshuffle, the cascade loop, matcher, marks. Property tests over 30 seeds (no standing match or empty cell after a cascade, matcher against a brute-force scan, `legal_swaps` against `can_swap`, clone determinism). Its own mutation run: 52 of 60 logic mutants killed (86.7%), 4 survivors equivalent, 3 covered by tests added afterwards, 1 a defensive guard. It checked its modules against 20 golden boards in a scratch script and all end boards matched.
- G3: economy (170 checks) and statuses (98 checks), each limit at the edge and one past it.
- G4b: areas, riders, class loader, `mason.json`, `fencer.json`. The class files match the golden fixture and the design doc.
- G4a: nine verbs; 33 checks ran during the wave and 27 tests waited on the other modules.
- New ruling from the wave: M9a (a reshuffle that finds no playable arrangement is quiet; a seat with no swap and no castable skill passes).
- Hazard found: a DSL board gives every unscripted column the same refill seed, so tests must script every column that refills.
- Fix passes: the verbs test was reshaped (no verb changed) and its 27 waiting tests pass; `Board.reshuffle` is quiet on failure and restores the board (M9a).
- Validation (orchestrator, 2026-11-29): `unit: 927 checks, 0 failures, 0 pending`, `integration: 4 checks, 43 pending`, `property: 16 checks`, total `947 checks, 0 failures, 43 pending`, PASS.
- Mutation, logic score per module against its own unit file (40 mutants each): class loader 33/33, statuses 34/40 (85%), areas 26/31 (84%), verbs 23/30 (77%), economy 29/40 (72.5%), riders 18/28 (64%). Board, matcher, refill and marks together 52/60 (87%, the worker's run).
- Survivors read by the orchestrator. None is a rule without a test. They fall into four groups: defaults in `step.get(key, default)` and `rider.get(...)` that a validated class file always supplies (riders, verbs); defensive guards for an off-board anchor or slot (areas 69, statuses 18-19, riders 63-64); guards on an amount of exactly 0 where either branch emits nothing that matters (economy 45, 96, harvest 34); and the `board` argument of seat-level events, which should be -1 and which no unit test reads (economy 126, 132, 142, 152, 168). The last group and Guard or Mend of exactly 0 (economy 138, 147) are small real gaps, left open: the golden scenarios compare those events through the turn engine. No further test work on this wave.

### Wave 1B so far (G5a, G1b, G5b)

- G5a turn engine: all 44 golden scenarios pass with the golden file unedited, the five unreviewed ones included. Its own mutation sample on `core/duel.gd`: 33 of 40 logic mutants killed (82.5%). Pass command and `passed` event added for M9a.
- G5b referee: the real duel is private (`_duel`); `sim_for` re-seeds every hidden refill and both reshuffle sources and overwrites the clone's seed; no-leak tests on sims and on the view dictionary.
- Validation (orchestrator, 2026-11-30): `unit: 1069 checks`, `integration: 243 checks`, `property: 26 checks`, total `1338 checks, 0 failures`, 0 pending, PASS.
- First pacing numbers, 20 whole duels of Mason against Fencer with random players on real boards: all 20 ended by HP; total turns shortest 92, median 160, longest 258; 1053 casts against 2237 swaps (32% casts). The gate is 20 to 30 turns per player, so random play runs about 80 per player. Random players do not aim for skulls or skills, so the AI sims decide whether the numbers need tuning.
- The orchestrator wrote one stub, `ai/ai_player.gd` (takes the first option), so the screen and the sims can load the AI before G6 fills it.
- The review of the core (G5R) ran beside G6, G7 and G8 instead of before them, to keep the build moving.

### Gate 1, first AI run (2026-11-30)

`tools/sim.ps1 -Duels 200 -Players ai -Shards 4 -Seed 1`, report saved as `reports/sim/sim-20261130-005252.txt`. 200 duels, 50 for each ordered class pair, 0 errors, 0 draws, all ended by HP.

| Gate | Target | Measured | Result |
|---|---|---|---|
| Duel length per player | 20 to 30 turns | mean 26.2, median 25, 5th percentile 3, 95th 52 | Pass |
| First player wins | 45 to 55% | 54.0% (Wilson 47.1 to 60.8) | Pass |
| Every class wins | 42 to 58% | Fencer 71.5%, Mason 28.5% | Fail |
| Skill cast rate | at least 30% of turns | 48.0% | Pass |
| Enemy-board changes from skills | at least 70% | 85.0% (Mason only; the Fencer changes no enemy cell) | Pass |
| No duel over 80 turns per player, none stuck | none | 1 over 80 (seed 149, 86 turns) | Fail |

- The class rates include the mirror pairs, which give each class 50 wins. In the 100 Mason against Fencer duels the Fencer won 93 and the Mason 7.
- Fencer: 18.3 Extra turns per duel against Mason's 10.3. Lunge is 70% of its casts (1552 of 2207) and Strike deals 41 of its 65 damage per duel. Lunge has no cooldown and its "Hold 15 yellow: Extra turn" rider lets it be cast again in the same run, three or four times from a full yellow bar. This is design risk 1 (the Fencer snowball), by a route the brakes in the design do not cover: rule 9 and Edge's cooldown both leave Lunge free.
- Mason: Wall is 47% of its casts, but in the AI worker's check 81 of 103 Mason turns found no Stone standing on the Fencer's board, so Rubble rarely has anything to cash in.
- The AI is one ply and never saves mana for a Hold rider, so some of this is AI style. A 93 to 7 split is far past what style explains.

### Gate 1, second AI run, after design rule 12 (2026-11-30)

User ruling X1 (design rule 12): a skill with an Extra turn step can be cast once per run. Implemented by the turn-engine engineer in `core/seat_data.gd` (`extra_turn_cast_runs`), `core/statuses.gd` (`slot_open`, `note_cast`) and `core/duel.gd`; 8 unit tests and one golden added; no existing golden changed. Suite `1454 checks, 0 failures`; greybox smoke `775 checks`, PASS. The greybox shows `Cast this run` on a shut button.

Same 200 duels (`-Seed 1`, 4 shards), report `reports/sim/sim-20261130-091025.txt`:

| Gate | Target | Before rule 12 | After | Result |
|---|---|---|---|---|
| Duel length per player | 20 to 30 turns | mean 26.2 | mean 38.7, median 37, 5th percentile 16, 95th 70 | Fail |
| First player wins | 45 to 55% | 54.0% | 54.0% | Pass |
| Every class wins | 42 to 58% | Fencer 71.5%, Mason 28.5% | Fencer 55.5%, Mason 44.5% | Pass |
| Skill cast rate | at least 30% | 48.0% | 42.2% | Pass |
| Enemy-board changes from skills | at least 70% | 85.0% | 83.7% | Pass |
| No duel over 80 turns per player | none | 1 | 8 of 200, longest 96 | Fail |

- Mason against Fencer alone, mirrors set aside: the Fencer wins 61 of 100 (it was 93).
- The first run looked on target for length only because the Fencer ended duels early. With that gone, duels run about half again too long: 38.7 turns per player against 20 to 30.
- Fencer: Lunge is now 43% of its casts (it was 70%), skull damage 43 and Strike 41 per duel, 28 Extra turns per duel. Mason: skull 34, Strike 31, 14 Extra turns.
- Next: a tuning pass on HP (the plain lever for length) and, if the Fencer still leads, on the Mason's Stones. Numbers are the user's; the sims propose.

### G7 greybox, first user playtest (2026-11-30)

- User report: in Human vs computer, after one human swap the screen soft-locked on "Turn 5: Fencer"; the computer never moved.
- Cause: `_submit()` in `scripts/greybox/duel_screen.gd` never called `_schedule()`, so a human move that passed the turn to a computer seat did not start the computer's timer. Only the computer's own moves restarted it. The dev autoplay and the smoke test never crossed a human-to-computer hand-over through the real timer, and the builder had listed the timer as untested; the orchestrator reported the screen as playable without closing that gap.
- Fix: `_submit()` schedules after every applied command, so swaps, casts, anchor clicks and Pass all pass through it. A computer seat with no usable pick now writes `Computer seat has no move` to the log.
- Regression: two smoke tests on the real timer (10 human turns at seed 1 against the AI; a human cast answered by the computer), each wait bounded. With the fix removed they fail. New dev flag `--dev-human-swaps=<n>`.
- Validation (orchestrator): the user's case replayed in the real scene, `--dev-mode=hvc --dev-players=ai --dev-seed=1 --dev-human-swaps=8`: `turn 32, duel over: false`, PASS; shot `tools/shots/greybox_hvc_check.png` read: "Turn 32: Mason", the human's kit lit, both seats in the log. Smoke `800 checks, 0 failures`, PASS. Core suite `1454 checks, 0 failures`.
- Project icon added the same day: `icon.png` (four set B gems on the board checker, 32x32 grid at 4x), built by `tools/art/make_icon.py`.

### Wave 2B look (A1 to A4), 2026-11-30

- A1: 53 files imported at native size by `tools/art/import_art.py`, which audits edges, sizes, pixels and colours on every run. `assets/SOURCES.md` records each source and its licence status. Mock target rebuilt from the imported files.
- A2: theme, baked plain-rule panels (`tools/art/build_ui.py`, palette check passes), widgets in `scenes/ui/`. Fused gems show the gem with the bomb in the corner and the count top right. Mana bar tones moved up through each gem's own colours, so the bars are brighter than the mock.
- A3: `scenes/duel/duel.tscn` at the mock's coordinates, driven from `Session`. `duel_smoke` ports every greybox check, both real-timer hand-over tests included: `865 checks, 0 failures`.
- A4: title, setup and settings; `menu_smoke` `48 checks, 0 failures`. On-screen strings are labels and buttons only; the one extra word is the seed field's placeholder `Random`.
- Orchestrator: `Session` autoload and the project-wide theme added to `project.godot`; main scene set to `scenes/menu/title.tscn`; the title, setup and duel scenes each load headless with no error; shots `duel_hvc.png`, `duel_turn24.png`, `menu_title.png`, `menu_setup.png` read beside the mock.
- Found on reading the shots: a skill's hover panel covered the button being hovered (Wall's hover is about 130 px tall with its keyword lines); the turn label's dividers overlap the seat panels by 2 px at two-digit turns; status chips have no hover; the setup hover is one dense block. No test walks title to setup to duel. All five are in the A3 follow-up.
- A3 follow-up, done: a skill's hover sits below its row (top two rows) or above it (bottom two), so the hovered button stays visible; status chips have hovers; the turn label's dividers stay clear of the seat panels at any turn; the setup hover has its blank line and clears both seat panels; `tests/scenes/flow_smoke` walks title, setup, Start, a human swap answered through the real timer, pause, Title, then a computer-against-computer duel with the classes swapped.
- Validation (orchestrator, 2026-11-30): `flow_smoke` 15 checks, `duel_smoke` 895, `menu_smoke` 48, core 1454, all 0 failures. Shot `duel_hover_top.png` read: Wall and Edge visible above Wall's hover.
- Still open for the look: a long hover (Wall has 13 lines) covers the lower skill rows and the log while it shows; the last-move outline is a thin 1 px rule; the end of a duel can show empty cells (the duel stops mid-cascade); the log lines are terse; the Pass button and the end panel's Title button have no test.

### User review of the look (2026-11-30)

- User: "Do we have animations and such put in? Also let's polish up our information display so it uses clean design patterns. It currently looks like a hard to read wall of text".
- Animations: none existed. J1a builds the presenter in a sandbox while I1 owns the duel screen file; J1b wires it in afterwards, so the two never edit the same file at once.
- Information display, the direction given to I1, drawn from what the user approved in Delve, Ungilded and Zenith: a caption with one bold number over a sentence; two to five numbers at rest; detail on a held key (Alt), never at rest; nothing that does not change a decision; pack icons for resources. The skill hover becomes a card with a header (icon, name, cost, cooldown), the card text with keywords in bold and rider numbers resolved for a cast made now, up to three outcome chips, and keyword rules only while Alt is held. The text log becomes a small feed of icons and numbers. A closed button shows its shortfall on the cost pips.
- I1 studies the card-game reference stills in `F:\UnityNVME\Art\Reference Material\Cards\` first and iterates on its own screenshots for at least three rounds.

### I1 and J1a results (2026-11-30)

- I1: the Wall hover at rest went from 13 lines and 156 px to a header, two text lines and an outcome row in 66 px. Keyword rules open in a box beside the card, over the caster's own board, only while Alt is held. Closed reasons are header chips; a cost the seat cannot meet is marked on the pip, on the button and the card; the sentence `Cannot pay: needs ...` and every log line are gone. The feed groups one command into icon rows. Nine keyword icons added from the Raven sheets through `import_art.py`. Live numbers are tested against what the cast then does (Wall at 25 and 26 green, Lunge at 12 and 13 red, the Extra turn chip at 18 and 19 yellow).
- The engineer corrected the brief's example: with 23 green, Wall leaves 17 after paying, so it adds one Stone, not two (ruling E13).
- Validation (orchestrator): `duel_smoke` 1139 checks, `menu_smoke` 57, `flow_smoke` 15, core 1454, all 0 failures. Shots `duel_card_rest.png` and `duel_card_alt.png` read and sent to the user.
- Open from I1: the Fuse rule wraps to four lines in its hover; the waiting seat's buttons also mark short costs; the Pattern diagram needs `Areas` support before the Sapper's and Thief's shapes exist.
- J1a: the presenter keeps its own display copy and advances it one event at a time. Three things the events do not carry are copied from the next view: whether a cast is once per run (97 times in 20 duels), a Hex's colour, and the active seat after a turn-limit draw. A swap with a three-wave cascade takes 1.41 s, a single match 0.42 s. Motion was reviewed on contact sheets over four rounds.
- Validation (orchestrator): sheet `presenter_cascade_r4.png` read: the swap slides, the match goes colour, half-bright, white, then shrinks, the bars step as the wave clears, and new gems fall from the strip.

### J1b animation in the duel screen (2026-11-30)

- Every command plays through the presenter: input locks while it plays; bars, numbers and chips step from the presenter's callables and are synced from the view when the play ends; damage numbers float beside the name; `Extra turn` and `Surge` pop as chips; a cast flashes its button on whichever kit cast it; portraits show a pained, casting, glad or sad frame (`data/portraits.json`); a click, Space or Enter skips; the end panel waits for the last beat. Settings has `Animation`: Normal, Fast, Off.
- Tests: `duel_smoke` 1302 checks (input refused mid-play, the computer never moving mid-play and always moving after, a rematch mid-play leaving nothing behind, widget values equal to a fresh screen after each of 30 commands), `flow_smoke` 17, `menu_smoke` 65, `presenter_smoke` 28, core 1454, all 0 failures, rerun by the orchestrator. No existing check was deleted; tests that assumed a synchronous submit now run with animation off or await the screen's `input_ready` signal.
- Shot read by the orchestrator: `duel_anim_cast_3.png` (the `-6` float beside Mason's name fading, HP at 45).
- Rough: the float is small (9 px bold beside the name); a word chip can overlap the Guard icon for a moment; floats queue 0.5 s apart, so a seat with three numbers shows them briefly after the play ends; the presenter does not name the hurt seat in its damage beat and does not stop safely when its node leaves the tree (worked around in the screen).

### J2 audio (2026-11-30)

- 58 files under `assets/audio/` (15.7 MB, of which the three music loops are 15.0 MB), copied unchanged by `tools/art/import_audio.py`; every choice is in `data/audio.json` (files, volume, pitch, pitch step per cascade wave, priority). Buses Master, Music, SFX in `default_bus_layout.tres`. A duel audio node listens to the presenter's beats through a pool of 5 players (4 at once, the same sound at most once per 50 ms). Music lives in a hub under the root so it survives scene changes. Settings has Music and Sound, 0 to 10.
- Music: menu "The Last King (Loop)"; duel "March of Thorns (Loop)" and "Stone and Flame (Loop)", alternating.
- Tests: `audio_smoke` 50 checks, `menu_smoke` 83, `duel_smoke` 1302, `flow_smoke` 17, `presenter_smoke` 28, core 1454, all 0 failures; `audio_smoke`, `duel_smoke` and `flow_smoke` rerun by the orchestrator.
- NOT judged: nobody listened. Fit of each sound, relative loudness, the win and lose pair, the pitch climb per wave, the loop seams and the 3.5 s blast tail are all unheard.
- Licence: the Old Kingdom pack's `License Info.pdf` allows commercial use and forbids redistributing the tracks as they are. The orchestrator added `assets/audio/` and the other pack-derived folders to `gemellion/.gitignore`, following the repo's own convention for pack art; Kenney and Pixeloid files stay tracked. `icon.png` is made of four Raven gems and is still tracked: the user's call.
- Slip: the audio worker ran `git stash list` once (read-only) against the standing no-git rule, and appended one node to `setup.tscn` with a shell command instead of the Edit tool.
- Rough: with Animation off or after a skip no game sound plays; selecting a gem has no sound; every button ticks on hover at -30 dB; each menu run ends with `2 resources still in use at exit` from the playing music.

### J3 juice pass (2026-11-30)

- User: "add some more vfx and polish to the board changes and whatnot. looking for a bit more juice to make the cascades and mana gains and such all fun and readable", then "we can use shaders or whatever if needed too".
- In the real duel screen now: shards on every cleared gem (2 px sparks with a white first frame and a tail); a bright bar, an outline, a shake and a hit-stop for lines of 4 and 5; an `x2`, `x3` counter under the board; motes with tails flying to the gaining seat's mana row, where the bar flashes, counts up and shows `+N`; skulls flying to the hurt portrait, which flashes while the panel jolts and the HP bar drops with a pale band; the damage number in Alagard 16 at the HP bar and Guard's share beside the shield; Stones dropping in with dust and cracking into debris; a Fuse at 1 blinking; a blast with an outline, shards, a shake and a hit-stop; Edge sweeping its row; Harvest sending motes and Shatter crumbling grey; the active board's frame lit and the waiting board drawn one tone darker on each sprite's own ramp; a ring bursting from the frame for Surge and a white line running round it for an Extra turn; a sign for every cast with no anchor (the shield pops for Guard, the chip pops for Riposte and Ward, a Daze icon flies from the caster's portrait to the target's).
- A hit or a gain now lands before the turn changes.
- No shader was used: the dim is done with pre-built darker sprites, which stay on palette and leave the anchors and outline alone.
- Bug found and fixed on the way: headless, `get_image()` returns the texture's own image, so the flash silhouette (from J1a) rewrote the gem sprites in place during headless runs. Readers now copy first.
- Validation (orchestrator): `duel_smoke` 1318 checks, `flow_smoke` 19, `presenter_smoke` 56, `audio_smoke` 50, `menu_smoke` 83, core 1454, all 0 failures. Sheets read: `juice_duel_cascade.png` (swap, flash, burst, motes heading for the bars) and `juice_duel_rest.png` (lit and dimmed boards).
- Timing: Feint 0.70 s, a skull hit with its turn change 1.2 s, the seed-1 opening three-wave cascade 2.2 s; four-wave cascades with a line of 4 up to 2.5 s.
- Still weak, from the engineer: a hit split between Guard and HP with a three-character number can have the two numbers touch; skulls fly to the portrait even when Guard takes the whole hit; a blocked or reflected cast has no sign beyond the chip going; the Extra turn line is quick; the Surge ring is partly under the skill buttons on the board's inner side; motes are small at 1x.
- Not yet given sound: the new moments (motes arriving, the status flight, the Surge ring) have no entry in `data/audio.json`.

### G5R Review of the core

Verdict: sound to build and balance on. No rule errors. `mason.json` and `fencer.json` match design section 7 in every number, cost, cooldown, anchor and step. The reviewer read every core file, checked each rule and ruling against its code, and played the positions the goldens skip in scratch scripts (seats reversed, a Fencer mirror with a reflected Lunge, four Lunges chained in one run, the chain at the turn limit, Daze through an Extra turn, a Fuse blast killing its owner, Edge on a row with marks and from seat 1, riders at their edges, start mana, caps reached mid-cascade). All came out as the rules say.

Questions for the user at Gate 1 (design choices the code made, not errors):

1. M8 is stricter than design rule 9. Today the Fencer's passive cannot fire on the turn after it fired, whatever granted that Extra turn. Rule 9's own words would block it only when the passive itself granted the turn.
2. A hostile skill that does nothing still uses up the enemy's Riposte or Ward (Rubble with no Stones). A reflected Lunge still gives its caster the Hold 15 Extra turn.
3. Edge is offered on every row, red gems or not, so it can be cast for nothing. Either the core stops offering an anchor where the skill would change no cell, or the screens and the AI filter it.
4. The Fencer weakness "Stone on its rows blocks Edge" is implemented as Edge skipping the Stoned cells; the rest of the row still converts.

Done from the review: design doc section 3 now says a cast can also earn its Extra turn from a 4+ match in its own cascade (it said only "a rider"); ruling E6a records that a status cast again replaces the old one. Kept in mind for online play: the duel seed decides every refill, so it stays with the referee and never reaches a client.

### T0 Testing standard

- User, 2026-11-29: tests must be reasonable and cover useful things, with no fluff, and match published unit and integration test patterns.
- [x] `docs/testing.md`: what a test is for, levels (unit, integration, property, end to end, scene smoke), rules for every test, a fluff list, property kinds, mutation checks, a review checklist, sources.
- [x] The builder, engineer and reviewer definitions and `CLAUDE.md` carry the short form. The reviewer reports fluff, untested rules and the mutation score.
- [x] Sent to the running 0C engineer mid-task. The brief's test that pinned each number in `rules.json` was withdrawn as a change detector; the loader's refusals are tested in its place.
- Each wave from 1A on ends with a mutation check per finished module: at least 80% killed, every survivor classified.

### T1 Test folders by level

- [x] `tests/unit/` holds `test_harness.gd`, `test_data.gd`, `test_dsl.gd`; `tests/integration/` holds `test_golden.gd`; `tests/property/` is empty with a README. `tests/core/` is gone.
- [x] Runner: `--suite=unit|integration|property`, `--only=<name>`, a line per level before the totals. The last two lines are unchanged.
- Validation (orchestrator, 2026-11-29): `unit: 148 checks, 0 failures, 1 pending`, `integration: 6 checks, 0 failures, 38 pending`, `property: 0 checks`, total `154 checks, 0 failures, 39 pending`, PASS, exit 0.

### T2 Mutation-check tool

- [x] `tools/mutation/mutate.py` works on a scratch copy under the system temp folder and never changes the real tree. Reports go to `reports/mutation/`.
- [x] `tools/mutation/selftest.py` on the fixture project: strong tests kill their mutants, the planted weak spot (`>=` to `>` in `is_lethal`) survives, parse-breaking mutants are classed invalid, two mutants that loop forever are classed timeout and the run carries on, the fixture is unchanged, and no Godot process is left.
- Validation (orchestrator, 2026-11-29): `SELFTEST: PASS`, exit 0, run twice, the second time with the hanging mutants.
- First real run: `core/seed_mix.gd`, 0 of 15 killed, because no test covered that file yet. Rerun after 0C lands.
- Limits: a `return` that spans lines is not mutated; equivalent mutants are not detected and show as survivors; `--runner-args` only passes `--only=<name>` until task T1 adds `--suite=`; the self-test's process check is Windows only.

## Verification log

- 2026-11-29, Phase 0 so far: suite green (6 checks), probe PASS. Waiting on the user for the rulings.
- 2026-11-29, later: the session restarted while the first 0C engineer was working. It left the data classes and typed stubs (33 files in `core/`, 9 verb stubs, 2 files in `ai/`, `board_dsl.gd`, `rules.json`) but no tests, no golden scenarios and no `docs/api.md`. `--import` is clean and the suite still passes, though no test loads the new files yet. A second engineer is auditing those files and finishing the task. The editor re-saved `project.godot` in between (a `[dotnet]` section appeared and the explicit stretch aspect line went; "keep" is the default).
