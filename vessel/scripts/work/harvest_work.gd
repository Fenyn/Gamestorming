class_name HarvestWork
extends MachineWork
## A garden bed's plants. Pulling the mouse up lifts the next plant out of the soil; past PULL_POP it
## comes free and VesselSim.harvest() puts it in a hand. Picked plants grow back from the soil over
## the bed's regrow time. This node sits on the soil at the bed's centre.

const HERB_COLOR: Color = Color(0.4, 0.58, 0.27)
## Pulled fraction per pixel of upward mouse motion.
const PULL_PER_PIXEL: float = 0.005
## Plant lift (m) when fully pulled.
const LIFT: float = 0.12
## A regrowing plant starts this far under the soil (m).
const SINK: float = 0.2

## Parent of the plant nodes, one per plant in grow order.
@export var plants_root: Node3D

var pulled: float = 0.0
var _plants: Array[Node3D] = []
var _rest: Array[Vector3] = []


func _ready() -> void:
	if plants_root == null:
		return
	for c: Node in plants_root.get_children():
		if c is Node3D:
			_plants.append(c as Node3D)
			_rest.append((c as Node3D).position)


func can_start(s: VesselSim, m: MachineState, h: int) -> bool:
	if m == null:
		return false
	if s.hands.is_empty(h):
		return true
	return s.hands.ids[h] == m.def.supply and s.hands.room_for(h, m.def.supply) > 0


func motion(rel: Vector2) -> void:
	if _stock() <= 0:
		pulled = 0.0
		return
	pulled = clampf(pulled - rel.y * PULL_PER_PIXEL, 0.0, 1.0)
	if pulled >= 1.0 and _pick():
		pulled = 0.0


func prompt() -> String:
	return "Mouse up  Pull\nQ or E  Leave"


func _pick() -> bool:
	var at: Vector3 = Vector3.ZERO
	var i: int = _stock() - 1
	if i >= 0 and i < _plants.size():
		at = _plants[i].position
	if not sim.harvest(state, hand) and not sim.harvest(state, Hands.COUNT - 1 - hand):
		return false
	_toss(_lump(0.04, HERB_COLOR), at + Vector3(0.0, 0.1, 0.0),
		to_local(player.camera.global_position) + Vector3(0.0, -0.25, 0.1), 0.12, 0.3)
	player.jolt(0.003)
	return true


## Work while the bed has herbs and a hand has room for one.
func has_work(s: VesselSim, m: MachineState) -> bool:
	var k: StringName = m.def.supply
	return int(m.stock.get(k, 0)) > 0 and (s.hands.room_for(0, k) > 0 or s.hands.room_for(1, k) > 0)


func _on_end() -> void:
	var t: Tween = create_tween()
	t.tween_property(self, "pulled", 0.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _process(_delta: float) -> void:
	var m: MachineState = _state()
	if m == null:
		return
	var stock: int = _stock()
	var grow: float = 0.0
	if m.def.grow_seconds > 0.0:
		grow = clampf(float(m.progress_ticks) / (m.def.grow_seconds * VesselSim.TICK_HZ), 0.0, 1.0)
	for i: int in _plants.size():
		var p: Node3D = _plants[i]
		if i < stock:
			p.visible = true
			p.scale = Vector3.ONE
			var lift: float = LIFT * pulled if i == stock - 1 else 0.0
			p.position = _rest[i] + Vector3(0.0, lift, 0.0)
		else:
			p.visible = grow > 0.0
			p.scale = Vector3.ONE * lerpf(0.3, 1.0, grow)
			p.position = _rest[i] - Vector3(0.0, SINK * (1.0 - grow), 0.0)


func _stock() -> int:
	var m: MachineState = _state()
	if m == null:
		return 0
	return int(m.stock.get(m.def.supply, 0))


func _state() -> MachineState:
	var v: MachineView = get_parent() as MachineView
	return v.state if v != null else null
