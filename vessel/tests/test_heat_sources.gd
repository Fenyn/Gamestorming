extends "res://tests/test_case.gd"
## Charcoal, the spirit lamp, the water bath and the bellows (design doc 9.2).


func test_charcoal_burns_hotter_and_twice_as_long() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(6, 0, 5), 0)
	fb.fuel = &"charcoal"
	fb.fuel_count = 1
	sim.set_damper(fb, 100)
	sim.tick()
	check_near(fb.fire_temp, 950.0, 0.001, "950 C at full damper")
	sim.run_seconds(39.8)
	check_eq(fb.state, MachineState.State.BURNING, "still burning near 40 s")
	sim.run_seconds(0.3)
	check_eq(fb.state, MachineState.State.OUT, "out after 40 s")


func test_spirit_lamp_burns_a_twentieth_flask_a_second_at_full_damper() -> void:
	var sim: VesselSim = new_sim()
	var lamp: MachineState = sim.place(&"spirit_lamp_2x2", Vector3i(6, 0, 5), 0)
	lamp.tank.add(&"spirit_of_wine", 1.0)
	sim.set_damper(lamp, 100)
	sim.tick()
	check_near(lamp.fire_temp, 150.0, 0.001, "150 C at full damper")
	sim.run_seconds(9.9)
	check_near(lamp.tank.amount, 0.5, 0.001, "half a flask in 10 s")
	sim.set_damper(lamp, 50)
	sim.tick()
	check_near(lamp.fire_temp, 18.0 + 132.0 * 0.5, 0.001, "damper sets the flame")
	sim.run_seconds(9.9)
	check_near(lamp.tank.amount, 0.25, 0.001, "half the burn at half damper")
	sim.run_seconds(10.2)
	check_eq(lamp.state, MachineState.State.OUT, "out when dry")
	check_near(lamp.fire_temp, 18.0, 0.001, "a dry lamp gives no heat")


func test_spirit_lamp_takes_spirit_and_a_firebox_does_not() -> void:
	var sim: VesselSim = new_sim()
	var lamp: MachineState = sim.place(&"spirit_lamp_2x2", Vector3i(6, 0, 5), 0)
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(10, 0, 5), 0)
	sim.hands.add(0, &"spirit_of_wine", 1)
	sim.hands.add(1, &"wood", 5)
	check(not sim.interact(fb, 0), "spirit is not firebox fuel")
	check(not sim.interact(lamp, 1), "wood is not lamp fuel")
	check(not sim.can_accept_item(lamp, &"wood"), "nor by belt")
	check(sim.interact(lamp, 0), "a flask poured in")
	check_near(lamp.tank.amount, 1.0, 0.001, "one flask")
	check(sim.fluid_room(lamp, &"spirit_of_wine"), "a pipe may bring spirit")
	check(not sim.fluid_room(lamp, &"water"), "but not water")


func test_spirit_lamp_heats_the_vessel_above_it() -> void:
	var sim: VesselSim = new_sim()
	var lamp: MachineState = sim.place(&"spirit_lamp_2x2", Vector3i(6, 0, 5), 0)
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 1, 5), 0)
	check(calc != null, "a calcinator sits on a 2x2 lamp")
	lamp.tank.add(&"spirit_of_wine", 2.0)
	sim.set_damper(lamp, 100)
	sim.run_seconds(1.0)
	check_near(sim.target_temp(calc), 150.0, 0.001, "pushed toward the flame")


func _calcinator_on_bath(sim: VesselSim) -> Array[MachineState]:
	sim.buy_upgrade(&"high_ceiling")
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(6, 0, 5), 0)
	var bath: MachineState = sim.place(&"water_bath_2x2", Vector3i(6, 1, 5), 0)
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 2, 5), 0)
	check(bath != null and calc != null, "stacked")
	bath.tank.add(&"water", 4.0)
	fb.fuel = &"wood"
	fb.fuel_count = 10
	return [fb, bath, calc] as Array[MachineState]


func test_a_water_bath_never_lets_the_vessel_pass_100() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array[MachineState] = _calcinator_on_bath(sim)
	var bath: MachineState = parts[1]
	var calc: MachineState = parts[2]
	sim.set_damper(parts[0], 100)
	var hottest: float = 0.0
	for i: int in 1500:
		sim.tick()
		if not bath.tank.is_empty():
			hottest = maxf(hottest, calc.temp)
	check(hottest <= 100.0, "never past 100 while it holds water, got %.2f" % hottest)
	check(hottest > 90.0, "climbs toward 100, got %.2f" % hottest)
	check_eq(sim.firebox_under(calc), parts[0], "the fire under the bath heats it")


## The bath is there to hold spirit distillation in band without watching the damper.
func test_a_full_bath_holds_spirit_distillation_inside_its_band() -> void:
	var sim: VesselSim = new_sim()
	var band: RecipeDef = null
	for r: RecipeDef in sim.data.recipes:
		if r.id == &"distil_must":
			band = r
	check(band != null, "distil_must exists")
	if band == null:
		return
	for id: StringName in [&"water_bath_2x2", &"water_bath_2x3"]:
		var cap: float = (sim.data.machines[id] as MachineDef).bath_cap
		check(cap >= band.min_temp and cap <= band.max_temp, "%s caps at %.0f, inside %.0f-%.0f" % [id, cap, band.min_temp, band.max_temp])


func test_a_water_bath_doubles_the_lag() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array[MachineState] = _calcinator_on_bath(sim)
	var calc: MachineState = parts[2]
	sim.set_damper(parts[0], 10)
	sim.run_seconds(30.0)
	var fire: float = 18.0 + (700.0 - 18.0) * 0.1
	check_near(calc.temp, 18.0 + (fire - 18.0) * (1.0 - exp(-30.0 / 60.0)), 0.6, "lag 60 s on the bath")


func test_a_bath_boils_dry_over_a_hot_fire_and_then_caps_nothing() -> void:
	var sim: VesselSim = new_sim()
	var parts: Array[MachineState] = _calcinator_on_bath(sim)
	var bath: MachineState = parts[1]
	sim.set_damper(parts[0], 100)
	sim.run_seconds(50.0)
	check_near(bath.tank.amount, 4.0 - 0.02 * 50.0, 0.05, "0.02 flasks a second boil off")
	sim.run_seconds(160.0)
	check(bath.tank.is_empty(), "dry")
	check_near(sim.target_temp(parts[2]), parts[0].fire_temp, 0.001, "a dry bath passes the whole fire")


func test_a_bath_or_vessel_must_match_what_is_under_it() -> void:
	var sim: VesselSim = new_sim()
	sim.buy_upgrade(&"high_ceiling")
	sim.place(&"firebox_2x3", Vector3i(2, 0, 5), 0)
	check_eq(sim.can_place(&"water_bath_2x2", Vector3i(2, 1, 5), 0), VesselSim.Fit.WRONG_FIREBOX, "2x2 bath on a 2x3 fire")
	sim.place(&"water_bath_2x3", Vector3i(2, 1, 5), 0)
	check_eq(sim.can_place(&"calcinator", Vector3i(2, 2, 5), 0), VesselSim.Fit.WRONG_FIREBOX, "2x2 vessel on a 2x3 bath")


func test_bellows_add_10_seconds_of_boost_a_pump_up_to_30() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(6, 0, 5), 0)
	var bellows: MachineState = sim.place(&"bellows", Vector3i(8, 0, 5), 0)
	var far: MachineState = sim.place(&"bellows", Vector3i(10, 0, 5), 0)
	check_eq(sim.pump(far), 0, "nothing beside it")
	check_eq(sim.pump(bellows), 1, "reaches the firebox")
	check_near(fb.boost_left, 10.0, 0.001, "10 s a pump")
	for i: int in 5:
		sim.pump(bellows)
	check_near(fb.boost_left, 30.0, 0.001, "stops at 30 s")
	fb.fuel = &"wood"
	fb.fuel_count = 3
	sim.set_damper(fb, 100)
	sim.tick()
	check_near(fb.fire_temp, 700.0 * 1.3, 0.001, "+30% of max while boosted")
	sim.run_seconds(30.0)
	check_near(fb.fire_temp, 700.0, 0.001, "back to max when the boost runs out")
