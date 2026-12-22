extends "res://tests/test_case.gd"


func test_calcinator_at_500_makes_one_ash_in_4_seconds() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	var fb: MachineState = pair[0]
	var calc: MachineState = pair[1]
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 71)
	calc.temp = 500.0
	calc.inputs[&"herb"] = 2
	for i: int in 39:
		sim.tick()
	check_eq(int(calc.outputs.get(&"plant_ash", 0)), 0, "no ash before 4 s")
	check_eq(int(calc.inputs.get(&"herb", 0)), 2, "herb kept before 4 s")
	sim.tick()
	check_eq(int(calc.outputs.get(&"plant_ash", 0)), 1, "one ash at 4 s")
	check_eq(int(calc.inputs.get(&"herb", 0)), 0, "two herb used")
	check(calc.temp >= 400.0 and calc.temp <= 700.0, "stayed in band, temp %.1f" % calc.temp)


func test_vessel_with_no_fuel_cools_to_room() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	var calc: MachineState = pair[1]
	calc.temp = 500.0
	sim.run_seconds(30.0)
	var want: float = 18.0 + 482.0 * pow(1.0 - 0.1 / 30.0, 300.0)
	check_near(calc.temp, want, 0.01, "after one lag")
	sim.run_seconds(600.0)
	check_near(calc.temp, 18.0, 0.01, "after 630 s")


func test_matching_firebox_heats_a_2x2_vessel() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	var fb: MachineState = pair[0]
	var calc: MachineState = pair[1]
	check(calc != null, "calcinator on a 2x2 firebox")
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 100)
	sim.tick()
	check_near(sim.target_temp(calc), 700.0, 0.001, "target from the matching firebox")


func test_1x1_vessel_ignores_a_2x2_firebox_target() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(6, 0, 5), 0)
	var def: MachineDef = MachineDef.new()
	def.kind = MachineDef.Kind.VESSEL
	var fire: MachineDef.Kind = MachineDef.Kind.FIREBOX
	check_eq(sim._matching_under(def, Vector3i(6, 1, 5), 0, fire), null, "size must match")
	def.footprint = Vector3i(2, 2, 2)
	check(sim._matching_under(def, Vector3i(6, 1, 5), 0, fire) == fb, "2x2 matches")
	check_eq(sim._matching_under(def, Vector3i(7, 1, 5), 0, fire), null, "offset by one does not match")


func test_firebox_beside_does_not_heat() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(5, 0, 5), 0)
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 100)
	sim.run_seconds(10.0)
	check_near(calc.temp, 18.0, 0.001, "beside is not under")


func test_vessel_on_floor_cools_to_room() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(8, 0, 5), 0)
	calc.temp = 650.0
	sim.run_seconds(600.0)
	check_near(calc.temp, 18.0, 0.01, "no firebox below")


func test_full_damper_climbs_toward_700() -> void:
	var sim: VesselSim = new_sim()
	var pair: Array[MachineState] = calcinator_on_firebox(sim, 6, 5)
	var fb: MachineState = pair[0]
	var calc: MachineState = pair[1]
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 100)
	var last: float = calc.temp
	var rising: bool = true
	for i: int in 300:
		sim.tick()
		if calc.temp <= last:
			rising = false
		last = calc.temp
	check(rising, "temperature rises every tick")
	var want: float = 700.0 - 682.0 * pow(1.0 - 0.1 / 30.0, 300.0)
	check_near(calc.temp, want, 0.01, "after 30 s at full damper")
	check(calc.temp > 400.0, "in band after 30 s")


func test_fire_temperature_follows_damper() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 5
	sim.set_damper(fb, 50)
	sim.tick()
	check_near(fb.fire_temp, 18.0 + 682.0 * 0.5, 0.001, "damper 50%")
	sim.set_damper(fb, 100)
	sim.tick()
	check_near(fb.fire_temp, 700.0, 0.001, "damper 100%")
	sim.set_damper(fb, 150)
	check_eq(fb.damper_pct, 100, "damper clamps at 100")


func test_one_wood_burns_20_seconds_at_full_damper() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 1
	sim.set_damper(fb, 100)
	check_eq(_burning_ticks(sim, fb), 200, "ticks burning")
	check_eq(fb.fuel_count, 0, "wood used")
	check_eq(fb.state, MachineState.State.OUT, "out after")
	check_near(fb.fire_temp, 18.0, 0.001, "out means room temp")


func test_half_damper_burns_twice_as_long() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 1
	sim.set_damper(fb, 50)
	check_eq(_burning_ticks(sim, fb), 400, "ticks burning")


func test_second_wood_follows_without_a_gap() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 2
	sim.set_damper(fb, 100)
	check_eq(_burning_ticks(sim, fb), 400, "two wood back to back")


func test_closed_damper_does_not_light_wood() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 3
	sim.set_damper(fb, 0)
	sim.run_seconds(60.0)
	check_eq(fb.fuel_count, 3, "wood kept")
	check_eq(fb.state, MachineState.State.OUT, "not burning")


func _burning_ticks(sim: VesselSim, fb: MachineState) -> int:
	var n: int = 0
	for i: int in 2000:
		sim.tick()
		if fb.state == MachineState.State.BURNING:
			n += 1
	return n
