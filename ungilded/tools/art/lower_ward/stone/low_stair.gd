extends "res://tools/art/lower_ward/stone/wide_stair.gd"
## Draft of the lower stair: 4 m wide, 1.5 m up from z 6.4 to z 2, then a level landing to z 0. Same stone, wear and coping
## as wide_stair. The risers stand where the walked slope reaches them, so a tread is 0.25 m deep in the middle and up to 0.6 m at the ends.

const HIGH := 1.5
const COUNT := 12
const LOW := 0.42
## The walked ground, z and height, from the height grid in WARD_HOOKS.md.
const SLOPE := [Vector2(6.5, 0.0), Vector2(6.0, 0.125), Vector2(5.0, 0.5), Vector2(4.0, 1.0), Vector2(3.0, 1.375), Vector2(2.0, 1.5)]
## The map's ground follows the slope, so at the back of a step it stands 0.05 m over the step's height. The map sets the stair 0.05 m up.
## The back of each step rises this far over its height, to cover the ground where the front is worn.
const BACK := 0.012
var fronts := []


func body() -> void:
	for i in COUNT: fronts.append(at_height((i + 0.4) * HIGH / COUNT))
	fronts.append(0.0)
	for i in COUNT: tread(i)
	for x in [0.0, WIDE - SIDE]: wall(x)


func at_height(h: float) -> float:
	for i in SLOPE.size() - 1:
		if h <= SLOPE[i + 1].y: return lerpf(SLOPE[i].x, SLOPE[i + 1].x, (h - SLOPE[i].y) / (SLOPE[i + 1].y - SLOPE[i].y))
	return 2.0


func tread(i: int) -> void:
	var z: float = fronts[i]
	var back: float = fronts[i + 1] - 0.03
	var y := HIGH * (i + 1) / COUNT
	var low := HIGH * i / COUNT
	var x := SIDE
	var end := WIDE - SIDE
	while x < end - 0.01:
		var e := minf(x + k.rnd.randf_range(0.7, 1.2), end)
		if end - e < 0.4: e = end
		var give := k.rnd.randf_range(-0.008, 0.008)
		for j in 2:
			var a := lerpf(x, e - 0.014, j / 2.0)
			var b := lerpf(x, e - 0.014, (j + 1) / 2.0)
			var ya := y + give - worn(a) * 0.6
			var yb := y + give - worn(b) * 0.6
			var t := Vector2(k.rnd.randf(), 0)
			var ra := maxf(0.0, y + BACK - ya) if i < COUNT - 1 else 0.0
			var rb := maxf(0.0, y + BACK - yb) if i < COUNT - 1 else 0.0
			var up := 0.06 / (z - back)
			k.patch(Vector3(a, ya + ra, back), Vector3(b, yb + rb, back), Vector3(b, yb, z), Vector3(a, ya, z), UP, ["step"], Vector2(t.x, 0.25))
			k.patch(Vector3(a, ya + ra * up + 0.004, z - 0.06), Vector3(b, yb + rb * up + 0.004, z - 0.06), Vector3(b, yb + 0.004, z), Vector3(a, ya + 0.004, z), UP, ["nose"], t)
			k.patch(Vector3(a, ya, z), Vector3(b, yb, z), Vector3(b, low - 0.05, z), Vector3(a, low - 0.05, z), OUT, ["riser"], t)
		x = e


## A low parapet that follows the slope, with a pillar at its foot and one at the head of the steps.
func wall(x: float) -> void:
	var foot := 6.4
	var head := 2.6
	var line := [Vector2(0, 0), Vector2(0, LOW), Vector2(LONG - foot, LOW), Vector2(LONG - head, HIGH + LOW), Vector2(LONG, HIGH + LOW), Vector2(LONG, 0)]
	for s in [["e", Vector3(x + SIDE, 0, LONG), 1.0], ["w", Vector3(x, 0, 0), -1.0]]:
		at_wall(s[1], s[0], func() -> void:
			k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, line.map(func(q: Vector2) -> Vector2: return Vector2(q.x if s[2] > 0 else LONG - q.x, -q.y)), OUT, ["wall_ab"], ["wall_foot"]))
	var ends := []
	for i in 6: ends.append([lerpf(foot, head, i / 5.0), HIGH * i / 5.0])
	ends.append([1.3, HIGH])
	ends.append([0.0, HIGH])
	for i in ends.size() - 1:
		var off := k.rnd.randf_range(-0.02, 0.02)
		var top := LOW + 0.07 + k.rnd.randf_range(-0.012, 0.012)
		k.beam(Vector3(x + SIDE / 2 + off, ends[i][1] + top, ends[i][0]), Vector3(x + SIDE / 2 + off, ends[i + 1][1] + top, ends[i + 1][0] + 0.01), SIDE + 0.14, 0.18, "coping", UP, "soue")
	for q in [[LONG - 0.68, 0.0, 1.35], [1.75, HIGH, 0.95]]: post_stone(x, q[0], q[1], q[2])
	k.lantern(Vector3(x + SIDE / 2, 1.3, LONG + 0.24))
	k.beam(Vector3(x + SIDE / 2, 1.32, LONG), Vector3(x + SIDE / 2, 1.32, LONG + 0.28), 0.05, 0.05, "iron")


func post_stone(x: float, z: float, y: float, h: float) -> void:
	k.block(Vector3(x - 0.05, 0.0, z), Vector3(x + SIDE + 0.05, y + h, z + 0.68), ["wall_big_a"], "nesw")
	k.block(Vector3(x - 0.13, y + h, z - 0.08), Vector3(x + SIDE + 0.13, y + h + 0.16, z + 0.76), ["trim_wall"], "neswud")
	k.block(Vector3(x + 0.03, y + h + 0.16, z + 0.08), Vector3(x + SIDE - 0.03, y + h + 0.34, z + 0.6), ["trim_wall"], "neswu")
	if y < 1: k.block(Vector3(x - 0.1, 0, z - 0.04), Vector3(x + SIDE + 0.1, 0.35, z + 0.73), ["wall_foot"], "neswu")
