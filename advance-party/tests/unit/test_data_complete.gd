extends "res://tests/support/test_case.gd"
## The shipped data/ folder holds every row the demo needs and the rows fit together: every part can
## be made, every machine and recipe can be unlocked, research cannot deadlock, and the map matches
## the crater scene. These run on data/, not on the fixtures.

const LAYOUT_PATH: String = "res://tools/world/layout.json"

const MACHINE_IDS: Array[StringName] = [&"lander", &"solar_panel", &"wind_turbine", &"battery", &"power_pole", &"drill",
	&"smelter", &"assembler", &"crate", &"belt", &"inserter", &"splitter", &"lab", &"regolith_oven", &"dust_spreader",
	&"air_sampler", &"pipe", &"tank", &"chemical_plant", &"pfc_emitter", &"ice_vaporiser", &"water_extractor", &"electrolyser",
	&"grow_box", &"water_pump"]
const ITEM_IDS: Array[StringName] = [&"iron_ore", &"copper_ore", &"carbonate", &"basalt", &"fluorite", &"ice", &"iron_plate",
	&"copper_plate", &"gear", &"wire", &"circuit", &"frame", &"dark_dust", &"air_sample", &"survey_pack", &"atmosphere_pack",
	&"ration"]
const FLUID_IDS: Array[StringName] = [&"water", &"pfc_gas", &"oxygen"]
const TECH_IDS: Array[StringName] = [&"automation", &"logistics", &"sorting", &"power_storage", &"albedo", &"air_sampling",
	&"wind_power", &"fluid_handling", &"greenhouse_gas", &"ice_processing", &"life_support", &"hydrology"]
const STAGE_IDS: Array[StringName] = [&"blue_sky", &"clouds", &"soft_suit", &"thaw", &"first_rain"]
const READING_IDS: Array[StringName] = [&"heat", &"pressure", &"humidity", &"shield", &"soil", &"life", &"oxygen"]
const LOCKED_READINGS: Array[StringName] = [&"shield", &"soil", &"life", &"oxygen"]


func test_every_canonical_id_has_a_row() -> void:
	# Bug caught: a machine, item, tech, stage or reading left out of the data.
	var g: GameData = GameData.load_dir()
	eq(g.errors, PackedStringArray(), "data/ should load clean before its contents are checked")
	eq(_missing(MACHINE_IDS, g.machines.keys()), [], "machines with no row")
	eq(_missing(ITEM_IDS, g.items.keys()), [], "solid items with no row")
	eq(_missing(FLUID_IDS, g.items.keys()), [], "fluids with no row")
	eq(_missing(TECH_IDS, g.techs.keys()), [], "techs with no row")
	var stage_ids: Array = []
	for s: GameData.StageDef in g.planet.stages:
		stage_ids.append(s.id)
	eq(stage_ids, STAGE_IDS, "the five demo stages, in firing order")
	var reading_ids: Array = []
	var locked: Array = []
	for r: Dictionary in g.planet.readings:
		reading_ids.append(r["id"])
		if r["locked"]:
			locked.append(r["id"])
	eq(reading_ids, READING_IDS, "all seven readings, in screen order")
	eq(locked, LOCKED_READINGS, "the four readings that are not in the demo carry locked")
	for id: StringName in FLUID_IDS:
		check(g.is_fluid(id), "%s should be a fluid" % id)
	for id: StringName in ITEM_IDS:
		check(g.items.has(id) and not g.is_fluid(id), "%s should be a solid item" % id)


func test_every_machine_and_recipe_is_unlocked_by_exactly_one_source() -> void:
	# Bug caught: a machine no research unlocks, or one two techs both unlock.
	var g: GameData = GameData.load_dir()
	var machine_sources: Dictionary = {}
	var recipe_sources: Dictionary = {}
	for id: StringName in g.start_machines:
		machine_sources[id] = int(machine_sources.get(id, 0)) + 1
	for id: StringName in g.start_recipes:
		recipe_sources[id] = int(recipe_sources.get(id, 0)) + 1
	for t: GameData.TechDef in g.techs.values():
		for id: StringName in t.machines:
			machine_sources[id] = int(machine_sources.get(id, 0)) + 1
		for id: StringName in t.recipes:
			recipe_sources[id] = int(recipe_sources.get(id, 0)) + 1
	var bad: Array[String] = []
	for m: GameData.MachineDef in g.machines.values():
		var n: int = int(machine_sources.get(m.id, 0))
		var want: int = 0 if m.fixed else 1
		if n != want:
			bad.append("machine %s has %d sources" % [m.id, n])
	for r: GameData.RecipeDef in g.recipes.values():
		var n: int = int(recipe_sources.get(r.id, 0))
		if n != 1:
			bad.append("recipe %s has %d sources" % [r.id, n])
	eq(bad, [], "every non-fixed machine and every recipe has one unlock source")


func test_research_can_finish_from_the_starting_state() -> void:
	# Bug caught: a tech whose packs cannot be made before it is researched (a deadlock), or one that needs a tech outside the tree.
	var g: GameData = GameData.load_dir()
	var reached: Dictionary = _play_out_research(g)
	var stuck: Array[String] = []
	for id: StringName in g.techs:
		if not reached["techs"].has(id):
			stuck.append(String(id))
	eq(stuck, [], "techs that no order of research can reach")
	for t: GameData.TechDef in g.techs.values():
		check(t.in_build, "%s should be in this build" % t.id)
	for m: GameData.MachineDef in g.machines.values():
		check(m.fixed or reached["machines"].has(m.id), "%s should be unlocked once all research is done" % m.id)


func test_every_part_can_be_obtained() -> void:
	# Bug caught: a cost or recipe input that nothing mines, makes or hands out.
	var g: GameData = GameData.load_dir()
	var have: Dictionary = {}
	for dep: Dictionary in g.map.deposits:
		have[dep["item"]] = true
	for r: GameData.RecipeDef in g.recipes.values():
		for id: Variant in r.outputs:
			have[id] = true
	for m: GameData.MachineDef in g.machines.values():
		if m.kind == &"sampler" or m.kind == &"pump":
			have[m.output] = true
	for id: Variant in g.rules.start_kit:
		have[id] = true
	var bad: Array[String] = []
	for m: GameData.MachineDef in g.machines.values():
		for id: Variant in m.cost:
			if not have.has(id):
				bad.append("machine %s cost %s" % [m.id, id])
	for r: GameData.RecipeDef in g.recipes.values():
		for id: Variant in r.inputs:
			if not have.has(id):
				bad.append("recipe %s input %s" % [r.id, id])
	for t: GameData.TechDef in g.techs.values():
		for id: Variant in t.cost:
			if not have.has(id):
				bad.append("tech %s cost %s" % [t.id, id])
	eq(bad, [], "parts that nothing can supply")


func test_every_recipe_has_a_machine_or_hands_to_run_it() -> void:
	# Bug caught: a recipe whose category no machine crafts, so it can never run.
	var g: GameData = GameData.load_dir()
	var crafted: Dictionary = {}
	for m: GameData.MachineDef in g.machines.values():
		for c: StringName in m.crafts:
			crafted[c] = true
	var bad: Array[String] = []
	for r: GameData.RecipeDef in g.recipes.values():
		if not r.hand and not crafted.has(r.category):
			bad.append("%s (%s)" % [r.id, r.category])
	eq(bad, [], "recipes no machine can run and the pioneer cannot make by hand")
	for m: GameData.MachineDef in g.machines.values():
		if m.kind == &"crafter" and m.recipe_mode == &"fixed":
			check(g.recipes.has(m.recipe), "%s is fixed to a recipe that exists" % m.id)


func test_the_atmosphere_pack_cannot_be_gated_behind_itself() -> void:
	# Bug caught: the Atmosphere pack drops its air sample input, or the air sampler's research costs Atmosphere packs.
	var g: GameData = GameData.load_dir()
	var pack: GameData.RecipeDef = g.recipe(&"atmosphere_pack")
	check(pack.inputs.has(&"air_sample"), "the Atmosphere pack needs an air sample")
	var producers: Array[StringName] = []
	for r: GameData.RecipeDef in g.recipes.values():
		if r.outputs.has(&"air_sample"):
			producers.append(r.id)
	eq(producers, [], "no recipe makes air samples, only the air sampler")
	var sampler: GameData.MachineDef = g.machine(&"air_sampler")
	eq(sampler.output, &"air_sample", "the air sampler makes air samples")
	var gate: Array[StringName] = _techs_unlocking_machine(g, &"air_sampler")
	eq(gate.size(), 1, "one tech unlocks the air sampler")
	var chain: Array[StringName] = _tech_and_prerequisites(g, gate[0])
	for id: StringName in chain:
		var costs: Array = g.tech(id).cost.keys()
		costs.sort()
		eq(costs, [&"survey_pack"], "%s on the way to the air sampler should cost Survey packs only" % id)
	check(g.tech(gate[0]).recipes.has(&"atmosphere_pack"), "the tech that gives the air sampler also gives the Atmosphere pack recipe")
	for id: StringName in _techs_unlocking_recipe(g, &"atmosphere_pack"):
		check(chain.has(id), "no tech may unlock the pack recipe before the air sampler's tech")


func test_the_map_matches_the_crater_scene_layout() -> void:
	# Bug caught: data/map.json drifts from the layout the crater scene was built from.
	var g: GameData = GameData.load_dir()
	var layout: Dictionary = _read_json(LAYOUT_PATH)
	check(not layout.is_empty(), "tools/world/layout.json should read")
	if layout.is_empty():
		return
	var lander: Dictionary = layout["lander"]
	eq(g.map.lander_cell, Vector2i(int(lander["cell_min"][0]), int(lander["cell_min"][1])), "lander origin cell")

	var floor_row: Dictionary = layout["floor"]
	var pad: Dictionary = layout["fluorite_pad"]
	var shelf: Dictionary = layout["ice_shelf"]
	var want_build: Array[Dictionary] = [_disc(floor_row, "height"), _disc(pad, "height"), _disc(shelf, "height")]
	eq(_discs_of(g.map.build, true), want_build, "build discs: crater floor, fluorite pad, ice shelf")

	var pond: Dictionary = layout["pond"]
	# A pump floats at the full waterline, so the sim's pond height is that line, not the bed.
	var want_pond: Dictionary = {"centre": _vec(pond["centre"]), "radius": float(pond["radius"]), "height": float(pond["full_height"])}
	eq(_discs_of(g.map.pond, true), [want_pond], "the pond disc, its height the full waterline")

	var want_patches: Array[Dictionary] = []
	for p: Dictionary in layout["dry_ice"]:
		want_patches.append({"centre": _vec(p["centre"]), "radius": float(p["diameter"]) / 2.0})
	eq(_discs_of(g.map.no_build, false), want_patches, "one no-build disc per dry ice patch, radius half the diameter")

	var want_deposits: Array[Dictionary] = []
	for d: Dictionary in layout["deposits"]:
		want_deposits.append({"item": StringName(str(d["id"])), "centre": _vec(d["centre"]),
			"size": Vector2i(int(d["cells"][0]), int(d["cells"][1]))})
	eq(g.map.deposits, want_deposits, "every deposit's item, centre and size, in layout order")


func test_every_machine_and_solid_item_has_a_model_scene() -> void:
	# Bug caught: a machine or item in the data with no scene for the view code to place.
	var g: GameData = GameData.load_dir()
	var missing: Array[String] = []
	for id: StringName in g.machines:
		var path: String = "res://scenes/machines/%s.tscn" % id
		if not ResourceLoader.exists(path):
			missing.append(path)
	for id: StringName in g.items:
		if g.is_fluid(id) or g.is_packed_machine(id):
			continue
		var path: String = "res://scenes/items/%s.tscn" % id
		if not ResourceLoader.exists(path):
			missing.append(path)
	eq(missing, [], "scenes the data names that do not exist")


# Research played out in rounds: a tech can be done when its prerequisites are and every pack it
# costs can be made from what the pioneer has by then.
func _play_out_research(g: GameData) -> Dictionary:
	var machines: Dictionary = {}
	var recipes: Dictionary = {}
	var techs: Dictionary = {}
	var items: Dictionary = {}
	for id: StringName in g.start_machines:
		machines[id] = true
	for id: StringName in g.start_recipes:
		recipes[id] = true
	for dep: Dictionary in g.map.deposits:
		items[dep["item"]] = true
	for id: Variant in g.rules.start_kit:
		items[id] = true
	var changed: bool = true
	while changed:
		changed = false
		for m: GameData.MachineDef in g.machines.values():
			if machines.has(m.id) and (m.kind == &"sampler" or m.kind == &"pump") and not items.has(m.output):
				items[m.output] = true
				changed = true
		for r: GameData.RecipeDef in g.recipes.values():
			if not recipes.has(r.id) or not _can_run(g, r, machines) or not _have_all(items, r.inputs):
				continue
			for id: Variant in r.outputs:
				if not items.has(id):
					items[id] = true
					changed = true
		for t: GameData.TechDef in g.techs.values():
			if techs.has(t.id) or not t.in_build or not _have_all(items, t.cost):
				continue
			var ready: bool = true
			for n: StringName in t.needs:
				ready = ready and techs.has(n)
			if not ready:
				continue
			techs[t.id] = true
			for id: StringName in t.machines:
				machines[id] = true
			for id: StringName in t.recipes:
				recipes[id] = true
			changed = true
	return {"techs": techs, "machines": machines, "recipes": recipes, "items": items}


func _can_run(g: GameData, r: GameData.RecipeDef, machines: Dictionary) -> bool:
	if r.hand:
		return true
	for id: Variant in machines:
		var m: GameData.MachineDef = g.machine(id)
		if m != null and m.crafts.has(r.category):
			return true
	return false


func _have_all(items: Dictionary, needs: Dictionary) -> bool:
	for id: Variant in needs:
		if not items.has(id):
			return false
	return true


func _techs_unlocking_machine(g: GameData, id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for t: GameData.TechDef in g.techs.values():
		if t.machines.has(id):
			out.append(t.id)
	return out


func _techs_unlocking_recipe(g: GameData, id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for t: GameData.TechDef in g.techs.values():
		if t.recipes.has(id):
			out.append(t.id)
	return out


func _tech_and_prerequisites(g: GameData, id: StringName) -> Array[StringName]:
	var out: Array[StringName] = [id]
	var i: int = 0
	while i < out.size():
		for n: StringName in g.tech(out[i]).needs:
			if not out.has(n):
				out.append(n)
		i += 1
	return out


func _missing(want: Array[StringName], have: Array) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in want:
		if not have.has(id):
			out.append(String(id))
	return out


func _read_json(path: String) -> Dictionary:
	var j: JSON = JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary:
		return {}
	return j.data


func _vec(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


func _disc(row: Dictionary, height_key: String) -> Dictionary:
	return {"centre": _vec(row["centre"]), "radius": float(row["radius"]), "height": float(row[height_key])}


func _discs_of(list: Array[Dictionary], with_height: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in list:
		var row: Dictionary = {"centre": d["centre"], "radius": d["radius"]}
		if with_height:
			row["height"] = d["height"]
		out.append(row)
	return out
