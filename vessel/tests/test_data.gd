extends "res://tests/test_case.gd"


func test_recipes_name_real_machines_and_substances() -> void:
	var d: GameData = GameData.load_default()
	check(d.recipes.size() >= 2, "recipes loaded")
	for r: RecipeDef in d.recipes:
		check(d.machines.has(r.machine), "%s: machine %s" % [r.id, r.machine])
		for k: StringName in r.inputs:
			check(d.substances.has(k), "%s: input %s" % [r.id, k])
		for k: StringName in r.outputs:
			check(d.substances.has(k), "%s: output %s" % [r.id, k])


func test_machines_have_scenes_and_prices() -> void:
	var d: GameData = GameData.load_default()
	check(d.machines.has(VesselSim.CRATE_ID), "crate exists for removal drops")
	for id: StringName in d.machines:
		var m: MachineDef = d.machines[id] as MachineDef
		check(m.scene != null, "%s has a scene" % id)
		if m.placeable:
			check(m.price > 0, "%s has a price" % id)
		if m.kind == MachineDef.Kind.SUPPLY:
			check(d.substances.has(m.supply), "%s supplies %s" % [id, m.supply])


func test_milestone_numbers() -> void:
	var d: GameData = GameData.load_default()
	check_eq(d.workshop.room_temp, 18.0, "room temp")
	check_eq((d.machines[&"calcinator"] as MachineDef).lag, 30.0, "calcinator lag")
	var wood: HeatSourceDef = d.heat_sources[&"wood"] as HeatSourceDef
	check_eq(wood.max_temp, 700.0, "wood max")
	check_eq(wood.burn_seconds, 20.0, "wood burn")
	var r: RecipeDef = d.recipes_for(&"calcinator")[0]
	check_eq(int(r.inputs[&"herb"]), 2, "2 herb")
	check_eq(int(r.outputs[&"plant_ash"]), 1, "1 ash")
	check_eq(r.seconds, 4.0, "4 s")
	check_eq([r.min_temp, r.max_temp], [400.0, 700.0], "band")
	check_eq(d.stack_size(&"herb"), 10, "stack size")
	check_eq((d.machines[&"calcinator"] as MachineDef).footprint, Vector3i(2, 2, 2), "calcinator 2x2x2")
	check_eq((d.machines[&"mortar_bench"] as MachineDef).footprint, Vector3i(1, 1, 2), "mortar 1 wide, 2 deep, 1 high")
	check_eq((d.machines[&"crate"] as MachineDef).slot_capacity, 50, "crate holds 50")
	check_eq(d.workshop.size, Vector3i(16, 3, 18), "workshop 16x12 and courtyard, 3 high")
	check_eq(d.workshop.roof_depth, 12, "roof over the first 12 rows")
	check_eq(d.workshop.delivery_seconds, 20.0, "carter takes 20 s")
	check_eq(d.price_of(&"tonic"), 12.0, "tonic sells for 12")
	check_eq(d.price_of(&"salt"), 4.0, "salt sells for 4")
	check_eq(d.price_of(&"spirit_of_wine"), 6.0, "spirit sells for 6")
	check_eq(int((d.pages[0] as CatalogPageDef).items[&"wood"]), 1, "wood costs 1")
	check_eq((d.machines[&"fermenter"] as MachineDef).footprint, Vector3i(2, 3, 2), "fermenter 2x2x3")
	check_eq((d.heat_sources[&"charcoal"] as HeatSourceDef).max_temp, 950.0, "charcoal 950 C")
