extends "res://tests/test_case.gd"


func test_cold_calcinator_stalls_and_keeps_herb() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.inputs[&"herb"] = 2
	sim.run_seconds(10.0)
	check_eq(calc.state, MachineState.State.TOO_COLD, "state")
	check_eq(int(calc.inputs.get(&"herb", 0)), 2, "herb kept")
	check(calc.outputs.is_empty(), "no output")


func test_too_hot_stalls_and_keeps_herb() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.inputs[&"herb"] = 2
	calc.temp = 900.0
	sim.run_seconds(1.0)
	check_eq(calc.state, MachineState.State.TOO_HOT, "state")
	check_eq(int(calc.inputs.get(&"herb", 0)), 2, "herb kept")
	check_eq(calc.progress_ticks, 0, "no progress")


func test_progress_survives_a_stall() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	var fb: MachineState = pair[0]
	var calc: MachineState = pair[1]
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 71)
	calc.temp = 500.0
	calc.inputs[&"herb"] = 2
	sim.run_seconds(2.0)
	check_eq(calc.progress_ticks, 20, "half done")
	calc.temp = 300.0
	sim.tick()
	check_eq(calc.state, MachineState.State.TOO_COLD, "stalled")
	check_eq(calc.progress_ticks, 20, "progress kept while stalled")
	calc.temp = 500.0
	sim.run_seconds(2.0)
	check_eq(int(calc.outputs.get(&"plant_ash", 0)), 1, "finished after reheating")


func test_full_output_stalls() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.temp = 500.0
	calc.inputs[&"herb"] = 2
	calc.outputs[&"plant_ash"] = 10
	sim.tick()
	check_eq(calc.state, MachineState.State.OUTPUT_FULL, "state")
	check_eq(int(calc.inputs.get(&"herb", 0)), 2, "herb kept")


func test_one_herb_is_not_enough() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.temp = 500.0
	calc.inputs[&"herb"] = 1
	sim.run_seconds(10.0)
	check_eq(calc.state, MachineState.State.IDLE, "idle")
	check(calc.outputs.is_empty(), "no output")


func test_mortar_grinds_one_herb_per_4_turns() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(6, 0, 5), 0)
	mortar.inputs[&"herb"] = 3
	check_eq(sim.turn(mortar, 3.9), 0, "nothing before 4 turns")
	check(mortar.outputs.is_empty(), "no output yet")
	check_eq(sim.turn(mortar, 0.1), 1, "one batch at 4 turns")
	check_eq(int(mortar.outputs.get(&"crushed_herb", 0)), 1, "one crushed herb")
	check_eq(int(mortar.inputs.get(&"herb", 0)), 2, "one herb used")


func test_mortar_turns_carry_over_and_stop_when_out_of_herb() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(6, 0, 5), 0)
	mortar.inputs[&"herb"] = 2
	check_eq(sim.turn(mortar, 9.0), 2, "two herbs in 9 turns")
	check(not mortar.inputs.has(&"herb"), "bowl empty")
	check_eq(mortar.work, 0.0, "spare turn not banked without herb")
	mortar.inputs[&"herb"] = 1
	check_eq(sim.turn(mortar, 3.0), 0, "a new herb needs its own 4 turns")


func test_mortar_keeps_progress_when_left_and_time_does_nothing() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(6, 0, 5), 0)
	mortar.inputs[&"herb"] = 1
	sim.turn(mortar, 2.5)
	sim.run_seconds(30.0)
	check_eq(mortar.state, MachineState.State.READY, "ready, nobody working it")
	check(mortar.outputs.is_empty(), "time alone grinds nothing")
	check_eq(mortar.work, 2.5, "progress kept")
	check_eq(sim.turn(mortar, 1.5), 1, "finishes from where it stopped")


func test_mortar_stops_turning_when_tray_full() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(6, 0, 5), 0)
	mortar.inputs[&"herb"] = 2
	mortar.outputs[&"crushed_herb"] = 10
	check_eq(sim.turn(mortar, 8.0), 0, "full tray, no batch")
	check_eq(int(mortar.inputs[&"herb"]), 2, "herb kept")
	sim.tick()
	check_eq(mortar.state, MachineState.State.OUTPUT_FULL, "shows output full")


func test_turning_a_timed_machine_does_nothing() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.inputs[&"herb"] = 2
	calc.temp = 500.0
	check_eq(sim.turn(calc, 50.0), 0, "calcinator ignores turns")
	check(calc.outputs.is_empty(), "no ash")
