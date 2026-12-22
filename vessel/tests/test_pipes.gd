extends "res://tests/test_case.gd"
## Pipes, tanks, valves, drains, fluid machines and cooling (design doc 6.3, 7.2, 9.3, 15).


## The water barrel at (5,0,1), its spout facing +Z, pipes 2 m into a tank at (5,0,4).
func _barrel_to_tank(sim: VesselSim) -> Array:
	var barrel: MachineState = find(sim, &"water_barrel")
	var tank: MachineState = sim.place(&"tank", Vector3i(5, 0, 4), 0)
	var pipe: LinkState = link(sim, &"glass_pipe", barrel, 0, tank, 0)
	return [barrel, tank, pipe]


func test_barrel_fills_tank_no_faster_than_the_pipe() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _barrel_to_tank(sim)
	var tank: MachineState = parts[1]
	var pipe: LinkState = parts[2]
	check_near(pipe.length, 2.0, 0.05, "pipe runs 2 m")
	sim.run_seconds(1.0)
	check(tank.tank.amount <= 2.0 + 0.001, "at most 2 flasks in the first second, got %.2f" % tank.tank.amount)
	sim.run_seconds(9.0)
	check_near(tank.tank.amount, 18.0, 2.5, "about 2 flasks a second")
	check_eq(tank.tank.fluid, &"water", "tank holds water")
	check_near(pipe.flow, 2.0, 0.3, "pipe flow while filling")
	check(not pipe.is_still(), "a flowing pipe is not still")


func test_full_pipe_holds_still() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _barrel_to_tank(sim)
	var tank: MachineState = parts[1]
	var pipe: LinkState = parts[2]
	tank.tank.fluid = &"water"
	tank.tank.amount = 50.0
	pipe.pool.fluid = &"water"
	pipe.pool.amount = pipe.pool.capacity
	sim.run_seconds(3.0)
	check_near(tank.tank.amount, 50.0, 0.001, "full tank takes no more")
	check_near(pipe.pool.fill(), 1.0, 0.001, "pipe stays full")
	check(pipe.is_still(), "pipe into a full tank holds still")


func test_tank_refuses_a_second_fluid() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array = _barrel_to_tank(sim)
	var tank: MachineState = parts[1]
	var pipe: LinkState = parts[2]
	tank.tank.fluid = &"brine"
	tank.tank.amount = 10.0
	sim.run_seconds(5.0)
	check_eq(tank.tank.fluid, &"brine", "still brine")
	check_near(tank.tank.amount, 10.0, 0.001, "no water went in")
	check_eq(pipe.pool.fluid, &"water", "the pipe holds the water back")


func test_blocked_pipe_stalls_the_machine_pushing_into_it() -> void:
	var sim: VesselSim = new_sim()
	var dis: MachineState = sim.place(&"dissolver", Vector3i(8, 0, 5), 0)
	var tank: MachineState = sim.place(&"tank", Vector3i(12, 0, 5), 3)
	link(sim, &"copper_pipe", dis, 2, tank, 0)
	tank.tank.fluid = &"water"
	tank.tank.amount = 20.0
	dis.inputs = {&"rock_salt": 10, &"water": 10}
	dis.outputs = {&"brine": 6}
	sim.run_seconds(20.0)
	check_eq(dis.state, MachineState.State.BLOCKED_PIPE, "dissolver shows Blocked pipe")
	check_eq(tank.tank.fluid, &"water", "tank kept its water")
	check_near(tank.tank.amount, 20.0, 0.001, "nothing mixed in")
	check(int(dis.inputs.get(&"rock_salt", 0)) > 0, "inputs wait")


func test_full_output_into_an_empty_full_pipe_is_not_blocked() -> void:
	var sim: VesselSim = new_sim()
	var dis: MachineState = sim.place(&"dissolver", Vector3i(8, 0, 5), 0)
	var tank: MachineState = sim.place(&"tank", Vector3i(12, 0, 5), 3)
	link(sim, &"copper_pipe", dis, 2, tank, 0)
	tank.tank.fluid = &"brine"
	tank.tank.amount = 50.0
	dis.inputs = {&"rock_salt": 10, &"water": 10}
	dis.outputs = {&"brine": 6}
	sim.run_seconds(20.0)
	check_eq(dis.state, MachineState.State.OUTPUT_FULL, "same fluid, full tank: Output full")


func test_closed_valve_stops_flow_and_opening_resumes_it() -> void:
	var sim: VesselSim = new_sim()
	var barrel: MachineState = find(sim, &"water_barrel")
	var valve: MachineState = sim.place(&"valve", Vector3i(5, 0, 3), 0)
	var tank: MachineState = sim.place(&"tank", Vector3i(5, 0, 5), 0)
	link(sim, &"copper_pipe", barrel, 0, valve, 0)
	link(sim, &"copper_pipe", valve, 1, tank, 0)
	sim.set_valve(valve, false)
	sim.run_seconds(5.0)
	check_near(tank.tank.amount, 0.0, 0.001, "nothing past a shut valve")
	sim.set_valve(valve, true)
	sim.run_seconds(5.0)
	check(tank.tank.amount > 4.0, "flows once open, got %.2f" % tank.tank.amount)


func test_drain_destroys_two_flasks_a_second() -> void:
	var sim: VesselSim = new_sim()
	var tank: MachineState = sim.place(&"tank", Vector3i(8, 0, 4), 3)
	var drain: MachineState = sim.place(&"drain", Vector3i(5, 0, 4), 0)
	link(sim, &"copper_pipe", tank, 0, drain, 0, PackedVector3Array([Vector3(6.6, 0.9, 4.5)]))
	tank.tank.fluid = &"water"
	tank.tank.amount = 50.0
	sim.run_seconds(2.0)
	var before: float = tank.tank.amount
	sim.run_seconds(10.0)
	check_near(before - tank.tank.amount, 20.0, 1.5, "2 flasks a second go down the drain")
	check(drain.tank.amount < 0.5, "the drain holds nothing back")


func test_pipe_feeds_a_machine_input_until_its_slot_is_full() -> void:
	var sim: VesselSim = new_sim()
	var barrel: MachineState = find(sim, &"water_barrel")
	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 2)
	link(sim, &"copper_pipe", barrel, 0, dis, 1)
	sim.run_seconds(15.0)
	check_eq(int(dis.inputs.get(&"water", 0)), 10, "water fills the input slot")
	check_eq(dis.state, MachineState.State.IDLE, "no rock salt yet")


func test_dissolver_makes_two_brine_in_four_seconds() -> void:
	var sim: VesselSim = new_sim()
	var dis: MachineState = sim.place(&"dissolver", Vector3i(8, 0, 5), 0)
	dis.inputs = {&"rock_salt": 1, &"water": 2}
	sim.run_seconds(3.9)
	check(dis.outputs.is_empty(), "not before 4 s")
	sim.run_seconds(0.1)
	check_eq(int(dis.outputs.get(&"brine", 0)), 2, "2 brine")
	check(dis.inputs.is_empty(), "inputs used")


## Alembic at (6,0,5), a water tank at (3,0,5) on its cooling inlet, and its cooling outlet piped
## to a drain at (4,0,3) when drained is true.
func _alembic(sim: VesselSim, cooled: bool, drained: bool) -> MachineState:
	sim.buy_upgrade(&"high_ceiling")
	var al: MachineState = sim.place(&"alembic", Vector3i(6, 0, 5), 0)
	if cooled:
		var tank: MachineState = sim.place(&"tank", Vector3i(3, 0, 5), 1)
		tank.tank.fluid = &"water"
		tank.tank.amount = 50.0
		link(sim, &"copper_pipe", tank, 0, al, 3)
	if drained:
		var drain: MachineState = sim.place(&"drain", Vector3i(4, 0, 2), 0)
		link(sim, &"copper_pipe", al, 4, drain, 0)
	return al


func _run_hot(sim: VesselSim, al: MachineState, seconds: float) -> void:
	for i: int in roundi(seconds * VesselSim.TICK_HZ):
		al.temp = 115.0
		sim.tick()


func test_alembic_without_cooling_water_waits() -> void:
	var sim: VesselSim = new_sim()
	var al: MachineState = _alembic(sim, false, false)
	al.inputs = {&"brine": 2}
	_run_hot(sim, al, 6.0)
	check_eq(al.state, MachineState.State.NO_COOLING, "No cooling")
	check(al.outputs.is_empty(), "nothing made")
	check_eq(int(al.inputs.get(&"brine", 0)), 2, "brine kept")


func test_cooled_alembic_makes_salt_and_water() -> void:
	var sim: VesselSim = new_sim()
	var al: MachineState = _alembic(sim, true, true)
	al.inputs = {&"brine": 4}
	_run_hot(sim, al, 14.0)
	check_eq(int(al.outputs.get(&"salt", 0)), 2, "2 salt from 4 brine")
	check(al.inputs.is_empty(), "brine used")


func test_alembic_runs_only_in_its_band() -> void:
	var sim: VesselSim = new_sim()
	var al: MachineState = _alembic(sim, true, true)
	al.inputs = {&"brine": 2}
	al.temp = 90.0
	sim.tick()
	check_eq(al.state, MachineState.State.TOO_COLD, "90 C too cold")
	al.temp = 140.0
	sim.tick()
	check_eq(al.state, MachineState.State.TOO_HOT, "140 C too hot")


func test_cooling_water_with_nowhere_to_go_stops_the_still() -> void:
	var sim: VesselSim = new_sim()
	var al: MachineState = _alembic(sim, true, false)
	al.inputs = {&"brine": 10}
	_run_hot(sim, al, 12.0)
	check_eq(al.state, MachineState.State.NO_COOLING, "warm water backs up")
	var made: int = int(al.outputs.get(&"salt", 0))
	_run_hot(sim, al, 10.0)
	check_eq(int(al.outputs.get(&"salt", 0)), made, "no more salt while backed up")


func test_cooling_uses_half_a_flask_a_second() -> void:
	var sim: VesselSim = new_sim()
	var al: MachineState = _alembic(sim, true, true)
	var tank: MachineState = find(sim, &"tank")
	al.inputs = {&"brine": 10}
	_run_hot(sim, al, 3.0)
	var before: float = tank.tank.amount
	_run_hot(sim, al, 10.0)
	check_near(before - tank.tank.amount, 5.0, 0.5, "0.5 flask a second")


func test_hand_fills_a_flask_from_a_tank_and_pours_it_back() -> void:
	var sim: VesselSim = new_sim()
	var tank: MachineState = sim.place(&"tank", Vector3i(8, 0, 4), 0)
	tank.tank.fluid = &"water"
	tank.tank.amount = 3.0
	check(sim.interact(tank, 0), "fill a flask")
	check_eq(sim.hands.ids[0], &"water", "hand holds water")
	check_eq(sim.hands.counts[0], 1, "one flask")
	check_near(tank.tank.amount, 2.0, 0.001, "tank down one")
	check(sim.interact(tank, 1), "the other hand fills one too")
	check_near(tank.tank.amount, 1.0, 0.001, "tank down two")
	check(sim.interact(tank, 0), "pour back")
	check(sim.hands.is_empty(0), "hand empty")
	check_near(tank.tank.amount, 2.0, 0.001, "tank back up")


func test_flask_of_another_fluid_is_refused_by_a_tank() -> void:
	var sim: VesselSim = new_sim()
	var tank: MachineState = sim.place(&"tank", Vector3i(8, 0, 4), 0)
	tank.tank.fluid = &"brine"
	tank.tank.amount = 3.0
	sim.hands.add(0, &"water", 1)
	check(not sim.interact(tank, 0), "water refused")
	check_near(tank.tank.amount, 3.0, 0.001, "tank unchanged")


func test_crate_refuses_fluid() -> void:
	var sim: VesselSim = new_sim()
	var crate: MachineState = sim.place(&"crate", Vector3i(8, 0, 4), 0)
	sim.hands.add(0, &"water", 1)
	check(not sim.interact(crate, 0), "no water in a crate")
	check(crate.stock.is_empty(), "crate empty")


func test_water_barrel_gives_one_flask() -> void:
	var sim: VesselSim = new_sim()
	var barrel: MachineState = find(sim, &"water_barrel")
	check(sim.interact(barrel, 0), "take water")
	check_eq(sim.hands.counts[0], 1, "one flask")
	check(sim.interact(barrel, 0), "pour it back")
	check(sim.hands.is_empty(0), "hand empty")


func test_flask_poured_into_dissolver() -> void:
	var sim: VesselSim = new_sim()
	var dis: MachineState = sim.place(&"dissolver", Vector3i(8, 0, 5), 0)
	sim.hands.add(0, &"water", 1)
	check(sim.interact(dis, 0), "pour")
	check_eq(int(dis.inputs.get(&"water", 0)), 1, "one water in")
