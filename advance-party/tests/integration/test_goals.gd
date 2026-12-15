extends "res://tests/support/test_case.gd"
## The goal chain (design 12.1, docs/contracts.md 5.13, rulings 41 and 42) run through Sim: each
## step type at its edge, done steps that stay done, one goal a tick, the tracker view, the
## blueprint totals, and saves made in the middle of a goal. Most tests set their own short chain
## through a data override, so the fixture chain only matters where a test says so.

const Fx = preload("res://tests/support/fixtures.gd")
## Readings that hold still: no dry ice, no leak, Pressure 1 kPa (no Blue sky).
const STILL: Dictionary = {"planet": {"start": {"pressure_kpa": 1.0, "dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}}
const BUILD: Dictionary = {"free_build": true, "all_unlocked": true}


func _all() -> Array:
	return [WorldGrid, Machine, BeltNet, Inserter, Planet, PowerNet, PipeNet, Research, Survival]


static func _goal(id: String, steps: Array) -> Dictionary:
	return {"id": id, "name": id.capitalize(), "steps": steps}


## A new game on the fixture data with `chain` in place of the fixture's goals.
static func _sim_with(chain: Array, options: Dictionary, over: Dictionary = STILL) -> Sim:
	return Fx.sim(options, Fx.merge(over, {"goals": {"goals": chain}}))


## [type, goal, step or index, tick] for each goal event in `list`.
static func _goal_events(list: Array[Dictionary]) -> Array:
	var out: Array = []
	for e: Dictionary in list:
		if e["type"] == Events.GOAL_STEP_DONE:
			out.append(["step", e["goal"], e["step"], e["tick"]])
		elif e["type"] == Events.GOAL_DONE:
			out.append(["goal", e["goal"], e["index"], e["tick"]])
	return out


static func _give(sim: Sim, id: int, item: StringName, n: int) -> void:
	sim.backpack.add(item, n)
	sim.apply(Cmd.put(id, item, n))


## Bug caught: a view that is empty until the first step, reads the state at new game, or counts the
## kit's plates and rations in kit_taken's target. Fixture kit: 2 solar panels, 6 poles, 2 drills, a
## smelter, an oven and a lab are packed machines, 13 units.
func test_a_new_game_shows_the_first_goal_with_every_value_0() -> void:
	var sim: Sim = Fx.sim()
	eq(sim.goals_view(), {"index": 0, "total": 6, "done": false, "id": &"unpack", "name": "Unpack", "steps": [
		{"id": &"kit", "type": &"kit_taken", "done": false, "value": 0, "target": 13, "marker": {"kind": &"lander"}}]},
		"goal 1 of 6, Unpack, kit 0 of 13")


## Bug caught: kit_taken done when the first machine leaves, or kept open by the plates the kit also
## holds.
func test_kit_taken_is_done_when_the_last_packed_machine_leaves_the_lander() -> void:
	if needs(_all()):
		return
	var sim: Sim = Fx.sim()
	for row: Array in [[&"solar_panel", 2], [&"power_pole", 6], [&"drill", 2], [&"smelter", 1], [&"regolith_oven", 1]]:
		sim.apply(Cmd.take(1, row[0], row[1]))
	Fx.steps(sim, 2)
	var step: Dictionary = (sim.goals_view()["steps"] as Array)[0]
	eq([step["value"], step["target"], step["done"]], [12, 13, false], "the lab is still in the lander: 12 of 13")
	sim.drain_events()
	sim.apply(Cmd.take(1, &"lab", 1))
	sim.step()
	eq(_goal_events(sim.drain_events()), [["step", &"unpack", &"kit", 3], ["goal", &"unpack", 0, 3]],
		"the lab out on tick 2 finishes the step and the goal on tick 3; 20 iron plates are still in the lander")


## Bug caught: have counted with > instead of >=, or from the lander's store.
func test_have_is_done_at_its_count_and_not_one_short() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("gears", [{"id": "gears", "type": "have", "item": "gear", "count": 3}])], {})
	_give(sim, sim.lander_id(), &"gear", 5)
	sim.backpack.add(&"gear", 2)
	Fx.steps(sim, 2)
	eq([(sim.goals_view()["steps"] as Array)[0]["value"], sim.goals_view()["done"]], [2, false], "2 gears in the backpack and 5 in the lander: 2 of 3")
	sim.backpack.add(&"gear", 1)
	sim.drain_events()
	sim.step()
	eq(_goal_events(sim.drain_events()), [["step", &"gears", &"gears", 3], ["goal", &"gears", 0, 3]], "the third gear finishes it on tick 3")


## Bug caught: a blueprint counted as built, or placed entities counted instead of built ones.
func test_built_counts_built_machines_and_not_blueprints() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("smelters", [{"id": "two", "type": "built", "def": "smelter", "count": 2}])], {"all_unlocked": true})
	sim.backpack.add(&"smelter", 1)
	Fx.place(sim, &"smelter", Vector2i(5, 2))
	var bp: int = Fx.place(sim, &"smelter", Vector2i(8, 2))
	Fx.steps(sim, 2)
	eq([sim.is_built(bp), (sim.goals_view()["steps"] as Array)[0]["value"], sim.goals_view()["done"]], [false, 1, false],
		"one built smelter and one blueprint: 1 of 2")
	_give(sim, bp, &"iron_plate", 6)
	sim.drain_events()
	sim.step()
	eq(_goal_events(sim.drain_events()), [["step", &"smelters", &"two", 3], ["goal", &"smelters", 0, 3]],
		"the blueprint's 6 plates build it on tick 2, and tick 3 counts it")


## Sets machine `id` working: its input, recipe, tech or fluid, or for the sampler its pole.
func _start_work(sim: Sim, def: StringName, id: int) -> void:
	match def:
		&"smelter":
			_give(sim, id, &"iron_ore", 1)
		&"assembler":
			sim.apply(Cmd.set_recipe(id, &"gear"))
			_give(sim, id, &"iron_plate", 2)
		&"grow_box":
			sim.machines.fluid_insert(id, &"water", 50.0)
		&"regolith_oven":
			_give(sim, id, &"carbonate", 1)
		&"ice_vaporiser":
			_give(sim, id, &"ice", 1)
		&"pfc_emitter":
			sim.machines.fluid_insert(id, &"pfc_gas", 10.0)
		&"air_sampler":
			Fx.place(sim, &"power_pole", Vector2i(3, 0))
		&"lab":
			_give(sim, id, &"survey_pack", 1)
			sim.apply(Cmd.research(&"automation"))


## Pole (3, 0) by the lander's 15 kW, the machine at (4, 1); Pressure 2 kPa so the sampler runs.
## Three idle ticks (no input, no recipe, no tech, no fluid; the sampler on no network), then the
## machine is given its work after tick 3 and runs on tick 4.
## Bug caught: a kind whose working flag never reaches the goal (a lab read from Machine, a fluid
## terraformer with no cycle), or a machine counted as working because it is built and powered.
func test_working_means_the_machine_ran_on_that_tick_for_every_kind_the_chain_uses() -> void:
	if needs(_all()):
		return
	var problems: Array[String] = []
	for def: StringName in [&"smelter", &"assembler", &"grow_box", &"regolith_oven", &"ice_vaporiser", &"pfc_emitter", &"air_sampler", &"lab"]:
		var sim: Sim = _sim_with([_goal("work", [{"id": "on", "type": "working", "def": String(def)}])], BUILD,
			Fx.merge(STILL, {"planet": {"start": {"pressure_kpa": 2.0}}}))
		if def != &"air_sampler":
			Fx.place(sim, &"power_pole", Vector2i(3, 0))
		var id: int = Fx.place(sim, def, Vector2i(4, 1))
		Fx.steps(sim, 3)
		var idle_done: bool = sim.goals_view()["done"]
		sim.drain_events()
		_start_work(sim, def, id)
		sim.step()
		var got: Array = [idle_done, _goal_events(sim.drain_events())]
		var want: Array = [false, [["step", &"work", &"on", 4], ["goal", &"work", 0, 4]]]
		if got != want:
			problems.append("%s: got %s" % [def, got])
	eq(problems, [], "each machine is idle for three ticks and working on tick 4")


## Smelter at (4, 1) on pole (3, 0), its one output slot already holding 50 iron plates (a full
## stack) and 2 ore in. Cycle 1 starts on tick 1 and reaches its 60 ticks on tick 60, but its plate
## does not fit, so it holds at full progress from tick 61 on. A gear on tick 70 finishes goal 1, so
## "working" is checked from tick 71. The plates are taken after tick 100; tick 101 finishes the held
## cycle and tick 102 starts cycle 2 on the second ore.
## Bug caught: a machine with a cycle running counted as working while it waits for output room.
func test_a_cycle_held_at_full_progress_is_not_working() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("first", [{"id": "gear", "type": "have", "item": "gear"}]),
		_goal("smelt", [{"id": "on", "type": "working", "def": "smelter"}])], BUILD)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var sm: int = Fx.place(sim, &"smelter", Vector2i(4, 1))
	sim.machines.output_inventory(sm).add(&"iron_plate", 50)
	_give(sim, sm, &"iron_ore", 2)
	Fx.steps(sim, 69)
	sim.backpack.add(&"gear", 1)
	Fx.steps(sim, 31)
	eq([sim.goals_view()["index"], sim.goals_view()["done"]], [1, false], "ticks 71 to 100: the cycle holds full and the step stays open")
	sim.apply(Cmd.take(sm, &"iron_plate", 50))
	sim.drain_events()
	Fx.steps(sim, 2)
	eq(_goal_events(sim.drain_events()), [["step", &"smelt", &"on", 102], ["goal", &"smelt", 1, 102]], "cycle 2 runs on tick 102")


## Bug caught: a lab step that can never finish once nothing is left to research (a save from before
## goals, or a chain held back), or one done while an in-build tech is still open.
func test_a_lab_step_is_done_once_every_tech_in_the_build_is_done() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("lab", [{"id": "on", "type": "working", "def": "lab"}])]
	var sim: Sim = _sim_with(chain, {})
	var every: Array = []
	for key: StringName in sim.data.techs:
		every.append(String(key))
	var d: Dictionary = Fx.save_round_trip(sim.to_dict())
	d["research"]["done"] = every.filter(func(t: String) -> bool: return t != "automation")
	var short: Sim = Sim.from_dict(d, sim.data)
	Fx.steps(short, 5)
	eq(short.goals_view()["done"], false, "every tech but Automation done, no lab: open")
	d["research"]["done"] = every
	var all_done: Sim = Sim.from_dict(d, sim.data)
	all_done.step()
	eq(_goal_events(all_done.drain_events()), [["step", &"lab", &"on", 1], ["goal", &"lab", 0, 1]], "every tech done, no lab: done on tick 1")
	var outside: Sim = _sim_with(chain, {}, Fx.merge(STILL, {"techs": {"techs": {"hydrology": {"in_build": false}}}}))
	d = Fx.save_round_trip(outside.to_dict())
	d["research"]["done"] = every.filter(func(t: String) -> bool: return t != "hydrology")
	var built_out: Sim = Sim.from_dict(d, outside.data)
	built_out.step()
	eq(built_out.goals_view()["done"], true, "Hydrology left open but not in the build: done on tick 1")


## Fixture lab: 10 Survey packs at one a round of 3 s (60 ticks) finish on tick 600.
## Bug caught: researched read from the unlocks, which all_unlocked fakes, or a tick late.
func test_researched_is_done_on_the_tick_the_tech_finishes() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("tech", [{"id": "automation", "type": "researched", "tech": "automation"}])], Fx.FREE)
	var lab: int = Fx.place(sim, &"lab", Vector2i(4, 1))
	_give(sim, lab, &"survey_pack", 10)
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 599)
	eq(sim.goals_view()["done"], false, "tick 599: the tenth round is one tick short, though all_unlocked unlocks everything")
	sim.drain_events()
	sim.step()
	eq(_goal_events(sim.drain_events()), [["step", &"tech", &"automation", 600], ["goal", &"tech", 0, 600]], "tick 600")


## Bug caught: goals checked before the planet in the step, so a stage counts a tick late, or a
## stage counted before it fires.
func test_stage_is_done_on_the_tick_the_stage_fires() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("sky", [{"id": "blue", "type": "stage", "stage": "blue_sky"}])]
	var low: Sim = _sim_with(chain, {}, Fx.merge(STILL, {"planet": {"start": {"pressure_kpa": 1.99}}}))
	Fx.steps(low, 50)
	eq(low.goals_view()["done"], false, "1.99 kPa: Blue sky (2 kPa) never fires")
	var at: Sim = _sim_with(chain, {}, Fx.merge(STILL, {"planet": {"start": {"pressure_kpa": 2.0}}}))
	at.step()
	eq(_goal_events(at.drain_events()), [["step", &"sky", &"blue", 1], ["goal", &"sky", 0, 1]], "2 kPa: Blue sky fires on tick 1 and so does the step")


## Extractor at (3, 2), out port north onto a pipe at (3, 1); a pipe at (3, 0) meets the lander's
## water port. The extractor pumps 0.1 water on its first tick and pushes it into the pipes, and the
## lander takes all of it the same tick, so the network ends the tick empty.
## Bug caught: the lander's start stock counted as piped, any lander fluid counted, water through the
## pipe counted as oxygen, a network read after the share has emptied it, or last tick's flow kept.
func test_lander_piped_needs_that_fluid_from_a_pipe_on_that_tick() -> void:
	if needs(_all()):
		return
	var water: Sim = _sim_with([_goal("supply", [{"id": "water", "type": "lander_piped", "fluid": "water"}])], Fx.FREE)
	var oxygen: Sim = _sim_with([_goal("supply", [{"id": "oxygen", "type": "lander_piped", "fluid": "oxygen"}])], Fx.FREE)
	for sim: Sim in [water, oxygen]:
		Fx.steps(sim, 20)
	eq([water.goals_view()["done"], oxygen.goals_view()["done"]], [false, false], "20 ticks on the start stock: nothing piped")
	water.drain_events()
	for sim: Sim in [water, oxygen]:
		Fx.place(sim, &"pipe", Vector2i(3, 0))
		Fx.place(sim, &"pipe", Vector2i(3, 1))
		Fx.place(sim, &"water_extractor", Vector2i(3, 2))
	water.step()
	eq(_goal_events(water.drain_events()), [["step", &"supply", &"water", 21], ["goal", &"supply", 0, 21]], "water arrives on tick 21")
	Fx.steps(oxygen, 20)
	eq(oxygen.goals_view()["done"], false, "piped water does not finish an oxygen step")
	var later: Sim = _sim_with([_goal("first", [{"id": "gear", "type": "have", "item": "gear"}]),
		_goal("supply", [{"id": "water", "type": "lander_piped", "fluid": "water"}])], Fx.FREE)
	Fx.place(later, &"pipe", Vector2i(3, 0))
	Fx.place(later, &"pipe", Vector2i(3, 1))
	var ext: int = Fx.place(later, &"water_extractor", Vector2i(3, 2))
	Fx.steps(later, 5)
	later.apply(Cmd.remove(ext))
	Fx.steps(later, 5)
	eq([later.goals_view()["index"], later.goals_view()["done"]], [1, false],
		"water flowed on ticks 1 to 5; the extractor's 2 gears finish the first goal on tick 6, and from tick 7 nothing flows")


## No power, so nothing pumps or crafts: each network holds what the test gives it. Lander water
## port outside (3, 0). An extractor at (10, 2) pushes north onto pipes (10, 1) and (11, 1), which
## meet the water in port of an electrolyser at (12, 0); with 100 water in each buffer the two pipes
## fill to 20 on tick 1 and stay full.
## Bug caught: any network of the fluid counted wherever it runs, a network of another fluid at the
## port counted, an empty network at the port counted, or a full lander that takes nothing left open
## (the reviewer's case: Water meter off, lander water full, the step never finished).
func test_lander_piped_counts_a_charged_network_at_that_port_and_nothing_else() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("supply", [{"id": "water", "type": "lander_piped", "fluid": "water"}])]
	var away: Sim = _sim_with(chain, BUILD)
	away.machines.fluid_insert(Fx.place(away, &"water_extractor", Vector2i(10, 2)), &"water", 100.0)
	var pipe: int = Fx.place(away, &"pipe", Vector2i(10, 1))
	Fx.place(away, &"pipe", Vector2i(11, 1))
	away.machines.fluid_insert(Fx.place(away, &"electrolyser", Vector2i(12, 0)), &"water", 100.0)
	Fx.steps(away, 5)
	var net: Dictionary = away.fluid_view(pipe)
	eq([net["fluid"], net["amount"], away.goals_view()["done"]], [&"water", 20.0, false], "20 water at an electrolyser, none at the lander: open")

	var empty: Sim = _sim_with(chain, BUILD)
	pipe = Fx.place(empty, &"pipe", Vector2i(3, 0))
	Fx.steps(empty, 5)
	eq([empty.fluid_view(pipe)["amount"], empty.goals_view()["done"]], [0.0, false], "an empty pipe at the water port: open")

	var d: Dictionary = Fx.save_round_trip(empty.to_dict())
	d["pipes"]["nets"][str(pipe)] = {"fluid": "oxygen", "amount": 5.0}
	var wrong: Sim = Sim.from_dict(d, empty.data)
	Fx.steps(wrong, 5)
	net = wrong.fluid_view(pipe)
	eq([net["fluid"], net["amount"], wrong.goals_view()["done"]], [&"oxygen", 5.0, false], "5 oxygen in a pipe at the water port: open")

	var full: Sim = _sim_with(chain, BUILD)
	var lander: int = full.lander_id()
	full.machines.fluid_insert(lander, &"water", 5000.0)
	pipe = Fx.place(full, &"pipe", Vector2i(3, 0))
	Fx.place(full, &"pipe", Vector2i(3, 1))
	full.machines.fluid_insert(Fx.place(full, &"water_extractor", Vector2i(3, 2)), &"water", 100.0)
	full.step()
	eq([_goal_events(full.drain_events()), full.fluid_view(pipe)["amount"], full.machines.fluid_amount(lander, &"water")],
		[[["step", &"supply", &"water", 1], ["goal", &"supply", 0, 1]], 20.0, 5000.0],
		"the lander at its 5000 cap takes nothing, and 20 water at its port finishes the step on tick 1")


## Bug caught: done steps checked again each tick, so a removed machine or a used item takes a step
## back and the goal never finishes.
func test_a_done_step_stays_done_after_its_machine_goes_or_its_items_leave() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("a", [{"id": "smelter", "type": "built", "def": "smelter"}, {"id": "gears", "type": "have", "item": "gear", "count": 2}])],
		{"all_unlocked": true})
	sim.backpack.add(&"smelter", 1)
	var id: int = Fx.place(sim, &"smelter", Vector2i(5, 2))
	sim.step()
	sim.apply(Cmd.remove(id))
	Fx.steps(sim, 2)
	eq((sim.goals_view()["steps"] as Array)[0], {"id": &"smelter", "type": &"built", "done": true, "value": 1, "target": 1, "marker": {}, "def": &"smelter"},
		"the smelter was removed after tick 1 and its step still reads done, 1 of 1")
	sim.backpack.add(&"gear", 2)
	sim.step()
	eq(sim.goals_view()["index"], 1, "two gears on tick 4 finish the goal")
	var items: Sim = _sim_with([_goal("b", [{"id": "gears", "type": "have", "item": "gear", "count": 2}, {"id": "lab", "type": "built", "def": "lab"}])], BUILD)
	items.backpack.add(&"gear", 2)
	items.step()
	items.backpack.remove(&"gear", 2)
	Fx.place(items, &"lab", Vector2i(4, 1))
	items.drain_events()
	items.step()
	eq(_goal_events(items.drain_events()), [["step", &"b", &"lab", 2], ["goal", &"b", 0, 2]], "the gears left after tick 1 and the lab on tick 2 still finishes the goal")


## Bug caught: steps of later goals marked done when met early, against ruling 42.
func test_a_step_met_before_its_goal_is_current_counts_only_if_it_still_holds() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("first", [{"id": "gear", "type": "have", "item": "gear"}]), _goal("then", [{"id": "smelter", "type": "built", "def": "smelter"}])]
	var gone: Sim = _sim_with(chain, BUILD)
	gone.apply(Cmd.remove(Fx.place(gone, &"smelter", Vector2i(5, 2))))
	gone.backpack.add(&"gear", 1)
	Fx.steps(gone, 4)
	eq([gone.goals_view()["index"], (gone.goals_view()["steps"] as Array)[0]["value"]], [1, 0], "built and removed before its goal: goal 2 waits, 0 of 1")
	Fx.place(gone, &"smelter", Vector2i(5, 2))
	gone.drain_events()
	gone.step()
	eq(_goal_events(gone.drain_events()), [["step", &"then", &"smelter", 5], ["goal", &"then", 1, 5]], "built again after tick 4: done on tick 5")
	var kept: Sim = _sim_with(chain, BUILD)
	Fx.place(kept, &"smelter", Vector2i(5, 2))
	kept.backpack.add(&"gear", 1)
	Fx.steps(kept, 2)
	eq(_goal_events(kept.drain_events()), [["step", &"first", &"gear", 1], ["goal", &"first", 0, 1], ["step", &"then", &"smelter", 2], ["goal", &"then", 1, 2]],
		"a smelter that still stands counts on tick 2, the tick after its goal comes up")


## Bug caught: a loop that finishes every met goal in one tick, goal_done before its steps' events,
## or a wrong step_index.
func test_one_goal_is_done_a_tick_with_goal_done_after_its_steps() -> void:
	if needs(_all()):
		return
	var chain: Array = [
		_goal("one", [{"id": "gear", "type": "have", "item": "gear"}, {"id": "wire", "type": "have", "item": "wire"}]),
		_goal("two", [{"id": "gears", "type": "have", "item": "gear", "count": 2}]),
		_goal("three", [{"id": "smelter", "type": "built", "def": "smelter"}]),
	]
	var sim: Sim = _sim_with(chain, BUILD)
	sim.backpack.add(&"gear", 2)
	sim.backpack.add(&"wire", 1)
	Fx.place(sim, &"smelter", Vector2i(5, 2))
	sim.drain_events()
	Fx.steps(sim, 4)
	var events: Array[Dictionary] = sim.drain_events()
	eq(_goal_events(events), [
		["step", &"one", &"gear", 1], ["step", &"one", &"wire", 1], ["goal", &"one", 0, 1],
		["step", &"two", &"gears", 2], ["goal", &"two", 1, 2],
		["step", &"three", &"smelter", 3], ["goal", &"three", 2, 3],
	], "three met goals finish on ticks 1, 2 and 3, each goal_done after its last step, and tick 4 adds nothing")
	eq([Fx.of_type(events, Events.GOAL_STEP_DONE)[1], Fx.of_type(events, Events.GOAL_DONE)[2]], [
		{"type": Events.GOAL_STEP_DONE, "tick": 1, "goal": &"one", "step": &"wire", "step_index": 1},
		{"type": Events.GOAL_DONE, "tick": 3, "goal": &"three", "index": 2, "total": 3}], "the event fields")


## Bug caught: a key named differently from the contract, a value not capped, or a marker lost.
## Two solar panels taken leave 11 of the 13 packed units in the lander.
func test_the_view_gives_value_and_target_for_each_step_type() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("all", [
		{"id": "kit", "type": "kit_taken"},
		{"id": "solar", "type": "have", "item": "solar_panel", "count": 3},
		{"id": "poles", "type": "built", "def": "power_pole", "count": 2},
		{"id": "smelting", "type": "working", "def": "smelter", "marker": {"kind": "machine", "def": "smelter"}},
		{"id": "tech", "type": "researched", "tech": "automation"},
		{"id": "sky", "type": "stage", "stage": "blue_sky"},
		{"id": "water", "type": "lander_piped", "fluid": "water", "marker": {"kind": "lander_port", "fluid": "water"}},
	])], Fx.FREE)
	sim.apply(Cmd.take(1, &"solar_panel", 2))
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	sim.step()
	eq(sim.goals_view(), {"index": 0, "total": 1, "done": false, "id": &"all", "name": "All", "steps": [
		{"id": &"kit", "type": &"kit_taken", "done": false, "value": 2, "target": 13, "marker": {}},
		{"id": &"solar", "type": &"have", "done": false, "value": 2, "target": 3, "marker": {}, "item": &"solar_panel"},
		{"id": &"poles", "type": &"built", "done": false, "value": 1, "target": 2, "marker": {}, "def": &"power_pole"},
		{"id": &"smelting", "type": &"working", "done": false, "value": 0, "target": 1, "marker": {"kind": &"machine", "def": &"smelter"}, "def": &"smelter"},
		{"id": &"tech", "type": &"researched", "done": false, "value": 0, "target": 1, "marker": {}, "tech": &"automation"},
		{"id": &"sky", "type": &"stage", "done": false, "value": 0, "target": 1, "marker": {}, "stage": &"blue_sky"},
		{"id": &"water", "type": &"lander_piped", "done": false, "value": 0, "target": 1, "marker": {"kind": &"lander_port", "fluid": &"water"}, "fluid": &"water"},
	]}, "one row per step with its own key")
	sim.backpack.add(&"solar_panel", 5)
	sim.step()
	eq((sim.goals_view()["steps"] as Array)[1]["value"], 3, "7 solar panels in the backpack show as 3 of 3")


## Bug caught: an index that runs past the end, a finished view that keeps the last goal's steps, or
## a game with no goals that never reads as done.
func test_the_finished_view_and_a_game_with_no_goals() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("only", [{"id": "gear", "type": "have", "item": "gear"}])], {})
	sim.backpack.add(&"gear", 1)
	sim.step()
	Fx.steps(sim, 3)
	var finished: Dictionary = {"index": 1, "total": 1, "done": true, "id": &"", "name": "", "steps": []}
	eq(sim.goals_view(), finished, "after the last goal: index 1 of 1, done, no steps")
	eq(sim.to_dict()["goals"], {"goal": "", "steps": []}, "the save says no goal is current")
	var none: Sim = _sim_with([], {})
	Fx.steps(none, 2)
	eq([none.goals_view(), _goal_events(none.drain_events())], [{"index": 0, "total": 0, "done": true, "id": &"", "name": "", "steps": []}, []],
		"an empty chain reads done from the start and raises nothing")


## Fixture costs: crate 4 iron plate; inserter 1 iron plate, 1 gear, 1 wire.
## Bug caught: one blueprint counted, delivered parts still counted as missing, or a finished
## blueprint left in the totals.
func test_blueprints_missing_adds_up_every_blueprint() -> void:
	var sim: Sim = Fx.sim({"all_unlocked": true})
	eq(sim.blueprints_missing(), {"count": 0, "missing": {}}, "none")
	var crate: int = Fx.place(sim, &"crate", Vector2i(5, 5))
	eq(sim.blueprints_missing(), {"count": 1, "missing": {&"iron_plate": 4}}, "a crate")
	var ins: int = Fx.place(sim, &"inserter", Vector2i(5, 8))
	eq(sim.blueprints_missing(), {"count": 2, "missing": {&"iron_plate": 5, &"gear": 1, &"wire": 1}}, "a crate and an inserter")
	_give(sim, crate, &"iron_plate", 1)
	eq(sim.blueprints_missing(), {"count": 2, "missing": {&"iron_plate": 4, &"gear": 1, &"wire": 1}}, "one plate into the crate")
	_give(sim, crate, &"iron_plate", 3)
	eq(sim.blueprints_missing(), {"count": 1, "missing": {&"iron_plate": 1, &"gear": 1, &"wire": 1}}, "the crate is built and leaves the totals")
	_give(sim, ins, &"iron_plate", 1)
	eq(sim.blueprints_missing(), {"count": 1, "missing": {&"gear": 1, &"wire": 1}}, "the inserter's plate is in, so iron plate leaves the list")


## Source crate (5, 2) with 4 iron plates, an inserter at (6, 2) facing east on pole (3, 0), and a
## crate blueprint at (7, 2). The inserter takes a plate on ticks 1, 21, 41 and 61 and each lands 19
## ticks later, so the fourth lands on tick 80 and the blueprint is built at the end of tick 80.
## Bug caught: goals checked before the step finishes blueprints, so a machine an inserter completes
## counts a tick late.
func test_a_blueprint_an_inserter_finishes_counts_on_that_tick() -> void:
	if needs(_all()):
		return
	var sim: Sim = _sim_with([_goal("crates", [{"id": "two", "type": "built", "def": "crate", "count": 2}])], {"all_unlocked": true})
	sim.backpack.add(&"power_pole", 1)
	sim.backpack.add(&"iron_plate", 5)
	sim.backpack.add(&"gear", 1)
	sim.backpack.add(&"wire", 1)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var src: int = Fx.place(sim, &"crate", Vector2i(5, 2))
	Fx.place(sim, &"inserter", Vector2i(6, 2), 1)
	var bp: int = Fx.place(sim, &"crate", Vector2i(7, 2))
	_give(sim, src, &"iron_plate", 4)
	Fx.steps(sim, 79)
	eq([sim.is_built(bp), sim.goals_view()["done"]], [false, false], "tick 79: three plates in")
	sim.step()
	eq([sim.is_built(bp), _goal_events(sim.drain_events())], [true, [["step", &"crates", &"two", 80], ["goal", &"crates", 0, 80]]],
		"the fourth plate lands on tick 80 and the second crate counts the same tick")


## Bug caught: the goal or its done steps left out of the save, or restored on another goal.
func test_a_game_saved_in_the_middle_of_a_goal_runs_on_exactly() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("a", [{"id": "smelter", "type": "built", "def": "smelter"}, {"id": "gears", "type": "have", "item": "gear", "count": 2}]),
		_goal("b", [{"id": "wire", "type": "have", "item": "wire"}])]
	var sim: Sim = _sim_with(chain, {"all_unlocked": true})
	sim.backpack.add(&"smelter", 1)
	Fx.place(sim, &"smelter", Vector2i(5, 2))
	sim.step()
	eq(sim.to_dict()["goals"], {"goal": "a", "steps": ["smelter"]}, "goal a with its smelter step done")
	var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	eq(back.goals_view(), sim.goals_view(), "the loaded view: the smelter 1 of 1 done, gears 0 of 2")
	sim.drain_events()
	for s: Sim in [sim, back]:
		s.backpack.add(&"gear", 2)
		s.backpack.add(&"wire", 1)
		Fx.steps(s, 3)
	eq(back.drain_events(), sim.drain_events(), "the same events after loading")
	eq(back.to_dict(), sim.to_dict(), "and the same state, with both goals done")


## Bug caught: a save from before goals crashing, loading with every goal done, or skipping ahead
## more than one goal a tick.
func test_a_save_with_no_goals_key_starts_at_the_first_goal_and_catches_up() -> void:
	if needs(_all()):
		return
	var chain: Array = [_goal("a", [{"id": "gear", "type": "have", "item": "gear"}]), _goal("b", [{"id": "gear", "type": "have", "item": "gear"}]),
		_goal("c", [{"id": "wire", "type": "have", "item": "wire"}])]
	var sim: Sim = _sim_with(chain, {})
	sim.backpack.add(&"gear", 1)
	sim.backpack.add(&"wire", 1)
	Fx.steps(sim, 3)
	eq(sim.goals_view()["done"], true, "three goals done on ticks 1 to 3")
	var d: Dictionary = Fx.save_round_trip(sim.to_dict())
	d.erase("goals")
	var back: Sim = Sim.from_dict(d, sim.data)
	eq([back.goals_view()["index"], back.goals_view()["id"], (back.goals_view()["steps"] as Array)[0]["value"]], [0, &"a", 0], "loads at goal a, 0 of 1")
	Fx.steps(back, 4)
	eq(_goal_events(back.drain_events()), [["step", &"a", &"gear", 4], ["goal", &"a", 0, 4], ["step", &"b", &"gear", 5], ["goal", &"b", 1, 5],
		["step", &"c", &"wire", 6], ["goal", &"c", 2, 6]], "and catches up one goal a tick on ticks 4, 5 and 6")
