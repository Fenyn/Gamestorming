# Advance Party

First-person factory and terraforming game. You are one pioneer on a cold, dry planet with thin air. You mine ore, build machines that raise Pressure, Heat and Water, and watch the sky and ground change as each stage fires. The demo runs from landing at dawn to First rain, about 55 minutes. Godot 4.6, GDScript only. Single player, one hand-made crater map.

## Run it

1. Install Godot 4.6.2. The owner's copy is `G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe`.
2. Open `advance-party/project.godot` and press F5. The main scene is `scenes/main.tscn`.

`addons/godot_base` is an NTFS junction to the repo's `godot-base/addons/godot_base`. The root `.gitignore` leaves `advance-party/addons` out of git, so a fresh clone has no junction. To make it, run this from the repo root:

```powershell
New-Item -ItemType Directory -Force -Path advance-party\addons
New-Item -ItemType Junction -Path advance-party\addons\godot_base -Target G:\Godot\Gamestorming\godot-base\addons\godot_base
```

Pack art and sound stay out of git, as in the repo's other projects. The root `.gitignore` leaves out `advance-party/assets/`, `advance-party/audio/` except `CREDITS.md`, the `sheets/` and `shots/` screenshot folders under `scenes/dev/`, and the preview renders in `tools/assets/`. A fresh clone will not run until `assets/` and `audio/` are copied from this machine.

`assets/models/ozea/` must never be committed, because the Ozea SciFi Asset Library licence forbids redistribution. Its source is `F:\UnityNVME\Art\Models\Ozea_Studio_Ultimate_SciFi_Asset_Library`. Six machine scenes and `scenes/world/dropped_pack.tscn` load Ozea models from that folder.

## Play it

The pioneer starts at dawn beside the lander with a kit of two solar panels, two drills, a smelter, a regolith oven and a lab. Machines raise the planet readings. A reading that crosses a threshold fires a stage (Blue sky, Clouds, Soft suit, Thaw, First rain), changes the world and releases the input for the next science pack. The demo ends at First rain, when the pond fills.

| Key | Action |
|---|---|
| W A S D, mouse | Move, look |
| Space, Shift | Jump, sprint |
| Left mouse | Mine or place |
| Right mouse | Remove or cancel |
| E | Open a machine, or add parts to a blueprint |
| Q, R | Build menu, rotate |
| F | Helmet lamp |
| Tab, T, P | Inventory, research, planet |
| 1 to 8 | Hotbar |
| Esc | Menu |
| F9 | Unlock every machine and recipe, and add a stack of each solid item |
| F10 | Raise the readings so the next stage fires on the next tick |
| F11 (hold) | Run the sim 20 times as fast |
| F12 | Run on to the next dawn |

The dev keys work only in a debug build, which F5 from the editor is, and only while `DevKeys` in `scenes/main.tscn` has `enabled = true`. An exported build ignores them. A game in which a dev key was pressed stops autosaving, and nothing on screen says so. The pause menu's Save still writes it. Starting a new game or loading a save turns autosave back on.

Hold the left mouse button and drag to lay a line of belts or pipes. Two pipes side by side always join, so a water run and an oxygen run need an empty cell between them.

The tracker on the right of the HUD holds the current goal, the tech being researched, the parts missing from waiting blueprints, and up to three pins. Right mouse on a build menu entry or a hand recipe pins or unpins it. The goal chain is 18 goals in `data/goals.json`, from "Unpack the Lander" to "Water pump" (design section 12.1). A marker with a distance points at the place the current step needs, and the build menu, inventory and research screen put a "Goal" tag on what it asks for. Settings has a Goals toggle. The pause menu has a Controls screen with every key.

A ghost in hand and every blueprint waiting for parts carry an outline and show their cells on the ground. A machine that draws power and gets none shows a blinking sign above it, and pole reach shows as rings on the ground while a pole or a powered machine is in hand.

The first seven goals, about 15 minutes:

1. Unpack the Lander: take the kit out of the lander.
2. Power: two solar panels and a pole.
3. Iron: a drill on the iron deposit, a smelter, and poles to reach them.
4. Thicker air: the regolith oven, fed with carbonate rock.
5. Research: the lab, and a Survey pack made by hand.
6. Life support: research it (5 Survey packs), then build a water extractor, an electrolyser and a grow box.
7. Lander supply: pipe water and oxygen to the lander's two ports.

With nothing built, the lander's air runs out between minutes 20 and 22, food near minute 29 and water near minute 30. Settings has an On/Off toggle each for Air, Water and Food. A meter that is off is hidden and never drains.

## Check it

From the repo root in PowerShell. `$godot` is the exe above.

| Command | Purpose |
|---|---|
| `powershell -File advance-party\tools\test.ps1 -SkipImport` | Every headless suite. Ends `TEST RESULT: PASS` or `FAIL (n)`. |
| `$env:AP_FULL_ROUTE = "1"; & $godot --headless --path advance-party -s tests/run_core.gd -- --only=route` | Scripted steady and slow players to First rain, about 70 s. Clear the variable after. |
| `& $godot --headless --path advance-party -s tools/balance/run_route.gd` | Route report with stage times. Flags in `tools/balance/README.md`. |
| `& $godot --path advance-party --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 res://scenes/dev/play/play_check.tscn` | Placing, belts, inserters, mining and survival in the world. `--mode=perf` prints frame time. |
| `& $godot --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/ui/ui_check.tscn` | The HUD and every screen against sim state. |
| `& $godot --path advance-party --position -4000,-4000 --resolution 480x270 res://scenes/dev/audit/audit.tscn` | Clipping, floating and overlap audit of the world and machines. Prints `AUDIT RESULT`. |
| `& $godot --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/machines/fx_check.tscn` | Machine ports, working effects, dissolve and brownout. |
| `& $godot --headless --path advance-party -s res://scenes/dev/world/check_world.gd` | The built basin against the map layout in design section 20. |

The last suite run (2026-12-13) ended `995 checks, 0 failures, 2 pending` and `TEST RESULT: PASS`. The two pending tests are the full route, which runs only with `AP_FULL_ROUTE` set and ended `47 checks, 0 failures`. The same day `play_check` printed 221 PASS lines and `ui_check` 165. The windowed checks open off-screen and take no input.

Every Godot command above names a scene or a script. A command without one starts the game itself, and the game autosaves to `user://save.bin` every 5 minutes.

## Find things

| Where | What |
|---|---|
| `core/`, `data/` | The simulation, and every number (`data/*.json`) |
| `scripts/`, `scenes/`, `shaders/` | Presentation, static scenes, shaders |
| `tests/` | Suites and golden data |
| `tools/` | Test runner, balance route, build scripts |
| `docs/contracts.md`, `docs/testing.md` | Sim contracts and the testing standard |
| `CLAUDE.md` | Layers, physics layers, shader globals and worker rules |
| `../designs/advance-party.md` | The design |

To rebuild the terrain and basin scene, run this in a window, not `--headless`:

```powershell
& $godot --path advance-party --position -4000,-4000 --resolution 64x64 -s res://tools/world/build_world.gd
```

To rebuild machine scenes, which needs the Ozea models: `& $godot --headless --path advance-party --script res://tools/assets/build_machines.gd -- <machine id>`.

## Credits

| Use | Source | Licence |
|---|---|---|
| Belts, factory shells | Kenney Conveyor Kit, Factory Kit | CC0 |
| Rocks, craters, rover, astronaut | Kenney Space Kit, Space Station Kit, Modular Space Kit | CC0 |
| Drills, base modules, landing pad | KayKit Space Base Bits | CC0 |
| Alien plants, rocks | Quaternius Ultimate Space Kit | CC0 |
| Pipes, ore, ingots, solar, wind, generators | Ozea SciFi Asset Library | Custom, no redistribution |
| Sounds | Kenney interface, digital, impact, sci-fi and jingle packs | CC0 |
| UI | Kenney UI Pack Sci-Fi, input prompts | CC0 |
| Effects | vfx-studio VFX-Essential port, PolyBlocks EffectBlocks v4 | MIT, and no licence file |

Per-file sound sources are in `audio/CREDITS.md`. The model picks are in `tools/assets/manifest.json`.

## Not in the demo

Pipe pumps, deposits running out, underground belts, belt tiers, combat, hazards, and a day and night swing in Heat. On paper only: logistics ladder steps 3 to 6, stages 6 to 14, the Hydro, Bio and Field tiers, orbital mirrors and the Shield.

## Known rough edges

- Sound levels have not had a listening pass.
- The slow scripted route reaches First rain at minute 66, past the 60 minute target.
- A red pipe ghost does not say which fluids would mix until you click.
- An inserter drops a plate 0.135 m short of a crate's face.
- After the Thaw, one meltwater rill near the pond fills as a round patch.
- The jump height (1.2 m) is in `scripts/player/player.gd`, not in `data/rules.json`.
- Poles have no cables. Links between poles show as lines on the ground only while a pole is in hand.
- "Lander kit 0/13" in goal 1 counts the packed machines only, not the plates and wire.
- The first goal marker that points at a machine kind takes 17 to 25 ms to measure the model, which is one dropped frame.
- `fx_check` allows 1.0 ms a frame for 60 working machines' effects and measured 0.975 ms and 1.194 ms on two runs, so that one check can fail on a busy machine.
- The scripted slow player waits 24 minutes on the "Belts" goal and 21 on "Night power", because it researches in another order than the goals.
