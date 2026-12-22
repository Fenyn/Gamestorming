class_name MachineLayer
extends Node3D
## Keeps one MachineView per MachineState in the sim.

var _sim: VesselSim
var _views: Dictionary = {}  # MachineState -> MachineView
var _spun: int = -1


func bind(sim: VesselSim) -> void:
	_sim = sim
	for m: MachineState in sim.machines:
		_spawn(m)
	sim.machine_added.connect(_spawn)
	sim.machine_removed.connect(_despawn)
	sim.sold.connect(_on_sold)


## A sale turns the hatch drum, at most once per frame.
func _on_sold(_id: StringName, _coin: float) -> void:
	if _spun == Engine.get_process_frames():
		return
	_spun = Engine.get_process_frames()
	for m: MachineState in _views:
		if m.def.kind == MachineDef.Kind.HATCH:
			(_views[m] as MachineView).spin()


## World position of a machine's base centre.
static func cell_to_world(def: MachineDef, cell: Vector3i, rot: int) -> Vector3:
	return VesselSim.machine_origin(def, cell, rot)


static func rot_to_yaw(rot: int) -> float:
	return -rot * PI / 2.0


func _spawn(m: MachineState) -> void:
	var v: MachineView = m.def.scene.instantiate() as MachineView
	v.state = m
	v.data = _sim.data
	v.sim = _sim
	v.room_temp = _sim.room_temp
	for r: RecipeDef in _sim.data.recipes_for(m.def.id):
		if r.heated:
			v.band = Vector2(r.min_temp, r.max_temp)
			break
	v.position = cell_to_world(m.def, m.cell, m.rot)
	v.rotation.y = rot_to_yaw(m.rot)
	add_child(v)
	_views[m] = v


func _despawn(m: MachineState) -> void:
	var v: MachineView = _views.get(m) as MachineView
	if v != null:
		v.queue_free()
	_views.erase(m)
