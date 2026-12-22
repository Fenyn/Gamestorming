extends "res://tests/test_case.gd"


func test_place_pays_coin_and_fills_every_cell() -> void:
	var sim: VesselSim = new_sim()
	var before: int = sim.coin
	var m: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	check(m != null, "placed")
	check_eq(sim.coin, before - 30, "coin paid")
	for c: Vector3i in [Vector3i(6, 0, 5), Vector3i(7, 0, 5), Vector3i(6, 1, 6), Vector3i(7, 1, 6)]:
		check(sim.at(c) == m, "cell %s holds the calcinator" % str(c))
	check(sim.at(Vector3i(8, 0, 5)) == null, "2 wide, not 3")
	check(sim.at(Vector3i(6, 2, 5)) == null, "2 high, not 3")


func test_mortar_bench_is_two_deep_and_turns() -> void:
	var sim: VesselSim = new_sim()
	var m: MachineState = sim.place(&"mortar_bench", Vector3i(6, 0, 5), 0)
	check(sim.at(Vector3i(6, 0, 6)) == m and sim.at(Vector3i(7, 0, 5)) == null, "rot 0 runs along z")
	var turned: MachineState = sim.place(&"mortar_bench", Vector3i(9, 0, 5), 1)
	check(sim.at(Vector3i(10, 0, 5)) == turned and sim.at(Vector3i(9, 0, 6)) == null, "rot 1 runs along x")


func test_overlap_is_refused() -> void:
	var sim: VesselSim = new_sim()
	sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	check_eq(sim.can_place(&"firebox_1x1", Vector3i(7, 0, 6), 0), VesselSim.Fit.OCCUPIED, "inside the calcinator")
	check_eq(sim.can_place(&"calcinator", Vector3i(5, 0, 4), 0), VesselSim.Fit.OCCUPIED, "corner overlap")
	check_eq(sim.can_place(&"firebox_1x1", Vector3i(1, 0, 1), 0), VesselSim.Fit.OCCUPIED, "fixture there")


func test_floating_is_refused() -> void:
	var sim: VesselSim = new_sim()
	check_eq(sim.can_place(&"calcinator", Vector3i(6, 1, 5), 0), VesselSim.Fit.NO_SUPPORT, "nothing below")


func test_calcinator_sits_on_a_matching_firebox() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	check(pair[0] != null and pair[1] != null, "2x2 calcinator on a 2x2 firebox")


func test_wrong_size_firebox_is_refused() -> void:
	var sim: VesselSim = new_sim()
	sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	check_eq(sim.can_place(&"calcinator", Vector3i(6, 1, 5), 0), VesselSim.Fit.WRONG_FIREBOX, "1x1 under 2x2")
	sim.place(&"firebox_1x1", Vector3i(7, 0, 5), 0)
	sim.place(&"firebox_1x1", Vector3i(6, 0, 6), 0)
	sim.place(&"firebox_1x1", Vector3i(7, 0, 6), 0)
	check_eq(sim.can_place(&"calcinator", Vector3i(6, 1, 5), 0), VesselSim.Fit.WRONG_FIREBOX, "four 1x1 are not a 2x2")


func test_offset_firebox_is_refused() -> void:
	var sim: VesselSim = new_sim()
	sim.place(&"firebox_2x2", Vector3i(6, 0, 5), 0)
	sim.place(&"crate", Vector3i(8, 0, 5), 0)
	sim.place(&"crate", Vector3i(8, 0, 6), 0)
	check_eq(sim.can_place(&"calcinator", Vector3i(7, 1, 5), 0), VesselSim.Fit.WRONG_FIREBOX, "half on the firebox")


func test_every_base_cell_needs_support() -> void:
	var sim: VesselSim = new_sim()
	sim.place(&"crate", Vector3i(6, 0, 5), 0)
	check_eq(sim.can_place(&"calcinator", Vector3i(6, 1, 5), 0), VesselSim.Fit.NO_SUPPORT, "one crate under a 2x2")
	check(sim.place(&"crate", Vector3i(6, 1, 5), 0) != null, "1x1 on a crate is fine")


func test_out_of_bounds_is_refused() -> void:
	var sim: VesselSim = new_sim()
	check_eq(sim.can_place(&"firebox_1x1", Vector3i(-1, 0, 5), 0), VesselSim.Fit.OUT_OF_BOUNDS, "x < 0")
	check_eq(sim.can_place(&"firebox_1x1", Vector3i(16, 0, 5), 0), VesselSim.Fit.OUT_OF_BOUNDS, "x = size")
	check_eq(sim.can_place(&"calcinator", Vector3i(15, 0, 10), 0), VesselSim.Fit.OUT_OF_BOUNDS, "second column past the wall")
	check_eq(sim.can_place(&"calcinator", Vector3i(6, 2, 5), 0), VesselSim.Fit.OUT_OF_BOUNDS, "through the ceiling")


func test_price_beyond_coin_is_refused() -> void:
	var sim: VesselSim = new_sim()
	sim.coin = 100
	for i: int in 3:
		check(sim.place(&"calcinator", Vector3i(i * 2, 0, 6), 0) != null, "calcinator %d" % i)
	check_eq(sim.coin, 10, "10 coin left")
	check_eq(sim.can_place(&"firebox_1x1", Vector3i(8, 0, 6), 0), VesselSim.Fit.CANT_AFFORD, "firebox costs 15")
	check(sim.place(&"firebox_1x1", Vector3i(8, 0, 6), 0) == null, "place returns null")
	check_eq(sim.coin, 10, "failed place costs nothing")


func test_remove_refunds_in_full() -> void:
	var sim: VesselSim = new_sim()
	var before: int = sim.coin
	var fixtures: int = sim.machines.size()
	sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	check(sim.remove(Vector3i(7, 1, 6)), "removed from any of its cells")
	check_eq(sim.coin, before, "full refund")
	check(sim.at(Vector3i(6, 0, 5)) == null and sim.at(Vector3i(7, 1, 6)) == null, "cells empty")
	check_eq(sim.machines.size(), fixtures, "only fixtures left, no empty crate")


func test_remove_drops_contents_as_a_crate() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.inputs[&"herb"] = 3
	calc.outputs[&"plant_ash"] = 2
	sim.remove(Vector3i(6, 0, 5))
	var crate: MachineState = sim.at(Vector3i(6, 0, 5))
	check(crate != null and crate.def.id == &"crate", "crate where it stood")
	check_eq(crate.stock, {&"herb": 3, &"plant_ash": 2}, "contents moved")
	check_eq(crate.paid, 0, "dropped crate cost nothing")
	sim.cycle_crate(crate, 0)
	sim.interact(crate, 0)
	sim.interact(crate, 1)
	check(crate.stock.is_empty(), "emptied by hand")
	var coin: int = sim.coin
	check(sim.remove(Vector3i(6, 0, 5)), "empty crate removed")
	check_eq(sim.coin, coin, "no refund for a dropped crate")


func test_firebox_drops_its_wood() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 4
	sim.remove(Vector3i(6, 0, 5))
	check_eq(sim.at(Vector3i(6, 0, 5)).stock, {&"wood": 4}, "wood in the crate")


func test_dropped_crate_lands_on_a_supported_cell() -> void:
	var sim: VesselSim = new_sim()
	calcinator_on_firebox(sim, 6, 5)
	var calc: MachineState = sim.at(Vector3i(6, 1, 5))
	calc.inputs[&"herb"] = 2
	sim.remove(Vector3i(6, 1, 5))
	check(sim.at(Vector3i(6, 1, 5)) != null and sim.at(Vector3i(6, 1, 5)).def.id == &"crate", "crate on the firebox")


func test_full_crate_cannot_be_removed() -> void:
	var sim: VesselSim = new_sim()
	var crate: MachineState = sim.place(&"crate", Vector3i(6, 0, 5), 0)
	crate.stock[&"herb"] = 1
	check_eq(sim.can_remove(Vector3i(6, 0, 5)), VesselSim.Fit.NOT_EMPTY, "not empty")


func test_cannot_remove_from_under_a_machine() -> void:
	var sim: VesselSim = new_sim()
	calcinator_on_firebox(sim, 6, 5)
	check_eq(sim.can_remove(Vector3i(6, 0, 5)), VesselSim.Fit.HOLDS_UP, "firebox under calcinator")
	check(not sim.remove(Vector3i(6, 0, 5)), "remove refused")
	check(sim.remove(Vector3i(6, 1, 5)), "top comes off")
	check(sim.remove(Vector3i(6, 0, 5)), "then the firebox")


func test_fixtures_cannot_be_removed() -> void:
	var sim: VesselSim = new_sim()
	check_eq(sim.can_remove(Vector3i(1, 0, 1)), VesselSim.Fit.NOT_PLACEABLE, "herb basket")
	check_eq(sim.can_remove(Vector3i(6, 0, 6)), VesselSim.Fit.NOTHING_THERE, "empty cell")
	check_eq(sim.can_place(&"wood_pile", Vector3i(6, 0, 6), 0), VesselSim.Fit.NOT_PLACEABLE, "wood pile not buildable")


func test_rotation_is_stored_in_quarter_turns() -> void:
	var sim: VesselSim = new_sim()
	var m: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 7)
	check_eq(m.rot, 3, "7 quarter turns -> 3")
