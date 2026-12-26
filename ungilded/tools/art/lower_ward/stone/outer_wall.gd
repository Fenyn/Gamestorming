extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## The city's outer wall in sections 4 m long and 3 m deep, facing east. A section's origin is its north-west corner.
## The player sees the lowest 6 to 8 m, so the big footing, the sloped plinth, the band and the repairs are there.

## Change this to make the wall higher or lower.
const HEIGHT := 18.0
const LONG := 4.0
const DEPTH := 3.0
const FOOTING := 1.02
const PLINTH := 1.5
const BAND := 5.2
const STEP := 0.26

const WALL := ["wall_ab", "wall_bc"]
const BIG := ["wall_big_a", "wall_big_b"]
const BIG_FOOT := ["wall_foot"]

## a has a buttress, b and c have none and differ in their repairs.
var kind := "a"


func body() -> void:
	at_wall(Vector3(DEPTH, 0, LONG), "e", face)
	k.surf(Vector3(0, HEIGHT, 0), RIGHT, OUT, [Vector2.ZERO, Vector2(DEPTH, 0), Vector2(DEPTH, LONG), Vector2(0, LONG)], UP, WALL)
	at_wall(Vector3(0.45, HEIGHT, LONG), "e", func() -> void: k.sheet(LONG, 0, 0.75, WALL))
	battlements()


func face() -> void:
	# Footing: two courses of the biggest blocks, then a slope back to the wall.
	k.surf(Vector3(0, 0, STEP), RIGHT, Vector3.DOWN, [Vector2(0, -FOOTING), Vector2(LONG, -FOOTING), Vector2(LONG, 0), Vector2(0, 0)], OUT, BIG_FOOT, BIG_FOOT)
	k.patch(Vector3(0, PLINTH, 0), Vector3(LONG, PLINTH, 0), Vector3(LONG, FOOTING, STEP), Vector3(0, FOOTING, STEP), Vector3(0, 1, 1), BIG_FOOT)
	piece(0, LONG, PLINTH, 3.5, BIG, [])
	piece(0, LONG, 3.5, HEIGHT, WALL, [])
	# Two mouldings: a heavy one at the top of the low part, a thin one far up.
	ledge(BAND - 0.42, 0.2, 0.12)
	ledge(BAND - 0.22, 0.22, 0.22)
	ledge(11.6, 0.24, 0.12)
	for i in 5: proud_stone(k.rnd.randf_range(0.1, LONG - 1.2), k.rnd.randf_range(1.7, 4.3), k.rnd.randf_range(0.55, 1.05), k.rnd.randf_range(0.34, 0.5))
	for i in 3: soot(k.rnd.randf_range(0.5, LONG - 0.5), BAND - 0.42, k.rnd.randf_range(0.6, 1.1), k.rnd.randf_range(1.0, 1.9), 0.06)
	for i in 3: soot(k.rnd.randf_range(0.5, LONG - 0.5), HEIGHT - 0.8, k.rnd.randf_range(0.8, 1.4), k.rnd.randf_range(1.6, 3.4), 0.03)
	# Damp that has run out of the plinth's joint.
	for i in 2: soot(k.rnd.randf_range(0.5, LONG - 0.5), FOOTING, k.rnd.randf_range(0.8, 1.5), FOOTING, STEP + 0.02)
	match kind:
		"a": wall_buttress(1.1, 1.8)
		"b": repair(0.5, 1.95, [[0.0, 0.0, 1.5], [0.25, 0.42, 1.7], [0.1, 0.84, 1.15], [0.5, 1.26, 0.8]])
		"c": repair(1.9, 2.9, [[0.2, 0.0, 0.8], [0.0, 0.42, 1.3], [0.35, 0.84, 1.1]])
	# Stones that carry the walk.
	for i in 5: k.block(Vector3(0.25 + i * 0.8, HEIGHT - 0.75, 0), Vector3(0.6 + i * 0.8, HEIGHT - 0.1, 0.26), ["trim_wall"], "eswd")
	ledge(HEIGHT - 0.12, 0.2, 0.32)
	k.block(Vector3(0, HEIGHT + 0.08, -0.22), Vector3(LONG, HEIGHT + 0.6, 0.24), WALL, "nsu", ["trim_wall"])


func ledge(y: float, high: float, out: float) -> void:
	var x := 0.0
	while x < LONG - 0.01:
		var e := minf(x + k.rnd.randf_range(0.8, 1.35), LONG)
		if LONG - e < 0.4: e = LONG
		k.block(Vector3(x, y, 0), Vector3(e - 0.015, y + high, out - k.rnd.randf_range(0.0, 0.025)), ["trim_wall"], "eswud")
		x = e


func proud_stone(x: float, y: float, w: float, h: float) -> void:
	k.block(Vector3(x, y, 0), Vector3(x + w, y + h, 0.035), ["trim_wall"], "eswu")


## Newer, paler stones where the wall has been mended. rows: [left, foot, width] of each course.
func repair(x: float, y: float, rows: Array) -> void:
	for r in rows:
		var a: float = x + r[0]
		var end: float = a + r[2]
		while a < end - 0.05:
			var e := minf(a + k.rnd.randf_range(0.34, 0.62), end)
			if end - e < 0.2: e = end
			k.block(Vector3(a, y + r[1], 0), Vector3(e - 0.012, y + r[1] + 0.41, 0.025 + k.rnd.randf_range(0, 0.02)), ["trim_wall"], "eswu")
			a = e


## Broad at the foot and narrower above the band, ending in a slope well below the walk.
func wall_buttress(x: float, w: float) -> void:
	var out := 0.5
	pier(Vector3(x - 0.12, 0, 0), Vector3(x + w + 0.12, FOOTING, out), BIG_FOOT, "esw", true)
	k.patch(Vector3(x, PLINTH, out - 0.1), Vector3(x + w, PLINTH, out - 0.1), Vector3(x + w + 0.12, FOOTING, out), Vector3(x - 0.12, FOOTING, out), Vector3(0, 1, 1), BIG_FOOT)
	for s in [[x, x - 0.12, -1], [x + w, x + w + 0.12, 1]]:
		k.patch(Vector3(s[0], PLINTH, 0), Vector3(s[0], PLINTH, out - 0.1), Vector3(s[1], FOOTING, out), Vector3(s[1], FOOTING, 0), Vector3(s[2], 0.3, 0), BIG_FOOT)
	pier(Vector3(x, PLINTH, 0), Vector3(x + w, BAND, out - 0.1), BIG, "esw", true)
	k.block(Vector3(x - 0.08, BAND - 0.22, 0), Vector3(x + w + 0.08, BAND, out), ["trim_wall"], "eswud")
	var top := HEIGHT - 4.8
	pier(Vector3(x + 0.2, BAND, 0), Vector3(x + w - 0.2, top, 0.32), WALL, "esw", true)
	k.patch(Vector3(x + 0.2, top + 0.6, 0), Vector3(x + w - 0.2, top + 0.6, 0), Vector3(x + w - 0.2, top, 0.36), Vector3(x + 0.2, top, 0.36), Vector3(0, 1, 1), ["trim_wall"])


func battlements() -> void:
	k.block(Vector3(0, HEIGHT, 0), Vector3(0.45, HEIGHT + 0.75, LONG), WALL, "wu", ["trim_wall"])
	for i in 3:
		var z := 0.2 + i * 1.333
		k.block(Vector3(0, HEIGHT + 0.75, z), Vector3(0.45, HEIGHT + 1.5, z + 0.85), WALL, "nesw")
		k.block(Vector3(-0.05, HEIGHT + 1.5, z - 0.05), Vector3(0.5, HEIGHT + 1.62, z + 0.9), ["trim_wall"], "neswud")
