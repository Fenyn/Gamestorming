# Vessel

First-person alchemy workshop prototype. Godot 4.6, GDScript only. The design doc is `designs/vessel.md` at the repo root. The repo CLAUDE.md applies here too.

## Layout

- `core/defs/` holds the Resource classes: `SubstanceDef`, `RecipeDef`, `MachineDef`, `HeatSourceDef`, `WorkshopDef`.
- `data/` holds the `.tres` files for them. Numbers live here and nowhere else.
- `core/sim/` holds the simulation: `VesselSim`, `MachineState`, `Hands`, `GameData`. These are plain `RefCounted` objects with no nodes.
- `scenes/` and `scripts/` hold the views. They read sim state and call `VesselSim` action methods (`place`, `remove`, `interact`, `set_damper`, `set_working`, `cycle_crate`).
- `tests/` holds the headless sim tests. `tools/probe.gd` is a windowed smoke run.
- `addons/godot_base/` and `addons/bug_reporter/` are copies from `godot-base/`.

## Rules

1. The sim never touches a node, a scene or `Input`. Anything a test needs goes in `core/sim/`.
2. The sim steps at a fixed 10 Hz (`VesselSim.TICK_HZ`). `SimRunner` turns frame time into ticks. Count recipe time in ticks, not in summed floats.
3. A new substance, machine, recipe or fuel is a new `.tres` in `data/`. Code changes only when a new kind of behaviour appears.
4. Every sim rule gets a headless test, and a test must fail when the rule breaks. Check that by breaking the rule once.
5. Placeholder art is primitive meshes in the machine scenes. Swap a scene's meshes and keep its root `MachineView` and a collision box that fills the footprint. The scene origin is the footprint's bottom centre, and the front faces -Z.
6. On-screen text is labels, values, and key names. Follow "A screen is not a narrator" in the repo CLAUDE.md.
7. Keep the bug reporter's `OS.is_debug_build()` check.
8. The design doc is the source of truth. Where it gives no number (prices, start coin), the value in `data/` is a placeholder and the report says so.

## Heat model

Each VESSEL stores a temperature T, starting at room temperature (18 C). Every tick, `T += (target - T) * dt / lag`. The target is the fire temperature of the matching FIREBOX under the vessel, or room temperature if there is none. A firebox matches when its width and depth equal the vessel's and it sits exactly under it, so a 2x2 vessel needs a Firebox 2x2. Each firebox size is its own `.tres`. A burning firebox's fire temperature is `room + (fuel max - room) * damper`. Fuel burns at a rate proportional to the damper, so wood lasts 20 s at 100% and 40 s at 50%. A firebox with the damper at 0% does not light new fuel. A heated recipe runs only inside its band; outside it the machine shows Too cold or Too hot and keeps its inputs and progress.

A spirit lamp is a FIREBOX with a tank: it burns fluid fuel (`flask_rate` a second at full damper) and takes no solid fuel; `fuel_fits` keeps the two apart. Charcoal is a solid fuel that burns hotter and longer than wood. A water bath sits between a firebox and a vessel: while it holds water it caps the vessel's target at `bath_cap` (100 C, the top of the spirit band) and doubles its lag, and when the fire is hotter than the cap it boils off `evaporate` flasks a second. A dry bath passes the whole fire. Bellows beside a firebox add `boost_seconds` of boost a pump, up to `boost_max`; while boosted the fire runs at `max * (1 + boost)`.

## Running

- Tests: `powershell -File vessel\tools\test.ps1` (add `-Only test_heat` for one file, `-SkipImport` after the first run).
- Game: open `vessel/project.godot` in Godot 4.6 and press F5.
- Smoke run with screenshots: `Godot.exe --path vessel --position -4000,-4000 -s res://tools/probe.gd -- --no-capture --out=<dir>`. Launch it with `Start-Process`, because the exe returns at once otherwise. `tools/probe_trade.gd` takes the same arguments and covers milestone 3 (courtyard, trade screens, the Tonic line, bath and bellows).

## Controls

WASD move, Shift sprint, Space jump, Ctrl or C crouch, mouse look, Esc frees the mouse and a click takes it back. Each hand has its own buttons: Q or LMB is the left hand, E or RMB the right. There is no active hand and nothing picks a hand for the player. A press at a machine's body puts the held stack in, and an empty hand there takes a vessel's inputs back out. A press at the mortar's board (`output_zone`, an AABB in the view's local space) takes its output.

Every machine that needs handling has its own work for each part, after Green Bean's stations (`green-bean/scripts/mini_games/`). A work is a `MachineWork` child of the machine view (`scripts/work/`) with a `zone` AABB in the view's local space; a view can hold several. Work starts from an empty hand, and the other hand brings the items. A press with an empty hand inside the zone moves the camera to the work's `CameraPoint` and stops walking and mouse look. Mouse motion and LMB go to the work. Q, E, S, A or D leaves, and Esc leaves and frees the mouse. A press inside a work zone never moves items by itself (`Port.WORK`).

A work with nothing to do never starts, and its prompt line does not show (`MachineWork.has_work`). One that runs out of things to do lets go of the view by itself: `finished()` turns true and the Interactor leaves after `DONE_PAUSE` (0.6 s). Mortar: bowl empty and no herb in a hand. Firebox door and crucible: nothing in a hand to put in. Ash drawer: no ash, or no hand can take it. Well: output full and no hand can take it. Garden: bed bare, or no hand has room. Bellows: every firebox beside it boosted to the cap, or none beside it. Valve: it has changed state. The damper never finishes.

Input never carries across a camera change. While the camera blends into or out of a work, and for `Player.LOOK_GRACE` after it returns, mouse motion goes nowhere (`Player.is_settling`). Movement keys held when a work or screen ends stay ignored until all are let go.

| Machine | Part | Work |
|---|---|---|
| Mortar | bowl | circle the mouse to sweep the pestle, 4 turns a herb (`VesselSim.turn`); click drops one herb from the other hand |
| Firebox | door | mouse down swings the grate open; click throws one log from the other hand |
| Firebox | damper slot | sideways mouse slides the plate over the glowing slot |
| Calcinator | crucible (upper body) | click drops one herb from the other hand; hold to keep dropping |
| Calcinator | ash drawer | mouse down pulls the drawer out; click scoops the ash into the hand |

| Valve | wheel | circle the mouse one way to shut, the other way to open |
| Garden bed | plants | mouse up pulls one herb into the hand |
| Well | crank | circle the mouse to wind the bucket, 3 turns a flask; click takes the flasks |
| Bellows | board | mouse down closes the boards; each full close is one `VesselSim.pump` |

HUD text follows one style. Prompt lines are written as "<input>  <action>" (two spaces) and `PromptText` (scripts/ui) draws the input as key caps on a dark plate under the crosshair; a line starting with `PromptText.BLOCKED` is a reason the action can't happen ("Hands full", a fit error) and shows in the blocked colour. When both hands would do the same thing the prompt shows one "Q or E" line. The inspect panel shows the name, then the state word in the machine's lamp colour (only for vessels, benches and fireboxes), then the rows. The tip and toasts sit on the same plate as the prompt.

Tab toggles free mouse (`Player.free_mouse`, off by default): the cursor shows, the view stops turning, and the aim ray follows the cursor, so hovering inspects, LMB or Q/E uses what is under the cursor, and in build mode LMB places there. Cards, tabs and group pills can be clicked. Starting a hand work leaves free mouse, because works run on mouse motion.

Machines and Logistics split into groups (`BuildTool.GROUP_NAMES`, `group_of`): Heat (fireboxes, spirit lamps, water baths, bellows), Vessels, Benches; Lines (belts, pipes) and Fittings. The strip shows the picked piece's group; pressing the open tab's key again moves to the next group, and the wheel runs on from one group into the next.

The build menu is `BuildBar` (scripts/ui), a bar at the bottom centre: tab pills, a strip of up to 7 cards (thumbnail, name, price) around the picked piece, a detail line above it (size, height, longest run, price, or what it needs) and the key list. `BuildIcons` draws each machine's own scene once into a small SubViewport for its thumbnail, so a new machine gets an icon with no extra work; belts, pipes and room upgrades get stand-in models. While build mode is open the hands panel hides and the prompt grows up from above the crosshair.

The wheel still sets a firebox damper in 10% steps without the locked view, or picks what to take from a crate. B toggles build mode. Keys 1-4 pick a tab (Machines, Logistics, Storage, Rooms) and the wheel picks a piece in it. In Rooms, LMB buys the picked upgrade. For a machine, R turns it, LMB places and RMB removes. For a belt or pipe, LMB on a port starts it, LMB on the floor adds a bend at the wheel height, LMB on a second port finishes it, and RMB takes back the last bend or the start.

## Upgrades

An `UpgradeDef` (`data/upgrades/`) is bought once with `VesselSim.buy_upgrade` and never refunded. `room_height` raises `sim.size.y`, and `WorkshopView` moves the walls, ceiling and lamps to match. A machine with `requires_upgrade` set is refused with `Fit.LOCKED` until then. The alembic (2x3, 3 high) needs the High ceiling, because on a firebox it reaches the 4th cell layer. `test_goals_never_ask_for_a_locked_machine_first` checks that no goal step or marker names a locked machine before a goal has the player buy its upgrade.

## Goals

`Goals` (core/sim/goals.gd) holds the goal list from `data/goals/*.tres` (`GoalDef` with `GoalStepDef` steps). `main.gd` creates it; most tests leave `sim.goals` null so rewards don't change their coin. Tutorial goals (t1-t6) each require the one before, so one is open at a time. When they are done, up to 3 other goals open in `order`. A step is done once its value reaches its count and stays done. Values come from the live state (machines, links, hands, crates, tanks) or from `sim.stats` running totals (`made:`, `delivered:`, `band:`). The HUD shows the open goals top left (G folds them), a toast when one is done, and the `tip` of the first open step whose anchor is in front of the player: the aimed machine, or the build panel in build mode. A tip is a few words of where or which key, never a rule, and is left empty when the machine's own prompt already says it. The rule goes in `hint`, at most two sentences, shown as a hover on the step row. `test_goal_text_stays_short` holds these limits. Guide markers (`scripts/views/guide_markers.gd`) mark what each open goal's next step is about, from the step's `marks`: a bobbing diamond above every machine named, or a pulsing ring on a named port (`"dissolver:1"`). They draw through other geometry. There is no tutorial skip; the tutorial is the start of normal play.

## Belts and pipes

A belt or pipe is a `LinkState` in `Logistics`, run between two ports (`PortDef`) of machines. It follows a curve (`LinkPath`) and is placed freely, not on the grid. `VesselSim.plan_link` checks it: matching port kinds, the right direction for a belt, free ports, length, room bounds, the curve hitting a machine cell, belt slope (30 degrees), bend radius and coin. Its cells then block machine placement.

- A pipe is one fluid pool. Two-way edges level the fill between pools, one-way edges run from an out port into the pipe and from the pipe into an in port. A pool holds one fluid; a second fluid jams the line and the machine pushing into it shows Blocked pipe.
- A belt moves items front first at 1 a second, 0.5 m apart. The front item goes into the machine at the far end or waits.
- An alembic needs cooling water to flow from its cool-in port to its cool-out port while it works, or it shows No cooling.
- The build tool picks the port nearest the view ray (`anchor_on_ray`), since a ray can pass right by a port that sticks out.

Collision layers: 1 world, 2 player, 4 machines and blocking link pieces, 8 link aim only. Link pieces above 2 m stay aim only so the player walks under them. The player ray mask is 13.

## Building

Pieces cost coin and refund it in full on removal. A removed machine's contents drop in a free crate on its spot. A crate with anything in it can't be removed. Every base cell of a piece must be on the floor or on another piece. A vessel placed on a firebox that does not match it is refused. A vessel or a water bath on heat must match the piece under it (`_matching_under`), and a vessel can sit on a bath that sits on a firebox.

The Herb basket, Wood pile, Water barrel and Salt sack are old stand-ins. The game no longer places them; `tests/test_case.gd` `new_sim()` and `tools/probe.gd` add them for the milestone 1-2 tests. `bare_sim()` is the real game start.

## Workshop and courtyard

`data/workshop.tres` is 16 x 3 x 18 cells. Rows z 0-11 are under the roof; z 12-17 are the open courtyard. The arcade pillars and beam at z 12 are `blocked` AABBs: nothing may be placed or routed through them, and `WorkshopView` builds them from the same AABBs. Fixed fixtures are listed in the workshop's `fixtures`: delivery hatch (west wall), order desk (north wall), letter board, turning hatch and contract crate (east wall), well and six garden beds in the courtyard.

## Trade

- The turning hatch buys any substance with a `price`. Each sale drops that price by `price_drop` (0.5%), and prices recover `price_recover` of base a second, up to base. Coin from sales keeps its fraction in `_coin_part`.
- Letters (`CommissionDef` in `data/commissions/`) arrive every `letter_seconds`, at most `max_letters` open. A pinned letter takes the goods it asks for at the hatch before they are sold. A filled letter pays coin and gold.
- The order desk posts orders from the catalogue pages (`data/catalogue/`). Orders are paid at once and reach the delivery hatch `delivery_seconds` later.
- Gold buys town unlocks (`data/town/`): a catalogue page, bulk discount, the night carter and the contract crate.
- A belt from a crate carries only what the far machine takes (`item_out(m, i, to)`), so a mixed crate never jams a belt.
- `TradeScreen` (scripts/ui) is the desk and the letter board. Opening it frees the mouse; Esc, Q or E closes it.
