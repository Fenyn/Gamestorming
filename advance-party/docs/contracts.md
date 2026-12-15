# Advance Party simulation contracts

The simulation core in `core/` and the rules every module owner builds to. Signatures and per-function contracts are the doc comments in each `core/*.gd` file; this document gives the shared rules, the data schemas, the command and event lists, the save format and who owns what. Design numbers come from `designs/advance-party.md` (called "design" below). Owner of this file: the scaffold. Report a wrong or missing contract instead of working round it.

## 1. Layers

- `core/` is RefCounted only. No Node, autoload, scene, `Time`, `OS`, `Engine`, `Input` or global RNG. `tests/unit/test_core_scripts.gd` scans for these. Only `core/game_data.gd` reads files.
- `Sim` is the only entry point. It owns one instance of every module as a field (`sim.world`, `sim.machines`, `sim.belts`, `sim.inserters`, `sim.planet`, `sim.power`, `sim.pipes`, `sim.research`, `sim.survival`, `sim.hands`, `sim.blueprints`). Modules receive `sim: Sim` as a parameter and never store it, so no reference cycle forms.
- Presentation (`scripts/`, `scenes/`) reads the sim through `Game.sim` query methods and changes it only with `Game.send(cmd)`. Events arrive on `EventBus.sim_event`. Presentation never calls a module function that changes state.
- `Sim.apply(cmd) -> Dictionary` answers `{ok: bool, error: StringName}` plus result fields. A refused command changes nothing and adds no event.
- `Sim.step()` advances one tick. `Sim.drain_events()` returns and clears the event list.
- Determinism: the same data, options and command list, applied between the same steps, give the same `to_dict()` and the same events. Every loop over entities runs in ascending id. Never depend on the order of a Dictionary that was filled in a data-dependent order; sort ids first.
- Sim options, for tests and dev tools only: `free_build` (placing needs no parts and builds at once), `free_power` (every consumer runs at satisfaction 1), `all_unlocked` (every machine and recipe counts as researched). The game starts with none.

## 2. Units, ids and geometry

- 20 ticks a second (`GameData.TICKS_PER_SECOND`). Data gives times in seconds and rates per second or per minute; `GameData` converts them once, rounding to whole ticks (`roundi`). Code never sees seconds.
- Ids are StringName in code and strings in JSON. A String and a StringName with the same text are equal as Dictionary keys and under `==`.
- A cell is `Vector2i(x, z)`, 1 m square. Cell (x, z) covers world x to x+1 and z to z+1. The lander's centre is the world origin, +x is east, +z is south (design 20).
- Directions: 0 north (-z), 1 east (+x), 2 south (+z), 3 west (-x), as `Grid.N`, `Grid.E`, `Grid.S`, `Grid.W`.
- A rotation r turns a footprint r quarter turns clockwise. The origin is the smallest (north-west) corner of the rotated footprint. Local cell (lx, ly) of a w x h machine lands at origin plus: r0 (lx, ly), r1 (h-1-ly, lx), r2 (w-1-lx, h-1-ly), r3 (ly, w-1-lx). A port's side turns with it. `Grid.to_world`, `Grid.footprint` and `Grid.place_ports` do this; use them.
- Belts, splitters and inserters face their rotation: a belt at rotation 1 moves items east.
- Distances are between cell centres (x + 0.5, z + 0.5). A cell is inside a disc when its centre is (`Grid.cell_in_disc`). Pole reach compares squared distances with squared radii, so there is no rounding.
- Entity ids start at 1, grow by 1 and are never reused. The lander is entity 1.
- A "packed machine" is an item whose id is also a machine id (the starting kit). Placing a machine while the backpack holds its packed item uses the item and builds at once.

## 3. Tick order

`Sim.step()` calls, in this order:

| # | Call | Why here |
|---|---|---|
| 1 | `tick += 1` | Events from this step carry the new tick. |
| 2 | `planet.advance_clock` | Every module this tick sees the same sun and time of day; dawn and dusk events come first. |
| 3 | `power.solve` | Satisfaction is fixed for the tick before anything that draws power runs. |
| 4 | `machines.tick` | Machines finish cycles before logistics move, so an output made this tick can leave this tick. |
| 5 | `research.tick` | Labs run like machines, on the same satisfaction. |
| 6 | `inserters.tick` | Inserters take from outputs made this tick and from belts before belts move. |
| 7 | `belts.tick` | Belts move and feed machine input ports. Running before step 8 frees the slot an output port pushes into. |
| 8 | `machines.push_outputs` | Output ports put one item each onto the belt they face. |
| 9 | `pipes.tick` | Fluids made in step 4 move the same tick; machines take them next tick. |
| 10 | `planet.tick` | Terraform amounts reported in step 4 apply this tick, and a stage fires on the tick its threshold is crossed. |
| 11 | `hands.tick` | Hand crafting and hand mining. |
| 12 | `survival.tick` | Meters drain after the planet, so Soft suit's larger tank applies the tick it fires. A blackout sees this tick's held craft inputs. |
| 13 | finish blueprints | A blueprint completed during the tick (by an inserter) becomes its machine at the end, so no module's entity set changes mid-phase. |
| 14 | `goals.tick` | Goal steps read the state the whole tick left, with this tick's new machines counted. (orchestrator, 2026-12-13) |

`Sim.apply` also finishes blueprints after each command. Commands run between steps, never inside one.

## 4. Data files

Every file is a JSON object in `data/`. `GameData.load_dir()` reads and checks all eight; each problem lands in `GameData.errors` as `"<file>: <where>: <problem>"`, and unknown keys are errors. The data agent owns `data/`. Golden tests use their own copy in `tests/fixtures/data/`, so tuning `data/` never breaks them. The examples below agree with `data/` as of 2026-12-13, some cut short; where one has drifted since, `data/` and the design are right.

### 4.1 items.json

Item id to row. `name` (text); `stack` (whole, at least 1) for a solid; `fluid: true` for a fluid, which has no stack.

```json
"iron_plate": {"name": "Iron plate", "stack": 50},
"water": {"name": "Water", "fluid": true},
"drill": {"name": "Drill", "stack": 50}
```

An item with a machine's id is that machine packed (section 2).

`GameData.item_ids` lists the item ids in file order, and `ItemDef.index` is an item's place in it. An index stays fixed for the life of a `GameData`, so views can pass it instead of the id (`Sim.belt_items_packed`). (orchestrator, 2026-12-12)

### 4.2 recipes.json

Recipe id to row. `name`, `category` (the machine crafts list names it), `seconds` (at least one tick), `inputs` and `outputs` (id to whole count, outputs not empty, fluids allowed), `hand` (default false; a hand recipe may not use fluids).

```json
"gear": {"name": "Gear", "category": "assembling", "seconds": 0.5, "inputs": {"iron_plate": 2}, "outputs": {"gear": 1}, "hand": true},
"melt_ice": {"name": "Melt ice", "category": "chemistry", "seconds": 2, "inputs": {"ice": 1}, "outputs": {"water": 10}}
```

### 4.3 machines.json

Machine id to row. Keys every kind takes:

| Key | Meaning |
|---|---|
| `name` | Text. |
| `kind` | One of the kinds below. Behaviour comes from the kind; a new crafter needs no code. |
| `size` | `[w, d]` cells at rotation 0. |
| `cost` | Part id to count. Required unless `fixed`. |
| `power_kw` | Draw while built and on a network. Default 0. |
| `ports` | Belt ports at rotation 0: `{"cell": [x, z], "side": "n"/"e"/"s"/"w", "dir": "in"/"out"}`. The cell must be on that edge. Only kinds that hold solid items take them. |
| `fluid_ports` | Pipe ports, the same plus optional `"fluid"`; without it the recipe decides. |
| `area` | `"build"` (default) or `"pond"`. |
| `fixed` | True for the lander: never placed, rotated or removed. |
| `requires_stage` | Placing is refused with `needs_stage` until this stage has fired. |

Keys per kind (seconds become ticks, per second becomes per tick):

| Kind | Keys | Example |
|---|---|---|
| lander | `slots`, `accepts` (what belts and inserters may bring), `supply_kw`, `fluid_capacity` | lander |
| drill | `seconds` (per item), `output_slots` | drill |
| crafter | `crafts` (categories), `recipe_mode` (`pick` by the player, `auto` from the first input, `fixed`), `recipe` (fixed only), `input_batches`, `output_slots`, `fluid_capacity` (optional) | smelter, assembler, chemical_plant, electrolyser, grow_box |
| terraformer | `input`, `effect` (`pressure`, `forcing`, `humidity`), `per_unit`; an item input adds `seconds` and `input_limit`, a fluid input adds `per_second` and `fluid_capacity` | regolith_oven, dust_spreader, ice_vaporiser, pfc_emitter |
| lab | `seconds` (per round of packs), `accepts`, `input_limit` | lab |
| sampler | `output`, `seconds` (at `base_kpa`), `base_kpa`, `min_seconds`, `output_slots` | air_sampler |
| storage | `slots`, `accepts` (optional filter for belts and inserters) | crate |
| generator | `source`: `solar` or `constant` with `supply_kw`, or `wind` with `kw_per_kpa` and `max_kw` | solar_panel, wind_turbine |
| battery | `capacity_kj`, `rate_kw` | battery |
| pole | `supply_radius`, `link_radius` | power_pole |
| belt, splitter | `slots` (per cell), `cells_per_second` | belt, splitter |
| inserter | `per_second` | inserter |
| pipe, tank | `capacity` | pipe, tank |
| pump | `output` (a fluid), `per_second`, `fluid_capacity` | water_extractor, water_pump |

```json
"smelter": {
	"name": "Smelter", "kind": "crafter", "size": [2, 2], "power_kw": 6, "cost": {"iron_plate": 6},
	"crafts": ["smelting"], "recipe_mode": "auto", "input_batches": 10, "output_slots": 1,
	"ports": [{"cell": [0, 1], "side": "s", "dir": "in"}, {"cell": [0, 0], "side": "n", "dir": "out"}]
}
```

Port layout used by the fixture and the seed (rotation 0, so items flow north): drill out (0,0) n; smelter in (0,1) s, out (0,0) n; crate in (0,0) s, out (0,0) n; oven in (1,2) s; dust spreader and ice vaporiser in (0,1) s. The lander has no belt ports (design 8, "None").

### 4.4 techs.json

```json
{
	"start": {"machines": ["solar_panel", "power_pole", "drill", "smelter", "crate", "lab", "regolith_oven"], "recipes": ["iron_plate", "gear"]},
	"techs": {
		"sorting": {"name": "Sorting", "cost": {"survey_pack": 20}, "needs": ["logistics"], "machines": ["splitter"], "recipes": [], "in_build": true}
	}
}
```

`needs`, `machines`, `recipes` default to empty; `in_build` defaults to true. A tech with `in_build: false` shows as "Not in this build" and cannot be chosen. Loops in `needs` are errors.

### 4.5 planet.json

```json
{
	"start": {"pressure_kpa": 0.6, "forcing_k": 0, "humidity": 0, "dry_ice_kpa": 1.5, "day_seconds": 0},
	"heat": {"base_k": 210, "k_per_doubling": 11, "reference_kpa": 0.6},
	"dry_ice": {"min_heat_k": 240, "kpa_per_minute": 0.5},
	"leak": {"floor_kpa": 0.6, "fraction_per_minute": 0.01},
	"liquid_water": {"min_heat_k": 273, "above_kpa": 0.61},
	"humidity_max": 100,
	"day": {"seconds": 720, "light_seconds": 480, "ramp_seconds": 30},
	"readings": [{"id": "heat", "name": "Heat", "unit": "K", "target": 288}, {"id": "shield", "name": "Shield", "unit": "%", "target": 100, "locked": true}],
	"stages": [
		{"id": "thaw", "name": "Thaw", "when": [{"reading": "heat", "at_least": 273}, {"reading": "pressure", "above": 0.61}],
		 "effects": [{"key": "humidity_factor", "op": "mul", "value": 2}, {"key": "ground_melt_per_minute", "op": "add", "value": 2}],
		 "daylight_moment": true}
	]
}
```

- `day_seconds` 0 is the start of the dawn ramp (the demo starts at dawn).
- A reading row without `locked` must be a live reading: `pressure`, `heat`, `humidity` or `forcing`.
- A stage condition gives exactly one of `at_least` and `above`. Stages fire in file order; the first is stage 1.
- Effect keys: `solar_factor`, `air_seconds`, `pressure_factor`, `forcing_factor`, `humidity_factor`, `ground_melt_per_minute`, `leak_factor`. Ops: `set`, `add`, `mul`. `Planet.modifier(key, base)` applies every fired stage's effects for that key to `base`, in stage order. The seed gives Clouds `solar_factor mul 0.8` (10 kW to 8 kW), Soft suit `air_seconds set 360`, Thaw `humidity_factor mul 2` and `ground_melt_per_minute add 2`.

### 4.6 rules.json

```json
{
	"backpack_slots": 24, "hand_mine_seconds": 1, "lander": "lander",
	"start_kit": {"solar_panel": 2, "power_pole": 6, "drill": 2, "smelter": 1, "regolith_oven": 1, "lab": 1, "iron_plate": 50, "copper_plate": 25, "ration": 1},
	"lander_stock": {"oxygen": 1200, "water": 300},
	"lander_low": {"oxygen": 400, "water": 100},
	"idle_power_share": 0.05,
	"survival": {"air_seconds": 180, "water_seconds": 600, "food_seconds": 900, "oxygen_per_air_second": 1, "water_per_full_meter": 100,
		"ration": "ration", "food_per_ration_seconds": 900, "blackout_seconds": 10, "slow_factor": 0.6},
	"player": {"walk_speed": 5, "sprint_speed": 8, "gravity": 6}
}
```

The start kit goes into the lander's slots; the lander stock into its fluid buffers. `lander_low` (optional, default empty; `GameData.rules.lander_low`, fluid id to amount) is where the HUD warns that the lander's stock runs low; the sim does not use it. Its fluids must be fluids and its amounts no more than the lander's `fluid_capacity`, as for `lander_stock`. (orchestrator, 2026-12-13) `idle_power_share` (required, 0 to 1) is the part of its `power_kw` an idle consumer draws (section 5.6); the fixture sets it to 1 so the older goldens keep full draw. `player` numbers are for `scripts/player`; the sim does not use them. (orchestrator, 2026-12-12)

### 4.7 map.json

```json
{
	"lander": {"cell": [-2, -2], "rotation": 0},
	"build": [{"centre": [0, 0], "radius": 90, "height": 0}, {"centre": [200, 0], "radius": 20, "height": 6}],
	"pond": [{"centre": [-5, 62], "radius": 18, "height": 0}],
	"no_build": [{"centre": [10, 30], "radius": 4}],
	"deposits": [{"item": "iron_ore", "centre": [-40, -20], "size": [12, 12]}]
}
```

- `lander.cell` is the lander's origin cell (cells -2 to 2 for a 5x5 centred on the origin).
- A cell is `build` when it is in a build disc and in no pond disc or no-build patch; `pond` when it is in a pond disc. Machines with `area: "pond"` stand only on pond cells, the rest only on build cells.
- A deposit is a `size` block centred on `centre`; its first cell is `floor(centre - size / 2)`, so 12x12 round (-40, -20) covers x -46 to -35 and z -26 to -15.
- Height is metres for placing models: the first pond disc holding the cell, else the first build disc, else 0.
- `data/map.json` must agree with the crater scene (`tools/world/layout.json` and `scenes/`). The data agent owns it; `WorldGrid` reads it through `GameData.map`.

### 4.8 goals.json

Added by the orchestrator on 2026-12-13 (design 12.1). The eighth data file.

```json
{
	"goals": [
		{"id": "iron", "name": "Iron", "steps": [
			{"id": "drill", "type": "built", "def": "drill", "count": 1, "marker": {"kind": "deposit", "item": "iron_ore"}},
			{"id": "smelter", "type": "built", "def": "smelter", "count": 1},
			{"id": "smelting", "type": "working", "def": "smelter", "marker": {"kind": "machine", "def": "smelter"}}
		]}
	]
}
```

- Goals run in file order. Goal ids are unique in the file, step ids are unique in their goal, and a goal has at least one step.
- Step types and their fields: `kit_taken` (none), `have` (`item`, `count`), `built` (`def`, `count`), `working` (`def`), `researched` (`tech`), `stage` (`stage`), `lander_piped` (`fluid`). `count` defaults to 1 and must be 1 or more; it is an unknown key on the other types.
- `marker` is optional and only for presentation; the loader checks its ids. Kinds: `lander`, `deposit` (`item`), `machine` (`def`), `lander_port` (`fluid`).
- An unknown type, key or id is an error, as in every data file. An empty `goals` list is allowed and means the game has no goals.
- The loader also refuses: a `have` item that is a fluid; a `working` def whose kind has no working state (only drill, crafter, terraformer, sampler, pump and lab have one); a `lander_piped` fluid or `lander_port` marker fluid the lander has no in port for; a `deposit` marker item that no deposit on the map holds; a `kit_taken` step when the starting kit holds no packed machine. (core engineer, 2026-12-13)

## 5. Modules

Every module that tracks entities has the same hooks, called by the Sim:

| Hook | When |
|---|---|
| `on_built(sim, id)` | The entity became a machine (placed with parts, packed, free build, or a blueprint finished), and for every built entity, ascending id, when a save loads, before `load_state`. Called in the order machines, belts, inserters, pipes, power, research. A module ignores kinds it does not keep. |
| `on_removed(sim, id)` | Before the entity is forgotten, after the Sim moved `contents(id)` to the backpack. Order: research, power, pipes, inserters, belts, machines. |
| `on_rotated(sim, id)` | After the rotation in `sim.entity(id)` changed. |
| `save_state() -> Dictionary` | JSON-safe state (section 8). |
| `load_state(sim, d)` | Restores it exactly, after setup and the `on_built` calls. |

Modules read entity placement through `sim.def_of(id)`, `sim.origin_of(id)`, `sim.rotation_of(id)` and `sim.is_built(id)`, which copy nothing, and defs from `sim.data`. `sim.entity(id)` returns a copy (`{id, def, origin, rotation, built}`) for presentation and is not called on a per-tick path. Modules read power through `sim.satisfaction(id)`, never `PowerNet` directly; PowerNet calls each module's `wants_power` (section 5.6). Research takes `on_built` and `on_removed` only for labs, to keep its lab list. (orchestrator, 2026-12-12)

### 5.1 WorldGrid (`core/world_grid.gd`, wave 1, engineer A)

Cells held by entities, build and pond areas, deposits. `check_place` returns, in order, `outside_area`, `blocked`, `needs_deposit` or `&""`. Placement also checks, in `Sim.check_place` before WorldGrid: unknown def, fixed, rotation, locked, needs_stage; and after: `PipeNet.check_place` (fluid_mix). Blueprints hold their cells. A drill mines the first deposit cell in reading order (z, then x) under it. Hand mining (in `Hands`) works on any deposit cell, under a machine or not.

### 5.2 Machine (`core/machine.gd`, wave 1, engineer A)

Buffers and cycles of the lander, drills, crafters, terraformers, labs (buffers only), samplers, storage and pumps. The cycle rule (doc comment on `tick`):

- A machine with no cycle running starts one on a tick when its inputs are there, takes them, and adds `s = sim.satisfaction(id)` to progress on that same tick.
- When progress reaches the cycle's ticks the outputs go to the output buffer if all fit; otherwise the cycle holds at full progress until they do.
- The next cycle starts on the next tick. At full power a 60-tick recipe whose inputs are present from tick 0 finishes on ticks 60, 120, 180.
- Drill: no inputs. Sampler: progress grows by `s * min(P / base_kpa, ticks / min_ticks)` while P is at least `base_kpa`, and not at all below it. Item terraformer: one input unit a cycle, then `sim.planet.add_terraform(effect, per_unit)`. Fluid terraformer: no cycle; uses up to `s * per_tick` units a tick and reports `per_unit` for each. Pump: `s * per_tick` units into its buffer, up to `fluid_capacity`.
- Input limits: a crafter holds up to `input_batches` times each recipe input; an auto crafter's recipe is set by the first input it takes and clears when it holds no input and runs no cycle; a lab or item terraformer holds up to `input_limit` of each accepted item; storage and the lander hold what fits. The same limits apply by hand.
- `accepts(.., by_hand)`: a storage or lander `accepts` list filters only belts and inserters (`by_hand` false).
- `takeable(id, false)` (inserters, output ports): the output buffer, or a storage's slots. `takeable(id, true)` (the take command): output, then input, or storage.
- Output ports: in `push_outputs`, each port pushes the first takeable item onto the belt on its outside cell, one item a port a tick, unless that belt faces into the machine.
- Fluid buffers: one per fluid the machine uses, each of `fluid_capacity`. Fluid ports resolve their fluid as in the doc comment on `fluid_ports`: the port's own `fluid` if it names one, else the recipe's first fluid input (dir in) or output (dir out), else the def's `input` (terraformer) or `output` (pump).

### 5.3 BeltNet (`core/belt_net.gd`, wave 1, engineer A)

A cell has `slots` slots, 0 at the back. An item entering a slot on tick t may leave it on tick t + `slot_ticks` (5 in the fixture: 2 slots a cell, 2 cells a second), so it crosses a cell in 10 ticks. Each tick items move one slot forward when the slot ahead is free; the front item leaves for the back slot of the belt ahead (unless that belt faces straight back) or into a machine input port there. Lines are handled from their downstream end so a full line moves together. Side entry goes to the back slot. A splitter's front item goes to left, front and right outputs in turn, skipping an output that cannot take it now. Worked example (fixture, `test_belt_net.gd`): a drill making ore on tick 40 feeds five belts and a crate, and the ore reaches the crate on tick 90.

### 5.4 Inserter (`core/inserter.gd`, wave 1, engineer A)

Model in the file header. Pick-up only of an item the front accepts now (`sim.cell_accepts`). An item taken on tick t lands on tick t + 19 at full power (progress counts the pick-up tick), and the next is taken on tick t + 20. A refused drop keeps the item in hand and retries each tick. The Sim's cell router (`cell_items`, `cell_accepts`, `cell_insert`, `cell_take`) hides what stands on a cell: a belt, a machine, or a blueprint (insert only, for its missing parts).

### 5.5 Planet (`core/planet.gd`, wave 1, engineer B)

Readings, stages, modifiers and the day clock. Per-tick order and the Heat formula are in the file header. Notes:

- Terraform amounts queue in `add_terraform` and apply in the next `Planet.tick`, which is the same step when a machine reports them, since machines run first. The factor modifier is read when the amount is added.
- Dry ice thaws while live Heat is at or above `min_heat_k`, whether or not Clouds has fired.
- The leak compounds every tick: `P -= (P - floor) * fraction_per_minute / 1200`.
- Sun factor: `t / ramp` on the dawn ramp (day ticks 0 to 600), 1 in full light, `(light - t) / ramp` on the dusk ramp (9,000 to 9,600), 0 at night.
- `next_stage` progress runs from the reading's value at game start (data start values) to the threshold, using the least-met condition.
- `Sim.dry_ice_left()` gives `{left, start}` in kPa of Pressure: the dry ice still frozen and `start.dry_ice_kpa`. `left` falls only on ticks when Heat is at or above `min_heat_k`, and the last release takes only what is left, so it ends at exactly 0. (orchestrator, 2026-12-12)

### 5.6 PowerNet (`core/power_net.gd`, wave 1, engineer C)

Model in the file header. A working consumer draws its full `power_kw`; an idle one draws `power_kw * rules.idle_power_share`. The lander is a constant 15 kW source and joins a network like any entity in pole reach. Batteries start empty; on a network with several, they charge and discharge in ascending id, each up to `rate_kw`. A consumer on no network runs at 0. Worked example (`test_power_net.gd`, idle share 1): five smelters (30 kW) on the lander's 15 kW run at 0.5, and a 60-tick smelt takes 120 ticks. (orchestrator, 2026-12-12)

- Network membership depends only on what is built: after any build, removal, rotation or load, in any order, each entity is on the network of the lowest-id pole that reaches it.
- `power.solve` decides each consumer's demand at step 3 of the tick, from the state the last step and the commands since left, before any machine runs. Nothing in the tick changes it. Each module answers with one query that allocates nothing: `Machine.wants_power(sim, id)`, `Inserter.wants_power(id)`, `Research.wants_power(sim, lab)`. A consumer kind none of them answers for counts as working.
- Working: a drill, crafter or sampler with a cycle under way and short of its full progress, or with a finished cycle whose outputs now fit, or with no cycle and one it could start now (recipe set, inputs there, room for its output; a sampler also needs Pressure at or above `base_kpa`). An item terraformer with a cycle under way or an input unit. A fluid terraformer holding its fluid. A pump with room in its buffer. An inserter holding an item. A lab while a tech is chosen and it holds one of each pack the tech still needs.
- The lag: work that becomes possible later in the tick, such as an inserter picking an item up or a machine taking an input from a belt, runs that tick at the satisfaction solved with the old demand, and its full draw counts from the next tick. A machine that starts a cycle with no room for the output (the cycle rule allows it) draws standby on that start tick and full draw while the cycle runs.
- The solve keeps its member list, sorted by id, and rebuilds it only when a pole or member is built, removed or turned, or a save loads.

### 5.7 PipeNet (`core/pipe_net.gd`, wave 2, builder D)

Model in the file header. A network holds one fluid, set by the first fluid that enters and cleared when it empties. Building or rotating anything that would join two fluids, held or carried by ports, is refused with `fluid_mix`; a blueprint that would mix waits, complete, until it no longer would, and `Sim.blueprint_view` reports `blocked: fluid_mix` while it waits. A removed pipe or tank loses its share of the fluid.

Each tick, after its out ports push, a network shares its stock among the machines with an in port for its fluid, max-min fair (ruling 39). A machine counts once however many of its ports reach the network, and claims `Machine.fluid_room`. When the claims fit in the stock, each takes its claim. Otherwise, in passes over the claims in ascending id, a claim no bigger than an equal share of what is left is filled, until a pass fills none or one claim is left, and every other machine gets an equal share of what is then left. So no machine with room gets less than another on the same network, whatever the ids or build order. Rounding is settled in a fixed order: filled claims are paid first in ascending id, then the equal shares in ascending id, and the last share takes whatever the network still holds, so a network that cannot fill every claim ends at exactly 0. The same amount leaves the network as enters the machine. Networks share in ascending id. A machine on two networks claims its room on the first, and on the second claims what is left of it. Out ports still push in ascending machine id. (orchestrator, 2026-12-13)

A recipe change goes through the same check (`PipeNet.check_recipe(sim, id, recipe)`): `set_recipe` is refused with `fluid_mix` when a port's fluid under the new recipe would meet a network that holds another fluid or that another machine's port fixes to another fluid. An auto crafter refuses an input whose recipe would fail that check. (orchestrator, 2026-12-12)

### 5.8 Research (`core/research.gd`, wave 2, builder D)

Model in the file header. The design's "1 pack of each needed type every 3 s" is one lab cycle of `seconds`; packs are taken at the end of the cycle, and only packs the tech still needs. More labs research faster. Packs paid stay paid when the player switches tech.

A lab round ends when its progress is within `Machine.EPS` of the cycle, as a machine cycle does, so a lab at 15/22 power finishes a 60-tick round in 88 ticks. Research keeps a sorted list of built labs through `on_built` and `on_removed`, rebuilt on load. `Sim.machine_view(lab).working` is true when the lab's round advanced on the last tick, and a save keeps it. (orchestrator, 2026-12-12)

### 5.9 Survival (`core/survival.gd`, wave 2, builder D)

Model in the file header. Meters count ticks left. A meter that is off never drains, keeps its value and is not refilled. Air's tank size follows `Planet.modifier("air_seconds")`; Soft suit makes the tank bigger without adding air. A blackout drops the backpack and the craft queue's held inputs into a new pack and fills air and water in full without taking anything from the lander's stock (orchestrator ruling, 2026-12-12: the only cost of a blackout is the walk back to the pack). Pack positions are opaque to the sim: the player scene sets them with `set_pack_position`.

### 5.10 Hands (`core/hands.gd`, scaffold, done)

Hand crafting and hand mining, in the file header. A job's inputs leave the backpack when it is queued; only the first job runs; a finished craft waits for backpack room; cancelling returns the inputs of the crafts not yet made.

### 5.11 Blueprints, Inventory, GameData, Grid, Events, Cmd (scaffold, done)

`Blueprints` holds delivered parts per unbuilt entity. `Inventory` is the slot container used by the backpack, machine buffers and packs; `first_item()` gives the item in the first slot that holds one, which output ports push, without building a list. `GameData` loads `data/`. `Grid` is placement geometry. `Events` and `Cmd` hold the event and command names.

### 5.12 Sim views for one entity

Signatures and keys are the doc comments in `core/sim.gd`. Each is cheap enough for a panel to call once a frame. Added or changed on 2026-12-12 (orchestrator):

| Query | Returns |
|---|---|
| `machine_view(id)` | `Machine.view` plus `satisfaction`; for a lab also `progress` and `working` from Research. |
| `blueprint_view(id)` | `{needed, delivered, blocked}`; `blocked` is `&""` or the error that keeps the complete blueprint from being built (`fluid_mix`). |
| `network_of(id)` | The power network `id` is on, numbered as `power_networks()` numbers them, or 0. |
| `power_at(def_id, origin, rotation)` | The power network a machine of `def_id` would be on if it were built there now, numbered as `network_of` numbers them, by ruling 19: the network of the lowest-id pole with any cell of the rotated footprint within its supply radius (squared distance between cell centres). For a pole, the lowest network id among the poles it would link to, which the joined network keeps, or 0 when it would start a new network. 0 when no pole reaches it, and for an unknown def or one that neither draws, makes nor carries power. It does not check the placement (`check_place` does) and changes nothing. (core engineer, 2026-12-13) |
| `pole_links()` | Every pair of built poles linked now, as `Vector2i(lower id, higher id)`, each pair once, sorted ascending. Blueprints are not built poles. A copy of the list PowerNet rebuilds when a pole is built, removed or turned, or a save loads, so a call allocates only the copy. (core engineer, 2026-12-13) |
| `pole_links_at(def_id, origin, rotation)` | The ids of the built poles a pole of `def_id` built there would link to, ascending: those whose nearest cells lie within the smaller of the two link radii, squared distance between cell centres (ruling 19). `[]` for an unknown def, a def that is not a pole, or when no pole is in reach. It does not check the placement and changes nothing. (core engineer, 2026-12-13) |
| `power_view(id)` | For a generator, the lander, a battery or a pole: `{network, kind}`, plus `output` (kW made now: solar at this hour, wind at this pressure, on a network or not) for a generator or the lander, and `stored`, `capacity` (kJ) and `flow` (kW it gave in the last solve, negative while charging) for a battery. `{}` for anything else or a blueprint. |
| `fluid_view(id)` | For a pipe or tank: `{network, fluid, amount, capacity}` of its pipe network, numbered as `pipe_networks()` numbers them; `fluid` is `&""` when it is empty. `{}` for anything else. |
| `blackout_share()` | How far the blackout count has got: the count over `blackout_ticks` while air is on and at 0, so 0 on the tick air runs out and `(blackout_ticks - 1) / blackout_ticks` on the tick before the blackout; 0 while air is above 0 or off, and again after the blackout. |

Presentation reads cells and belts through these, never through `sim.world` or `sim.belts` (orchestrator, 2026-12-12):

| Query | Returns |
|---|---|
| `deposit_at(cell)` | The deposit item at `cell`, or `&""`. A cell under a machine keeps its deposit. |
| `height_at(cell)` | Ground height in metres for a model on `cell`: the height of the first pond or build disc holding it, 0 when none does. |
| `belt_items_packed()` | The items `belt_items()` lists, in the same order (ascending belt id, then slot), as `{x, z, slot, item, ready}`. `x`, `z`, `slot` and `item` are `PackedInt32Array`, `ready` is `PackedInt64Array`; `item` holds indices into `data.item_ids`. Nothing is made per item. The arrays are new on each call, so the caller may keep them. |

### 5.13 Goals (`core/goals.gd`, orchestrator, 2026-12-13)

Design 12.1. One goal is current. `goals.tick(sim)` runs last in the step (section 3) and checks the steps of the current goal that are not yet done:

| Type | Done on a tick when |
|---|---|
| `kit_taken` | The lander's slots hold no packed machine (an item that is also a machine). |
| `have` | The backpack holds `count` or more of `item`. |
| `built` | `count` or more built entities have def `def`. A blueprint does not count. |
| `working` | A built entity of `def` ran its cycle on this tick. For a lab this is Research's `working`, and a lab step is also done when every tech with `in_build` true is done, lab or no lab. |
| `researched` | `tech` is done. |
| `stage` | `stage` has fired. |
| `lander_piped` | On this tick a pipe network holding more than 0 of `fluid` joins the lander's in port for `fluid`. The lander need not take any, so a full lander counts. |

- A step that is done stays done, whatever happens to the state afterwards. Only the current goal's steps are checked, so a step met earlier counts only if it still holds when its goal becomes current.
- When every step of the current goal is done, the goal is done on that tick and the next goal becomes current. At most one goal is done per tick, so a game far ahead of its goals moves one goal per tick.
- A step raises `goal_step_done` on the tick it is first done, and the goal raises `goal_done` after its last step's event.
- `Sim.goals_view()` returns what the last `goals.tick` saw and is cheap enough to call every frame:

```
{index, total, done, id, name,
 steps: [{id, type, done, value, target, marker, item | def | tech | stage | fluid}]}
```

`index` is the current goal's place from 0, `total` the number of goals, `done` true once every goal is done (then `index == total`, `id` is `&""`, `name` is `""` and `steps` is empty). A step's `value` over `target` is its progress: backpack count or built count capped at `count` for `have` and `built`, units taken over units in the starting kit for `kit_taken`, and 0 or 1 over 1 for the rest. `marker` is the data row's marker or `{}`. Before the first step of a new game the view shows goal 0 with every value 0.

Further detail (core engineer, 2026-12-13):

- `kit_taken`: `target` is the number of packed machine units in `rules.start_kit` (13 in the fixture, where plates and rations do not count); `value` is `target` minus the packed machine units the lander holds now, floored at 0. It is done when the lander holds none, whatever else it holds.
- `working`, by kind: a drill, crafter (smelter, assembler, grow box), item terraformer (regolith oven, ice vaporiser) or sampler (air sampler) added cycle progress on this tick, and a cycle held at full progress because its outputs do not fit does not count; a pump put fluid into its buffer; a fluid terraformer (PFC emitter), which has no cycle, used fluid on this tick; a lab's round advanced (Research's `working`). Built and powered is not enough. This is `Machine.view`'s `working`.
- `lander_piped` reads the network's amount after its out ports push and before the share, so a flow the lander takes in full, which leaves the network at 0, still counts. A network of another fluid, an empty network and a network that reaches other machines but not the lander's port for `fluid` do not count, nor do the start stock and fluid already in the lander. PipeNet keeps the result for one tick and does not save it; every check runs after `pipes.tick` in the same step.
- A done step shows `value == target`. When a goal is done, the next goal's rows show 0 until the next tick checks them. After a load, done steps show their target and the rest 0 until the next tick.
- The view is a deep copy; changing it changes nothing in the sim.
- Goals count built entities through `on_built` and `on_removed`, so a tick checks only the current goal's open steps and never walks every entity.
- `Sim.blueprints_missing()` returns `{count, missing}`: the number of unbuilt entities and, per item id, how many parts they still need in all. It reads only the blueprint list. Keys appear in ascending blueprint id, then each blueprint's cost order. `count` includes a complete blueprint that `fluid_mix` keeps waiting.

## 6. Commands

Build commands with `Cmd`. Every command is a Dictionary with `type` and the fields below. Errors are listed in the order they are checked. Any command can also fail with `bad_command` (no `type` text) or `unknown_command`. A field of the wrong type fails with `bad_field` and a `field` key naming it. The sim does not check reach: the player scene decides whether the pioneer is close enough.

| Command | Fields | Result fields | Errors |
|---|---|---|---|
| `place` | `def`, `origin` ([x, z] or Vector2i), `rotation` 0..3 | `id`, `built`, `moved` (parts taken from the backpack); a `needs_stage` refusal carries `stage`, the id of the stage it waits for; a `fluid_mix` refusal carries `fluids`, the fluid ids that would meet, ascending (two port fluids when an empty network would join them) | unknown_def, fixed, bad_rotation, locked, needs_stage, outside_area, blocked, needs_deposit, fluid_mix |
| `remove` | `id` | `returned` | unknown_entity, fixed, backpack_full |
| `rotate` | `id` (turns clockwise) | `rotation`; a `fluid_mix` refusal carries `fluids` as for `place` | unknown_entity, fixed, outside_area, blocked, needs_deposit, fluid_mix |
| `set_recipe` | `id`, `recipe` | `returned` (buffers and running inputs); a `fluid_mix` refusal carries `fluids` as for `place` | unknown_entity, not_built, no_recipe_choice, unknown_recipe, wrong_machine, locked, fluid_mix, backpack_full |
| `put` | `id`, `item`, `count` | `moved` (machine or blueprint, from the backpack) | unknown_entity, unknown_item, bad_count, missing_items, not_accepted |
| `take` | `id`, `item`, `count` | `moved` (into the backpack) | unknown_entity, unknown_item, bad_count, nothing_to_take, backpack_full |
| `contribute` | `id` | `moved`, `built` | unknown_entity, not_blueprint, nothing_needed |
| `mine` | `cell` | | no_deposit, backpack_full |
| `mine_stop` | | | |
| `craft` | `recipe`, `count` | `index` | unknown_recipe, not_hand_recipe, locked, bad_count, missing_items |
| `cancel_craft` | `index` | `returned` | bad_index, backpack_full |
| `research` | `tech` (`""` chooses none) | | unknown_tech, not_in_build, already_done, needs_prereq |
| `refill` | | `air_s`, `water_s` (seconds added) | nothing_to_refill, lander_empty |
| `eat` | | | meter_off, food_full, no_ration |
| `set_survival` | any of `air`, `water`, `food` (bool) | | bad_field |
| `set_pack_position` | `pack`, `position` (Array, kept as given) | | unknown_pack |
| `recover_pack` | `pack` | `moved`, `emptied` | unknown_pack, backpack_full |

`put` and `take` move up to `count`: a put of 10 into a blueprint that needs 2 moves 2. `remove` returns a built machine's cost plus everything it holds (buffers, the running cycle's inputs, belt items, an inserter's held item), or a blueprint's delivered parts; fluids are lost.

## 7. Events

Every event is a Dictionary with `type` and `tick` plus these fields. Events from a step carry that step's tick; events from a command carry the last step's tick.

| Event | Fields | Raised by |
|---|---|---|
| `built` | `id`, `def`, `origin`, `rotation` | Sim |
| `blueprint_placed` | `id`, `def`, `origin`, `rotation`, `needed` | Sim |
| `blueprint_progress` | `id`, `item`, `count`, `delivered`, `missing` | Sim |
| `removed` | `id`, `def`, `returned` | Sim |
| `rotated` | `id`, `rotation` | Sim |
| `recipe_set` | `id`, `recipe`, `returned` | Sim |
| `craft_queued` | `index`, `recipe`, `count` | Hands |
| `craft_done` | `recipe`, `items` | Hands |
| `craft_cancelled` | `index`, `recipe`, `returned` | Hands |
| `mined` | `item`, `cell` | Hands |
| `mining_stopped` | `reason` (`command`, `backpack_full`, `blackout`) | Hands |
| `machine_done` | `id`, `items` (what the cycle made) | Machine |
| `stage` | `id`, `name`, `index`, `daylight_moment`, `day_tick`, `is_day` | Planet |
| `dawn`, `dusk` | `day` | Planet |
| `research_started` | `tech` | Research |
| `research_done` | `tech`, `machines`, `recipes` | Research |
| `meter_empty` | `meter` | Survival |
| `blackout` | `pack` (0 when nothing was carried), `items` | Survival |
| `pack_recovered` | `pack`, `moved`, `emptied` | Survival |
| `refilled` | `air_s`, `water_s` (seconds added), from a `refill` command that succeeded | Survival |
| `ate` | `food_s` (seconds added), from an `eat` command that succeeded | Survival |
| `survival_set` | `air`, `water`, `food` | Sim |
| `goal_step_done` | `goal`, `step` (ids), `step_index` | Goals |
| `goal_done` | `goal` (id), `index` (the goal's place from 0), `total` | Goals |

A stage event fires on the tick the stage fires, day or night. When `daylight_moment` is true and `is_day` is false, the sky and stage moment wait for the next `dawn` event; the unlock is already in effect (design 13).

## 8. Save format

`Sim.to_dict()` returns:

```
{version: 1, tick, next_id, lander, options, entities: [{id, def, origin: [x, z], rotation, built}],
 backpack, hands, blueprints, machines, belts, inserters, planet, power, pipes, research, survival}
```

- A save is `Sim.to_bytes()`, which is `var_to_bytes(to_dict())`, and loads with `Sim.from_bytes`. This is exact for every float. JSON text is not used for saves, because Godot 4.6's JSON parser reads about one double in seven back one unit in the last place off.
- `to_dict()` stays JSON-safe in shape so a save can be printed and inspected: String keys, numbers, bools, arrays, nested objects. A Vector2i is `[x, z]`, a StringName a String. A `load_state` still converts with `int()` where it needs one, because old tests and tools may hand it floats.
- `Sim.from_dict(d, data)` restores the entities and blueprints, calls `on_built` for every built entity in ascending id, then each module's `load_state`. Undrained events are not saved. `research` also saves `working` (lab ids whose round advanced on the last tick); a save without it loads with every lab idle.
- A loaded game must run on exactly as the original: `tests/sim/test_determinism.gd` checks it, and each module's golden file has a save test.
- `Sim.SAVE_VERSION` goes up when the format changes; `from_dict` refuses other versions.
- The save file on disk is a wrapper written by the `Game` autoload, `var_to_bytes({version, sim, player, hud})`: `sim` is `Sim.to_bytes()`, `player` is `{position, yaw, pitch}` from the world scene, and `hud` is the HUD's own state (pins) from `Game.hud_state_provider`. A wrapper without `player` or `hud` loads with `{}` for it. `Game.SAVE_FORMAT` stays 1. (orchestrator, 2026-12-13)
- `to_dict()` also holds `goals: {goal, steps}`: the current goal's id (`""` once every goal is done) and the ids of its steps that are done. A save without the key loads with the first goal current and no step done, and the goals then catch up one per tick (ruling 41). `SAVE_VERSION` stays 1. (orchestrator, 2026-12-13)
- `from_dict` and `from_bytes` return null, with one logged error naming the id, for a save that names anything the data does not hold: a machine def, a solid item in any inventory, belt, inserter hand, blueprint or lab payment, a fluid in a machine buffer or pipe network, a recipe, a tech or a stage (ruling 40). (orchestrator, 2026-12-13)

## 9. Rule owners

| Design rule | Module |
|---|---|
| 4.1 readings, locked rows | Planet (`readings_view`) |
| 4.2 Pressure from ovens, dry ice, leak | Machine (oven cycle), Planet (queue, dry ice, leak) |
| 4.2 Heat formula, dark dust and PFC forcing | Planet (formula), Machine (spreader and emitter) |
| 4.2 humidity, vaporiser doubling, ground melt, liquid water | Machine (vaporiser), Planet |
| 4.3 stages, triggers, releases | Planet (firing, modifiers); Power (solar factor); Survival (air seconds); Machine (sampler pressure gate); Sim (pump needs_stage) |
| 5 lab rate, tech choice, unlocks, not in this build | Research; Machine (lab buffers) |
| 5.2 air sampler makes nothing below 2 kPa | Machine |
| 6 logistics steps 0 to 2 | Hands, BeltNet, Inserter, PipeNet |
| 7 grid, facing, build area | WorldGrid, Grid |
| 7 blueprints from backpack, by inserter, removal refunds | Sim, Blueprints |
| 7 drills on deposits | WorldGrid, Machine |
| 7 belt ports, belt speed and capacity, splitter | Machine (ports), BeltNet |
| 7 inserters | Inserter, Sim cell router |
| 7 pipe networks, one fluid, mixing refused | PipeNet, Machine (fluid buffers) |
| 7 pole reach and links, satisfaction, battery, solar ramp | PowerNet, Planet (sun factor) |
| 8 machine table (power, cycles, ports, costs) | data/machines.json, Machine |
| 8 lander supply, starting kit, oxygen and water by pipe, rations by inserter | PowerNet, Machine, PipeNet, Sim (new game) |
| 9 recipes, stack 50, 24 slots, hand mining 1 a second, hand queue | data, Inventory, Hands |
| 10 meters, toggles, refill, ration, blackout, dropped pack | Survival; Hands (held inputs); Game (settings to commands) |
| 11 map, buildable floor, pond, ice field, day length | data/map.json, WorldGrid, Planet |
| 13 stage moment waits for dawn | Planet (event fields); presentation waits |

## 10. Owners and golden files

| File | Owner | Golden tests (pending until READY is true) |
|---|---|---|
| `core/world_grid.gd` | wave 1, engineer A | `tests/integration/test_world_grid.gd` |
| `core/machine.gd` | wave 1, engineer A | `tests/integration/test_machine.gd` |
| `core/belt_net.gd` | wave 1, engineer A | `tests/integration/test_belt_net.gd` |
| `core/inserter.gd` | wave 1, engineer A | `tests/integration/test_inserter.gd` |
| `core/planet.gd` | wave 1, engineer B | `tests/integration/test_planet.gd` |
| `core/power_net.gd` | wave 1, builder C | `tests/integration/test_power_net.gd` |
| `core/pipe_net.gd` | wave 2, builder D | `tests/integration/test_pipe_net.gd` |
| `core/research.gd` | wave 2, builder D | `tests/integration/test_research.gd` |
| `core/survival.gd` | wave 2, builder D | `tests/integration/test_survival.gd` |
| `core/goals.gd` | core engineer, 2026-12-13 | `tests/integration/test_goals.gd` |
| `data/*.json` | wave 1, data builder | `tests/unit/test_game_data.gd` (the shipped data must load clean) |
| all of the above | | `tests/sim/test_determinism.gd` (needs every module) |
| `core/sim.gd`, `hands.gd`, `blueprints.gd`, `inventory.gd`, `game_data.gd`, `grid.gd`, `events.gd`, `cmd.gd`, `scripts/autoload/game.gd`, `tests/run_core.gd`, `tests/support/`, `tests/fixtures/`, `tools/test.ps1`, this file, `docs/testing.md` | scaffold | `tests/unit/` |

Many goldens need more than one module (a belt test needs WorldGrid, Machine and BeltNet). The `needs([...])` line at the top of each test lists them. A module owner adds tests for rules the goldens do not cover in their own golden file, and does not edit another owner's.

## 11. Rulings needed

Each is the reading the scaffold chose where the design is silent. The goldens test these readings; a change means a golden changes too.

1. A working consumer draws its full `power_kw` and an idle one `power_kw * idle_power_share` (rules.json), decided at the start of each tick from the state the last step left (section 5.6). (orchestrator, 2026-12-12; was "every built consumer draws full power, working or idle")
2. A packed machine (an item with a machine's id) builds at once when placed; removing any machine returns its cost in parts, never the packed item.
3. Removal returns cost plus everything held; fluids are lost; removal is refused unless all of it fits in the backpack. A blueprint returns only what was delivered.
4. Inserters lift only what the front accepts now; an item lands 19 ticks after pick-up and the next pick-up is 20 ticks after the last.
5. Belts: 5 ticks a slot, side entry into the back slot, a completely full closed loop may stall.
6. Splitter order is left, front, right, skipping outputs that cannot take the item now.
7. A drill mines the first deposit cell in reading order under it, and stops when its output is full.
8. Crafter cycles take inputs at the start; the start tick counts; the next cycle starts the tick after one ends; a finished cycle waits for output room. Changing recipe returns buffers and running inputs.
9. Input limits are `input_batches` times each recipe input, by hand too. An auto crafter's recipe is set by its first input.
10. Labs take packs at the end of a cycle, only the packs the tech still needs, and make no progress while one is missing. Changing tech resets lab progress and keeps packs paid.
11. The air sampler runs in proportion to Pressure from 2 kPa, at most one sample every 2.5 s, and makes nothing below 2 kPa.
12. The water pump cannot be placed before First rain (`needs_stage`) and stands only on the pond. The water extractor, also a pump, has neither rule: it stands on build cells and runs from the tick it is built. (orchestrator, 2026-12-13)
13. Dry ice thaws whenever live Heat is 240 K or more. It does not wait for the Clouds stage event.
14. The leak compounds every tick; Pressure never leaks below 0.6 kPa.
15. Thaw and First rain also need Pressure above 0.61 kPa, so liquid water is possible.
16. The vaporiser doubling applies to ice vaporised after Thaw fires, read when the unit is reported.
17. The day starts at the dawn ramp; both 30 s ramps sit inside the 8 minutes of light; the ramp is linear.
18. Clouds is `solar_factor x 0.8`, so 10 kW becomes 8 kW.
19. Batteries start empty and work in ascending id. A network's id is its lowest pole id; an entity joins the lowest-id pole that reaches it; distances run between cell centres.
20. Wind turbines run day and night at 3 kW per kPa.
21. A pipe network's fluid clears when it empties; a blueprint that would mix fluids waits; a removed pipe or tank loses its share.
22. Soft suit enlarges the air tank but adds no air.
23. A meter that is off keeps its value, never drains and is not refilled.
24. A blackout with nothing carried drops no pack; repeated blackouts make separate packs. Waking at the lander fills air and water in full and takes nothing from the lander's stock, so an empty lander cannot cause a second blackout straight away. (Changed by the orchestrator on 2026-12-12 from "repeats every 10 s". The survival owner updates the golden that tested the old reading.)
25. Eating at full food is refused. Refill fills only air and water.
26. Hand mining works on any deposit cell, also under a machine, 1 item a second, and stops when the backpack is full. The sim never checks reach.
27. The lander's ration filter applies to belts and inserters, not to the pioneer's hands.
28. Rotation turns clockwise round the origin corner and is refused when the new footprint is blocked.
29. No demo tech is "Not in this build" (Hydrology costs Survey and Atmosphere packs). The flag exists for later techs.
30. `data/map.json` and the crater scene are two records of one map; whoever changes one changes the other.
31. The Game autoload creates its TickEmitter in code, since an autoload has no scene.
32. The lander counts as storage for inserters and output ports: `takeable(id, false)` returns its slots. (orchestrator, 2026-12-12)
33. An auto crafter takes the first recipe in file order, among its categories, that uses the item as a solid input and is unlocked. (orchestrator, 2026-12-12)
34. Output ports push without power: a crate, or a drill with no power, still pushes what it holds. (orchestrator, 2026-12-12)
35. At satisfaction 0 a machine takes no inputs, makes no progress, and a finished cycle waiting for room does not deliver until power returns. (orchestrator, 2026-12-12)
36. `Planet.modifier` applies fired stages' effects in file order, and stages are independent, so a later stage in the file can fire before an earlier one. (orchestrator, 2026-12-12)
37. A stage that fires on day tick 0 reports `is_day` false, because the sun factor there is 0. A view that holds a daylight moment starts it as soon as the sun factor is above 0, and does not wait for a `dawn` event. (orchestrator, 2026-12-12)
38. Saves are binary (section 8). (orchestrator, 2026-12-12)
39. A pipe network shares what it holds among the machines that pull its fluid by equal shares, capped at each machine's room, with a full machine's unused share split again among the rest (max-min fair, section 5.7). The lander gets no more than an electrolyser or grow box on the same pipe. (orchestrator, 2026-12-13; was "in ports pull in ascending machine id", written only in the `pipe_net.gd` header, which let the lander, id 1, take all the water until its store was full)
40. A save that names a machine, item, fluid, recipe, tech or stage the data does not hold is refused whole: `Sim.from_dict` and `Sim.from_bytes` return null, so `Game.load_game` can set it aside as a bad save. Nothing in it is dropped or guessed. (orchestrator, 2026-12-13; before, an unknown machine reached `world.occupy` with a null def and an unknown done tech reached `Research._unlock(null)`, and both raised)
41. Goals are saved by id. A save with no `goals` key loads at the first goal, and a save whose goal id or step id the data does not hold is refused under ruling 40. The save version does not go up for the new key, so saves made before goals existed still load. (orchestrator, 2026-12-13)
42. Goal steps are checked only while their goal is current, and at most one goal is done per tick. Commands never check goals; the next step does. (orchestrator, 2026-12-13)
