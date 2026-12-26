extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## The face of the drop behind the yard, 7 m long and facing south. Its origin is the west end of the yard's edge, on the ground.
## The wall grows darker as it goes down, until its foot is lost.

const LONG := 7.0
## The wall stands this far past the edge, so that the steps to the sewer stay behind it.
const PROUD := 0.07
const FOOT_Y := -5.2
## Where the drain runs over the edge.
const DRAIN := Vector2(4.0, 7.0)
const SPILL := Vector2(4.75, 6.25)

const ROUGH := ["stone_ab"]
const DEEP_TILES := ["deep"]
## Where the darker stone and the darkest begin, on average.
const SHADE_Y := -1.5
const DEEP_Y := -2.75


func body() -> void: under(Transform3D(Basis.IDENTITY, Vector3(0, 0, PROUD)), face)


func face() -> void:
	var x := 0.0
	while x < LONG - 0.01:
		# The change comes at another course on every half metre. A course is a quarter of a metre.
		var e := minf(x + 0.5, LONG)
		var a := SHADE_Y + 0.25 * k.rnd.randi_range(-2, 2)
		var b := DEEP_Y + 0.25 * k.rnd.randi_range(-2, 2)
		piece(x, e, a, -0.06 if x < DRAIN.x else -0.3, ROUGH, [])
		piece(x, e, b, a, SHADE, [])
		piece(x, e, FOOT_Y, b, DEEP_TILES, [])
		x = e
	# Big stones along the edge under the drain, broken where the water goes over.
	x = DRAIN.x
	while x < DRAIN.y - 0.01:
		var e := minf(x + k.rnd.randf_range(0.5, 0.8), DRAIN.y)
		if DRAIN.y - e < 0.3: e = DRAIN.y
		var worn := x < SPILL.y and e > SPILL.x
		k.block(Vector3(x, -0.42, -0.3), Vector3(e - 0.012, -0.16 if worn else -0.1, 0.06 if worn else 0.12), TRIM, "eswud")
		x = e
	for i in 7: k.block(Vector3(0.3 + i * 0.95, -0.95 - 0.25 * (i % 3), 0), Vector3(0.68 + i * 0.95, -0.72 - 0.25 * (i % 3), 0.04), TRIM, "eswu")
	# Soot and damp from the top.
	for i in 7: soot(0.4 + i * 1.0 + k.rnd.randf_range(-0.2, 0.2), -0.3, k.rnd.randf_range(0.6, 1.0), k.rnd.randf_range(1.0, 1.7), 0.045)
	runoff()


## Slime under the broken stones, wide at the top and thinner as it goes down, with moss along both sides.
func runoff() -> void:
	var y := -0.14
	var half := (SPILL.y - SPILL.x) / 2
	var mid := (SPILL.x + SPILL.y) / 2
	var row := 0
	while y > -3.6:
		for i in 5:
			var x := mid + (i - 2) / 2.0 * half * (1.0 - row * 0.07) + k.rnd.randf_range(-0.05, 0.05)
			soot(x, y - k.rnd.randf_range(0.0, 0.2), 0.42, 1.5, (0.13 if row == 0 else 0.05) + i * 0.002)
		y -= 0.62
		row += 1
	for m in [[SPILL.x - 0.3, -0.35, 0.5], [SPILL.y - 0.15, -0.3, 0.5], [SPILL.x - 0.2, -1.05, 0.4], [SPILL.y - 0.2, -0.95, 0.45], [SPILL.x - 0.05, -1.75, 0.35]]:
		k.picture(Vector3(m[0], m[1], 0.134 if m[1] > -0.4 else 0.062), RIGHT * m[2], Vector3.DOWN * m[2] * 1.3, "moss")
