extends "yard.gd"
## What crosses the lanes over the heads of the people.

# ---------------------------------------------------------------- overhead
# The origin is the west fixing point on the wall. The piece runs to +X.

## Mended planks on two heavy beams, a rough rail on each side, a bracket under each end and two lanterns.
func plank_bridge() -> void:
	var s: Vector3 = SIZE.bridge
	var d := s.z / 2
	for z in [-d + 0.14, d - 0.14]:
		beam(Vector3(-0.05, -0.19, z), Vector3(s.x + 0.05, -0.19, z), 0.2, 0.24, "timber_b", Vector3.UP, 0.0)
		for side in 2: beam(Vector3(side * s.x, -1.0, z), Vector3(s.x * side + (0.8 if side == 0 else -0.8), -0.27, z), 0.18, 0.18, "timber_a", Vector3.UP, 0.0)
	var x := 0.0
	var i := 0
	while x < s.x - 0.05:
		var b := minf(rnd.randf_range(0.36, 0.5), s.x - x)
		if i != 7: beam(Vector3(x + b / 2, -0.03 + rnd.randf_range(-0.012, 0.012), -d + rnd.randf_range(-0.05, 0.03)), Vector3(x + b / 2, -0.03, d + rnd.randf_range(-0.03, 0.05)), b - 0.025, 0.07, "timber_a" if i % 3 else "timber_b", Vector3.UP, 0.0)
		x += b
		i += 1
	for z in [-d + 0.05, d - 0.05]:
		for k in 3:
			var p := Vector3(0.45 + k * (s.x - 0.9) / 2, -0.1, z)
			beam(p, p + Vector3(rnd.randf_range(-0.04, 0.04), s.y + 0.1 + (0.35 if (k == 0) == (z < 0) and k != 1 else 0.0), 0), 0.13, 0.13, "timber_b", Vector3.BACK, 0.0)
		beam(Vector3(0.0, s.y - 0.12, z + 0.01), Vector3(s.x * 0.56, s.y - 0.06, z + 0.01), 0.07, 0.13, "timber_a", Vector3.UP, 0.0)
		beam(Vector3(s.x * 0.46, s.y - 0.1, z - 0.02), Vector3(s.x, s.y - 0.07, z - 0.02), 0.07, 0.12, "timber_a", Vector3.UP, 0.0)
	at(Vector3(s.x - 0.45 - 0.14, s.y + 0.28, d - 0.05), lantern.bind(0.95))
	at(Vector3(0.45 + 0.14, s.y + 0.28, -d + 0.05), lantern.bind(0.95))


## A crooked little room on beams between two houses. Its floor is at y 0, its ridge 2.4 m above that.
func covered_bridge() -> void:
	var s: Vector3 = SIZE.room_bridge
	var d := s.z / 2
	var eave := 1.02
	for z in [-d + 0.12, d - 0.12]:
		beam(Vector3(-0.05, -0.16, z), Vector3(s.x + 0.05, -0.16, z), 0.28, 0.32, "timber_b", Vector3.UP, 0.03)
		for side in 2:
			var to: float = 1.0 if side == 0 else -1.0
			beam(Vector3(side * s.x, -1.45, z), Vector3(side * s.x + to * 1.1, -0.3, z), 0.24, 0.24, "timber_a", Vector3.UP, 0.03)
			at(Vector3(side * s.x, -0.3, z), corbel.bind(0.5, 0.42, 0.26), Vector3(0, 0.0 if side == 0 else PI, 0))
	for k in 6: beam(Vector3(0.4 + k * (s.x - 0.8) / 5, -0.06, -d - 0.1), Vector3(0.4 + k * (s.x - 0.8) / 5, -0.06, d + 0.12), 0.17, 0.17, "timber_a", Vector3.UP, 0.02)
	# The two long walls: a sill, a wall plate, posts, daub, crossed braces, a window in the second and fourth bay.
	var bay := s.x / 5
	for side in [-1, 1]:
		var z: float = side * (d - 0.06)
		var face: float = z + side * 0.02
		for k in 5: picture(Vector3((k if side > 0 else k + 1) * bay, eave, face), Vector3(bay * side, 0, 0), Vector3(0, -eave, 0), "daub" if k == 4 and side > 0 else "daub_b")
		beam(Vector3(0, 0.06, z), Vector3(s.x, 0.06, z), 0.2, 0.17, "timber_b", Vector3.UP, 0.02)
		beam(Vector3(0, eave - 0.02, z), Vector3(s.x, eave - 0.05, z), 0.22, 0.18, "timber_a", Vector3.UP, 0.025)
		for k in 6: beam(Vector3(clampf(k * bay, 0.09, s.x - 0.09), 0.1, z), Vector3(clampf(k * bay, 0.09, s.x - 0.09) + rnd.randf_range(-0.03, 0.03), eave - 0.08, z), 0.17, 0.17, "timber_b", Vector3.BACK, 0.0)
		for k in [0, 2, 4]:
			beam(Vector3(k * bay + 0.1, 0.14, z), Vector3((k + 1) * bay - 0.1, eave - 0.12, z), 0.12, 0.13, "timber_a", Vector3.BACK, 0.0)
			if k == 2: beam(Vector3(k * bay + 0.1, eave - 0.12, z), Vector3((k + 1) * bay - 0.1, 0.14, z), 0.13, 0.12, "timber_b", Vector3.BACK, 0.0)
		for k in [1, 3]:
			var o := Vector3(k * bay + 0.24, eave - 0.18, z + side * 0.05)
			picture(o, Vector3(bay - 0.48, 0, 0), Vector3(0, -0.56, 0), "pane", true)
			beam(o + Vector3(-0.09, -0.6, 0), o + Vector3(bay - 0.39, -0.6, 0), 0.16, 0.08, "timber_a", Vector3.UP, 0.0)
			for x in [-0.03, bay - 0.45]: beam(o + Vector3(x, -0.58, 0), o + Vector3(x, 0.03, 0), 0.07, 0.09, "timber_a", Vector3.BACK, 0.0)
	for x in [0.02, s.x - 0.02]: lay([Vector3(x, 0, -d), Vector3(x, 0, d), Vector3(x, eave, d), Vector3(x, eave, -d)], Vector3(signf(x - 1.0), 0, 0), "timber_b", Vector3.BACK)
	for x in [0.02, s.x - 0.02]: lay([Vector3(x, eave, d), Vector3(x, s.y - 0.05, 0), Vector3(x, eave, -d)], Vector3(signf(x - 1.0), 0, 0), "timber_b", Vector3.BACK)
	# One light for both south windows.
	lamp_at(Vector3(s.x / 2, 0.45, d + 0.35))
	# The roof, steep and swaybacked, with a patch of boards.
	for side in [-1, 1]:
		var rows := []
		for i in 4:
			var row := []
			for k in 6:
				var u := k / 5.0
				row.append(Vector3(u * s.x, lerpf(s.y, eave - 0.22, i / 3.0) - sin(u * PI) * 0.1 - (0.03 if i in [1, 2] else 0.0), side * lerpf(0.0, d + 0.18, i / 3.0)))
			rows.append(row)
		for i in 3:
			for k in 5: poly([rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]], Vector3(0, 0.6, side), "shingle", [Vector2(0, 0), Vector2(64, 0), Vector2(64, 40), Vector2(0, 40)])
		beam(Vector3(0, eave - 0.24, side * (d + 0.16)), Vector3(s.x, eave - 0.24, side * (d + 0.16)), 0.09, 0.1, "timber_b", Vector3.UP, 0.0)
	for k in 2: beam(Vector3(3.15 + k * 0.27, 1.95, 0.42), Vector3(3.2 + k * 0.25, 1.28, 0.9), 0.24, 0.04, "timber_a", Vector3(0, 0.6, 1).normalized(), 0.0)
	beam(Vector3(0, s.y - 0.02, 0), Vector3(s.x / 2, s.y - 0.12, 0), 0.16, 0.13, "timber_a", Vector3.UP, 0.02)
	beam(Vector3(s.x / 2 - 0.05, s.y - 0.12, 0), Vector3(s.x, s.y - 0.02, 0), 0.16, 0.13, "timber_a", Vector3.UP, 0.02)


## A beam out of a wall (+X), its brace, a wheel, a rope and an iron hook.
func hoist() -> void:
	var s: Vector2 = SIZE.hoist
	beam(Vector3(-0.05, 0, 0), Vector3(s.x, 0.05, 0), 0.24, 0.26, "timber_a", Vector3.UP, 0.03)
	beam(Vector3(0, -0.95, 0), Vector3(0.95, -0.08, 0), 0.19, 0.19, "timber_b", Vector3.UP, 0.02)
	block(Vector3(0, -1.15, -0.16), Vector3(0.09, 0.3, 0.16), "timber_b", 0.02, 0.006)
	block(Vector3(s.x - 0.42, -0.1, -0.135), Vector3(s.x - 0.32, 0.19, 0.135), "iron", 0.0, 0.003)
	var c := Vector3(s.x - 0.2, -0.3, 0)
	for z in [-0.07, 0.07]: beam(c + Vector3(0, -0.04, z), c + Vector3(0, 0.24, z), 0.07, 0.03, "iron", Vector3.BACK, 0.0)
	at(c, turned.bind([[-0.045, 0.1], [-0.04, 0.17], [0.0, 0.13], [0.04, 0.17], [0.045, 0.1]], "timber_edge", "", 7, true), Vector3(PI / 2, 0, 0))
	var foot := c + Vector3(0.15, -s.y, 0)
	tube([c + Vector3(0.15, 0, 0), foot], 0.026, "rope", 4, Vector3.BACK, false)
	tube([c + Vector3(-0.14, 0.03, 0), Vector3(0.12, -0.7, 0.13), Vector3(0.06, -0.95, 0.15)], 0.024, "rope", 4, Vector3.BACK, false)
	block(foot + Vector3(-0.07, -0.1, -0.05), foot + Vector3(0.07, 0.06, 0.05), "iron", 0.0, 0.003)
	tube(arc(foot + Vector3(0, -0.22, 0), Vector3(0, 0.12, 0), Vector3(0.11, 0, 0), 0, PI * 1.45, 6), 0.03, "iron_edge", 4, Vector3.BACK)


## How far a line of length l hangs down at x.
func hang(x: float, l: float, sag: float) -> float:
	var t := x / l
	return -4.0 * sag * t * (1.0 - t)


## Washing on a cord from wall to wall. Each thing hangs in two halves, so that it folds a little.
func washing_line(l: float, version: int) -> void:
	var sag := 0.3 + 0.05 * version
	tube(range(9).map(func(i: int) -> Vector3: return Vector3(l * i / 8.0, hang(l * i / 8.0, l, sag), 0)), 0.014, "rope", 3, Vector3.UP, false)
	var things: Array = [["wash_rag", "wash_shirt", "wash_breeches", "wash_cloth"], ["wash_sheet", "wash_rag", "wash_shirt"], ["wash_breeches", "wash_cloth", "wash_rag", "wash_rag", "wash_shirt"]][version]
	if l > 4.5: things = things + [["wash_sheet"], ["wash_breeches"], ["wash_rag"]][version]
	var total := 0.0
	for t in things: total += regions[t][2] / PPM
	var gap := (l - 0.7 - total) / things.size()
	var x := 0.35 + gap / 2
	for t in things:
		var r: Array = regions[t]
		var w: float = r[2] / PPM
		var h: float = r[3] / PPM
		var out := rnd.randf_range(-0.09, 0.09)
		for half in 2:
			var a := x + w * half / 2
			var b := a + w / 2
			var za := 0.03 if half else 0.0
			var zb := 0.0 if half else 0.03
			poly([Vector3(a, hang(a, l, sag), za * 0.4), Vector3(b, hang(b, l, sag), zb * 0.4), Vector3(b, hang(b, l, sag) - h, zb * 3 + out), Vector3(a, hang(a, l, sag) - h, za * 3 + out)], Vector3.BACK, t, [Vector2(r[2] * half / 2.0, 0), Vector2(r[2] * (half + 1) / 2.0, 0), Vector2(r[2] * (half + 1) / 2.0, r[3]), Vector2(r[2] * half / 2.0, r[3])])
		for q in [x + 0.06, x + w - 0.06]: block(Vector3(q - 0.014, hang(q, l, sag) - 0.05, -0.022), Vector3(q + 0.014, hang(q, l, sag) + 0.045, 0.03), "timber_edge", 0.0, 0.0)
		x += w + gap


## Two slack cables, tied together in one place, an iron eye at each end.
func cable(l: float) -> void:
	for c in [[0.16 * l, 0.0], [0.11 * l, 0.05]]:
		tube(range(9).map(func(i: int) -> Vector3: return Vector3(l * i / 8.0, hang(l * i / 8.0, l, c[0]), c[1] + 0.02 * sin(i))), 0.028, "iron", 4, Vector3.UP, false)
	for x in [0.0, l]: block(Vector3(x - 0.05, -0.09, -0.07), Vector3(x + 0.05, 0.08, 0.12), "iron_edge", 0.0, 0.004)
	var y := hang(l * 0.3, l, 0.135 * l)
	block(Vector3(l * 0.3 - 0.03, y - 0.09, -0.04), Vector3(l * 0.3 + 0.03, y + 0.1, 0.1), "rope", 0.0, 0.004)
