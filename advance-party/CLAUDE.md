# Advance Party

First-person factory and terraforming game. Godot 4.6, GDScript only. Design: `../designs/advance-party.md`. Simulation contracts, commands, events, save format and rulings: `docs/contracts.md`. Testing standard: `docs/testing.md`. The repo root `CLAUDE.md` governs writing and messages.

## Layers

- `core/` is the simulation: RefCounted only, no Nodes, autoloads, scene access, `Time`, `OS` or global RNG. The same data and command list give the same state on every run. `Sim` is the only entry point.
- Presentation reads the sim through the `Game` autoload (`Game.sim` queries) and changes it only with `Game.send(Cmd.<command>(...))`. Sim events arrive on `EventBus.sim_event`.
- Numbers live in `data/*.json`, never in code. Tests use their own copy in `tests/fixtures/data/`.
- The player's 3D position is not in the sim. Reach checks, camera and movement belong to `scripts/player`.

## Folders

| Folder | Holds |
|---|---|
| `core/` | The simulation (`sim.gd` and one file per module, see `docs/contracts.md` section 10) |
| `data/` | Items, recipes, machines, techs, planet, rules, map |
| `scripts/autoload/` | `EventBus`, `InputManager`, `Settings`, `Game` |
| `scripts/player/`, `scripts/world/`, `scripts/ui/`, `scripts/views/`, `scripts/build/` | Presentation |
| `scenes/` | Static content: world, machines, player, UI |
| `shaders/` | Shaders and materials |
| `tests/unit/`, `tests/integration/`, `tests/sim/` | Test suites; `tests/support/` helpers, `tests/fixtures/data/` golden data |
| `tools/` | `test.ps1`, world and asset build scripts |
| `assets/`, `audio/` | Imported art and sound |
| `addons/godot_base` | Shared base addon (junction); do not edit |

## Verify

```
powershell -File advance-party\tools\test.ps1 -SkipImport           # every suite
powershell -File advance-party\tools\test.ps1 -SkipImport -Only sim # one file, tests/*/test_sim.gd
& $godot --headless --path advance-party -s tests/run_core.gd -- --suite=integration --ignore-ready
```

`$godot` is `G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe`. The suite ends with `TEST RESULT: PASS` or `TEST RESULT: FAIL (n)`. Golden tests stay pending until their module's `READY` constant is true (`docs/testing.md` section 4).

## Running Godot

- Tests run headless. A windowed run goes off-screen (`--position -4000,-4000`, `DisplayServer.WINDOW_FLAG_NO_FOCUS`), never captures the mouse and never pushes input events to the OS.
- One Godot process at a time per agent, at most 6 across all agents.
- Only the orchestrator, or an agent its brief names, runs `--import` (or `test.ps1` without `-SkipImport`). A new `class_name` file is not known until an import pass runs.
- If a run fails on a file you do not own or on the import cache, check the file's modified time, wait a minute and run again. Report it if it stays broken.

## 3D physics layers

| Layer | Name | Used by |
|---|---|---|
| 1 | terrain | Ground, rocks, the rim |
| 2 | player | The pioneer's body |
| 3 | machines | Placed machines and blueprints |
| 4 | deposits | Ore and ice deposit areas for mining raycasts |
| 5 | pickups | Dropped packs and other things to pick up |

## Shader globals

Declared in `project.godot` under `[shader_globals]`: `planet_pressure`, `planet_heat`, `planet_humidity`, `planet_frost`, `planet_wetness`, `planet_growth`, `pond_level`, `day_time`, `sun_factor`, `stage_sky`, `stage_clouds`, `stage_thaw`, `stage_rain`. One driver script sets them from `Game.sim` each frame; no other script writes them. Write through `scripts/world/atmo_globals.gd` so readers can get the current value back.

`stage_sky`, `stage_clouds` and `stage_thaw` run 0 to 1 across their stage moment and hold at 1. `stage_rain` is the rain falling now: it rises through the First rain moment, eases back to 0 when the storm ends and rises again with each later shower. `pond_level` and `planet_wetness` keep what the rain left behind.

## Rules for worker agents

1. Edit only the files your brief lists as yours. Read anything else. If the task cannot be done inside them, stop and report why.
2. Frozen signatures stay frozen. If a contract in `docs/contracts.md` or a `core/` doc comment is wrong or missing something, stop and report the change you would make.
3. Do not add a `class_name` file and do not run `--import` unless your brief says so. A private helper is a `preload` constant inside your own files.
4. Do not edit `project.godot`, `docs/contracts.md`, `tests/run_core.gd` or this file unless your brief lists them.
5. Never put a design number in code. If a number in `data/` looks wrong, say so in your report and leave it.
6. No git commands. Edit with the Edit and Write tools, never sed, heredocs or patch scripts. UTF-8 without BOM, LF, tabs in GDScript.
7. Explicit types everywhere; no `:=` from Dictionary reads, Array elements or JSON.
8. Static content is placed in `.tscn` scenes, not spawned by script. Machines the player places are the exception.
9. Player-facing text is labels, values and button text. A rule the player cannot see goes in a one- or two-sentence hover of plain fact. No em dashes. Read `.claude/skills/no-ai-tells/SKILL.md` first.
10. Comment only what the code cannot say.
11. Tests follow `docs/testing.md`: name the bug each test would catch, expected values worked out by hand, seeded property tests where a rule holds for every input. A module owner sets `READY` to true when its goldens pass and never edits another owner's golden file.
12. Never run a simulation larger than your brief states.
13. Nothing clips, floats or overlaps by accident. Before you report visual work, look through your shots for meshes that pass through each other, parts that hang in the air or sink into the ground, gaps and flicker where two parts meet, a model that disagrees with its data (a port, a footprint, a collider), and scale that is off beside the 1.7 m player. List each one in your report, fixed or still open. `scenes/dev/audit/` holds the check that measures these.

Report in this shape, and nothing else:

- Result: one line, done or blocked.
- Files changed: paths.
- Tests: the command and the last two lines of output, then one line per test file on the kinds of bug it guards against. For visual work, the contact sheet paths and what you saw.
- Deviations: anything done differently from the brief, and why.
- Risks: what may break later, with measured numbers where you have them.
- Open questions: rules the contracts or design did not settle, with the reading you chose.
