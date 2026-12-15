extends "res://tests/support/test_case.gd"
## GameData: the real data loads clean, seconds become ticks at 20 a second, and every bad row is
## refused with a message that names the file, the row and the problem.

const Fx = preload("res://tests/support/fixtures.gd")


func test_the_shipped_data_folder_loads_with_no_errors() -> void:
	var g: GameData = GameData.load_dir()
	eq(g.errors, PackedStringArray(), "data/*.json should load with no errors")
	check(g.machine(g.rules.lander) != null, "data/rules.json should name a lander machine that exists")


func test_the_fixture_data_loads_with_no_errors() -> void:
	eq(Fx.data().errors, PackedStringArray(), "tests/fixtures/data should load with no errors")


## Bug caught: item indices in sorted or hashed order instead of file order, or an ItemDef.index
## that points at another id, so a view names the wrong item on a belt.
func test_item_ids_keep_file_order_and_each_index_names_its_item() -> void:
	var g: GameData = Fx.data()
	eq(g.item_ids.slice(0, 4), [&"iron_ore", &"copper_ore", &"carbonate", &"basalt"], "items.json starts iron ore, copper ore, carbonate, basalt")
	eq(g.item_ids.size(), g.items.size(), "one id per item row")
	var wrong: Array[StringName] = []
	for id: StringName in g.items:
		if g.item_ids[g.items[id].index] != id:
			wrong.append(id)
	eq(wrong, [], "item_ids[item.index] is the item, for every item")


func test_seconds_become_whole_ticks_at_20_a_second() -> void:
	var g: GameData = Fx.data()
	eq([g.recipe(&"iron_plate").ticks, g.recipe(&"gear").ticks, g.recipe(&"ration").ticks], [60, 20, 1200], "3 s, 1 s and 60 s recipes")
	eq([g.machine(&"drill").ticks, g.machine(&"lab").ticks, g.machine(&"regolith_oven").ticks], [40, 60, 80], "drill 2 s, lab 3 s, oven 4 s")
	eq([g.machine(&"air_sampler").ticks, g.machine(&"air_sampler").min_ticks], [200, 50], "sampler 10 s at 2 kPa, never faster than 2.5 s")
	eq(g.machine(&"belt").slot_ticks, 5, "2 cells a second with 2 slots a cell is one slot every 5 ticks")
	eq(g.machine(&"inserter").swing_ticks, 20, "1 item a second is one swing every 20 ticks")
	eq([g.planet.day_ticks, g.planet.light_ticks, g.planet.ramp_ticks], [14400, 9600, 600], "12 min day, 8 min light, 30 s ramp")
	eq([g.rules.air_ticks, g.rules.blackout_ticks, g.rules.hand_mine_ticks], [3600, 200, 20], "180 s air, 10 s to blackout, 1 s a mined item")
	eq(g.rules.idle_power_share, 1.0, "the fixture keeps idle machines at full draw, so older goldens hold")


## Bug caught: lander_low not read, read under another key, made required so the fixture fails to
## load, or kept with String keys the HUD cannot look up by fluid id.
func test_lander_low_is_optional_and_keyed_by_fluid_id() -> void:
	eq(Fx.data().rules.lander_low, {}, "the fixture has no lander_low and loads with an empty one")
	var g: GameData = Fx.data({"rules": {"lander_low": {"oxygen": 400, "water": 100}}})
	eq([g.errors, g.rules.lander_low], [PackedStringArray(), {&"oxygen": 400.0, &"water": 100.0}], "400 oxygen and 100 water, keyed by StringName")
	eq(GameData.load_dir().rules.lander_low.keys(), [&"oxygen", &"water"], "data/rules.json sets both")


func test_per_second_and_per_minute_rates_become_per_tick() -> void:
	var g: GameData = Fx.data()
	near(g.machine(&"pfc_emitter").per_tick, 0.25, 1e-12, "5 PFC a second is 0.25 a tick")
	near(g.machine(&"water_pump").per_tick, 1.0, 1e-12, "20 water a second is 1 a tick")
	near(g.planet.dry_ice_per_tick * 1200.0, 0.5, 1e-12, "0.5 kPa a minute over 1200 ticks")
	near(g.planet.leak_per_tick * 1200.0, 0.01, 1e-12, "1% a minute over 1200 ticks")


func test_bad_rows_are_refused_with_a_message_naming_row_and_problem() -> void:
	var rows: Array[Dictionary] = [
		{"set": {"items": {"gear": {"name": "Gear", "stak": 50}}}, "want": "items.json: gear: unknown key 'stak'"},
		{"set": {"items": {"water": {"name": "Water", "fluid": true, "stack": 50}}}, "want": "items.json: water: a fluid has no 'stack'"},
		{"set": {"recipes": {"gear": {"inputs": {"iron_plat": 2}}}}, "want": "recipes.json: gear: 'inputs' names unknown item 'iron_plat'"},
		{"set": {"recipes": {"gear": {"outputs": {"gear": 1.5}}}}, "want": "recipes.json: gear: 'outputs' gear must be a whole number of at least 1"},
		{"set": {"recipes": {"gear": {"seconds": 0.01}}}, "want": "recipes.json: gear: 'seconds' must be at least one tick"},
		{"set": {"recipes": {"melt_ice": {"hand": true}}}, "want": "recipes.json: melt_ice: a hand recipe cannot use the fluid 'water'"},
		{"set": {"machines": {"drill": {"seconds": null}}}, "want": "machines.json: drill: missing key 'seconds'"},
		{"set": {"machines": {"drill": {"kind": "teleporter"}}}, "want": "machines.json: drill: unknown kind 'teleporter'"},
		{"set": {"machines": {"drill": {"ports": [{"cell": [2, 0], "side": "n", "dir": "out"}]}}}, "want": "is outside the 2x2 footprint"},
		{"set": {"machines": {"drill": {"ports": [{"cell": [0, 0], "side": "e", "dir": "out"}]}}}, "want": "is not on the e edge"},
		{"set": {"machines": {"drill": {"ports": [{"cell": [0, 0], "side": "n", "dir": "sideways"}]}}}, "want": "'dir' must be 'in' or 'out'"},
		{"set": {"machines": {"power_pole": {"ports": [{"cell": [0, 0], "side": "n", "dir": "out"}]}}}, "want": "a pole has no solid items"},
		{"set": {"machines": {"electrolyser": {"recipe": "ration"}}}, "want": "machines.json: electrolyser: 'recipe' ration is in category 'growing'"},
		{"set": {"machines": {"pfc_emitter": {"seconds": 2}}}, "want": "a fluid terraformer takes 'per_second'"},
		{"set": {"machines": {"water_pump": {"requires_stage": "monsoon"}}}, "want": "'requires_stage' names unknown stage 'monsoon'"},
		{"set": {"machines": {"crate": {"cost": {"iron_plate": 0}}}}, "want": "'cost' iron_plate must be a whole number of at least 1"},
		{"set": {"machines": {"crate": {"cost": {"water": 2}}}}, "want": "'cost' names 'water', which is a fluid"},
		{"set": {"techs": {"techs": {"sorting": {"needs": ["logistic"]}}}}, "want": "techs.json: sorting: 'needs' names unknown tech 'logistic'"},
		{"set": {"techs": {"techs": {"automation": {"needs": ["power_storage"]}}}}, "want": "techs.json: automation: 'needs' loops back to itself"},
		{"set": {"techs": {"start": {"machines": ["teleporter"]}}}, "want": "techs.json: start: unknown machine 'teleporter'"},
		{"set": {"planet": {"leak": {"fraction_per_minute": -0.01}}}, "want": "planet.json: leak: 'fraction_per_minute' must not be negative"},
		{"set": {"planet": {"day": {"light_seconds": 800}}}, "want": "'light_seconds' must not be longer than 'seconds'"},
		{"set": {"planet": {"stages": [{"id": "x", "name": "X", "when": [{"reading": "heatt", "at_least": 1}]}]}}, "want": "'reading' must be one of"},
		{"set": {"planet": {"stages": [{"id": "x", "name": "X", "when": [{"reading": "heat", "at_least": 1, "above": 2}]}]}}, "want": "give exactly one of 'at_least' and 'above'"},
		{"set": {"planet": {"stages": [{"id": "x", "name": "X", "when": [{"reading": "heat", "at_least": 1}], "effects": [{"key": "solar_factr", "op": "mul", "value": 1}]}]}}, "want": "'key' must be one of"},
		{"set": {"planet": {"stages": [{"id": "x", "name": "X", "when": [{"reading": "heat", "at_least": 1}]}, {"id": "x", "name": "Y", "when": [{"reading": "heat", "at_least": 2}]}]}}, "want": "stage id 'x' is used twice"},
		{"set": {"rules": {"start_kit": {"drll": 2}}}, "want": "rules.json: 'start_kit' names unknown item 'drll'"},
		{"set": {"rules": {"lander": "crate"}}, "want": "rules.json: 'lander' must name a machine of kind lander"},
		{"set": {"rules": {"lander_stock": {"oxygen": 9000}}}, "want": "'lander_stock' oxygen is more than the lander's fluid_capacity"},
		{"set": {"rules": {"lander_low": {"oxygen": 9000}}}, "want": "rules.json: 'lander_low' oxygen is more than the lander's fluid_capacity"},
		{"set": {"rules": {"lander_low": {"ration": 1}}}, "want": "rules.json: 'lander_low' names 'ration', which is not a fluid"},
		{"set": {"rules": {"lander_low": {"water": -1}}}, "want": "rules.json: lander_low: 'water' must not be negative"},
		{"set": {"rules": {"idle_power_share": null}}, "want": "rules.json: missing key 'idle_power_share'"},
		{"set": {"rules": {"idle_power_share": 1.5}}, "want": "rules.json: 'idle_power_share' must be 1 or less"},
		{"set": {"rules": {"idle_power_share": -0.1}}, "want": "rules.json: 'idle_power_share' must not be negative"},
		{"set": {"map": {"deposits": [{"item": "iron", "centre": [0, 0], "size": [2, 2]}]}}, "want": "map.json: 'deposits' names unknown item 'iron'"},
		{"set": {"map": {"lander": {"cell": [0.5, 0]}}}, "want": "map.json: lander: 'cell' must be two whole numbers"},
		{"set": {"map": null}, "want": "map.json: missing file"},
	]
	eq(_row_problems(rows), [], "each bad row should be refused with its own message")


## Bug caught: goals.json left out of the files read, so the game has no goals, or a shipped goal
## with no steps or more than design 12.1's four.
func test_the_shipped_goal_chain_loads_with_one_to_four_steps_a_goal() -> void:
	var g: GameData = GameData.load_dir()
	check(g.goals.size() > 0, "data/goals.json holds goals")
	var wrong: Array[String] = []
	for goal: GameData.GoalDef in g.goals:
		if goal.steps.size() < 1 or goal.steps.size() > 4:
			wrong.append("%s has %d steps" % [goal.id, goal.steps.size()])
	eq(wrong, [], "every goal has one to four steps")
	eq([g.goals[0].index, g.goals[1].index, g.goal(g.goals[1].id) == g.goals[1]], [0, 1, true], "goals keep file order and goal() finds them")


## One goal "g" holding `steps`, as a data override.
static func _chain(steps: Array) -> Dictionary:
	return {"goals": {"goals": [{"id": "g", "name": "G", "steps": steps}]}}


## Bug caught: a goal row with a typo or an id the data lacks loads, and the tracker later shows a step
## no one can finish, or the sim reads a null def.
func test_bad_goal_rows_are_refused_with_a_message_naming_goal_and_step() -> void:
	var two: Dictionary = {"goals": {"goals": [{"id": "g", "name": "G", "steps": [{"id": "s", "type": "kit_taken"}]},
		{"id": "g", "name": "H", "steps": [{"id": "s", "type": "kit_taken"}]}]}}
	var rows: Array[Dictionary] = [
		{"set": {"goals": null}, "want": "goals.json: missing file"},
		{"set": _chain([{"id": "s", "type": "teleport"}]), "want": "goals.json: g: steps[0]: unknown type 'teleport'"},
		{"set": _chain([{"id": "s", "type": "stage", "stage": "blue_sky", "count": 2}]), "want": "goals.json: g: steps[0]: unknown key 'count'"},
		{"set": {"goals": {"goals": [{"id": "g", "name": "G", "steps": [{"id": "s", "type": "kit_taken"}], "hint": "x"}]}}, "want": "goals.json: g: unknown key 'hint'"},
		{"set": _chain([{"id": "s", "type": "built", "def": "teleporter"}]), "want": "goals.json: g: s: 'def' names unknown machine 'teleporter'"},
		{"set": _chain([{"id": "s", "type": "have", "item": "unobtainium"}]), "want": "goals.json: g: s: 'item' names unknown item 'unobtainium'"},
		{"set": _chain([{"id": "s", "type": "have", "item": "water"}]), "want": "goals.json: g: s: 'item' names 'water', which is a fluid"},
		{"set": _chain([{"id": "s", "type": "working", "def": "power_pole"}]), "want": "goals.json: g: s: a pole has no working state"},
		{"set": _chain([{"id": "s", "type": "researched", "tech": "time_travel"}]), "want": "goals.json: g: s: 'tech' names unknown tech 'time_travel'"},
		{"set": _chain([{"id": "s", "type": "stage", "stage": "monsoon"}]), "want": "goals.json: g: s: 'stage' names unknown stage 'monsoon'"},
		{"set": _chain([{"id": "s", "type": "lander_piped", "fluid": "pfc_gas"}]), "want": "goals.json: g: s: the lander has no in port for 'pfc_gas'"},
		{"set": _chain([{"id": "s", "type": "lander_piped", "fluid": "ration"}]), "want": "goals.json: g: s: 'fluid' names 'ration', which is not a fluid"},
		{"set": _chain([{"id": "s", "type": "researched"}]), "want": "goals.json: g: steps[0]: missing key 'tech'"},
		{"set": two, "want": "goals.json: g: goal id 'g' is used twice"},
		{"set": _chain([{"id": "s", "type": "kit_taken"}, {"id": "s", "type": "stage", "stage": "thaw"}]), "want": "goals.json: g: steps[1]: step id 's' is used twice in this goal"},
		{"set": _chain([]), "want": "goals.json: g: 'steps' must not be empty"},
		{"set": _chain([{"id": "s", "type": "have", "item": "gear", "count": 0}]), "want": "goals.json: g: steps[0]: 'count' must be at least 1"},
		{"set": _chain([{"id": "s", "type": "kit_taken", "marker": {"kind": "beacon"}}]), "want": "goals.json: g: steps[0]: marker: unknown kind 'beacon'"},
		{"set": _chain([{"id": "s", "type": "kit_taken", "marker": {"kind": "machine", "def": "teleporter"}}]), "want": "goals.json: g: s: marker: 'def' names unknown machine 'teleporter'"},
		{"set": _chain([{"id": "s", "type": "kit_taken", "marker": {"kind": "deposit", "item": "iron_plate"}}]), "want": "goals.json: g: s: marker: 'item' names 'iron_plate', which no deposit on the map holds"},
		{"set": _chain([{"id": "s", "type": "kit_taken", "marker": {"kind": "lander_port", "fluid": "pfc_gas"}}]), "want": "goals.json: g: s: marker: the lander has no in port for 'pfc_gas'"},
		{"set": _chain([{"id": "s", "type": "kit_taken", "marker": {"kind": "lander", "def": "lab"}}]), "want": "goals.json: g: steps[0]: marker: unknown key 'def'"},
		{"set": Fx.merge(_chain([{"id": "s", "type": "kit_taken"}]), {"rules": {"start_kit": {"solar_panel": null, "power_pole": null, "drill": null,
			"smelter": null, "regolith_oven": null, "lab": null}}}),
			"want": "goals.json: g: s: the starting kit holds no packed machine, so 'kit_taken' has nothing to take"},
	]
	eq(_row_problems(rows), [], "each bad goal row should be refused with its own message")
	eq(Fx.data({"goals": {"goals": []}}).errors, PackedStringArray(), "an empty chain is allowed")


func test_whole_numbers_written_as_floats_are_accepted() -> void:
	var g: GameData = Fx.data({"items": {"gear": {"stack": 50.0}}, "machines": {"crate": {"slots": 20.0, "size": [1.0, 1.0]}}})
	eq(g.errors, PackedStringArray(), "JSON gives every number as a float, so 50.0 is a whole number")
	eq(typeof(g.item(&"gear").stack), TYPE_INT, "and it lands as an int")


func test_recipes_in_keeps_file_order_within_the_categories_asked_for() -> void:
	var ids: Array[StringName] = []
	for r: GameData.RecipeDef in Fx.data().recipes_in([&"smelting", &"chemistry"]):
		ids.append(r.id)
	eq(ids, [&"iron_plate", &"copper_plate", &"melt_ice", &"pfc_gas"], "smelting then chemistry recipes, in file order")


func test_a_machine_with_an_item_row_is_a_packed_machine() -> void:
	var g: GameData = Fx.data()
	eq([g.is_packed_machine(&"drill"), g.is_packed_machine(&"assembler"), g.is_packed_machine(&"iron_plate")], [true, false, false],
		"drill has an item row; assembler has none; iron plate is no machine")


func test_ports_are_stored_as_cells_sides_and_directions() -> void:
	var smelter: GameData.MachineDef = Fx.data().machine(&"smelter")
	eq(smelter.ports, [{"cell": Vector2i(0, 1), "side": Grid.S, "dir": &"in"}, {"cell": Vector2i(0, 0), "side": Grid.N, "dir": &"out"}],
		"the smelter takes belts on its south edge and feeds them on its north edge at rotation 0")


func _row_problems(rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		var g: GameData = Fx.data(row["set"])
		var want: String = row["want"]
		var hit: bool = false
		for e: String in g.errors:
			if e.contains(want):
				hit = true
		if not hit:
			out.append("%s: no error contains \"%s\" (got %s)" % [row["set"], want, g.errors])
	return out
