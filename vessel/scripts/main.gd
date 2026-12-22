extends Node3D
## Builds the sim from data and hands it to the views.

@onready var _runner: SimRunner = %SimRunner
@onready var _machines: MachineLayer = %Machines
@onready var _links: LinkLayer = %Links
@onready var _player: Player = %Player
@onready var _hud: Hud = %Hud

var sim: VesselSim


func _ready() -> void:
	sim = VesselSim.new(GameData.load_default())
	sim.goals = Goals.new(sim.data)
	_runner.sim = sim
	_machines.bind(sim)
	_links.bind(sim, _runner)
	(%Guides as GuideMarkers).bind(sim)
	(%Workshop as WorkshopView).bind(sim)
	_player.bind(sim)
	_hud.bind(sim, _player)
	if has_node("/root/BugReporter"):
		get_node("/root/BugReporter").add_state_provider("vessel", _bug_state)


func _bug_state() -> Dictionary:
	var placed: Array = []
	for m: MachineState in sim.machines:
		placed.append({
			"machine": String(m.def.id), "cell": str(m.cell), "rot": m.rot,
			"temp": snappedf(m.temp, 0.1), "state": m.state,
			"inputs": str(m.inputs), "outputs": str(m.outputs),
			"fuel": m.fuel_count, "damper": m.damper_pct,
		})
	return {
		"tick": sim.tick_count,
		"player": str(_player.global_position),
		"hands": str(sim.hands.ids) + " " + str(sim.hands.counts),
		"machines": placed,
	}
