class_name AshWork
extends MachineWork
## The calcinator's ash drawer. Pulling the mouse down draws the drawer out; with it out, a click
## scoops the ash into the hand. The drawer slides home when the player leaves. This node sits at
## the drawer's front.

const ASH_COLOR: Color = Color(0.72, 0.72, 0.7)
## Pulled fraction per pixel of downward mouse motion.
const PULL_PER_PIXEL: float = 0.004
## Drawer travel when fully out (m, toward the player).
const TRAVEL: float = 0.3
## The drawer must be at least this far out to scoop.
const SCOOP_OUT: float = 0.7

@export var slide: Node3D

var pulled: float = 0.0


func motion(rel: Vector2) -> void:
	pulled = clampf(pulled + rel.y * PULL_PER_PIXEL, 0.0, 1.0)


func prompt() -> String:
	var lines: PackedStringArray = ["Mouse down/up  Drawer"]
	if pulled >= SCOOP_OUT and sim.hand_to_take(state) >= 0:
		lines.append("Click  Take %s" % sim.data.name_of(state.outputs.keys()[0] as StringName))
	lines.append("Q or E  Leave")
	return "\n".join(lines)


func primary_tick() -> void:
	if pulled < SCOOP_OUT:
		return
	# The hand that opened the drawer scoops; the other hand only if it can and that one can't.
	var h: int = hand if sim.take_output(state, hand) else sim.hand_to_take(state)
	if h < 0:
		return
	if h != hand and not sim.take_output(state, h):
		return
	_toss(_lump(0.05, ASH_COLOR), Vector3(0.0, -0.05, -TRAVEL * pulled + 0.1),
		to_local(player.camera.global_position) + Vector3(0.0, -0.25, 0.1), 0.1, 0.25)


func has_work(s: VesselSim, m: MachineState) -> bool:
	return not m.outputs.is_empty() and s.hand_to_take(m) >= 0


func _on_end() -> void:
	var t: Tween = create_tween()
	t.tween_property(self, "pulled", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _process(_delta: float) -> void:
	if slide != null:
		slide.position.z = -TRAVEL * pulled
