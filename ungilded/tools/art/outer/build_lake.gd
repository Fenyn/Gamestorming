extends "res://tools/art/outer/build_quarry.gd"
## Builds what the lake has of its own: its sand (life_lake_sand), the dock, the rowing boat, the ducks' nest and eggs, and the reeds to cut.
##   Godot --headless --path . -s tools/art/outer/build_lake.gd
## The sand follows the shore of assets/world/screens/f2_lake.txt, so run tools/world/homestead/draw_lake.py first.

const LAKE_LOOKS := {
	"life_sand": {3: "7c684c 8c7757 9b8564 a99371 b69f7c c1ab88 cbb694 d5c1a1"},
	# Weathered wood (bark row), old red paint outside (stone row).
	"life_boat": {2: "33291f 463829 5a4936 6e5b45 837057 98856b ac9a80 c0b097", 3: "4a2320 5c2a25 6e322b 7f3b32 8f463b 9d5548 ad6c5d c08d7f"},
	# Buff eggs (petal_b row), down and dry stalks.
	"life_nest": {4: "4a3a22 5c492b 705a36 856c43 9a8053 af9566 c3ab7e d6c199", 2: "4a3a22 5c492b 705a36 856c43 9a8053 af9566 c3ab7e d6c199", 6: "6e4a34 8e6246 aa7c5a c29670 d4ad88 e2c4a2 eed8bc f7ebd8", 3: "4a3d2c 5b4c38 6c5b45 7e6c54 917e65 a49178 b7a58c c9b9a2"},
}
## Metres between the points of the sand.
const GRAIN := 0.42

var rows: PackedStringArray


func _initialize() -> void:
	for name: String in LAKE_LOOKS:
		dress(name, LAKE_LOOKS[name])
	read_map()
	look = "life_sand"
	keep("lake_sand", sand.bind(1201))
	look = "life_wood"
	keep("lake_dock", dock.bind(1210))
	look = "life_boat"
	keep("lake_boat", boat.bind(1220))
	look = "life_nest"
	keep("duck_nest", nest.bind(1230))
	keep("duck_eggs", eggs.bind(1231))
	look = "life_wet"
	keep("reed_stand", reeds.bind(30, 1.55, 0.4, 1240))
	quit()


func read_map() -> void:
	var text := FileAccess.get_file_as_string("res://assets/world/screens/f2_lake.txt").replace("\r", "")
	rows = text.split("\n\n")[1].strip_edges().split("\n")


func tile(x: int, y: int) -> String:
	return rows[clampi(y, 0, rows.size() - 1)][clampi(x, 0, rows[0].length() - 1)]


## Metres from a point to the nearest edge between land and water: over 0 on land, under 0 on the water.
func from_shore(x: float, z: float) -> float:
	var wet := tile(floori(x), floori(z)) in "~="
	var best := 9.0
	for j in range(floori(z) - 6, floori(z) + 7):
		for i in range(floori(x) - 6, floori(x) + 7):
			if (tile(i, j) in "~=") != wet:
				var dx := maxf(maxf(i - x, x - i - 1), 0.0)
				var dz := maxf(maxf(j - z, z - j - 1), 0.0)
				best = minf(best, sqrt(dx * dx + dz * dz))
	return -best if wet else best


## How high the ground the party walks on stands at the corner of four tiles: 0.25 m down where one of them is water.
func corner(x: int, y: int) -> float:
	var wet := false
	for t in [tile(x, y), tile(x - 1, y), tile(x, y - 1), tile(x - 1, y - 1)]:
		if t == "=":
			return 0.0
		wet = wet or t == "~"
	return -0.25 if wet else 0.0


func ground_at(x: float, z: float) -> float:
	var i := floori(x)
	var j := floori(z)
	return lerpf(lerpf(corner(i, j), corner(i + 1, j), x - i), lerpf(corner(i, j + 1), corner(i + 1, j + 1), x - i), z - j)


## A rim of sand on the land, and the shallows that run out from it. The water's colour comes from how deep the sand lies.
func sand(seed: int) -> void:
	rnd.seed = seed
	var bends := FastNoiseLite.new()
	bends.seed = seed
	bends.frequency = 0.13
	var wide := int(rows[0].length() / GRAIN)
	var deep := int(rows.size() / GRAIN)
	var at := {}
	# How far inside the sand's edge each point is. The edge is cut where this is 0.
	var inner := {}
	for i in wide + 1:
		for j in deep + 1:
			var k := Vector2i(i, j)
			var x := (i + rnd.randf_range(-0.28, 0.28)) * GRAIN
			var z := (j + rnd.randf_range(-0.28, 0.28)) * GRAIN
			var d := from_shore(x, z)
			var reach := 1.0 + 0.4 * bends.get_noise_2d(x, z)
			# The drawn bank bulges over the ground the party walks on.
			var y := ground_at(x, z) + 0.014 + 0.1 * sin(PI * clampf(d / 1.5, 0.0, 1.0))
			if d < 0.0:
				var out := -d / reach
				y = -0.235 - 0.12 * out - 0.045 * out * out
			# The river keeps its bed as far as the middle of the lake.
			y -= 0.95 * smoothstep(1.7, 0.7, from_river(x, z)) * smoothstep(0.2, -0.6, d)
			at[k] = Vector3(x, y, z)
			var rim := clampf(1.15 + 1.1 * bends.get_noise_2d(x * 1.7 + 90.0, z * 1.7), 0.72, 2.0) - 0.7 * smoothstep(11.0, 8.5, z) * smoothstep(23.0, 21.5, x)
			inner[k] = minf(rim - d, (y + 0.93) * 4.0)
	for i in wide:
		for j in deep:
			var c := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			for t in [[c[0], c[1], c[2]], [c[0], c[2], c[3]]]:
				var cut := []
				for k in 3:
					var a: Vector2i = t[k]
					var b: Vector2i = t[(k + 1) % 3]
					if inner[a] >= 0.0:
						cut.append(at[a])
					if (inner[a] >= 0.0) != (inner[b] >= 0.0):
						cut.append(at[a].lerp(at[b], inner[a] / (inner[a] - inner[b])))
				if cut.size() < 3:
					continue
				var middle: Vector3 = (cut[0] + cut[1] + cut[2]) / 3.0
				var under := maxf(0.0, -0.235 - middle.y)
				var damp := 0.3 if absf(from_shore(middle.x, middle.z) - 0.1) < 0.3 else 0.0
				for k in range(1, cut.size() - 1):
					facet(cut[0], cut[k], cut[k + 1], "stone", cut[0] + Vector3.DOWN * 9, damp + 0.55 * minf(under, 0.6) + rnd.randf_range(0.0, 0.08))


## Metres from the middle of the river's bed.
func from_river(x: float, z: float) -> float:
	var bed := [Vector2(19.5, -1), Vector2(19.6, 10.5), Vector2(22.4, 13.6), Vector2(27.5, 16.5)]
	var best := 99.0
	for k in 3:
		best = minf(best, Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), bed[k], bed[k + 1])))
	return best


## The posts and beams of the dock, 7 m along +X and 3 m wide. The boards are the map's own. The origin is the middle of the landward end.
func dock(seed: int) -> void:
	rnd.seed = seed
	for side in [-1.0, 1.0]:
		var z: float = side * 1.56
		plank(Vector3(-0.35, -0.12, z), Vector3(7.1, -0.12, z), 0.12, 0.26, 0.2)
		for k in 5:
			var tall := 0.62 if k == 4 or k == 2 and side > 0.0 else rnd.randf_range(0.1, 0.2)
			var x := 0.3 + k * 1.68
			plank(Vector3(x, -1.0, z + side * 0.13), Vector3(x + rnd.randf_range(-0.03, 0.03), tall, z + side * 0.13), 0.2, 0.2, 0.05 + 0.05 * (k % 3))
			block(Vector3(x, tall + 0.015, z + side * 0.13), Vector3(0.23, 0.05, 0.23), Basis(Vector3.UP, 0.06 * k), "bark", 0.0, 0.0)
	plank(Vector3(7.08, -0.12, -1.6), Vector3(7.08, -0.12, 1.6), 0.12, 0.26, 0.15)
	# The rope the boat is tied with, from the middle post on the south side.
	var from := Vector3(3.66, 0.42, 1.69)
	for turn in 3:
		pipe(from + Vector3.DOWN * 0.05 * turn, from + Vector3.DOWN * (0.05 * turn + 0.045), 0.145, 0.145, 8, 0.0, "bark")
	var before := from + Vector3(0.0, -0.05, 0.13)
	for k in 6:
		var t := (k + 1) / 6.0

		var here := from + Vector3(0.62 * t, -0.05 - 0.24 * t - 0.3 * sin(PI * t) * 0.6, 0.13 + 0.55 * t)
		pipe(before, here, 0.022, 0.022, 5, 0.0, "bark")
		before = here


## A small rowing boat, its bow at +X, 3.1 m long. The origin is on the water. Its floor lies over the water, so none shows inside.
func boat(seed: int) -> void:
	rnd.seed = seed
	var parts := 10
	var hull := []
	for i in parts + 1:
		var t := -1.0 + 2.0 * i / parts
		var x := t * 1.55
		var half := 0.6 * pow(maxf(0.0, 1.0 - pow(maxf(t, 0.0), 2.3)), 0.75) * (1.0 - 0.3 * pow(maxf(-t, 0.0), 2.0))
		var top := 0.34 + 0.15 * t * t
		var rake := 0.12 * maxf(t, 0.0) * maxf(t, 0.0)
		hull.append([Vector3(x - rake, -0.3 + 0.16 * t * t, 0), Vector3(x - rake * 0.6, -0.12 + 0.1 * t * t, half * 0.72), Vector3(x, 0.12 + 0.06 * t * t, half * 0.95), Vector3(x + rake * 0.4, top, half)])
	for side in [-1.0, 1.0]:
		var flip := Vector3(1, 1, side)
		for i in parts:
			for s in 3:
				var q := [hull[i][s] * flip, hull[i + 1][s] * flip, hull[i + 1][s + 1] * flip, hull[i][s + 1] * flip]
				var middle := Vector3((q[0].x + q[1].x) * 0.5, 0.3, 0)
				var dim := [0.5, 0.28, 0.06][s] + rnd.randf_range(0.0, 0.09) as float
				for k in [[0, 1, 2], [0, 2, 3]]:
					var out: Vector3 = (q[k[1]] - q[k[0]]).cross(q[k[2]] - q[k[0]]).normalized() * 0.02
					out *= signf(out.dot(q[k[0]] - middle))
					facet(q[k[0]] + out, q[k[1]] + out, q[k[2]] + out, "stone", middle, dim)
					var inner: Vector3 = (q[k[0]] + q[k[1]] + q[k[2]]) / 3.0
					facet(q[k[0]], q[k[1]], q[k[2]], "bark", inner + (inner - middle) * 4.0, 0.18 + 0.08 * s)
			plank(hull[i][3] * flip, hull[i + 1][3] * flip, 0.075, 0.05, 0.0)
	# The flat stern, seen from both sides.
	var s: Array = hull[0]
	for side in [-1.0, 1.0]:
		var flip := Vector3(1, 1, side)
		for k in 3:
			var low: Vector3 = s[k] * flip
			var high: Vector3 = s[k + 1] * flip
			for look_from in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				var region := "stone" if look_from.x > 0 else "bark"
				var push: Vector3 = -look_from * 0.012
				facet(low + push, high + push, Vector3(high.x, high.y, 0) + push, region, low + look_from, 0.2)
				facet(low + push, Vector3(high.x, high.y, 0) + push, Vector3(low.x, low.y, 0) + push, region, low + look_from, 0.24)
	plank(s[3] * Vector3(1, 1, -1), s[3], 0.08, 0.06, 0.0)
	# The floor under its boards, from side to side.
	for i in parts:
		var a: Vector3 = hull[i][2] * Vector3(1, 0, 0.92) + Vector3.UP * 0.05
		var b: Vector3 = hull[i + 1][2] * Vector3(1, 0, 0.92) + Vector3.UP * 0.05
		for t in [[a, b, b * Vector3(1, 1, -1)], [a, b * Vector3(1, 1, -1), a * Vector3(1, 1, -1)]]:
			facet(t[0], t[1], t[2], "bark", a + Vector3.DOWN * 9, 0.5)
	# Floor boards, two seats, the stern seat.
	for z in [-0.3, -0.1, 0.1, 0.3]:
		plank(Vector3(-1.38, 0.07, z), Vector3(1.05 - absf(z) * 0.9, 0.07, z), 0.19, 0.03, rnd.randf_range(0.2, 0.4))
	for seat in [[-0.35, 0.55], [0.55, 0.5], [-1.3, 0.44]]:
		plank(Vector3(seat[0], 0.22, -seat[1]), Vector3(seat[0], 0.22, seat[1]), 0.24, 0.04, 0.02)
	# The oars lie in it, blades to the bow.
	for side in [-1.0, 1.0]:
		var a := Vector3(-1.05, 0.29, side * 0.2)
		var b := Vector3(0.95, 0.32, side * 0.13)
		pipe(a, b, 0.024, 0.024, 6, 0.0, "bark")
		plank(b, b + Vector3(0.42, 0.03, -side * 0.02), 0.12, 0.025, 0.0)


## A bowl of dry stalks on trampled reed.
func nest(seed: int) -> void:
	rnd.seed = seed
	for k in 120:
		var a := k * 2.39996 + rnd.randf_range(-0.2, 0.2)
		var out := rnd.randf_range(0.15, 0.3)
		var way := ring(a + PI * 0.5 + rnd.randf_range(-0.5, 0.5))
		var at := ring(a) * out + Vector3.UP * (0.03 + 0.5 * (out - 0.15) * rnd.randf_range(0.6, 1.4))
		dry_stalk(at - way * 0.12, at + way * rnd.randf_range(0.1, 0.2) + Vector3.UP * rnd.randf_range(-0.03, 0.04), 0.014)
	for k in 40:
		var a := k * 2.39996
		var at := ring(a) * rnd.randf_range(0.28, 0.5) + Vector3.UP * 0.02
		dry_stalk(at, at + ring(a + rnd.randf_range(-0.9, 0.9)) * rnd.randf_range(0.12, 0.26), 0.013)
	var floor_at := Vector3.UP * 0.035
	for k in 10:
		facet(floor_at, floor_at + ring(TAU * k / 10) * 0.2 + Vector3.UP * 0.03, floor_at + ring(TAU * (k + 1) / 10) * 0.2 + Vector3.UP * 0.03, "stone", Vector3.DOWN * 9, 0.5)


## What lies in the nest on a good morning.
func eggs(seed: int) -> void:
	rnd.seed = seed
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		var turn := Basis(Vector3.UP, a + 1.0) * Basis(Vector3.RIGHT, 1.25)
		var at := ring(a) * 0.088 + Vector3.UP * 0.12
		var spot := func(i: int, j: int) -> Vector3:
			var up := PI * i / 6.0
			var round := TAU * j / 9.0
			return at + turn * Vector3(sin(up) * cos(round) * 0.074, cos(up) * 0.1 - 0.02 * sin(up), sin(up) * sin(round) * 0.074)
		for i in 6:
			for j in 9:
				var q := [spot.call(i, j), spot.call(i + 1, j), spot.call(i + 1, j + 1), spot.call(i, j + 1)]
				if i < 5:
					facet(q[0], q[1], q[2], "petal_b", at, 0.05)
				if i > 0:
					facet(q[0], q[2], q[3], "petal_b", at, 0.05)
