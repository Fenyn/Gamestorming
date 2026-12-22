class_name CrankWork
extends MachineWork
## A well's crank. The handle follows the mouse around the axle; every full turn of it counts as
## one turn for VesselSim.turn(), and the well's recipe fills a flask every recipe.turns. The bucket
## climbs as the turns add up. A click takes the filled flasks into a hand. This node sits on the
## axle at the crank.

const WATER_COLOR: Color = Color(0.3, 0.55, 0.92)
## Handle reach from the axle in mouse space, and units per pixel of mouse.
const REACH: float = 1.0
const MOUSE_SCALE: float = 0.006
## Inside this fraction of REACH the hand is near the axle and no turn counts.
const SWEEP_MIN: float = 0.35
## How fast the handle catches up with the hand (1/s). Lower feels heavier.
const FOLLOW: float = 14.0
## Turns a flask takes when the recipe is not known yet.
const TURNS_DEFAULT: float = 3.0

## Turns around local X with the handle.
@export var crank: Node3D
@export var bucket: Node3D
## Hangs from the axle; its mesh runs down from the node, 1 m long at scale 1.
@export var rope: Node3D
## Bucket height change (m) from the start to the end of a flask's turns.
@export var bucket_rise: float = 0.6
## Where a taken flask starts its arc, in this node's local space.
@export var take_point: Vector3 = Vector3.ZERO

var _target: Vector2 = Vector2(0.0, -REACH)
var _tip: Vector2 = Vector2(0.0, -REACH)
var _last_turn_ms: int = -100000
var _bucket_rest: Vector3 = Vector3.ZERO
var _rope_rest: float = 1.0
var _bucket_k: float = 0.0


func _ready() -> void:
	if bucket != null:
		_bucket_rest = bucket.position
	if rope != null:
		_rope_rest = rope.scale.y


func motion(rel: Vector2) -> void:
	# The camera looks at the crank from the +X side: _tip.x is screen right (local -Z), _tip.y is up.
	_target += Vector2(rel.x, -rel.y) * MOUSE_SCALE
	if _target.length() > REACH:
		_target = _target.normalized() * REACH


func prompt() -> String:
	var lines: PackedStringArray = ["Circle mouse  %s" % verb]
	if not state.outputs.is_empty() and sim.hand_to_take(state) >= 0:
		lines.append("Click  Take %s" % sim.data.name_of(state.outputs.keys()[0] as StringName))
	lines.append("Q or E  Leave")
	return "\n".join(lines)


func primary_tick() -> void:
	if state.outputs.is_empty():
		return
	var h: int = hand if sim.take_output(state, hand) else sim.hand_to_take(state)
	if h < 0:
		return
	if h != hand and not sim.take_output(state, h):
		return
	_toss(_lump(0.04, WATER_COLOR), take_point, to_local(player.camera.global_position) + Vector3(0.0, -0.25, 0.1),
		0.1, 0.25)


func has_work(s: VesselSim, m: MachineState) -> bool:
	return m.state != MachineState.State.OUTPUT_FULL or s.hand_to_take(m) >= 0


func progress() -> float:
	var m: MachineState = _state()
	if m == null or m.recipe == null or m.recipe.turns <= 0.0:
		return -1.0
	return clampf(m.work / m.recipe.turns, 0.0, 1.0)


func _on_begin() -> void:
	_target = _tip


func _on_end() -> void:
	sim.set_working(state, false)


func _process(delta: float) -> void:
	var before: Vector2 = _tip
	_tip = _tip.lerp(_target, minf(1.0, FOLLOW * delta))
	if crank != null and _tip.length() > 0.001:
		crank.rotation.x = atan2(_tip.x, -_tip.y)
	_place_bucket(delta)
	if not active:
		return
	var turns: float = 0.0
	if before.length() > REACH * SWEEP_MIN and _tip.length() > REACH * SWEEP_MIN:
		turns = absf(before.angle_to(_tip)) / TAU
	if turns > 0.0005:
		_last_turn_ms = Time.get_ticks_msec()
		if sim.turn(state, turns) > 0:
			player.jolt(0.004)
	var turning: bool = Time.get_ticks_msec() - _last_turn_ms < 150
	sim.set_working(state, turning and state.recipe != null)


func _place_bucket(delta: float) -> void:
	var m: MachineState = _state()
	if bucket == null or m == null:
		return
	var per: float = TURNS_DEFAULT
	if m.recipe != null and m.recipe.turns > 0.0:
		per = m.recipe.turns
	_bucket_k = lerpf(_bucket_k, clampf(m.work / per, 0.0, 1.0), minf(1.0, 10.0 * delta))
	bucket.position = _bucket_rest + Vector3(0.0, bucket_rise * _bucket_k, 0.0)
	if rope != null:
		rope.scale.y = maxf(0.01, _rope_rest - bucket_rise * _bucket_k)


func _state() -> MachineState:
	var v: MachineView = get_parent() as MachineView
	return v.state if v != null else null
