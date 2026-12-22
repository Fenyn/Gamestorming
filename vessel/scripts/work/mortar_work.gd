class_name MortarWork
extends MachineWork
## The mortar's bowl. The pestle follows the mouse around the bowl; every full sweep around the
## centre is one turn, and VesselSim.turn() grinds a herb every recipe.turns. This node sits at the
## bowl's centre.

const HERB_COLOR: Color = Color(0.4, 0.58, 0.27)
const CRUSHED_COLOR: Color = Color(0.31, 0.45, 0.2)
## Pestle reach from the centre (m) and metres moved per pixel of mouse.
const REACH: float = 0.12
const MOUSE_SCALE: float = 0.0006
## Inside this fraction of REACH the pestle is mashing the middle, not sweeping, and no turn counts.
const SWEEP_MIN: float = 0.35
## How fast the pestle catches up with the hand (1/s). Lower feels heavier.
const FOLLOW: float = 18.0
const PESTLE_LEN: float = 0.32
const REST: Vector2 = Vector2(0.07, 0.03)

@export var pestle: Node3D
@export var pile: MeshInstance3D
## Where a finished batch lands (the board), in this node's local space.
@export var drop_point: Vector3 = Vector3.ZERO

var _target: Vector2 = REST
var _tip: Vector2 = REST
var _last_turn_ms: int = -100000
var _pile_mat: StandardMaterial3D
var _dust: GPUParticles3D


func _ready() -> void:
	_pile_mat = StandardMaterial3D.new()
	_pile_mat.roughness = 1.0
	_pile_mat.albedo_color = HERB_COLOR
	if pile != null:
		pile.material_override = _pile_mat
	_dust = _make_dust()
	add_child(_dust)
	_place_pestle()


func motion(rel: Vector2) -> void:
	# The camera faces +Z from the front, so screen right is local -X and screen down is local -Z.
	_target += Vector2(-rel.x, -rel.y) * MOUSE_SCALE
	if _target.length() > REACH:
		_target = _target.normalized() * REACH


func prompt() -> String:
	var lines: PackedStringArray = ["Circle mouse  %s" % verb]
	var h: int = sim.hand_to_put(state)
	if h >= 0:
		lines.append("Click  Add %s" % sim.data.name_of(sim.hands.ids[h]))
	lines.append("Q or E  Leave")
	return "\n".join(lines)


func primary_tick() -> void:
	var h: int = sim.hand_to_put(state)
	if h < 0:
		return
	var color: Color = (sim.data.substances[sim.hands.ids[h]] as SubstanceDef).color
	if sim.put_one(state, h):
		_toss(_lump(0.025, color), to_local(player.camera.global_position) + Vector3(0.0, -0.25, 0.1),
			Vector3(0.0, 0.02, 0.0), 0.08, 0.25)


func progress() -> float:
	var m: MachineState = _state()
	if m == null or m.recipe == null or m.recipe.turns <= 0.0:
		return -1.0
	return clampf(m.work / m.recipe.turns, 0.0, 1.0)


func _on_begin() -> void:
	_target = _tip


func _on_end() -> void:
	sim.set_working(state, false)
	_dust.emitting = false


func _process(delta: float) -> void:
	var before: Vector2 = _tip
	_tip = _tip.lerp(_target, minf(1.0, FOLLOW * delta))
	_place_pestle()
	_tint_pile()
	if not active:
		return
	_repeat_primary(delta)
	var turns: float = 0.0
	if before.length() > REACH * SWEEP_MIN and _tip.length() > REACH * SWEEP_MIN:
		turns = absf(before.angle_to(_tip)) / TAU
	if turns > 0.0005:
		_last_turn_ms = Time.get_ticks_msec()
		var done: int = sim.turn(state, turns)
		for i: int in done:
			_land_batch()
	var turning: bool = Time.get_ticks_msec() - _last_turn_ms < 150
	sim.set_working(state, turning and state.recipe != null)
	_dust.emitting = turning and not state.inputs.is_empty()
	_dust.position = _tip_local()


func _state() -> MachineState:
	var v: MachineView = get_parent() as MachineView
	return v.state if v != null else null


func _tip_local() -> Vector3:
	# The bowl curves up toward the rim.
	return Vector3(_tip.x, -0.04 + _tip.length() * 0.45, _tip.y)


func _place_pestle() -> void:
	if pestle == null:
		return
	var tip: Vector3 = _tip_local()
	var top: Vector3 = Vector3(_tip.x * 1.8, 0.3, _tip.y * 1.8)
	var dir: Vector3 = (top - tip).normalized()
	pestle.position = tip + dir * PESTLE_LEN * 0.5
	pestle.basis = Basis(Quaternion(Vector3.UP, dir))


func _tint_pile() -> void:
	var m: MachineState = _state()
	if m == null or pile == null:
		return
	var f: float = 0.0
	if m.recipe != null and m.recipe.turns > 0.0:
		f = clampf(m.work / m.recipe.turns, 0.0, 1.0)
	_pile_mat.albedo_color = HERB_COLOR.lerp(CRUSHED_COLOR, f)
	var n: int = 0
	for k: StringName in m.inputs:
		n += int(m.inputs[k])
	pile.scale = Vector3(1.0, 0.4 + 0.6 * minf(n, 10) / 10.0, 1.0)


func _land_batch() -> void:
	_toss(_lump(0.035, CRUSHED_COLOR), Vector3(0.0, 0.04, 0.0), drop_point, 0.18, 0.35)
	player.jolt(0.006)


func has_work(s: VesselSim, m: MachineState) -> bool:
	return not m.inputs.is_empty() or s.hand_to_put(m) >= 0


func _make_dust() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.6
	p.emitting = false
	p.local_coords = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 55.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3(0.0, -3.0, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.04
	p.process_material = pm
	var speck: BoxMesh = BoxMesh.new()
	speck.size = Vector3(0.008, 0.008, 0.008)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = CRUSHED_COLOR
	speck.material = mat
	p.draw_pass_1 = speck
	return p
