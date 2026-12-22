class_name PumpWork
extends MachineWork
## A bellows' top board. Pushing the mouse down closes the board, pulling it up opens it again. Each
## full close is one stroke: VesselSim.pump() boosts the fireboxes beside it and a puff leaves the
## nozzle. This node sits at the nozzle's tip.

const PUFF_COLOR: Color = Color(0.6, 0.6, 0.58)
## Closed fraction per pixel of mouse motion (down closes).
const CLOSE_PER_PIXEL: float = 0.006
## Board angle when fully open (rad, front edge up).
const OPEN_ANGLE: float = 0.35
## The board must open past this before the next close counts as a stroke.
const REARM: float = 0.4

## The top board's hinge at the back.
@export var top: Node3D
## The leather between the boards; scaled on Y with the opening.
@export var leather: Node3D

var closed: float = 0.0
var _armed: bool = true
var _leather_rest: float = 1.0


func _ready() -> void:
	if leather != null:
		_leather_rest = leather.scale.y


func motion(rel: Vector2) -> void:
	closed = clampf(closed + rel.y * CLOSE_PER_PIXEL, 0.0, 1.0)
	if closed < 1.0 - REARM:
		_armed = true
	if closed >= 1.0 and _armed:
		_armed = false
		sim.pump(state)
		_puff()
		player.jolt(0.003)


func prompt() -> String:
	return "Mouse down/up  Pump\nQ or E  Leave"


func _puff() -> void:
	var mesh: SphereMesh = _lump(0.05, PUFF_COLOR)
	(mesh.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(mesh.material as StandardMaterial3D).albedo_color.a = 0.5
	_toss(mesh, Vector3.ZERO, Vector3(0.0, 0.05, -0.45), 0.03, 0.35)


## Work while a firebox beside the bellows is below the boost cap.
func has_work(s: VesselSim, m: MachineState) -> bool:
	for fb: MachineState in s.fireboxes_beside(m):
		if fb.boost_left < m.def.boost_max - m.def.boost_seconds * 0.5:
			return true
	return false


func _on_end() -> void:
	_armed = true
	var t: Tween = create_tween()
	t.tween_property(self, "closed", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	var open: float = 1.0 - closed
	if top != null:
		top.rotation.x = lerp_angle(top.rotation.x, OPEN_ANGLE * open, minf(1.0, 20.0 * delta))
	if leather != null:
		leather.scale.y = lerpf(0.25, 1.0, top.rotation.x / OPEN_ANGLE if top != null else open) * _leather_rest
