class_name LoadWork
extends MachineWork
## Loading a vessel by hand, such as the calcinator's crucible. Each click (or every repeat_every
## while held) drops one input from the hand that holds it. This node sits at the opening.

## Where a dropped item lands, in this node's local space.
@export var drop_point: Vector3 = Vector3.ZERO


func prompt() -> String:
	var lines: PackedStringArray = []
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
		_toss(_lump(0.04, color), to_local(player.camera.global_position) + Vector3(0.0, -0.3, 0.2),
			drop_point, 0.15, 0.3)


func has_work(s: VesselSim, m: MachineState) -> bool:
	return s.hand_to_put(m) >= 0


func _process(delta: float) -> void:
	_repeat_primary(delta)
