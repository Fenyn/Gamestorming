class_name DamperWork
extends MachineWork
## A firebox's damper slide. Dragging the mouse sideways slides the plate and sets the damper.
## The plate always shows the damper, worked or not. This node sits at the slot's centre.

## Damper percent per pixel of sideways mouse motion.
const PCT_PER_PIXEL: float = 0.3

@export var plate: Node3D
## Plate travel (m). At 0 the plate covers the glowing slot; at -span (screen right) it clears it.
@export var span: float = 0.18

var _pct: float = 0.0


func motion(rel: Vector2) -> void:
	_pct = clampf(_pct + rel.x * PCT_PER_PIXEL, 0.0, 100.0)
	sim.set_damper(state, roundi(_pct))


func prompt() -> String:
	return "Mouse left/right  %s %d%%\nQ or E  Leave" % [verb, state.damper_pct]


func _on_begin() -> void:
	_pct = state.damper_pct


func _process(delta: float) -> void:
	var v: MachineView = get_parent() as MachineView
	if plate == null or v == null or v.state == null:
		return
	# The camera faces +Z, so screen right is local -X: open slides right on screen.
	var x: float = -span * v.state.damper()
	plate.position.x = lerpf(plate.position.x, x, minf(1.0, 20.0 * delta))
