extends "res://tests/test_case.gd"
## The Tonic line: fermenter, alembic on must, bottler (design doc 7.2), and the whole line from
## the garden to coin.


func test_fermenter_makes_must_at_room_temperature_in_20_seconds() -> void:
	var sim: VesselSim = new_sim()
	var f: MachineState = sim.place(&"fermenter", Vector3i(6, 0, 5), 0)
	f.inputs = {&"crushed_herb": 2, &"water": 2}
	sim.run_seconds(19.9)
	check(f.outputs.is_empty(), "not before 20 s")
	sim.run_seconds(0.1)
	check_eq(int(f.outputs.get(&"must", 0)), 2, "2 must")
	check(f.inputs.is_empty(), "inputs used")


func test_fermenter_stops_when_too_warm() -> void:
	var sim: VesselSim = new_sim()
	var f: MachineState = sim.place(&"fermenter", Vector3i(6, 0, 5), 0)
	f.inputs = {&"crushed_herb": 2, &"water": 2}
	f.temp = 40.0
	sim.tick()
	check_eq(f.state, MachineState.State.TOO_HOT, "above 35 C")


func test_alembic_distils_must_into_spirit_between_78_and_100() -> void:
	var sim: VesselSim = new_sim()
	sim.buy_upgrade(&"high_ceiling")
	var al: MachineState = sim.place(&"alembic", Vector3i(6, 0, 5), 0)
	var tank: MachineState = sim.place(&"tank", Vector3i(3, 0, 5), 1)
	tank.tank.add(&"water", 50.0)
	link(sim, &"copper_pipe", tank, 0, al, 3)
	var drain: MachineState = sim.place(&"drain", Vector3i(4, 0, 2), 0)
	link(sim, &"copper_pipe", al, 4, drain, 0)
	al.inputs = {&"must": 2}
	al.temp = 102.0
	sim.tick()
	check_eq(al.state, MachineState.State.TOO_HOT, "past 100 C boils the water over too")
	for i: int in 60:
		al.temp = 85.0
		sim.tick()
	check_eq(int(al.outputs.get(&"spirit_of_wine", 0)), 1, "1 spirit from 2 must")


func test_bottler_makes_tonic_from_spirit_and_salt() -> void:
	var sim: VesselSim = new_sim()
	var b: MachineState = sim.place(&"bottler", Vector3i(6, 0, 5), 0)
	sim.hands.add(0, &"salt", 3)
	sim.hands.add(1, &"spirit_of_wine", 1)
	check(sim.interact(b, 0), "salt in by hand")
	check(sim.interact(b, 1), "spirit poured in by hand")
	sim.run_seconds(3.0)
	check_eq(int(b.outputs.get(&"tonic", 0)), 1, "1 tonic in 3 s")
	check_eq(int(b.inputs.get(&"salt", 0)), 2, "2 salt left")


## Garden to coin in the starting workshop: herbs picked and ground by hand, water cranked from
## the well and piped to the fermenter, must piped to an alembic on a spirit lamp, cooling water
## run round a tank and back, spirit piped to the bottler, tonic sold at the turning hatch.
func test_the_tonic_line_runs_from_the_garden_to_coin() -> void:
	var sim: VesselSim = bare_sim()
	sim.coin = 2000
	sim.buy_upgrade(&"high_ceiling")
	var well: MachineState = find(sim, &"well")
	var hatch: MachineState = find(sim, &"turning_hatch")
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(3, 0, 13), 0)
	var ferm: MachineState = sim.place(&"fermenter", Vector3i(4, 0, 8), 0)
	var lamp: MachineState = sim.place(&"spirit_lamp_2x3", Vector3i(9, 0, 7), 0)
	var al: MachineState = sim.place(&"alembic", Vector3i(9, 1, 7), 0)
	var bottler: MachineState = sim.place(&"bottler", Vector3i(13, 0, 7), 1)
	var cool: MachineState = sim.place(&"tank", Vector3i(6, 0, 5), 1)
	for m: MachineState in [mortar, ferm, lamp, al, bottler, cool]:
		check(m != null, "placed")
	if fails.size() > 0:
		return
	link(sim, &"glass_pipe", well, 0, ferm, 1)
	link(sim, &"glass_pipe", ferm, 2, al, 0)
	link(sim, &"glass_pipe", cool, 0, al, 3)
	link(sim, &"glass_pipe", al, 4, cool, 1)
	link(sim, &"glass_pipe", al, 1, bottler, 0)
	cool.tank.add(&"water", 20.0)
	lamp.tank.add(&"spirit_of_wine", 2.0)
	sim.set_damper(lamp, 50)
	if fails.size() > 0:
		return
	var coin: int = sim.coin
	for round_i: int in 4:
		for bed: MachineState in sim.machines.filter(func(m: MachineState) -> bool: return m.def.id == &"garden_bed"):
			while sim.harvest(bed, 0):
				pass
		sim.interact(mortar, 0)
		sim.turn(mortar, 4.0 * 10)
		sim.take_output(mortar, 1)
		sim.interact(ferm, 1)
		sim.turn(well, 3.0 * 10)
		sim.hands.add(0, &"salt", 2)
		sim.interact(bottler, 0)
		sim.hands.take(0, 10)
		sim.hands.take(1, 10)
		sim.run_seconds(60.0)
		lamp.tank.add(&"spirit_of_wine", lamp.tank.room())
		if sim.take_output(bottler, 0):
			check(sim.interact(hatch, 0), "tonic sold by hand")
	check(int(sim.stats.get("made:must", 0)) >= 4, "must made, got %d" % int(sim.stats.get("made:must", 0)))
	check(int(sim.stats.get("made:spirit_of_wine", 0)) >= 2, "spirit made, got %d" % int(sim.stats.get("made:spirit_of_wine", 0)))
	check(int(sim.stats.get("sold:tonic", 0)) >= 2, "tonic sold, got %d (al %s %.0f C, bottler %s %s)" % [
		int(sim.stats.get("sold:tonic", 0)), al.state, al.temp, bottler.inputs, bottler.outputs])
	check(sim.coin > coin, "coin came back")
