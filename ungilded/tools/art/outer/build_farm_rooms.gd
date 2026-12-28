extends "res://tools/art/outer/build_life.gd"
## Builds the props of the overgrown farm rooms (life_barn_*, life_mill_*, life_tunnel_*).
##   Godot --headless --path . -s tools/art/outer/build_farm_rooms.gd

## Weathered brown timber (bark), field stone (stone), straw (blade), old roof shingles (petal_a), the dark inside of things (petal_b).
const BARN := {
	2: "2b211d 3c2f28 504035 655243 7b6653 917b65 a8927a c0ab92",
	3: "37322f 4a443e 5c554c 6f675b 837a6b 978d7c aba18f c0b7a6",
	4: "5a4424 6e5630 86693a 9e8048 b69858 c8ac6a d8c084 e8d4a0",
	5: "35211d 4a2f28 613e34 784f41 8d6250 a07662 b28b76 c4a28d",
	6: "0c0d14 0c0d14 10111a 10111a 14151f 14151f 181924 181924",
}


func _initialize() -> void:
	dress("life_barn", BARN)
	look = "life_barn"
	# The ruin in the farmyard: the whole back wall, one side, and what is left of the other two.
	keep("barn_back", barn_wall.bind(11.0, [3.0, 3.1, 3.1, 3.0, 2.6, 3.0, 3.1, 2.9, 2.2, 1.5, 1.9], [6, 21, 22, 37], 1001))
	keep("barn_side", barn_wall.bind(5.0, [3.0, 3.0, 2.7, 2.1, 1.3], [9, 14], 1002))
	keep("barn_stub", barn_wall.bind(2.0, [1.7, 0.9], [4], 1003))
	keep("barn_low", barn_wall.bind(3.0, [0.5, 1.5, 0.7], [2, 3, 9], 1004))
	keep("barn_rafters", rafters.bind(1005))
	keep("barn_door", door_leaf.bind(1006))
	keep("barn_door_flat", func(): at_place(Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.05), Vector3(0, 0.07, 1.0)), door_leaf.bind(1007)))
	keep("barn_post", barn_post.bind(1008))
	for i in 2:
		keep("barn_stall_" + "ab"[i], stall.bind(3.0, i == 1, 1010 + i))
	keep("barn_rail", loft_rail.bind(3.0, 1013))
	keep("barn_loft_front", loft_front.bind(2.84, 1014))
	for i in 3:
		keep("barn_hay_" + "abc"[i], hay.bind([0.85, 0.6, 0.42][i], [0.95, 0.62, 0.34][i], 1015 + i))
	keep("mill_house", mill_house.bind(1020))
	keep("mill_wheel", mill_wheel.bind(1021))
	keep("mill_stones", mill_stones.bind(1022))
	keep("tunnel_shut", tunnel.bind(false, 1030))
	keep("tunnel_open", tunnel.bind(true, 1031))
	quit()


## Upright boards on a frame, on a foot of field stone, along X. The frame faces +z. tops: the height of each metre.
## gone: the boards, counted from -x, that have dropped off.
func barn_wall(long: float, tops: Array, gone: Array, seed: int) -> void:
	rnd.seed = seed
	var half := long * 0.5
	var top := func(x: float) -> float: return tops[clampi(int(x + half), 0, tops.size() - 1)]
	bare = true
	courses(-half, half, 0.46, 0.0, func(x: float): return minf(top.call(x), 0.5), 0.0, 0.24, 0.46)
	bare = false
	for i in tops.size():
		block(Vector3(-half + 0.5 + i, 0.21, 0), Vector3(1.0, 0.4, 0.4), Basis.IDENTITY, "stone", 0.8, 0.0)
	var foot := 0.46
	var k := 0
	var x := -half + 0.12
	while x < half - 0.05:
		var high: float = top.call(x) + rnd.randf_range(-0.16, 0.12)
		if not k in gone and high > foot + 0.2:
			timber(Vector3(x, foot, -0.1), Vector3(x + rnd.randf_range(-0.025, 0.025), minf(high, foot + 0.98), -0.1), Vector3.BACK, 0.215, 0.045, 0.05 + rnd.randf_range(0.0, 0.3))
			var y := foot + 0.98
			while y < high:
				timber(Vector3(x, y, -0.1), Vector3(x, minf(high, y + 0.98), -0.1), Vector3.BACK, 0.215, 0.045, 0.05 + rnd.randf_range(0.0, 0.3))
				y += 0.98
		x += 0.24
		k += 1
	var posts := maxi(2, roundi(long / 1.9) + 1)
	for i in posts:
		var at := -half + 0.1 + (long - 0.2) * i / (posts - 1)
		var high: float = top.call(clampf(at, -half + 0.1, half - 0.1)) + 0.08
		if high > 0.9:
			plank(Vector3(at, foot - 0.02, 0.03), Vector3(at, high, 0.03), 0.17, 0.17, 0.1)
	for y: float in [1.15, 2.1, 2.86]:
		var from := -half
		for i in tops.size() + 1:
			var here: bool = i < tops.size() and tops[i] > y + 0.05
			if not here:
				var to := -half + i
				if to - from > 0.5:
					plank(Vector3(from + 0.02, y, 0.0), Vector3(to - 0.02, y, 0.0), 0.13, 0.13, 0.22)
				from = -half + i + 1


## Three rafters that slid off the back wall, still holding a few battens. The high end is at -z.
func rafters(seed: int) -> void:
	rnd.seed = seed
	for r in [[-1.0, 2.5, 1.5, 0.05], [0.0, 2.35, 1.65, 0.05], [1.05, 1.1, 1.3, 0.05]]:
		plank(Vector3(r[0], r[1], -1.55), Vector3(r[0] + rnd.randf_range(-0.25, 0.25), r[3], r[2]), 0.13, 0.16, 0.12)
	for k in 5:
		var t := 0.12 + k * 0.17
		var at := Vector3(-1.05, 2.58, -1.55).lerp(Vector3(-1.05, 0.14, 1.55), t)
		plank(at, at + Vector3(2.0 if k < 3 else 1.1, rnd.randf_range(-0.12, 0.02), rnd.randf_range(-0.1, 0.1)), 0.09, 0.035, 0.25)
	for k in 9:
		var at := Vector3(rnd.randf_range(-1.1, 0.4), 0, 0)
		var t := rnd.randf_range(0.1, 0.5)
		at.y = lerpf(2.6, 0.2, t)
		at.z = lerpf(-1.55, 1.55, t)
		block(at, Vector3(0.32, 0.03, 0.4), Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.UP, rnd.randf_range(-0.2, 0.2)), "petal_a", rnd.randf_range(0.0, 0.4), 0.02)


## One leaf of a barn door, upright, facing +z.
func door_leaf(seed: int) -> void:
	rnd.seed = seed
	for k in 7:
		if k == 5:
			continue
		var x := -0.72 + k * 0.24
		for part in [[0.04, 1.02], [1.02, 2.02 - rnd.randf_range(0.0, 0.12)]]:
			timber(Vector3(x, part[0], 0), Vector3(x, part[1], 0), Vector3.BACK, 0.225, 0.045, rnd.randf_range(0.0, 0.25))
	for y in [0.34, 1.7]:
		plank(Vector3(-0.83, y, 0.045), Vector3(0.83, y, 0.045), 0.06, 0.16, 0.05)
	timber(Vector3(-0.78, 0.42, 0.05), Vector3(0.78, 1.62, 0.05), Vector3.BACK, 0.13, 0.05, 0.1)
	for y in [0.34, 1.7]:
		block(Vector3(-0.72, y, 0.09), Vector3(0.26, 0.07, 0.03), Basis.IDENTITY, "petal_b", 0.4, 0.01)


## A post on a pad stone with two braces and the stub of its tie beam, cut off where the roof is out of the picture.
func barn_post(seed: int) -> void:
	rnd.seed = seed
	bare = true
	block(Vector3(0, 0.09, 0), Vector3(0.56, 0.2, 0.56), Basis(Vector3.UP, 0.1), "stone", 0.1, 0.05)
	bare = false
	plank(Vector3(0, 0.16, 0), Vector3(0, 2.75, 0), 0.25, 0.25, 0.08)
	for s in [-1.0, 1.0]:
		plank(Vector3(s * 0.08, 1.85, 0), Vector3(s * 0.72, 2.55, 0), 0.12, 0.13, 0.18)
	plank(Vector3(-1.05, 2.66, 0), Vector3(1.05, 2.66, 0), 0.22, 0.22, 0.05)
	stick(Vector3(0, 1.5, 0.12), Vector3(0, 1.56, 0.3), 0.04)


## A low partition along X with a stout post at the open end (+x).
func stall(long: float, broken: bool, seed: int) -> void:
	rnd.seed = seed
	var half := long * 0.5
	for y in 4:
		var from := -half
		while from < half - 0.1:
			var to := minf(from + 1.0, half)
			if not (broken and y > 1 and from > -0.6 and from < 0.6):
				timber(Vector3(from, 0.17 + y * 0.25, 0), Vector3(to, 0.17 + y * 0.25 - (0.1 if broken and from > 0.4 else 0.0), 0), Vector3.BACK, 0.235, 0.05, rnd.randf_range(0.0, 0.25))
			from = to
	for x in [-half + 0.08, 0.0, half - 0.08]:
		var high := 1.6 if x > 0.5 else 1.12
		plank(Vector3(x, -0.05, 0.02), Vector3(x, high, 0.02), 0.16, 0.16, 0.1)
	if not broken:
		plank(Vector3(-half, 1.17, 0), Vector3(half - 0.05, 1.17, 0), 0.17, 0.07, 0.0)


func loft_rail(long: float, seed: int) -> void:
	rnd.seed = seed
	for k in 3:
		var x := (k - 1) * (long * 0.5 - 0.1)
		plank(Vector3(x, 0, 0), Vector3(x, 0.92, 0), 0.1, 0.1, 0.1)
	plank(Vector3(-long * 0.5, 0.86, 0), Vector3(long * 0.5, 0.84, 0), 0.09, 0.07, 0.0)
	plank(Vector3(-long * 0.5, 0.46, 0), Vector3(long * 0.12, 0.45, 0), 0.07, 0.05, 0.2)


## What is under the edge of the loft: posts, a beam and boards over the dark, 1 m high along X.
func loft_front(long: float, seed: int) -> void:
	rnd.seed = seed
	var half := long * 0.5
	block(Vector3(0, 0.45, -0.1), Vector3(long, 0.94, 0.04), Basis.IDENTITY, "petal_b", 0.0, 0.0)
	for k in int(long / 0.245):
		if k in [4, 9]:
			continue
		var x := -half + 0.12 + k * 0.245
		timber(Vector3(x, -0.02, -0.03), Vector3(x, 0.92 if k != 5 else 0.6, -0.03), Vector3.BACK, 0.215, 0.045, rnd.randf_range(0.15, 0.45))
	for x in [-half + 0.09, 0.0, half - 0.09]:
		plank(Vector3(x, -0.05, 0.04), Vector3(x, 0.94, 0.04), 0.17, 0.17, 0.1)
	plank(Vector3(-half, 0.95, 0.03), Vector3(half, 0.95, 0.03), 0.18, 0.15, 0.05)


## A heap of hay: a lumpy mound with stalks standing out of it.
func hay(reach: float, high: float, seed: int) -> void:
	rnd.seed = seed
	var rings := 6
	var sides := 16
	var p := []
	for r in rings + 1:
		var t := float(r) / rings
		var row := []
		for s in sides:
			var a := TAU * s / sides
			var wide := reach * sin(t * PI * 0.5) * (1.0 + 0.12 * sin(a * 3.0 + seed) + rnd.randf_range(-0.06, 0.06))
			row.append(Vector3(cos(a) * wide, high * (1.0 - pow(t, 1.9)) * (1.0 + 0.08 * sin(a * 2.0 + seed)), sin(a) * wide * 0.86))
		p.append(row)
	for r in rings:
		for s in sides:
			var g := (s + 1) % sides
			var dim := rnd.randf_range(0.05, 0.4) + 0.15 * r / rings
			if r > 0:
				facet(p[r][s], p[r][g], p[r + 1][g], "blade", Vector3.DOWN * 9, dim)
			facet(p[r][s], p[r + 1][g], p[r + 1][s], "blade", Vector3.DOWN * 9, dim)
	for k in int(260 * reach * reach + 40):
		var a := rnd.randf() * TAU
		var t := sqrt(rnd.randf())
		var at := Vector3(cos(a) * reach * t, high * (1.0 - pow(t, 2.6)) + 0.01, sin(a) * reach * t * 0.86)
		var turn := rnd.randf() * TAU
		stalk_of_hay(at, at + Vector3(cos(turn) * 0.2, rnd.randf_range(-0.1, 0.09), sin(turn) * 0.2))
	for k in int(70 * reach):
		var a := rnd.randf() * TAU
		var far := reach * rnd.randf_range(0.95, 1.4)
		var at := Vector3(cos(a) * far, 0.02, sin(a) * far * 0.86)
		var turn := rnd.randf() * TAU
		stalk_of_hay(at, at + Vector3(cos(turn), 0.02, sin(turn)) * 0.2)


func stalk_of_hay(a: Vector3, b: Vector3) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.014
	var dim := rnd.randf_range(0.0, 0.45)
	var up := [Vector3.UP, Vector3.UP, Vector3.UP]
	tri([a - side, a + side, b + side], up, "blade", [Vector2(2, 30), Vector2(4, 30), Vector2(4, 12)], [dim, dim, dim])
	tri([a - side, b + side, b - side], up, "blade", [Vector2(2, 30), Vector2(4, 12), Vector2(2, 12)], [dim, dim, dim])


## The mill, 5.6 m along X and 3.7 deep: a stone ground floor, boards above it and a shingled roof with a hole. The door is on
## the south face (+z) and the wheel stands against the east one.
func mill_house(seed: int) -> void:
	rnd.seed = seed
	var half := Vector2(2.8, 1.85)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2)
		var long: float = half.x if side % 2 == 0 else half.y
		var away: float = half.y if side % 2 == 0 else half.x
		at_place(Transform3D(turn, turn * Vector3(0, 0, away - 0.2)), mill_face.bind(long, side))
	block(Vector3(0, 1.4, 0), Vector3(half.x * 2 - 0.5, 2.6, half.y * 2 - 0.5), Basis.IDENTITY, "petal_b", 0.0, 0.0)
	# Gable ends, then the roof.
	for s in [-1.0, 1.0]:
		for k in 15:
			var z := -1.72 + k * 0.246
			var high := 2.72 + (1.0 - absf(z) / 1.95) * 1.75
			timber(Vector3(s * 2.72, 2.66, z), Vector3(s * 2.72, minf(high, 3.6), z), Vector3.RIGHT, 0.225, 0.05, rnd.randf_range(0.05, 0.35))
			if high > 3.6:
				timber(Vector3(s * 2.72, 3.6, z), Vector3(s * 2.72, high, z), Vector3.RIGHT, 0.225, 0.05, rnd.randf_range(0.05, 0.35))
	plank(Vector3(-3.1, 4.52, 0), Vector3(3.1, 4.4, 0), 0.16, 0.16, 0.1)
	for s in [-1.0, 1.0]:
		var foot := Vector3(0, 2.52, s * 2.3)
		var ridge := Vector3(0, 4.58, 0)
		for k in 6:
			var x := -2.95 + k * 1.18
			plank(Vector3(x, foot.y - 0.12, foot.z - s * 0.03), Vector3(x, ridge.y - 0.3, 0), 0.1, 0.12, 0.3)
		var rows := 11
		for r in rows:
			var at := foot.lerp(ridge, (r + 0.4) / rows)
			var x := -3.05
			while x < 3.05:
				var wide := rnd.randf_range(0.24, 0.42)
				var hole: bool = s > 0 and Vector2(x - 1.35, (r - 6.5) * 0.3).length() < 0.75 + rnd.randf_range(-0.1, 0.15)
				if not hole and rnd.randf() > 0.015:
					var sag := -0.1 * sin((x + 3.05) / 6.1 * PI) * (r / float(rows))
					block(at + Vector3(x + wide * 0.5, sag, 0), Vector3(wide - 0.015, 0.045, 0.36), Basis(Vector3.RIGHT, s * 0.73) * Basis(Vector3.UP, rnd.randf_range(-0.04, 0.04)),
						"moss" if rnd.randf() < 0.07 else "petal_a", rnd.randf_range(0.0, 0.42), 0.015)
				x += wide


## One face of the mill along X, its outside at +z.
func mill_face(half: float, side: int) -> void:
	var door := side == 0
	bare = true
	var top := func(x: float) -> float: return 0.12 if door and absf(x + 0.9) < 0.52 else 1.5
	courses(-half, half, 0.42, 0.0, top, 0.0, 0.25, 0.44)
	bare = false
	var x := -half + 0.12
	while x < half:
		var window := side == 0 and absf(x - 1.2) < 0.38
		if window:
			timber(Vector3(x, 1.48, 0.1), Vector3(x, 1.75, 0.1), Vector3.BACK, 0.225, 0.05, rnd.randf_range(0.05, 0.3))
			timber(Vector3(x, 2.4, 0.1), Vector3(x, 2.68, 0.1), Vector3.BACK, 0.225, 0.05, rnd.randf_range(0.05, 0.3))
		else:
			timber(Vector3(x, 1.48, 0.1), Vector3(x, 2.1, 0.1), Vector3.BACK, 0.225, 0.05, rnd.randf_range(0.05, 0.3))
			timber(Vector3(x, 2.1, 0.1), Vector3(x, 2.68, 0.1), Vector3.BACK, 0.225, 0.05, rnd.randf_range(0.05, 0.3))
		x += 0.238
	plank(Vector3(-half - 0.05, 1.5, 0.14), Vector3(half + 0.05, 1.5, 0.14), 0.12, 0.15, 0.05)
	for s in [-1.0, 1.0]:
		plank(Vector3(s * half, 1.5, 0.12), Vector3(s * half, 2.7, 0.12), 0.18, 0.18, 0.05)
	if door:
		for s in [-1.0, 1.0]:
			plank(Vector3(-0.9 + s * 0.56, 0, 0.2), Vector3(-0.9 + s * 0.56, 1.5, 0.2), 0.12, 0.14, 0.05)
			plank(Vector3(1.2 + s * 0.42, 1.7, 0.14), Vector3(1.2 + s * 0.42, 2.46, 0.14), 0.09, 0.09, 0.05)
		plank(Vector3(0.7, 1.74, 0.16), Vector3(1.7, 1.74, 0.16), 0.12, 0.08, 0.0)
		plank(Vector3(0.7, 2.42, 0.14), Vector3(1.7, 2.42, 0.14), 0.09, 0.09, 0.1)
		# A shutter on one hinge and the door, ajar.
		timber(Vector3(1.86, 1.62, 0.17), Vector3(1.96, 2.38, 0.17), Vector3.BACK, 0.36, 0.04, 0.12)
		var swing := Basis(Vector3.UP, -0.9)
		for k in 4:
			var at := Vector3(-1.4, 0, 0.2) + swing * Vector3(0.12 + k * 0.235, 0, 0)
			timber(at + Vector3.UP * 0.06, at + Vector3.UP * 0.76, swing * Vector3.BACK, 0.22, 0.045, rnd.randf_range(0.0, 0.25))
			timber(at + Vector3.UP * 0.76, at + Vector3.UP * 1.42, swing * Vector3.BACK, 0.22, 0.045, rnd.randf_range(0.0, 0.25))
		block(Vector3(-0.9, 0.06, 0.45), Vector3(1.2, 0.14, 0.5), Basis.IDENTITY, "stone", 0.05, 0.04)


## The wheel, 2.7 m across, its axle along X. Two paddles and part of the near rim are gone.
func mill_wheel(seed: int) -> void:
	rnd.seed = seed
	var radius := 1.3
	for s in [-1.0, 1.0]:
		for i in 16:
			if s > 0 and i in [2, 3]:
				continue
			var a := TAU * i / 16
			var b := TAU * (i + 1) / 16
			for far: float in [radius, radius * 0.8]:
				timber(Vector3(s * 0.32, sin(a) * far, cos(a) * far), Vector3(s * 0.32, sin(b) * far, cos(b) * far), Vector3.RIGHT, 0.15 if far > 1.1 else 0.08, 0.07, rnd.randf_range(0.0, 0.25))
		for i in 8:
			var a := TAU * (i + 0.5) / 8
			timber(Vector3(s * 0.3, 0, 0), Vector3(s * 0.3, sin(a) * radius * 0.98, cos(a) * radius * 0.98), Vector3.RIGHT, 0.09, 0.07, 0.15)
	for i in 16:
		if i in [3, 10]:
			continue
		var a := TAU * (i + 0.5) / 16
		var out_way := Vector3(0, sin(a), cos(a))
		timber(Vector3(-0.36, 0, 0) + out_way * 1.2, Vector3(0.36, 0, 0) + out_way * 1.2, Vector3(0, cos(a), -sin(a)), 0.36, 0.045, rnd.randf_range(0.0, 0.3))
	limb([Vector3(-0.95, 0, 0), Vector3(0.62, 0, 0)], 0.13, 0.13, 8, 0.1)
	cap(Vector3(0.62, 0, 0), Vector3.RIGHT, 0.13, 8, 0.0, "cap")


## Two millstones against each other, one flat and one leaning.
func mill_stones(seed: int) -> void:
	rnd.seed = seed
	bare = true
	at_place(Transform3D(Basis.IDENTITY, Vector3(-0.1, 0, 0.1)), millstone)
	at_place(Transform3D(Basis(Vector3.BACK, 1.15), Vector3(0.72, 0.42, -0.05)), millstone)
	bare = false


func millstone() -> void:
	var n := 14
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := [ring(a) * 0.55, ring(b) * 0.55]
		var up := Vector3.UP * 0.17
		facet(p[0], p[1], p[1] + up, "stone", Vector3.ZERO, 0.25)
		facet(p[0], p[1] + up, p[0] + up, "stone", Vector3.ZERO, 0.25)
		var hole := [ring(a) * 0.11 + up, ring(b) * 0.11 + up]
		facet(p[0] + up, p[1] + up, hole[1], "stone", Vector3.ZERO, 0.0 if i % 2 else 0.12)
		facet(p[0] + up, hole[1], hole[0], "stone", Vector3.ZERO, 0.0 if i % 2 else 0.12)
		facet(hole[0], hole[1], up * 0.7, "petal_b", Vector3.ZERO, 0.4)
	for i in n:
		facet(ring(TAU * i / n) * 0.55, ring(TAU * (i + 1) / n) * 0.55, Vector3.ZERO, "stone", Vector3.UP, 0.4)


## A low way through a cellar wall, facing +z: a timber frame round the dark, or the same place boarded over and heaped with stones.
func tunnel(open: bool, seed: int) -> void:
	rnd.seed = seed
	if open:
		block(Vector3(0, 0.62, 0.0), Vector3(1.0, 1.24, 0.06), Basis.IDENTITY, "petal_b", 0.0, 0.0)
		for s in [-1.0, 1.0]:
			plank(Vector3(s * 0.56, -0.04, 0.08), Vector3(s * 0.53, 1.34, 0.07), 0.15, 0.17, 0.1)
		plank(Vector3(-0.76, 1.36, 0.08), Vector3(0.78, 1.33, 0.08), 0.19, 0.19, 0.05)
		for at in [[-0.82, 0.3, 0.24], [0.84, 0.36, 0.2], [0.62, 0.52, 0.14], [-0.5, 0.5, 0.12]]:
			block(Vector3(at[0], at[2] * 0.45, at[1]), Vector3(at[2] * 1.5, at[2], at[2] * 1.2), Basis(Vector3.UP, at[0] * 5), "stone", -1.0, 0.04)
		return
	courses(-0.62, 0.62, 0.16, 0.05, func(x: float): return 1.36 - 0.12 * absf(x), 0.0, 0.2, 0.3)
	for k in 3:
		timber(Vector3(-0.72, 0.35 + k * 0.38, 0.17), Vector3(0.74, 0.4 + k * 0.37, 0.17), Vector3.BACK, 0.17, 0.04, rnd.randf_range(0.0, 0.25))
