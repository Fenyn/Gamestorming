extends "ground.gd"
## The places where the ward goes on and the player can't. Run this file to build the whole street kit.

const RISE := 0.27
const RUN := 0.23
const HALF := 0.46

func extra(list: Dictionary) -> void:
	super(list)
	list["edge_stair_gate"] = stair_gate
	list["edge_rope_rail"] = rope_rail
	list["edge_cart"] = cart
	list["edge_bar_gate"] = bar_gate
	list["edge_fallen_stair_upper"] = stair_upper
	list["edge_fallen_stair_lower"] = stair_lower
	list["edge_drop_rail"] = drop_rail
	list["lower_roofs"] = lower_roofs


## A short heavy chain of solid links, each turned a quarter from the last.
func heavy_chain(points: Array) -> void:
	var run := 0.0
	var turned_link := false
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var d: Vector3 = points[i + 1] - a
		while run < d.length():
			var p := a + d.normalized() * run
			var up := d.cross(Vector3.UP).normalized() if turned_link else Vector3.UP
			plank(p - d.normalized() * 0.05, p + d.normalized() * 0.05, 0.02, 0.06, "iron_edge" if turned_link else "worn", up, 0.0)
			turned_link = not turned_link
			run += 0.075
		run -= d.length()


## Upright iron bars from x0 to x1, with two flat rails.
func bars(x0: float, x1: float, count: int, foot: float, top: float, z := 0.0) -> void:
	for i in count:
		var x := lerpf(x0, x1, (i + 0.5) / count)
		tube([Vector3(x, foot, z), Vector3(x + rnd.randf_range(-0.012, 0.012), top, z), Vector3(x, top + 0.12, z)], [0.028, 0.028, 0.004], "iron_edge", 4, Vector3.BACK, false)
	for y in [foot + 0.18, top - 0.16]: plank(Vector3(x0, y, z), Vector3(x1, y, z), 0.05, 0.09, "iron")


func padlock(p: Vector3) -> void:
	block(p + Vector3(-0.07, -0.16, -0.03), p + Vector3(0.07, 0, 0.04), "iron", 0.015, 0.003)
	tube(arc(p, Vector3(0.045, 0, 0), Vector3(0, 0.07, 0), 0, PI, 4), 0.013, "iron_edge", 3, Vector3.BACK, false)


## Bars between two stone posts, half way up the wide stair. Two leaves, chained.
func stair_gate() -> void:
	for side in [-1, 1]:
		var x: float = side * 1.72
		block(Vector3(x - 0.28, -0.05, -0.28), Vector3(x + 0.28, 0.34, 0.28), "stone_b", 0.05, 0.015)
		block(Vector3(x - 0.23, 0.32, -0.23), Vector3(x + 0.23, 1.22, 0.23), "stone_a", 0.04, 0.012)
		block(Vector3(x - 0.225, 1.23, -0.225), Vector3(x + 0.225, 2.12, 0.225), "stone_b", 0.04, 0.012)
		block(Vector3(x - 0.29, 2.1, -0.29), Vector3(x + 0.29, 2.26, 0.29), "stone_a", 0.04, 0.012)
		at(Vector3(x, 0, 0), turned.bind([[2.25, 0.33], [2.4, 0.03]], "stone_b", "", 4, true, PI / 4))
		bars(side * 0.03 if side > 0 else -1.5, 1.5 if side > 0 else -0.03, 7, 0.1, 1.94)
		plank(Vector3(side * 0.06, 0.08, 0), Vector3(side * 0.06, 2.0, 0), 0.07, 0.07, "iron", Vector3.BACK)
		plank(Vector3(side * 1.46, 0.32, 0.01), Vector3(side * 0.1, 1.74, 0.01), 0.06, 0.02, "iron", Vector3.BACK)
	heavy_chain([Vector3(-0.21, 1.12, 0.05), Vector3(-0.1, 0.99, 0.075), Vector3(0.02, 0.95, 0.085), Vector3(0.12, 1.0, 0.075), Vector3(0.21, 1.12, 0.05)])
	padlock(Vector3(0.02, 0.9, 0.09))


## A low rail and a slack rope in front of the packed alley.
func rope_rail() -> void:
	for k in 3:
		var x := -0.92 + k * 0.92
		beam(Vector3(x, -0.02, 0), Vector3(x + rnd.randf_range(-0.03, 0.03), 0.75 - 0.04 * (k % 2), 0), 0.14, 0.14, "timber_b" if k == 1 else "timber_a", Vector3.BACK, 0.02)
	plank(Vector3(-1.0, 0.38, 0.08), Vector3(0.05, 0.41, 0.08), 0.045, 0.12, "timber_a")
	plank(Vector3(-0.08, 0.43, 0.1), Vector3(1.0, 0.36, 0.08), 0.045, 0.11, "timber_b")
	for k in 2:
		var x := -0.92 + k * 0.92
		rope(range(5).map(func(i: int) -> Vector3: return Vector3(x + i * 0.23, 0.64 + hang(i * 0.23, 0.92, 0.1 + 0.05 * k), 0.0)), 0.028)
		rope(range(5).map(func(i: int) -> Vector3: return Vector3(x + i * 0.23, 0.55 + hang(i * 0.23, 0.92, 0.3 - 0.08 * k), 0.12)), 0.026)
	# Somebody has left a rag on the rope.
	cloth([[Vector3(0.3, 0.3, -0.05), Vector3(0.62, 0.34, -0.05)], [Vector3(0.31, 0.545, 0.0), Vector3(0.63, 0.55, 0.0)], [Vector3(0.3, 0.33, 0.15), Vector3(0.6, 0.3, 0.16)], [Vector3(0.33, 0.13, 0.15), Vector3(0.62, 0.06, 0.17)]], "linen", Vector3(0, 0.5, 1))
	for k in 3: at(Vector3(-0.92 + k * 0.92, 0.61, 0), turned.bind([[0, 0.112], [0.06, 0.112]], "rope", "", 5))


func crate(s: Vector3) -> void:
	var h := s / 2
	block(-h, h, "timber_b", 0.0, 0.006, "", true)
	for z in [-h.z, h.z]:
		for y in [-h.y + 0.035, h.y - 0.035]: plank(Vector3(-h.x - 0.012, y, z), Vector3(h.x + 0.012, y, z), 0.035, 0.07, "timber_a")
		for x in [-h.x + 0.035, h.x - 0.035]: plank(Vector3(x, -h.y, z), Vector3(x, h.y, z), 0.036, 0.07, "timber_a", Vector3.RIGHT)


func wheel(r: float) -> void:
	turned([[-0.045, r - 0.085], [-0.04, r], [0.04, r], [0.045, r - 0.085], [-0.045, r - 0.085]], "timber_edge", "", 12, true)
	turned([[-0.035, r + 0.004], [-0.034, r + 0.014], [0.034, r + 0.014], [0.035, r + 0.004]], "worn", "", 12, true)
	turned([[-0.09, 0.06], [-0.08, 0.09], [0.08, 0.09], [0.1, 0.05]], "timber_b", "iron", 6, true)
	for k in 7: plank(spoke(k, 7) * 0.06, spoke(k, 7) * (r - 0.07), 0.045, 0.055, "timber_a")


## A handcart jammed across the lane. One wheel stands on the kerb, the other has lost its grip, and the load slides off to the south.
func cart() -> void:
	at(Vector3(0, 0.62, -0.25), func() -> void:
		for k in 5: plank(Vector3(-0.44 + k * 0.22, 0, -1.0), Vector3(-0.44 + k * 0.22, 0, 0.95), 0.21, 0.05, "timber_a" if k % 2 else "timber_b")
		for side in [-1, 1]:
			beam(Vector3(side * 0.5, -0.07, -1.1), Vector3(side * 0.44, -0.07, 1.62), 0.1, 0.11, "timber_a")
			for z in [-0.85, 0.0, 0.8]: plank(Vector3(side * 0.56, -0.06, z), Vector3(side * 0.62, 0.42, z), 0.07, 0.07, "timber_b", Vector3.BACK)
			for y in [0.14, 0.34]:
				if side < 0 or y < 0.2: plank(Vector3(side * (0.55 + y * 0.12), y, -0.98), Vector3(side * (0.55 + y * 0.12), y + 0.01, 0.92), 0.035, 0.15, "timber_a" if y < 0.2 else "timber_b")
			at(Vector3(side * 0.74, -0.12, -0.1), wheel.bind(0.5), Vector3(0, 0, PI / 2 + side * 0.05))
		plank(Vector3(-0.52, 0.19, -1.0), Vector3(0.52, 0.19, -1.0), 0.04, 0.32, "timber_b")
		tube([Vector3(-0.8, -0.12, -0.1), Vector3(0.8, -0.12, -0.1)], 0.045, "iron_edge", 5)
		at(Vector3(-0.2, 0.31, -0.6), crate.bind(Vector3(0.55, 0.5, 0.5)), Vector3(0, 0.12, 0.03))
		at(Vector3(-0.14, 0.76, -0.58), crate.bind(Vector3(0.42, 0.36, 0.42)), Vector3(0.05, -0.3, -0.06))
		at(Vector3(0.28, 0.22, 0.1), crate.bind(Vector3(0.44, 0.34, 0.52)), Vector3(0.1, 0.35, -0.12))
		at(Vector3(0.24, 0.05, -0.62), sack_body.bind(1.25, 1.0, "sacking"), Vector3(0, 0.4, -0.1))
		at(Vector3(-0.2, 0.03, 0.06), sack_body.bind(1.15, 1.05, "sacking"), Vector3(0.2, 0, 0.1))
		at(Vector3(-0.1, 0.06, 0.62), sack_body.bind(1.1, 1.0, "sacking"), Vector3(0.75, 0.2, 0))
		rope([Vector3(-0.62, 0.42, -0.85), Vector3(-0.42, 0.98, -0.62), Vector3(0.1, 0.97, -0.55), Vector3(0.5, 0.52, -0.3), Vector3(0.58, 0.1, 0.0)], 0.022), Vector3(0.2, 0.22, 0.14))
	# What has already come off.
	at(Vector3(0.2, 0.19, 1.17), crate.bind(Vector3(0.46, 0.36, 0.42)), Vector3(0, 0.7, 0.04))
	at(Vector3(-0.55, 0.12, 1.1), sack_body.bind(1.05, 1.0, "sacking"), Vector3(1.25, -0.9, 0))
	for i in 5: at(Vector3(rnd.randf_range(0.72, 0.96), 0.0, rnd.randf_range(0.95, 1.45)), turned.bind([[0.0, 0.03], [0.05, 0.055], [0.1, 0.02]], "turnip", "turnip", 5))


## A barred gate in a timber frame, chained shut.
func bar_gate() -> void:
	for side in [-1, 1]:
		beam(Vector3(side * 0.87, -0.03, 0), Vector3(side * 0.87, 2.24, 0), 0.26, 0.28, "timber_b" if side > 0 else "timber_a", Vector3.BACK, 0.03, 0.01)
		at(Vector3(side * 0.75, 2.12, 0), corbel.bind(0.3, 0.3, 0.2), Vector3(0, 0.0 if side < 0 else PI, 0))
	beam(Vector3(-1.0, 2.26, 0), Vector3(1.0, 2.23, 0), 0.3, 0.28, "timber_a", Vector3.UP, 0.03, 0.01)
	block(Vector3(-0.76, -0.04, -0.16), Vector3(0.76, 0.06, 0.16), "stone_b", 0.02, 0.01)
	bars(-0.72, 0.72, 7, 0.1, 1.86)
	for x in [-0.7, 0.7]: plank(Vector3(x, 0.08, 0), Vector3(x, 1.92, 0), 0.06, 0.06, "iron", Vector3.BACK)
	heavy_chain([Vector3(0.5, 1.16, 0.05), Vector3(0.56, 1.05, 0.08), Vector3(0.74, 1.0, 0.165), Vector3(1.0, 1.04, 0.165)])
	heavy_chain([Vector3(0.5, 0.86, 0.05), Vector3(0.58, 0.95, 0.08), Vector3(0.76, 0.9, 0.165), Vector3(1.0, 0.93, 0.165)])
	padlock(Vector3(0.56, 0.98, 0.09))


## A piece of a flight that climbs from the origin to -X: two side beams with the treads let in between them. `gone` lists the treads that are missing.
func flight(treads: int, gone := [], splinter_low := false, splinter_high := false) -> void:
	var slope := Vector3(-RUN, RISE, 0)
	var up := Vector3(RISE, RUN, 0).normalized()
	for side in [-1, 1]:
		var a := Vector3(0.02, 0.02, side * HALF)
		var b: Vector3 = a + slope * (treads + 0.25 - 0.3 * (side + 1) / 2.0)
		beam(a, b, 0.1, 0.29, "timber_b", up, 0.012, 0.008)
		if splinter_high: splinter(b, slope.normalized(), up)
		if splinter_low: splinter(a, -slope.normalized(), up)
	for i in treads:
		if i in gone: continue
		var p := slope * (i + 0.5) + Vector3(0, 0.09, 0)
		beam(p + Vector3(0, 0, -HALF + 0.03), p + Vector3(0, rnd.randf_range(-0.012, 0.012), HALF - 0.03), 0.27, 0.06, "timber_a", Vector3.UP, 0.012, 0.006)


## Where a beam has snapped: three long points of torn wood.
func splinter(p: Vector3, d: Vector3, up: Vector3) -> void:
	for k in 3: beam(p + up * (0.09 - k * 0.09) - d * 0.04, p + up * (0.08 - k * 0.07) + d * [0.24, 0.12, 0.17][k], 0.085, 0.085, "timber_edge", up, 0.0, 0.004, 0.12)


## An outside stair that has come down in a gap 2 m wide. It climbed from the wall at x 1 to a landing on the wall at x -1. The street is at +Z.
## Two models with one origin, the middle of the gap. The upper one hangs from the wall at x -1: the landing and its last two treads.
func stair_upper() -> void:
	# The landing, on two brackets in the west wall.
	for z in [-0.38, 0.38]:
		beam(Vector3(-1.02, 2.33, z), Vector3(-0.42, 2.33, z), 0.13, 0.15, "timber_b", Vector3.UP, 0.015)
		beam(Vector3(-1.0, 1.72, z), Vector3(-0.5, 2.28, z), 0.11, 0.11, "timber_b", Vector3.UP, 0.012)
	block(Vector3(-1.02, 1.6, -0.52), Vector3(-0.92, 1.78, 0.52), "timber_b", 0.012, 0.008)
	for k in 3: beam(Vector3(-0.92 + k * 0.2, 2.44, -0.56 + 0.03 * k), Vector3(-0.92 + k * 0.2, 2.44, 0.55 - 0.02 * k), 0.19, 0.06, "timber_a", Vector3.UP, 0.012)
	# What is left of its rail.
	beam(Vector3(-0.48, 2.36, -0.5), Vector3(-0.45, 3.2, -0.5), 0.1, 0.1, "timber_b", Vector3.BACK, 0.015)
	beam(Vector3(-1.0, 3.08, -0.5), Vector3(-0.49, 3.1, -0.5), 0.08, 0.09, "timber_a", Vector3.UP, 0.012)
	beam(Vector3(-1.0, 2.76, -0.5), Vector3(-0.49, 2.75, -0.5), 0.06, 0.08, "timber_a", Vector3.UP, 0.0)
	beam(Vector3(-0.44, 3.06, -0.5), Vector3(-0.1, 2.62, -0.47), 0.08, 0.09, "timber_a", Vector3.UP, 0.0, 0.006, 0.25)
	beam(Vector3(-0.48, 2.36, 0.5), Vector3(-0.42, 2.78, 0.5), 0.1, 0.1, "timber_b", Vector3.BACK, 0.0, 0.006, 0.35)
	# The last two treads sag from it.
	at(Vector3(-0.4 + RUN * 2, 2.36 - RISE * 2, 0), flight.bind(2, [], true), Vector3(0.05, 0, -0.05))


## The lower half of the same stair, off its line and rolled over on the rubble.
func stair_lower() -> void:
	at(Vector3(0.93, 0.3, 0.1), flight.bind(4, [2], false, true), Vector3(0.2, -0.16, 0.24))
	# Rubble, high under the flight and against both walls.
	at(Vector3(-0.25, 0, -0.1), lump.bind([[0.0, 0.76, 0.86], [0.3, 0.68, 0.66], [0.62, 0.48, 0.44], [0.86, 0.24, 0.24]], "stone_b", 9, 0.06))
	at(Vector3(0.62, 0, -0.42), lump.bind([[0.0, 0.4, 0.46], [0.36, 0.34, 0.36], [0.72, 0.2, 0.22]], "stone_b", 8, 0.05))
	for q in [[-0.72, 0.62, 0.5, 0.3], [-0.3, 0.2, 0.78, 0.2], [0.3, 0.14, 0.8, 0.24], [0.74, 0.15, 0.68, 0.26], [0.36, 0.66, -0.5, 0.2], [-0.74, 0.16, 0.74, 0.25], [-0.66, 0.95, -0.2, 0.24], [0.02, 0.12, 1.02, 0.15], [0.55, 0.1, 1.0, 0.14], [-0.5, 0.12, -0.86, 0.2], [0.3, 0.14, -0.88, 0.22], [-0.3, 0.5, -0.62, 0.24], [0.1, 0.36, -0.74, 0.27], [0.62, 0.5, -0.72, 0.25], [-0.72, 0.4, -0.66, 0.26], [0.36, 0.78, -0.46, 0.2], [0.82, 0.16, -0.84, 0.2]]:
		var s: float = q[3] / 1.7
		at(Vector3(q[0], q[1], q[2]), func() -> void: block(Vector3(-s, -s * 0.6, -s * 0.75), Vector3(s, s * 0.6, s * 0.75), "stone_a", 0.02, s * 0.15), Vector3(rnd.randf_range(-0.35, 0.35), rnd.randf() * TAU, rnd.randf_range(-0.3, 0.3)))
	# Long timbers that came down with it. They lie the same way and close the gap from wall to wall.
	beam(Vector3(-0.94, 0.76, 0.52), Vector3(0.95, 1.33, 0.34), 0.14, 0.17, "timber_b", Vector3.UP, 0.015, 0.01)
	beam(Vector3(-0.94, 1.24, -0.72), Vector3(0.94, 0.8, -0.46), 0.13, 0.16, "timber_b", Vector3.UP, 0.015, 0.01)
	beam(Vector3(-0.96, 0.3, 0.8), Vector3(0.7, 0.62, 0.62), 0.12, 0.15, "timber_a", Vector3.UP, 0.012, 0.01, 0.4)
	# Loose treads.
	plank(Vector3(-0.92, 1.3, -0.4), Vector3(-0.42, 1.0, 0.34), 0.26, 0.055, "timber_a")
	plank(Vector3(0.1, 0.06, 0.94), Vector3(0.8, 0.24, 0.86), 0.24, 0.05, "timber_a")


## A rail on a stone lip, 4 m wide. The street ends here.
func drop_rail() -> void:
	var x := -2.0
	for w in [0.95, 1.1, 0.9, 1.05]:
		block(Vector3(x + 0.008, -0.35, -0.24), Vector3(x + w - 0.008, 0.2 - rnd.randf() * 0.025, 0.24), "stone_a" if w > 1.0 else "stone_b", 0.05, 0.014)
		x += w
	for k in 4:
		var px := -1.86 + k * 1.24
		beam(Vector3(px, 0.1, 0), Vector3(px + rnd.randf_range(-0.05, 0.05), 0.9, 0.03 * (k % 2)), 0.15, 0.15, "timber_b" if k % 2 else "timber_a", Vector3.BACK, 0.0)
		block(Vector3(px - 0.1, 0.17, -0.1), Vector3(px + 0.1, 0.24, 0.1), "iron", 0.0, 0.003)
	plank(Vector3(-2.0, 0.84, 0.0), Vector3(-0.55, 0.83, 0.02), 0.1, 0.11, "timber_a")
	plank(Vector3(-0.7, 0.8, 0.02), Vector3(2.0, 0.86, 0.0), 0.1, 0.11, "timber_b")
	plank(Vector3(-2.0, 0.52, 0.0), Vector3(0.72, 0.5, 0.02), 0.07, 0.09, "timber_b")
	# The low rail has come loose at one end, and rope does its work.
	plank(Vector3(0.55, 0.52, 0.08), Vector3(1.9, 0.27, 0.12), 0.07, 0.09, "timber_a")
	rope([Vector3(0.62, 0.62, 0.0), Vector3(1.2, 0.52, 0.03), Vector3(1.86, 0.63, 0.0)], 0.024)


## Two steep roofs below the lip, to the south (+Z), in 4 x 4 m. The origin is the west end of the drop rail, at street level.
## The 3 m east of them stay open: the drain falls there.
func lower_roofs() -> void:
	house(Vector3(1.02, -0.35, 0.35), 1.56, 3.5, 1.9)
	at(Vector3(2.08, -0.8, 2.35), house.bind(Vector3.ZERO, 2.3, 1.82, 1.9, -0.8), Vector3(0, PI / 2, 0))


## A house with its gable to the south. top is the north end of its ridge, `steep` the height of the roof, `low` how far the caller has moved it down.
func house(top: Vector3, wide: float, deep: float, steep: float, low := 0.0) -> void:
	at(top, func() -> void:
		var h := wide / 2
		var foot := -5.4 - top.y - low
		var south := deep - 0.25
		for side in [-1, 1]:
			for i in 4:
				for k in 4:
					var p := []
					for q in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
						var t: float = q[0] / 4.0
						p.append(Vector3(side * (h + 0.22) * t, -(steep + 0.4) * t - sin(q[1] / 4.0 * PI) * 0.08 - (0.05 if q[0] in [1, 2] else 0.0), deep * q[1] / 4.0))
					poly(p, Vector3(side, 0.5, 0), "shingle", [Vector2(0, 0), Vector2(64, 0), Vector2(64, 40), Vector2(0, 40)])
			for z in [0.03, south + 0.22]: plank(Vector3(side * 0.02, -0.06, z), Vector3(side * (h + 0.2), -steep - 0.36, z), 0.1, 0.15, "timber_a", Vector3.UP)
			picture(Vector3(side * h, -steep, south if side > 0 else 0.0), Vector3(0, 0, -south if side > 0 else south), Vector3(0, foot + steep, 0), "daub_b")
		plank(Vector3(0, 0.0, 0), Vector3(0, -0.02, deep + 0.03), 0.16, 0.13, "timber_b")
		# The two gables, daub and a rail each. The south one has a post, a second rail and lit windows.
		for side in [-1, 1]:
			lay([Vector3(0, -0.1, south), Vector3(side * h, -steep, south), Vector3(0, -steep, south)], Vector3.BACK, "daub_b", Vector3.RIGHT)
			lay([Vector3(0, -0.1, 0.01), Vector3(side * h, -steep, 0.01), Vector3(0, -steep, 0.01)], Vector3.FORWARD, "daub_b", Vector3.RIGHT)
		picture(Vector3(-h, -steep, south), Vector3(wide, 0, 0), Vector3(0, foot + steep, 0), "daub_b")
		picture(Vector3(h, -steep, 0.01), Vector3(-wide, 0, 0), Vector3(0, foot + steep, 0), "daub_b")
		plank(Vector3(-h, -steep, south + 0.04), Vector3(h, -steep - 0.03, south + 0.04), 0.12, 0.18, "timber_b")
		plank(Vector3(-h, -steep, 0.04), Vector3(h, -steep, 0.04), 0.08, 0.18, "timber_b")
		plank(Vector3(-h * 0.52, -steep * 0.52, south + 0.04), Vector3(h * 0.52, -steep * 0.5, south + 0.04), 0.1, 0.13, "timber_a")
		plank(Vector3(0, -steep, south + 0.03), Vector3(0, -0.2, south + 0.03), 0.13, 0.08, "timber_b", Vector3.BACK)
		for x in [-h + 0.07, h - 0.07]: plank(Vector3(x, foot, south + 0.03), Vector3(x, -steep, south + 0.03), 0.15, 0.09, "timber_b", Vector3.BACK)
		var pane := minf(0.42, h * 0.52)
		var panes := [Vector3(-h * 0.5 - pane / 2, -steep - 0.26, south + 0.03)]
		if h > 0.7: panes.append_array([Vector3(h * 0.5 - pane / 2, -steep - 1.3, south + 0.03), Vector3(-0.09 - h * 0.34, -steep * 0.6, south + 0.03)])
		for o in panes:
			var wide_pane: float = pane if o.y < -steep else h * 0.34
			picture(o, Vector3(wide_pane, 0, 0), Vector3(0, -wide_pane * 1.4, 0), "pane", true)
			plank(o + Vector3(-0.05, -wide_pane * 1.4 - 0.04, 0.02), o + Vector3(wide_pane + 0.05, -wide_pane * 1.4 - 0.04, 0.02), 0.12, 0.08, "timber_a")
		var c := maxf(0.13, h * 0.2)
		block(Vector3(h * 0.42 - c, -steep * 0.62, deep * 0.3), Vector3(h * 0.42 + c, 0.12, deep * 0.3 + c * 2), "brick", 0.0, 0.01)
		block(Vector3(h * 0.42 - c - 0.05, 0.1, deep * 0.3 - 0.05), Vector3(h * 0.42 + c + 0.05, 0.19, deep * 0.3 + c * 2 + 0.05), "stone_b", 0.0, 0.01))
