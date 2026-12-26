extends "res://tools/art/scenery/build_scenery.gd"
## Builds the great tree of Swing hill and its limb with the swing. The Glowing Woman's sprite is written by
## design/story-characters/glowing-woman/install.py.
##   Godot --headless --path . -s tools/art/outer/build_swing_tree.gd
## Everything is saved as .res, so nothing waits for the editor's import.

const SIZE := 3.0
## The way the limb runs from the trunk, and how far out the swing hangs.
const OUT_WAY := Vector3(0.7071, 0, 0.7071)
const SWING_OUT := 3.7
const LIMB_HEIGHT := 3.3
const SEAT_HEIGHT := 0.55
const SEAT_HALF := 0.34


func _initialize() -> void:
	save("tree_swing", func(): great_tree(33))
	save("tree_swing_limb", limb)
	quit()


func great_tree(seed: int) -> void:
	tree_round(SIZE, seed)
	for i in 6:
		var a := TAU * i / 6 + rnd.randf_range(-0.3, 0.3)
		var way := Vector3(cos(a), 0, sin(a))
		var reach := rnd.randf_range(1.35, 1.75)
		tube([[way * 0.35 + Vector3.UP * 0.75, 0.24], [way * 0.95 + Vector3.UP * 0.18, 0.19], [way * reach + Vector3.DOWN * 0.12, 0.08]], 6, "bark", 0.15)


func limb() -> void:
	rnd.seed = 7
	var up := Vector3.UP * LIMB_HEIGHT
	var at := func(out: float, lift: float) -> Vector3: return OUT_WAY * out + up + Vector3.UP * lift
	tube([[at.call(0.1, -0.35), 0.34], [at.call(1.2, 0.0), 0.25], [at.call(2.6, 0.16), 0.19], [at.call(4.2, 0.12), 0.13], [at.call(5.1, 0.4), 0.05]], 7, "bark", 0.1)
	# Leaves along the whole limb, on twigs that stand up from it. They stay above the ropes.
	var lobes := []
	for spot in [[1.7, 0.85, 0.62], [2.5, 1.15, 0.8], [3.3, 1.0, 0.72], [4.1, 0.95, 0.78], [4.9, 0.7, 0.66], [5.5, 0.45, 0.45]]:
		var side := Vector3.UP.cross(OUT_WAY) * rnd.randf_range(-0.35, 0.35)
		lobes.append([at.call(spot[0], spot[1]) + side, spot[2]])
		tube([[at.call(spot[0] - 0.25, 0.1), 0.06], [at.call(spot[0], spot[1]) + side, 0.03]], 4, "bark", 0.2)
	crown(lobes, at.call(3.4, 0.2), 0.62, 30.0)
	for side in [-1.0, 1.0]:
		var hang: float = SWING_OUT + side * SEAT_HALF
		var top: Vector3 = at.call(hang, 0.12)
		var seat := OUT_WAY * hang + Vector3.UP * SEAT_HEIGHT
		tube([[seat + Vector3.DOWN * 0.07, 0.026], [seat, 0.022], [top, 0.022]], 4, "blade", 0.9)
		tube([[top + Vector3.DOWN * 0.2, 0.05], [top + Vector3.UP * 0.02, 0.05]], 5, "bark", 0.4)
	plank(OUT_WAY * SWING_OUT + Vector3.UP * SEAT_HEIGHT, OUT_WAY * (SEAT_HALF + 0.1), Vector3.UP.cross(OUT_WAY) * 0.15, Vector3.UP * 0.035)


func plank(middle: Vector3, long: Vector3, wide: Vector3, thick: Vector3) -> void:
	for face in [[long, wide, thick], [wide, long, thick], [thick, long, wide]]:
		for side in [-1.0, 1.0]:
			var c: Vector3 = middle + face[0] * side
			var p := [c - face[1] - face[2], c + face[1] - face[2], c + face[1] + face[2], c - face[1] + face[2]]
			for q in [[0, 1, 2], [0, 2, 3]]:
				facet(p[q[0]], p[q[1]], p[q[2]], "bark", middle, 0.0)
