extends "res://tests/support/test_case.gd"
## Golden scenarios for core/world_grid.gd (wave 1, engineer A) and hand mining through it. Map:
## tests/fixtures/data/map.json. Build disc r 90 round (0, 0) at height 0, pad r 20 round (200, 0)
## at height 6, pond r 18 round (-5, 62) at height -2, no-build r 4 round (-40, -40), iron ore on
## x 10..13 z 0..3, copper on z 10..13, ice on x -20..-17 z 20..23. A cell counts when its centre
## (x + 0.5, z + 0.5) is inside.

const Fx = preload("res://tests/support/fixtures.gd")


func test_area_at_follows_disc_edges_and_pond_and_no_build_priority() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(89, 0), Vector2i(90, 0), Vector2i(-5, 62), Vector2i(-40, -40), Vector2i(-40, -45), Vector2i(200, 0), Vector2i(150, 0)]
	eq(cells.map(func(c: Vector2i) -> StringName: return sim.world.area_at(c)),
		[&"build", &"build", &"", &"pond", &"", &"build", &"build", &""],
		"centre 89.5 is inside r 90 and 90.5 is not; the pond and the no-build patch override the crater floor")


func test_height_comes_from_the_disc_holding_the_cell() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq([sim.world.height_at(Vector2i(0, 0)), sim.world.height_at(Vector2i(200, 0)), sim.world.height_at(Vector2i(-5, 62)), sim.world.height_at(Vector2i(500, 500))],
		[0.0, 6.0, -2.0, 0.0], "crater floor 0, pad 6, pond -2, nowhere 0")


func test_deposits_are_the_blocks_round_their_centres() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var cells: Array[Vector2i] = [Vector2i(10, 0), Vector2i(13, 3), Vector2i(14, 0), Vector2i(9, 0), Vector2i(13, 13), Vector2i(-20, 20), Vector2i(-17, 23), Vector2i(-16, 23)]
	eq(cells.map(func(c: Vector2i) -> StringName: return sim.world.deposit_at(c)),
		[&"iron_ore", &"iron_ore", &"", &"", &"copper_ore", &"ice", &"ice", &""], "4x4 blocks: iron x 10..13, ice x -20..-17")


## Bug caught: the Sim pass-throughs the views use reading another cell, another map layer, or
## losing a deposit under a placed machine.
func test_sim_deposit_at_and_height_at_match_the_world() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"drill", Vector2i(10, 0))
	var cells: Array[Vector2i] = [Vector2i(10, 0), Vector2i(14, 0), Vector2i(-17, 23), Vector2i(200, 0), Vector2i(-5, 62), Vector2i(500, 500)]
	eq(cells.map(func(c: Vector2i) -> StringName: return sim.deposit_at(c)),
		[&"iron_ore", &"", &"ice", &"", &"", &""], "iron under the drill, nothing beside it, ice at x -17")
	eq(cells.map(func(c: Vector2i) -> float: return sim.height_at(c)),
		[0.0, 0.0, 0.0, 6.0, -2.0, 0.0], "crater floor 0, pad 6, pond -2, off the map 0")


func test_check_place_refuses_outside_then_blocked_then_no_deposit() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"crate", Vector2i(5, 5))
	var rows: Array = [
		[&"crate", Vector2i(95, 0), Cmd.OUTSIDE_AREA],
		[&"smelter", Vector2i(89, 0), Cmd.OUTSIDE_AREA],
		[&"smelter", Vector2i(-41, -41), Cmd.OUTSIDE_AREA],
		[&"water_pump", Vector2i(20, 20), Cmd.OUTSIDE_AREA],
		[&"crate", Vector2i(0, 0), Cmd.BLOCKED],
		[&"smelter", Vector2i(4, 4), Cmd.BLOCKED],
		[&"drill", Vector2i(20, 20), Cmd.NEEDS_DEPOSIT],
		[&"drill", Vector2i(95, 0), Cmd.OUTSIDE_AREA],
		[&"drill", Vector2i(13, 3), Cmd.NO_ERROR],
		[&"drill", Vector2i(9, -1), Cmd.NO_ERROR],
		[&"smelter", Vector2i(11, 1), Cmd.NO_ERROR],
		[&"crate", Vector2i(3, 0), Cmd.NO_ERROR],
	]
	var got: Array = rows.map(func(r: Array) -> StringName: return sim.world.check_place(sim.data.machine(r[0]), r[1], 0))
	eq(got, rows.map(func(r: Array) -> StringName: return r[2]),
		"past the rim, half past the rim, on the no-build patch, a pump off the pond, the lander, the crate, a drill on bare ground, then four legal spots")


func test_a_pump_fits_only_in_the_pond() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq(sim.world.check_place(sim.data.machine(&"water_pump"), Vector2i(-5, 62), 0), Cmd.NO_ERROR, "a pump in the pond")
	eq(sim.world.check_place(sim.data.machine(&"crate"), Vector2i(-5, 62), 0), Cmd.OUTSIDE_AREA, "a crate in the pond")


func test_occupy_and_vacate_track_every_footprint_cell() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var id: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	eq(sim.world.cells_of(id), [Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6), Vector2i(6, 6)], "a 2x2 at (5, 5) in reading order")
	eq([sim.entity_at(Vector2i(6, 6)), sim.entity_at(Vector2i(7, 6)), sim.entity_at(Vector2i(2, 2))], [id, 0, 1], "its far corner is held, the next cell is free, the lander holds (2, 2)")
	sim.apply(Cmd.remove(id))
	eq([sim.entity_at(Vector2i(5, 5)), sim.world.cells_of(id)], [0, []], "removal frees the cells")


func test_rotating_in_place_ignores_the_machines_own_cells() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var id: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	eq(sim.apply(Cmd.rotate(id))["ok"], true, "a 2x2 turned in place overlaps only itself")


func test_a_drill_mines_the_first_deposit_cell_in_reading_order() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq([sim.world.deposit_under(sim.data.machine(&"drill"), Vector2i(9, -1), 0), sim.world.deposit_under(sim.data.machine(&"drill"), Vector2i(20, 20), 0)],
		[&"iron_ore", &""], "a drill with one corner on iron mines iron; one on bare ground mines nothing")


func test_hand_mining_adds_one_item_every_second() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq(sim.apply(Cmd.mine(Vector2i(10, 0)))["ok"], true, "iron at (10, 0) can be mined")
	Fx.steps(sim, 19)
	eq(sim.backpack.count(&"iron_ore"), 0, "nothing after 19 ticks")
	sim.step()
	eq(sim.backpack.count(&"iron_ore"), 1, "one ore on tick 20")
	Fx.steps(sim, 40)
	eq(sim.backpack.count(&"iron_ore"), 3, "three by tick 60")
	var mined: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.MINED)
	eq([mined.size(), mined[0]["item"], mined[0]["cell"]], [3, &"iron_ore", Vector2i(10, 0)], "one mined event an ore")


func test_hand_mining_refuses_bare_ground_and_stops_when_the_backpack_fills() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq(sim.apply(Cmd.mine(Vector2i(20, 20)))["error"], Cmd.NO_DEPOSIT, "no deposit at (20, 20)")
	sim.backpack.add(&"copper_plate", 1150)
	sim.backpack.add(&"iron_ore", 49)
	sim.apply(Cmd.mine(Vector2i(10, 0)))
	Fx.steps(sim, 20)
	eq(sim.backpack.count(&"iron_ore"), 50, "the last free stack space takes one ore")
	var stopped: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.MINING_STOPPED)
	eq([stopped.size(), stopped[0]["reason"] if stopped.size() > 0 else &"", sim.mining()], [1, Cmd.BACKPACK_FULL, {}], "then mining stops with reason backpack_full")
	eq(sim.apply(Cmd.mine(Vector2i(10, 0)))["error"], Cmd.BACKPACK_FULL, "and cannot start again")


func test_mine_stop_ends_mining_with_reason_command() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	sim.apply(Cmd.mine(Vector2i(10, 0)))
	Fx.steps(sim, 10)
	sim.apply(Cmd.mine_stop())
	Fx.steps(sim, 30)
	eq(sim.backpack.count(&"iron_ore"), 0, "stopped at half a second, no ore")
	eq(Fx.of_type(sim.drain_events(), Events.MINING_STOPPED)[0]["reason"], &"command", "reason command")


# --- added by the module owner ----------------------------------------------------------------

## Every fixture machine is square, so only a 2x1 shows whether rotation checks the turned footprint.
func test_rotation_checks_the_turned_footprint() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, {"machines": {"crate": {"size": [2, 1]}}})
	var a: int = Fx.place(sim, &"crate", Vector2i(5, 5))
	var b: int = Fx.place(sim, &"crate", Vector2i(5, 6))
	eq(sim.apply(Cmd.rotate(a))["error"], Cmd.BLOCKED, "a 2x1 at (5, 5) turned once covers (5, 5) and (5, 6), where crate b stands")
	sim.apply(Cmd.remove(b))
	eq([sim.apply(Cmd.rotate(a))["ok"], sim.world.cells_of(a), sim.entity_at(Vector2i(6, 5))], [true, [Vector2i(5, 5), Vector2i(5, 6)], 0],
		"with b gone it turns onto (5, 5) and (5, 6) and lets (6, 5) go")


func test_a_drill_over_two_deposits_mines_the_first_in_reading_order() -> void:
	if needs([WorldGrid, Machine]):
		return
	var copper_beside_iron: Dictionary = {"map": {"deposits": [
		{"item": "iron_ore", "centre": [12, 2], "size": [4, 4]},
		{"item": "copper_ore", "centre": [16, 0], "size": [4, 4]},
	]}}
	var sim: Sim = Fx.sim(Fx.FREE, copper_beside_iron)
	var drill: int = Fx.place(sim, &"drill", Vector2i(13, -1))
	Fx.steps(sim, 40)
	eq(sim.machines.output_inventory(drill).counts(), {&"copper_ore": 1},
		"copper covers x 14..17 z -2..1; the drill's cells read (13, -1) bare, (14, -1) copper, (13, 0) iron, so it mines copper even though iron is listed first")


func test_a_drill_on_the_lander_is_blocked_before_it_lacks_a_deposit() -> void:
	if needs([WorldGrid]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	eq(sim.world.check_place(sim.data.machine(&"drill"), Vector2i(0, 0), 0), Cmd.BLOCKED, "the lander holds (0, 0) and there is no ore there; blocked is checked first")
