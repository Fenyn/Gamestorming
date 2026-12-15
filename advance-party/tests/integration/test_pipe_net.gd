extends "res://tests/support/test_case.gd"
## Golden scenarios for core/pipe_net.gd (wave 2, builder D). Fixture: pipe 10 units, tank 1,000;
## chemical plant melt_ice makes 10 water from 1 ice in 2 s (40 ticks) and holds 2 ice; it pushes
## from its east port at rotation 0. Electrolyser: 10 water -> 8 oxygen in 2 s, water in on its
## west edge. Plant A at (30, 30) pushes into a pipe at (33, 31).

const Fx = preload("res://tests/support/fixtures.gd")


func _plant(sim: Sim, at: Vector2i, rotation: int, recipe: StringName) -> int:
	var id: int = Fx.place(sim, &"chemical_plant", at, rotation)
	sim.apply(Cmd.set_recipe(id, recipe))
	return id


## Plant A with 2 ice -> pipes (33, 31) and (34, 31) -> tank on (35..36, 30..31).
func _water_line() -> Dictionary:
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	var p1: int = Fx.place(sim, &"pipe", Vector2i(33, 31))
	var p2: int = Fx.place(sim, &"pipe", Vector2i(34, 31))
	var tank: int = Fx.place(sim, &"tank", Vector2i(35, 30))
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(a, &"ice", 2))
	return {"sim": sim, "a": a, "p1": p1, "p2": p2, "tank": tank}


func test_water_flows_from_a_plant_through_pipes_into_a_tank() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 79)
	var row: Dictionary = sim.pipe_networks()[0]
	eq([sim.pipe_networks().size(), row["fluid"], row["capacity"]], [1, &"water", 1020.0], "two pipes and a tank make one water network of 1,020")
	near(float(row["amount"]), 10.0, 1e-9, "the first 10 water arrived on tick 40")
	sim.step()
	near(float(sim.pipe_networks()[0]["amount"]), 20.0, 1e-9, "the second on tick 80")


func test_joining_two_fluids_is_refused() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	_plant(sim, Vector2i(36, 30), 2, &"pfc_gas")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(35, 31))
	eq([sim.check_place(&"pipe", Vector2i(34, 31), 0), sim.apply(Cmd.place(&"pipe", Vector2i(34, 31), 0))["error"]], [Cmd.FLUID_MIX, Cmd.FLUID_MIX],
		"a pipe between a water port and a PFC port is refused while both are still empty")
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(a, &"ice", 2))
	Fx.steps(sim, 40)
	eq(sim.check_place(&"pipe", Vector2i(34, 31), 0), Cmd.FLUID_MIX, "and once water is in the pipe")
	eq(sim.entity_at(Vector2i(34, 31)), 0, "nothing was built")


func test_a_network_clears_its_fluid_when_it_empties() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(37, 30))
	Fx.steps(sim, 40)
	var row: Dictionary = sim.pipe_networks()[0]
	eq([row["fluid"], row["amount"]], [&"", 0.0], "the electrolyser pulls all 10 water on tick 40, and the empty network has no fluid")
	near(sim.machines.fluid_amount(el, &"water"), 10.0, 1e-9, "the 10 water is in the electrolyser")
	Fx.steps(sim, 80)
	near(sim.machines.fluid_amount(el, &"oxygen"), 16.0, 1e-9, "two cycles, 41..80 and 81..120, make 16 oxygen")


func test_a_removed_pipe_loses_its_share() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 80)
	sim.apply(Cmd.remove(f["p1"]))
	var rows: Array[Dictionary] = sim.pipe_networks()
	eq(rows.size(), 1, "the other pipe and the tank stay one network")
	near(float(rows[0]["amount"]), 20.0 * 1010.0 / 1020.0, 1e-9, "a 10-unit pipe of a 1,020-unit network takes 10/1,020 of the 20 water with it")


## Plants A (30, 30) and A2 (30, 34) with melt_ice; their out ports face (33, 31) and (33, 35).
func _two_plants(sim: Sim) -> Array[int]:
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	var a2: int = _plant(sim, Vector2i(30, 34), 0, &"melt_ice")
	return [a, a2]


func _column(sim: Sim) -> void:
	for z: int in range(31, 36):
		Fx.place(sim, &"pipe", Vector2i(33, z))


func test_a_removal_that_splits_a_network_gives_each_part_its_share() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 80)
	sim.apply(Cmd.remove(f["p2"]))
	var rows: Array[Dictionary] = sim.pipe_networks()
	eq(rows.size(), 2, "removing the middle pipe leaves the first pipe and the tank apart")
	near(float(rows[0]["amount"]), 20.0 * 10.0 / 1020.0, 1e-9, "the 10-unit pipe keeps 10/1,020 of 20 water")
	near(float(rows[1]["amount"]), 20.0 * 1000.0 / 1020.0, 1e-9, "the tank keeps 1,000/1,020 of 20 water; the removed pipe's 10/1,020 is lost")
	eq([rows[0]["capacity"], rows[1]["capacity"]], [10.0, 1000.0], "capacities are the parts' own")


func test_joining_two_networks_with_the_same_fluid_sums_them() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	var b: int = _plant(sim, Vector2i(38, 30), 2, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"tank", Vector2i(35, 30))
	Fx.place(sim, &"pipe", Vector2i(37, 31))
	sim.backpack.add(&"ice", 4)
	sim.apply(Cmd.put(a, &"ice", 2))
	sim.apply(Cmd.put(b, &"ice", 2))
	Fx.steps(sim, 40)
	var rows: Array[Dictionary] = sim.pipe_networks()
	eq([rows.size(), rows[0]["amount"], rows[1]["amount"]], [2, 10.0, 10.0], "each side holds the 10 water its plant made on tick 40")
	eq(sim.apply(Cmd.place(&"pipe", Vector2i(34, 31), 0))["ok"], true, "a pipe between two water networks is allowed")
	var row: Dictionary = sim.pipe_networks()[0]
	eq([sim.pipe_networks().size(), row["fluid"], row["amount"], row["capacity"]], [1, &"water", 20.0, 1030.0], "one network of 10 + 10 + 1,000 + 10 holds 10 + 10 water")
	eq(row["members"].size(), 4, "pipe, pipe, tank and the new pipe")


func test_a_machine_port_next_to_a_network_with_another_fluid_is_refused() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(34, 31))
	eq(sim.check_place(&"pfc_emitter", Vector2i(35, 30), 0), Cmd.FLUID_MIX, "an emitter's pfc port on a pipe that a water port feeds, both empty")
	eq(sim.check_place(&"electrolyser", Vector2i(35, 30), 0), &"", "an electrolyser's water port is fine there")
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(a, &"ice", 2))
	Fx.steps(sim, 40)
	eq(sim.pipe_networks()[0]["fluid"], &"water", "the pipes hold water")
	eq(sim.check_place(&"pfc_emitter", Vector2i(35, 30), 0), Cmd.FLUID_MIX, "and still when they hold water")


## An electrolyser at (36, 30) has its water port on (35, 31) and its oxygen port on (38, 30).
const RING: Array[Vector2i] = [Vector2i(35, 31), Vector2i(35, 32), Vector2i(36, 32), Vector2i(37, 32), Vector2i(38, 32), Vector2i(38, 31)]


func test_a_machine_whose_ports_would_share_a_network_with_two_fluids_is_refused() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	for cell: Vector2i in RING:
		Fx.place(sim, &"pipe", cell)
	eq(sim.check_place(&"electrolyser", Vector2i(36, 30), 0), &"", "with no pipe on (38, 30) only the water port reaches the ring")
	Fx.place(sim, &"pipe", Vector2i(38, 30))
	eq(sim.check_place(&"electrolyser", Vector2i(36, 30), 0), Cmd.FLUID_MIX, "with (38, 30) laid, one network would carry water and oxygen")


func test_a_pipe_that_joins_a_water_port_to_an_oxygen_port_is_refused() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"electrolyser", Vector2i(36, 30))
	for cell: Vector2i in RING:
		Fx.place(sim, &"pipe", cell)
	var r: Dictionary = sim.apply(Cmd.place(&"pipe", Vector2i(38, 30), 0))
	eq([r["ok"], r["error"]], [false, Cmd.FLUID_MIX], "(38, 30) is the oxygen port's pipe cell, and the ring already carries water")
	eq(sim.entity_at(Vector2i(38, 30)), 0, "nothing was built")


## Bug caught: a fluid_mix refusal that does not say which fluids met, names one of them, lists them
## in the order found, or names a network's empty contents instead of the two port fluids.
func test_a_fluid_mix_refusal_names_the_two_fluids_in_ascending_order() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	_plant(sim, Vector2i(36, 30), 2, &"pfc_gas")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(35, 31))
	var r: Dictionary = sim.apply(Cmd.place(&"pipe", Vector2i(34, 31), 0))
	eq([r["error"], r["fluids"]], [Cmd.FLUID_MIX, [&"pfc_gas", &"water"]], "both pipes empty: the water port and the PFC port")
	var ring: Sim = Fx.sim(Fx.FREE)
	Fx.place(ring, &"electrolyser", Vector2i(36, 30))
	for cell: Vector2i in RING:
		Fx.place(ring, &"pipe", cell)
	eq(ring.apply(Cmd.place(&"pipe", Vector2i(38, 30), 0))["fluids"], [&"oxygen", &"water"], "the electrolyser's oxygen port meets its own water ring: oxygen before water")
	var wet: Sim = Fx.sim(Fx.FREE)
	var plant: int = _plant(wet, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(wet, &"pipe", Vector2i(33, 31))
	Fx.place(wet, &"pipe", Vector2i(34, 31))
	wet.machines.fluid_insert(plant, &"water", 10.0)
	wet.step()
	eq(wet.apply(Cmd.place(&"pfc_emitter", Vector2i(35, 30), 0))["fluids"], [&"pfc_gas", &"water"], "an emitter beside pipes holding water")
	eq(wet.apply(Cmd.set_recipe(plant, &"pfc_gas"))["fluids"], [&"pfc_gas", &"water"], "a recipe change that would push PFC into them")
	var turn: Sim = Fx.sim(Fx.FREE)
	_plant(turn, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(turn, &"pipe", Vector2i(33, 31))
	Fx.place(turn, &"pipe", Vector2i(33, 30))
	var b: int = _plant(turn, Vector2i(34, 29), 0, &"pfc_gas")
	turn.apply(Cmd.rotate(b))
	eq(turn.apply(Cmd.rotate(b))["fluids"], [&"pfc_gas", &"water"], "a rotation that turns a PFC port onto a water pipe")
	eq(sim.apply(Cmd.place(&"pipe", Vector2i(40, 40), 0)).has("fluids"), false, "an accepted place carries no fluids key")


func test_rotating_a_machine_onto_another_fluid_is_refused_and_changes_nothing() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	_plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(33, 30))
	var b: int = _plant(sim, Vector2i(34, 29), 0, &"pfc_gas")
	eq(sim.apply(Cmd.rotate(b))["ok"], true, "rotation 1 puts the out port on (35, 32), which has no pipe")
	var r: Dictionary = sim.apply(Cmd.rotate(b))
	eq([r["ok"], r["error"]], [false, Cmd.FLUID_MIX], "rotation 2 puts it on (33, 30), a pipe fed by water")
	eq(sim.entity(b)["rotation"], 1, "the rotation stayed 1")
	eq(sim.drain_events().filter(func(e: Dictionary) -> bool: return e["type"] == Events.ROTATED).size(), 1, "only the first rotation raised an event")


func test_a_network_that_emptied_accepts_another_fluid() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(34, 31))
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(35, 30))
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(a, &"ice", 2))
	Fx.steps(sim, 40)
	sim.apply(Cmd.remove(el))
	sim.apply(Cmd.remove(a))
	eq([sim.pipe_networks()[0]["fluid"], sim.pipe_networks()[0]["amount"]], [&"", 0.0], "the electrolyser took all 10 water on tick 40")
	eq(sim.check_place(&"pfc_emitter", Vector2i(35, 30), 0), &"", "with the machines gone, a PFC port may join the empty pipes")


func test_a_port_pushes_only_what_the_network_has_room_for() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	sim.machines.fluid_insert(a, &"water", 100.0)
	sim.step()
	eq([sim.pipe_networks()[0]["amount"], sim.machines.fluid_amount(a, &"water")], [10.0, 90.0], "a 10-unit pipe takes 10 of 100")


## The Sim refuses this recipe change (fluid_mix), so the test makes it through Machine directly to
## check the pipe tick on its own.
func test_a_port_never_pushes_into_a_network_holding_another_fluid() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = _plant(sim, Vector2i(30, 30), 0, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	sim.machines.fluid_insert(a, &"water", 10.0)
	sim.step()
	sim.machines.set_recipe(sim, a, &"pfc_gas")
	sim.machines.fluid_insert(a, &"pfc_gas", 5.0)
	Fx.steps(sim, 2)
	eq([sim.pipe_networks()[0]["fluid"], sim.pipe_networks()[0]["amount"], sim.machines.fluid_amount(a, &"pfc_gas")], [&"water", 10.0, 5.0], "the pipe keeps its 10 water and the plant keeps its 5 PFC")


func test_ports_push_in_ascending_machine_id() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var ids: Array[int] = _two_plants(sim)
	_column(sim)
	sim.machines.fluid_insert(ids[0], &"water", 100.0)
	sim.machines.fluid_insert(ids[1], &"water", 100.0)
	sim.step()
	eq([sim.machines.fluid_amount(ids[0], &"water"), sim.machines.fluid_amount(ids[1], &"water")], [50.0, 100.0], "five pipes hold 50; the lower id fills them first and the other pushes nothing")


func test_a_port_pulls_no_more_than_its_buffer_has_room_for() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var ids: Array[int] = _two_plants(sim)
	_column(sim)
	Fx.place(sim, &"pipe", Vector2i(34, 31))
	Fx.place(sim, &"tank", Vector2i(35, 30))
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(37, 30))
	sim.machines.fluid_insert(ids[0], &"water", 100.0)
	sim.machines.fluid_insert(ids[1], &"water", 100.0)
	sim.step()
	eq([sim.machines.fluid_amount(el, &"water"), sim.pipe_networks()[0]["amount"]], [100.0, 100.0], "200 pushed in, the electrolyser's 100-unit buffer takes 100, 100 stay")


## Water in the world: the plant's buffer, every network and the lander's buffer. The lander starts
## with 400 and each melt_ice cycle makes 10.
func test_total_water_is_conserved_over_random_layouts() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	for seed_value: int in range(1, 21):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		var sim: Sim = Fx.sim(Fx.FREE)
		var x0: int = rng.randi_range(8, 20)
		var z0: int = rng.randi_range(4, 12)
		var plant: int = _plant(sim, Vector2i(x0, z0), 0, &"melt_ice")
		var broken: bool = seed_value % 3 == 0
		var ok: bool = plant != 0
		for z: int in range(0, z0 + 2):
			ok = ok and Fx.place(sim, &"pipe", Vector2i(x0 + 3, z)) != 0
		for x: int in range(3, x0 + 3):
			if broken and x == 3:
				continue
			ok = ok and Fx.place(sim, &"pipe", Vector2i(x, 0)) != 0
		if seed_value % 2 == 0:
			ok = ok and Fx.place(sim, &"tank", Vector2i(x0 + 4, z0 + 1)) != 0
		eq(ok, true, "seed %d: the layout was built" % seed_value)
		sim.backpack.add(&"ice", 200)
		var lander: int = sim.lander_id()
		var made: int = 0
		var worst: float = 0.0
		for t: int in range(300):
			if t % 20 == 0:
				sim.apply(Cmd.put(plant, &"ice", 2))
			sim.step()
			for e: Dictionary in Fx.of_type(sim.drain_events(), Events.MACHINE_DONE):
				if e["id"] == plant:
					made += 10
			var total: float = sim.machines.fluid_amount(plant, &"water") + sim.machines.fluid_amount(lander, &"water")
			for row: Dictionary in sim.pipe_networks():
				total += float(row["amount"])
			worst = maxf(worst, absf(total - float(400 + made)))
		near(worst, 0.0, 1e-6, "seed %d: water in the world equals 400 plus what the plant made, on every tick" % seed_value)
		eq(made > 0, true, "seed %d: the plant ran" % seed_value)
		var lander_water: float = sim.machines.fluid_amount(lander, &"water")
		eq(lander_water > 400.0, not broken, "seed %d: water reaches the lander unless the last pipe is missing" % seed_value)


# --- Added in the review fix pass (orchestrator brief B, F). ---

## Bug caught: set_recipe with no pipe check, so a plant that made water switches to PFC, the PFC
## sticks in the plant and every later pipe beside the network is refused (review finding B).
func test_a_recipe_whose_port_would_mix_fluids_is_refused() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	var a: int = f["a"]
	Fx.steps(sim, 100)
	sim.drain_events()
	var before: Dictionary = sim.to_dict()
	eq(sim.apply(Cmd.set_recipe(a, &"pfc_gas"))["error"], Cmd.FLUID_MIX, "the pipes and tank hold the 20 water the plant made, and PFC would come out of the same port")
	check(sim.to_dict() == before and sim.drain_events().is_empty(), "the refusal changes nothing and raises no event")
	eq(sim.machines.recipe_of(a), &"melt_ice", "the plant keeps melting ice")
	eq(sim.check_place(&"pipe", Vector2i(34, 32), 0), &"", "and a pipe can still join the water network")


func test_a_recipe_is_refused_beside_an_empty_network_that_another_port_fixes() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var plant: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 30))
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	Fx.place(sim, &"pipe", Vector2i(34, 31))
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(35, 30))
	eq([sim.apply(Cmd.set_recipe(plant, &"pfc_gas"))["error"], sim.machines.recipe_of(plant)], [Cmd.FLUID_MIX, &""],
		"the pipes are empty but the electrolyser's in port on (34, 31) takes water")
	eq(sim.apply(Cmd.set_recipe(plant, &"melt_ice"))["ok"], true, "water out of the plant is allowed")
	sim.apply(Cmd.remove(el))
	eq(sim.apply(Cmd.set_recipe(plant, &"pfc_gas"))["ok"], true, "with the electrolyser gone and the pipes still empty, PFC is allowed")


## Bug caught: a complete blueprint that waits on fluid_mix shows its parts all delivered and gives
## the player no reason.
func test_a_complete_blueprint_held_by_a_fluid_mix_says_why() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim({"all_unlocked": true, "free_power": true})
	var gap: int = Fx.place(sim, &"pipe", Vector2i(34, 31))
	eq(sim.blueprint_view(gap), {"needed": {&"iron_plate": 1}, "delivered": {}, "blocked": &""}, "an empty pipe blueprint between nothing")
	for at: Vector2i in [Vector2i(30, 30), Vector2i(36, 30)]:
		sim.backpack.add_all({&"frame": 3, &"circuit": 6, &"iron_plate": 10})
		Fx.place(sim, &"chemical_plant", at, 0 if at.x == 30 else 2)
	sim.apply(Cmd.set_recipe(sim.entity_at(Vector2i(30, 30)), &"melt_ice"))
	sim.apply(Cmd.set_recipe(sim.entity_at(Vector2i(36, 30)), &"pfc_gas"))
	sim.backpack.add(&"iron_plate", 2)
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	var right: int = Fx.place(sim, &"pipe", Vector2i(35, 31))
	sim.backpack.add(&"iron_plate", 1)
	sim.apply(Cmd.put(gap, &"iron_plate", 1))
	eq([sim.entity(gap)["built"], sim.blueprint_view(gap)["blocked"]], [false, Cmd.FLUID_MIX],
		"with its plate in, the gap would join the water port's pipe to the PFC port's pipe, so it waits and says fluid_mix")
	sim.apply(Cmd.remove(right))
	eq([sim.entity(gap)["built"], sim.blueprint_view(gap)], [true, {}], "removing the PFC side's pipe lets it build at once")


## Bug caught: the auto-recipe path skips the pipe check that set_recipe makes.
func test_an_auto_crafter_refuses_an_input_whose_recipe_would_mix_fluids() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, {"machines": {"chemical_plant": {"recipe_mode": "auto"}}})
	var plant: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 30))
	Fx.place(sim, &"pipe", Vector2i(33, 31))
	eq(sim.machines.accepts(sim, plant, &"fluorite", true), 2, "beside an empty pipe, fluorite (pfc_gas) would be taken, 2 batches")
	sim.backpack.add(&"ice", 2)
	sim.backpack.add(&"fluorite", 1)
	sim.apply(Cmd.put(plant, &"ice", 2))
	Fx.steps(sim, 80)
	eq([sim.pipe_networks()[0]["fluid"], sim.pipe_networks()[0]["amount"], sim.machines.recipe_of(plant)], [&"water", 10.0, &""],
		"the first ice's 10 water filled the pipe on tick 40; the second cycle ended on 80 and cleared the recipe")
	eq(sim.apply(Cmd.put(plant, &"fluorite", 1))["error"], Cmd.NOT_ACCEPTED, "pfc_gas would push PFC into the water pipe, so fluorite is refused")
	eq(sim.machines.recipe_of(plant), &"", "and no recipe was set")


## Bug caught: an in port pulls whatever its network holds into the machine.
func test_an_in_port_takes_only_its_own_fluid() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var lander: int = sim.lander_id()
	var plant: int = Fx.place(sim, &"chemical_plant", Vector2i(-3, 4))
	Fx.place(sim, &"pipe", Vector2i(0, 5))
	Fx.place(sim, &"pipe", Vector2i(0, 4))
	Fx.place(sim, &"pipe", Vector2i(0, 3))
	sim.machines.set_recipe(sim, plant, &"melt_ice")
	sim.machines.fluid_insert(plant, &"water", 20.0)
	Fx.steps(sim, 3)
	eq([sim.pipe_networks()[0]["fluid"], sim.pipe_networks()[0]["amount"]], [&"water", 20.0],
		"the plant's out port (0, 5) fills the pipes with 20 water; the Sim refuses this recipe here, so Machine sets it")
	eq([sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")], [2400.0, 400.0],
		"the lander's oxygen port at (0, 3) takes no water, and its water stays 400")


func test_the_lander_takes_oxygen_and_water_by_pipe() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var lander: int = sim.lander_id()
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(-4, 4))
	for at: Vector2i in [Vector2i(-2, 4), Vector2i(-1, 4), Vector2i(0, 4), Vector2i(0, 3)]:
		Fx.place(sim, &"pipe", at)
	sim.machines.fluid_insert(el, &"water", 20.0)
	var plant: int = _plant(sim, Vector2i(5, -1), 2, &"melt_ice")
	Fx.place(sim, &"pipe", Vector2i(4, 0))
	Fx.place(sim, &"pipe", Vector2i(3, 0))
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(plant, &"ice", 2))
	Fx.steps(sim, 39)
	eq([sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")], [2400.0, 400.0], "nothing made by tick 39")
	sim.step()
	eq([sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")], [2408.0, 410.0],
		"tick 40: 8 oxygen from the electrolyser reach the south port by (0, 3), and 10 water from the plant reach the east port by (3, 0)")
	Fx.steps(sim, 40)
	eq([sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")], [2416.0, 420.0], "and the second cycles on tick 80")


## Bug caught: a pipe panel that shows its own share, another network, or nothing for an empty
## network (brief H).
func test_fluid_view_shows_the_network_of_a_pipe_or_tank() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	var net: int = f["p1"]
	eq([sim.fluid_view(f["p2"]), sim.fluid_view(f["tank"])], [{"network": net, "fluid": &"", "amount": 0.0, "capacity": 1020.0}, {"network": net, "fluid": &"", "amount": 0.0, "capacity": 1020.0}],
		"before any water: one empty network of 1,020, numbered by its lowest member, the first pipe")
	Fx.steps(sim, 40)
	eq(sim.fluid_view(f["p2"]), {"network": net, "fluid": &"water", "amount": 10.0, "capacity": 1020.0}, "the first 10 water on tick 40")
	eq([sim.fluid_view(f["a"]), sim.fluid_view(sim.lander_id())], [{}, {}], "a machine with ports is not a pipe or tank")


# --- In ports share a network's stock max-min fair (orchestrator ruling, 2026-12-13). ---

const NO_POWER: Dictionary = {"free_build": true, "all_unlocked": true}


## Pipe column x 3, z 0..8 (90 units) from the lander's water port on (3, 0). Electrolyser at
## (4, 3), in port on (3, 4); grow box at (4, 6), in port on (3, 7); a melt plant at (0, 5) pushes
## in on (3, 6). Each in port's buffer is filled to leave the room asked for. With no power nothing
## uses water. `at` moves everything but the lander's own port, and `lander` false leaves the
## column short of it.
func _share_rig(sim: Sim, rooms: Array, at: Vector2i = Vector2i.ZERO, lander: bool = true) -> Dictionary:
	for z: int in range(0 if lander else 1, 9):
		Fx.place(sim, &"pipe", at + Vector2i(3, z))
	var el: int = Fx.place(sim, &"electrolyser", at + Vector2i(4, 3))
	var grow: int = Fx.place(sim, &"grow_box", at + Vector2i(4, 6))
	var plant: int = _plant(sim, at + Vector2i(0, 5), 0, &"melt_ice")
	var ids: Array[int] = [sim.lander_id() if lander else 0, el, grow]
	for i: int in range(3):
		if ids[i] != 0:
			sim.machines.fluid_insert(ids[i], &"water", sim.machines.fluid_room(ids[i], &"water") - float(rooms[i]))
	return {"ids": ids, "plant": plant, "pipe": sim.entity_at(at + Vector2i(3, 4))}


## Puts `supply` water in the plant, steps once, and returns what each of `ids` gained, then what
## the network holds and its fluid.
func _share_step(sim: Sim, rig: Dictionary, supply: float) -> Array:
	var ids: Array[int] = rig["ids"]
	var before: Array[float] = []
	for id: int in ids:
		before.append(sim.machines.fluid_amount(id, &"water"))
	sim.machines.fluid_insert(rig["plant"], &"water", supply)
	sim.step()
	var out: Array = []
	for i: int in range(ids.size()):
		out.append(sim.machines.fluid_amount(ids[i], &"water") - before[i])
	var net: Dictionary = sim.fluid_view(rig["pipe"])
	out.append(net["amount"])
	out.append(net["fluid"])
	return out


## Bug caught: in ports pulling in ascending machine id, so the lander (id 1) takes everything and
## the electrolyser and grow box get nothing; an equal split that leaves a full port's unused share
## in the pipes; a last share that leaves a sliver, so the network keeps a fluid it does not hold.
func test_in_ports_share_the_stock_max_min_fair_at_30_100_and_300_percent_of_their_room() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var got: Array = []
	for supply: float in [4.5, 15.0, 45.0]:
		var sim: Sim = Fx.sim(NO_POWER)
		got.append(_share_step(sim, _share_rig(sim, [4.0, 10.0, 1.0]), supply))
	eq(got[0], [1.75, 1.75, 1.0, 0.0, &""], "30%: 4.5 against rooms 4, 10 and 1. The grow box's 1 is under 4.5 / 3, so it fills; the lander and the electrolyser split the other 3.5")
	eq(got[1], [4.0, 10.0, 1.0, 0.0, &""], "100%: 15 fills every room and the pipes are empty")
	eq(got[2], [4.0, 10.0, 1.0, 30.0, &"water"], "300%: 45 fills every room and 30 stay in the pipes")
	var third: Sim = Fx.sim(NO_POWER)
	var rig: Dictionary = _share_rig(third, [10.0, 10.0, 10.0])
	var row: Array = _share_step(third, rig, 1.0)
	eq(row.slice(3), [0.0, &""], "1 split three ways: the last share takes what the first two left, so the pipes end at exactly 0 and hold no fluid")
	near(float(row[0]) + float(row[1]) + float(row[2]), 1.0, 1e-12, "and the three got all of it")


## Bug caught: a port that is full keeps its share, or the shares are not worked out again each
## tick, so the others never get more once one fills.
func test_a_port_that_fills_hands_its_share_to_the_rest() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(NO_POWER)
	var rig: Dictionary = _share_rig(sim, [100.0, 100.0, 5.0])
	var got: Array = []
	for t: int in range(4):
		got.append(_share_step(sim, rig, 6.0).slice(0, 3))
	eq(got, [[2.0, 2.0, 2.0], [2.0, 2.0, 2.0], [2.5, 2.5, 1.0], [3.0, 3.0, 0.0]],
		"6 a tick: 2 each while the grow box has room; on tick 3 it takes its last 1 and the other two split 5; then they split 6")


## Bug caught: shares worked out over the in ports of every network, or one network's stock spent
## on another's ports.
func test_two_networks_share_their_own_stock_only() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(NO_POWER)
	var a: Dictionary = _share_rig(sim, [4.0, 10.0, 1.0])
	var b: Dictionary = _share_rig(sim, [0.0, 10.0, 1.0], Vector2i(30, 30), false)
	var ids: Array[int] = []
	ids.append_array(a["ids"])
	ids.append_array((b["ids"] as Array).slice(1))
	var before: Array[float] = []
	for id: int in ids:
		before.append(sim.machines.fluid_amount(id, &"water"))
	sim.machines.fluid_insert(a["plant"], &"water", 4.5)
	sim.machines.fluid_insert(b["plant"], &"water", 3.0)
	sim.step()
	var got: Array[float] = []
	for i: int in range(ids.size()):
		got.append(sim.machines.fluid_amount(ids[i], &"water") - before[i])
	eq(sim.pipe_networks().size(), 2, "two columns, two networks")
	eq(got, [1.75, 1.75, 1.0, 2.0, 1.0], "the first network splits its 4.5 as alone; the second's 3 fills its grow box's 1 and gives the electrolyser 2")


## Bug caught: a machine with two in ports on one network counted twice, so it takes two shares.
func test_a_machine_with_two_ports_on_a_network_takes_one_share() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var two: Array = [{"cell": [0, 1], "side": "w", "dir": "in"}, {"cell": [0, 0], "side": "w", "dir": "in"}]
	var sim: Sim = Fx.sim(NO_POWER, {"machines": {"grow_box": {"fluid_ports": two}}})
	var rig: Dictionary = _share_rig(sim, [50.0, 50.0, 50.0])
	eq(_share_step(sim, rig, 6.0).slice(0, 3), [2.0, 2.0, 2.0], "the grow box's ports on (3, 6) and (3, 7) are one claim: 6 splits 2, 2, 2")


## Bug caught: fluid made or lost in the share-out (a share given and not taken from the pipes, a
## sliver below 0 clamped back), more given than the pipes hold or than the ports have room for, or
## a port left short while another on its network gets more. Random columns with and without the
## lander, sometimes cut in two, sometimes with a tank, random fills and supplies, one machine
## removed on tick 30. No power, so water changes only by what the test puts in and the removal.
func test_sharing_conserves_water_and_is_max_min_fair_on_random_networks() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var wrong: Array[String] = []
	for seed_value: int in range(1, 21):
		wrong.append_array(_fair_run(seed_value))
	eq(wrong, [], "on every tick of every seed: water is conserved, each network gives min(stock, rooms), and no port with room gets less than another")


func _fair_run(seed_value: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var sim: Sim = Fx.sim(NO_POWER)
	var lander: bool = seed_value % 2 == 0
	var sx: int = 3 if lander else 40 + rng.randi_range(0, 10)
	var z0: int = 4 if lander else 20
	var slots: int = rng.randi_range(2, 6)
	var cut: int = rng.randi_range(0, slots - 2) if rng.randf() < 0.4 else -1
	for z: int in range(0 if lander else z0, z0 + 3 * slots):
		if cut >= 0 and z == z0 + 3 * cut + 2:
			continue
		Fx.place(sim, &"pipe", Vector2i(sx, z))
	if rng.randf() < 0.5:
		Fx.place(sim, &"tank", Vector2i(sx, z0 + 3 * slots))
	var sinks: Array[int] = []
	if lander:
		sinks.append(sim.lander_id())
	var plants: Array[int] = []
	for k: int in range(slots):
		var z: int = z0 + 3 * k
		var roll: float = rng.randf()
		if roll < 0.8:
			var id: int = Fx.place(sim, &"electrolyser" if roll < 0.4 else &"grow_box", Vector2i(sx + 1, z))
			sim.machines.fluid_insert(id, &"water", rng.randf() * 100.0)
			sinks.append(id)
		if rng.randf() < 0.6 or k == 0:
			plants.append(_plant(sim, Vector2i(sx - 3, z), 0, &"melt_ice"))
	var out: Array[String] = []
	if sinks.is_empty() or plants.has(0) or sinks.has(0):
		out.append("seed %d: the layout was not built" % seed_value)
		return out
	var expected: float = _water(sim, sinks, plants)
	for t: int in range(80):
		if t == 30 and sinks.size() > 1:
			var gone: int = sinks[sinks.size() - 1]
			expected -= sim.machines.fluid_amount(gone, &"water")
			if not sim.apply(Cmd.remove(gone))["ok"]:
				out.append("seed %d: the removal was refused" % seed_value)
				return out
			sinks.erase(gone)
		for p: int in plants:
			var put: float = rng.randf() * 30.0 if rng.randf() < 0.7 else 0.0
			expected += sim.machines.fluid_insert(p, &"water", put)
		var before: Dictionary = {}
		for row: Dictionary in sim.pipe_networks():
			before[row["id"]] = float(row["amount"])
		for id: int in sinks + plants:
			before[-id] = sim.machines.fluid_amount(id, &"water")
		var room: Dictionary = {}
		for s: int in sinks:
			room[s] = sim.machines.fluid_room(s, &"water")
		sim.step()
		var bad: String = _fair_problem(sim, sinks, plants, before, room)
		var total: float = _water(sim, sinks, plants)
		if bad == "" and absf(total - expected) > 1e-9:
			bad = "water %s, expected %s" % [total, expected]
		if bad != "":
			out.append("seed %d tick %d: %s" % [seed_value, sim.tick, bad])
			return out
	return out


## `before` holds each network's amount by id and each machine's water by -id, both taken just
## before the step. A network's stock this tick is its amount before plus what its plants pushed.
func _fair_problem(sim: Sim, sinks: Array[int], plants: Array[int], before: Dictionary, room: Dictionary) -> String:
	for row: Dictionary in sim.pipe_networks():
		var net: int = row["id"]
		var available: float = float(before.get(net, 0.0))
		for p: int in plants:
			if sim.pipes.network_of(p) == net:
				available += float(before[-p]) - sim.machines.fluid_amount(p, &"water")
		var claimed: float = 0.0
		var given: float = 0.0
		var most: float = 0.0
		var gains: Dictionary = {}
		for s: int in sinks:
			if sim.pipes.network_of(s) != net:
				continue
			var g: float = sim.machines.fluid_amount(s, &"water") - float(before[-s])
			gains[s] = g
			claimed += float(room[s])
			given += g
			most = maxf(most, g)
			if g < -1e-12 or g > float(room[s]) + 1e-9:
				return "machine %d gained %s with room %s" % [s, g, room[s]]
		if absf(given - minf(available, claimed)) > 1e-9:
			return "network %d gave %s of %s with %s claimed" % [net, given, available, claimed]
		if absf(float(row["amount"]) - (available - given)) > 1e-9:
			return "network %d holds %s, expected %s" % [net, row["amount"], available - given]
		for s: int in gains:
			if float(gains[s]) < float(room[s]) - 1e-9 and float(gains[s]) < most - 1e-9:
				return "machine %d got %s with room %s while another got %s" % [s, gains[s], room[s], most]
	return ""


func _water(sim: Sim, sinks: Array[int], plants: Array[int]) -> float:
	var total: float = 0.0
	for id: int in sinks + plants:
		total += sim.machines.fluid_amount(id, &"water")
	for row: Dictionary in sim.pipe_networks():
		total += float(row["amount"])
	return total


## Bug caught: a share that depends on anything a save does not keep (an order built at run time,
## a cached share), so a loaded game splits differently.
func test_sharing_after_a_load_matches_the_game_that_never_stopped() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var rig: Dictionary = _share_rig(sim, [100.0, 100.0, 5.0])
	var back: Sim = null
	var supplies: Array[float] = [6.0, 1.0, 0.7, 9.3, 2.0]
	for t: int in range(60):
		if t == 30:
			back = Sim.from_bytes(sim.to_bytes(), sim.data)
		for s: Sim in [sim, back]:
			if s != null:
				s.machines.fluid_insert(rig["plant"], &"water", supplies[t % supplies.size()])
				s.step()
	eq(back.to_bytes() == sim.to_bytes(), true, "a game loaded on tick 30 and the one that ran on are byte for byte the same on tick 60")
	check(sim.machines.fluid_amount(rig["ids"][1], &"oxygen") > 0.0, "the electrolyser ran on its share, so the run tested something")


func test_network_contents_survive_save_and_load() -> void:
	if needs([WorldGrid, Machine, PipeNet]):
		return
	var f: Dictionary = _water_line()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 60)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq(back.pipe_networks(), sim.pipe_networks(), "fluid, amount and members come back")
	Fx.steps(sim, 30)
	Fx.steps(back, 30)
	eq(back.pipe_networks(), sim.pipe_networks(), "and the second batch arrives the same")
