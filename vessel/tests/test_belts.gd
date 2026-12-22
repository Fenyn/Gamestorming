extends "res://tests/test_case.gd"
## Belts, and the placement rules shared by belts and pipes (design doc 6.2, 6.3).


## The rock salt sack at (7,0,1), its spout facing +Z, belts 3 m into a crate at (7,0,5).
func _sack_to_crate(sim: VesselSim) -> Array:
	var sack: MachineState = find(sim, &"salt_sack")
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	var belt: LinkState = link(sim, &"wooden_belt", sack, 0, crate, 0)
	return [sack, crate, belt]


func test_belt_carries_one_item_a_second() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _sack_to_crate(sim)
	var crate: MachineState = parts[1]
	sim.run_seconds(12.0)
	var before: int = int(crate.stock.get(&"rock_salt", 0))
	check(before > 0, "salt arrived")
	sim.run_seconds(10.0)
	check_near(float(int(crate.stock.get(&"rock_salt", 0)) - before), 10.0, 1.0, "1 a second")


func test_belt_waits_when_the_far_end_is_full() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _sack_to_crate(sim)
	var crate: MachineState = parts[1]
	var belt: LinkState = parts[2]
	crate.stock = {&"herb": 49}
	sim.run_seconds(30.0)
	check_eq(VesselSim.crate_total(crate), 50, "crate filled to 50")
	check(belt.stalled, "belt stalled")
	check_eq(belt.item_ids.size(), floori(belt.length / belt.def.spacing) + 1, "belt packed full")
	for i: int in range(1, belt.item_ids.size()):
		check(belt.item_pos[i - 1] - belt.item_pos[i] >= belt.def.spacing - 0.001, "items keep spacing")
	check_near(belt.item_pos[0], belt.length, 0.001, "front item waits at the end")


func test_belt_picked_from_the_input_end_runs_the_right_way() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	var belt: LinkState = link(sim, &"wooden_belt", crate, 0, sack, 0)
	check(belt != null and belt.a == sack and belt.b == crate, "runs from the sack to the crate")


func test_belt_between_two_outputs_is_refused() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	check_eq(sim.can_link(&"wooden_belt", sack, 0, crate, 1), VesselSim.Fit.WRONG_WAY, "out to out")


func test_belt_on_a_pipe_port_is_refused() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var tank: MachineState = sim.place(&"tank", Vector3i(12, 0, 1), 3)
	check_eq(sim.can_link(&"wooden_belt", sack, 0, tank, 0), VesselSim.Fit.WRONG_PORT, "belt to pipe port")
	var barrel: MachineState = find(sim, &"water_barrel")
	check_eq(sim.can_link(&"copper_pipe", barrel, 0, sack, 0), VesselSim.Fit.WRONG_PORT, "pipe to belt port")


func test_steep_belt_refused_but_steep_pipe_fits() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var calc: MachineState = sim.place(&"calcinator", Vector3i(8, 0, 3), 1)
	check_eq(sim.can_link(&"wooden_belt", sack, 0, calc, 0), VesselSim.Fit.TOO_STEEP, "belt over 30 degrees")
	var barrel: MachineState = find(sim, &"water_barrel")
	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 2)
	var plan: Dictionary = sim.plan_link(&"copper_pipe", barrel, 0, dis, 1)
	check_eq(plan["fit"], VesselSim.Fit.OK, "pipe climbs to the dissolver")
	check(LinkPath.max_slope(plan["curve"] as Curve3D) > 30.0, "and it is steeper than a belt may be")


func test_tight_bend_refused() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	var hairpin: PackedVector3Array = PackedVector3Array([Vector3(7.5, 0.4, 3.0), Vector3(9.0, 0.4, 3.1), Vector3(7.5, 0.4, 3.2)])
	check_eq(sim.can_link(&"wooden_belt", sack, 0, crate, 0, hairpin), VesselSim.Fit.TOO_TIGHT, "hairpin")


func test_a_port_takes_one_link() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _sack_to_crate(sim)
	var crate: MachineState = parts[1]
	var other: MachineState = sim.place(&"crate", Vector3i(12, 0, 5), 0)
	check_eq(sim.can_link(&"wooden_belt", other, 1, crate, 0), VesselSim.Fit.PORT_TAKEN, "input taken")


func test_link_costs_coin_by_the_metre_and_refunds_in_full() -> void:
	var sim: VesselSim = new_sim()
	var before: int = sim.coin
	var parts: Array = _sack_to_crate(sim)
	var crate: MachineState = parts[1]
	var belt: LinkState = parts[2]
	check_eq(belt.paid, ceili(belt.length) * belt.def.price_per_m, "price by started metre")
	check_eq(sim.coin, before - crate.paid - belt.paid, "paid")
	check(sim.remove_link(belt), "removed")
	check_eq(sim.coin, before - crate.paid, "refunded")
	check(sim.logistics.links.is_empty(), "gone")
	check(sim.can_link(&"wooden_belt", find(sim, &"salt_sack"), 0, crate, 0) == VesselSim.Fit.OK, "ports free again")


func test_link_too_dear_is_refused() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	sim.coin = 2
	check_eq(sim.can_link(&"wooden_belt", sack, 0, crate, 0), VesselSim.Fit.CANT_AFFORD, "3 m of belt costs 3")


func test_machine_cannot_go_where_a_belt_runs() -> void:
	var sim: VesselSim = new_sim()
	_sack_to_crate(sim)
	check_eq(sim.can_place(&"crate", Vector3i(7, 0, 3), 0), VesselSim.Fit.OCCUPIED, "belt in the way")
	check_eq(sim.can_place(&"crate", Vector3i(10, 0, 3), 0), VesselSim.Fit.OK, "beside it is fine")


func test_belt_through_a_machine_refused() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	sim.place(&"crate", Vector3i(7, 0, 3), 0)
	var crate: MachineState = sim.place(&"crate", Vector3i(7, 0, 5), 1)
	check_eq(sim.can_link(&"wooden_belt", sack, 0, crate, 0), VesselSim.Fit.BLOCKED, "crate in the way")


func test_removing_a_machine_removes_its_links_and_keeps_their_items() -> void:
	var sim: VesselSim = new_sim()
	var before: int = sim.coin
	var parts: Array = _sack_to_crate(sim)
	var crate: MachineState = parts[1]
	var belt: LinkState = parts[2]
	sim.run_seconds(3.0)
	var on_belt: int = belt.item_ids.size()
	check(on_belt > 0, "items on the belt")
	check(sim.remove(crate.cell), "crate removed")
	check(sim.logistics.links.is_empty(), "belt went with it")
	check_eq(sim.coin, before, "both refunded")
	var dropped: MachineState = sim.at(Vector3i(7, 0, 5))
	check(dropped != null and int(dropped.stock.get(&"rock_salt", 0)) == on_belt, "belt items dropped in a crate")


func test_belts_join_on_a_support_post() -> void:
	var sim: VesselSim = new_sim()
	var sack: MachineState = find(sim, &"salt_sack")
	var post: MachineState = sim.place(&"support_post", Vector3i(7, 0, 4), 0)
	var crate: MachineState = sim.place(&"crate", Vector3i(10, 0, 6), 0)
	link(sim, &"wooden_belt", sack, 0, post, 0)
	link(sim, &"wooden_belt", post, 0, crate, 0)
	var other: MachineState = sim.place(&"crate", Vector3i(4, 0, 4), 0)
	check_eq(sim.can_link(&"wooden_belt", other, 1, post, 0), VesselSim.Fit.PORT_TAKEN, "one belt arrives")
	sim.run_seconds(20.0)
	check(int(crate.stock.get(&"rock_salt", 0)) >= 5, "salt crossed the post")


func test_belt_feeds_wood_into_a_firebox() -> void:
	var sim: VesselSim = new_sim()
	var pile: MachineState = find(sim, &"wood_pile")
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(3, 0, 4), 1)
	link(sim, &"wooden_belt", pile, 0, fb, 0)
	sim.run_seconds(15.0)
	check(fb.fuel_count > 0 and fb.fuel == &"wood", "wood arrived as fuel")


func test_belt_takes_a_machine_solid_output_and_leaves_fluids() -> void:
	var sim: VesselSim = new_sim()
	sim.buy_upgrade(&"high_ceiling")
	var al: MachineState = sim.place(&"alembic", Vector3i(6, 0, 5), 0)
	var crate: MachineState = sim.place(&"crate", Vector3i(11, 0, 7), 0)
	link(sim, &"wooden_belt", al, 2, crate, 0)
	al.outputs = {&"salt": 2, &"water": 2}
	sim.run_seconds(15.0)
	check_eq(int(crate.stock.get(&"salt", 0)), 2, "salt out by belt")
	check_eq(int(al.outputs.get(&"water", 0)), 2, "water stays for the pipe")
