class_name ValveWork
extends MachineWork
## A valve's hand wheel. Circling the mouse turns the wheel; one full turn one way shuts the
## valve and a full turn back opens it. Between the stops the valve keeps its last state. This
## node sits at the wheel's centre.

## Turns from open to shut.
const TURNS: float = 1.0
const REACH: float = 0.12
const MOUSE_SCALE: float = 0.0006
## Inside this fraction of REACH the cursor is too near the hub to turn the wheel.
const HUB: float = 0.3

@export var wheel: Node3D

## Wheel angle (radians): 0 open, TURNS x TAU shut.
var _angle: float = 0.0
var _cursor: Vector2 = Vector2(REACH, 0.0)
var _was_open: bool = true


func can_start(s: VesselSim, m: MachineState, h: int) -> bool:
	return s.hands.is_empty(h)


func motion(rel: Vector2) -> void:
	var before: Vector2 = _cursor
	# The camera looks down at the wheel from the front: screen right is local -X, down is -Z.
	_cursor += Vector2(-rel.x, -rel.y) * MOUSE_SCALE
	if _cursor.length() > REACH:
		_cursor = _cursor.normalized() * REACH
	if before.length() < REACH * HUB or _cursor.length() < REACH * HUB:
		return
	var d: float = wrapf(_cursor.angle() - before.angle(), -PI, PI)
	_angle = clampf(_angle + d, 0.0, TURNS * TAU)
	if _angle >= TURNS * TAU - 0.001 and state.valve_open:
		sim.set_valve(state, false)
	elif _angle <= 0.001 and not state.valve_open:
		sim.set_valve(state, true)


func prompt() -> String:
	var goal: String = "Shut" if state.valve_open else "Open"
	return "Circle mouse  %s\nQ or E  Leave" % goal


func progress() -> float:
	return _angle / (TURNS * TAU)


## Done once the valve has gone from open to shut, or shut to open.
func finished() -> bool:
	return state.valve_open != _was_open


func _on_begin() -> void:
	_was_open = state.valve_open
	_angle = 0.0 if state.valve_open else TURNS * TAU
	_cursor = Vector2(REACH, 0.0)


func _process(delta: float) -> void:
	if wheel == null:
		return
	var v: MachineView = get_parent() as MachineView
	if not active and v != null and v.state != null:
		_angle = 0.0 if v.state.valve_open else TURNS * TAU
	wheel.rotation.y = lerp_angle(wheel.rotation.y, -_angle, minf(1.0, 20.0 * delta))
