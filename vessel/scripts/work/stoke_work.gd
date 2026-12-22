class_name StokeWork
extends MachineWork
## A firebox's door. Pulling the mouse down swings the door open; with it open, a click throws one
## log from the hand that holds wood. The door swings shut when the player leaves. This node sits
## at the centre of the firebox mouth.

const LOG_COLOR: Color = Color(0.45, 0.3, 0.17)
const SPARK_COLOR: Color = Color(1.0, 0.6, 0.2)
## Open fraction per pixel of downward mouse motion.
const OPEN_PER_PIXEL: float = 0.004
## Door angle when fully open (rad, outward).
const OPEN_ANGLE: float = -1.5
## The door must be at least this open to throw a log through.
const THROW_OPEN: float = 0.6

@export var hinge: Node3D
## Where a thrown log lands, in this node's local space (inside the firebox).
@export var log_target: Vector3 = Vector3(0.0, -0.05, 0.3)

var opened: float = 0.0
var _sparks: GPUParticles3D
var _log_mesh: CylinderMesh


func _ready() -> void:
	_sparks = _make_sparks()
	add_child(_sparks)
	_sparks.position = log_target
	_log_mesh = CylinderMesh.new()
	_log_mesh.top_radius = 0.045
	_log_mesh.bottom_radius = 0.045
	_log_mesh.height = 0.3
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = LOG_COLOR
	_log_mesh.material = mat


func motion(rel: Vector2) -> void:
	opened = clampf(opened + rel.y * OPEN_PER_PIXEL, 0.0, 1.0)


func prompt() -> String:
	var lines: PackedStringArray = ["Mouse down/up  Door"]
	var h: int = sim.hand_to_put(state)
	if h >= 0 and opened >= THROW_OPEN:
		lines.append("Click  Throw %s" % sim.data.name_of(sim.hands.ids[h]))
	lines.append("Q or E  Leave")
	return "\n".join(lines)


func primary_tick() -> void:
	if opened < THROW_OPEN:
		return
	var h: int = sim.hand_to_put(state)
	if h < 0 or not sim.put_one(state, h):
		return
	_toss(_log_mesh, to_local(player.camera.global_position) + Vector3(0.1, -0.3, 0.15), log_target,
		0.12, 0.3, func() -> void:
			_sparks.restart()
			player.jolt(0.004), Vector3(0.0, 0.0, PI * 0.5))


func has_work(s: VesselSim, m: MachineState) -> bool:
	return s.hand_to_put(m) >= 0


func _on_end() -> void:
	var t: Tween = create_tween()
	t.tween_property(self, "opened", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	if hinge != null:
		hinge.rotation.y = lerp_angle(hinge.rotation.y, opened * OPEN_ANGLE, minf(1.0, 18.0 * delta))
	_repeat_primary(delta)


func _make_sparks() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = 30
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, -0.6)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0.0, -2.0, 0.0)
	p.process_material = pm
	var speck: BoxMesh = BoxMesh.new()
	speck.size = Vector3(0.012, 0.012, 0.012)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = SPARK_COLOR
	speck.material = mat
	p.draw_pass_1 = speck
	return p
