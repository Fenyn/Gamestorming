extends RefCounted
## Base for test files. Each test_* method gets a fresh instance.

var checks: int = 0
var fails: Array = []


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails.append(msg)


func check_eq(got: Variant, want: Variant, msg: String) -> void:
	checks += 1
	if got != want:
		fails.append("%s: got %s, want %s" % [msg, str(got), str(want)])


func check_near(got: float, want: float, tol: float, msg: String) -> void:
	checks += 1
	if absf(got - want) > tol:
		fails.append("%s: got %.4f, want %.4f +- %.4f" % [msg, got, want, tol])


## A sim with the milestone 1 stand-in supplies (herbs, wood, water, rock salt that never run
## out) at their old spots by the north wall, so tests need no garden, well or orders.
func new_sim() -> VesselSim:
	var sim: VesselSim = bare_sim()
	for i: int in STAND_INS.size():
		sim._add(sim.data.machines[STAND_INS[i]] as MachineDef, Vector3i(1 + i * 2, 0, 1), 1)
	return sim


const STAND_INS: Array[StringName] = [&"herb_basket", &"wood_pile", &"water_barrel", &"salt_sack"]


## The sim as the game starts it.
func bare_sim() -> VesselSim:
	return VesselSim.new(GameData.load_default())


## The first machine with def id, such as a fixture.
func find(sim: VesselSim, id: StringName) -> MachineState:
	for m: MachineState in sim.machines:
		if m.def.id == id:
			return m
	return null


## A belt or pipe that must fit. Checks the fit and returns the link (null if it didn't fit).
func link(sim: VesselSim, id: StringName, a: MachineState, ai: int, b: MachineState, bi: int,
		bends: PackedVector3Array = PackedVector3Array()) -> LinkState:
	check_eq(sim.can_link(id, a, ai, b, bi, bends), VesselSim.Fit.OK, "%s fits" % id)
	return sim.add_link(id, a, ai, b, bi, bends)


## A calcinator at (x,1,z) on a firebox at (x,0,z).
func calcinator_on_firebox(sim: VesselSim, x: int, z: int) -> Array[MachineState]:
	var fb: MachineState = sim.place(&"firebox_2x2", Vector3i(x, 0, z), 0)
	var calc: MachineState = sim.place(&"calcinator", Vector3i(x, 1, z), 0)
	return [fb, calc] as Array[MachineState]
