extends "res://tools/art/outer/build_life.gd"
## Builds the broken field gate on the valley road, in the wood of the old pasture fence: life_field_gate_a, the post the gate hangs from,
## with the gate standing open along x and its far end on the ground, and life_field_gate_b, the snapped post across the road.
##   Godot --headless --path . -s tools/art/outer/build_field_gate.gd


func _initialize() -> void:
	look = "life_fence"
	keep("field_gate_a", hung.bind(731))
	keep("field_gate_b", snapped_post.bind(732))
	quit()


func hung(seed: int) -> void:
	rnd.seed = seed
	fence_post(Vector3.ZERO, Vector3(-0.09, 1.16, 0.03))
	var hinge := Vector3(0.1, 0, 0.1)
	var end := Vector3(1.95, 0, 0.16)
	# The bars run from the hinge stile down to the end that has sunk.
	for bar in [[0.92, 0.66, 0.0], [0.4, 0.13, 0.06]]:
		fence_rail(hinge + Vector3.UP * bar[0], end + Vector3.UP * bar[1], bar[2])
	# The middle bar is snapped short.
	fence_rail(hinge + Vector3.UP * 0.66, hinge.lerp(end, 0.52) + Vector3.UP * 0.5, 0.1)
	stile(hinge + Vector3(0.02, 0.24, 0.045), hinge + Vector3(0.02, 1.04, 0.045))
	stile(end + Vector3(-0.08, -0.03, 0.045), end + Vector3(-0.02, 0.8, 0.045))
	timber(hinge + Vector3(0.1, 0.4, 0.06), end + Vector3(-0.16, 0.62, 0.06), Vector3(0, 0, 1), 0.09, 0.04, 0.12)


func stile(low: Vector3, top: Vector3) -> void:
	timber(low, top, Vector3(0, 0, 1), 0.11, 0.05, 0.04)


func snapped_post(seed: int) -> void:
	rnd.seed = seed
	fence_post(Vector3.ZERO, Vector3(0.12, 0.62, 0.05))
	fence_rail(Vector3(0.25, 0.04, 0.42), Vector3(1.35, 0.05, 0.2), 0.08)
