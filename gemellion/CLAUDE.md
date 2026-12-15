# Gemellion

Turn-based match-3 duel. Godot 4.6, GDScript only. Design doc: `../designs/gemellion.md`. Rulings on what the design leaves open: `docs/rulings.md`. Module contracts: `docs/contracts.md`, exact signatures in `docs/api.md`. Testing standard: `docs/testing.md`. Build plan: `docs/build_plan.md`. Task state: `BUILD_TRACKER.md`.

## Rules

- `core/` and `ai/` are RefCounted only: no Nodes, no autoloads, no scene access, no `Time`, no global RNG. The same seed and the same command list give the same events.
- Every player decision is a list of legal options from the referee. Clients and the AI pick from that list and never build a command by hand.
- Clients render from `SeatView` and referee updates only. If the view lacks something, extend the view.
- The AI is fair. It gets duels from `Referee.sim_for` and nowhere else, so it never sees a refill past the next-gem row.
- Rules are data first. Class numbers and skill text live in `data/classes/*.json`, global numbers in `data/rules.json`. Code holds no class names and no skill names.
- Design numbers, skill text and lore belong to the user. Propose a change in your report; do not make it.
- Player-facing text follows the repo root `CLAUDE.md`: labels, values and buttons on screen, rules in one- or two-sentence hovers.
- Art comes from the packs listed in the design doc, section 14. UI chrome is Kenney plain rules on flat palette fills.
- Never run long simulations unless the brief gives the size. One sim run at a time, at most 6 processes.

## Working in a wave

- You own the files your brief lists. Read anything; edit nothing else. New logic goes in your own files.
- Do not add a new `class_name` file. The orchestrator creates stubs and runs the import. A private helper is a `preload` constant.
- Do not edit `project.godot`, `docs/contracts.md`, `docs/rulings.md`, `BUILD_TRACKER.md` or `tests/run_core.gd`. If a contract is wrong or missing something, stop and report it.
- No git commands. Edit with the Edit and Write tools, not sed or patch scripts. UTF-8 without BOM, LF, tabs in GDScript.

## Verify

Godot: `G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe` (call it `$godot`). From the repo root:

```
& $godot --headless --path gemellion -s tests/run_core.gd                  # tests/unit, tests/integration, tests/property
& $godot --headless --path gemellion -s tests/run_core.gd -- --suite=unit  # one level
& $godot --headless --path gemellion -s tests/run_core.gd -- --only=board  # one module's file
powershell -File gemellion/tools/test.ps1                                   # every suite
python gemellion/tools/mutation/mutate.py --files core/board.gd --max 60    # mutation check on one module
```

A suite prints `N checks, M failures`, then `TEST RESULT: PASS` or `TEST RESULT: FAIL (n)`, and exits 0 or 1. The runner fails a test that raises a script error, calls `push_error`, or makes no checks.

Add a test for every rule you touch, written to `docs/testing.md`. The short form:

- Name the bug a test would catch before writing it. No tests of getters, defaults, existence or config numbers.
- Test behaviour through the public API. One behaviour per test, named for the rule and the outcome.
- Expected values are literals worked out by hand from the design doc and the rulings, never computed from the code under test.
- Test each limit at the edge and one past it, and each refusal for unchanged state.
- A rule that holds for every input gets a seeded property test that prints its seed on failure.
- At the end of a wave, `tools/mutation/mutate.py` changes the code slightly and checks that a test fails. The target is 80% of mutants killed, and every survivor is read.

Windowed runs go off-screen: `--position -4000,-4000`, `DisplayServer.WINDOW_FLAG_NO_FOCUS`, never capture the mouse, never push input events. Wait on timers, not frame counts. Keep screenshots under 1900 px on each side.

## Style

- Explicit types everywhere. No `:=` from untyped sources (Dictionary reads, Array elements, JSON).
- snake_case files, one class per file, `class_name` matches the file. Autoloads live in `scripts/autoload/` without `class_name`.
- Scenes hold static content; scripts do not spawn what the editor can place.
- Comment only what the code cannot say.
