extends "res://tools/art/scenery/build_scenery.gd"
## Builds the masonry of the Old Road and the Old graveyard into assets/models/scenery/ (outer_*), and its two materials.
##   Godot --headless --path . -s tools/art/outer/build_road_maps.gd
## The atlas is the scenery's own. "outer" is cut stone, warmer than the wild rocks; petal_b in it is the dark behind a door.

const RAMPS := {
	"outer": {3: "37322f 4a443e 5c554c 6f675b 837a6b 978d7c aba18f c0b7a6", 6: "0c0d14 0c0d14 10111a 10111a 14151f 14151f 181924 181924"},
	"outer_cloth": {3: "1e1212 2a1716 371e1c 452624 53302c 613a35 70463f 80544b"},
	"outer_bone": {3: "4a4038 6a5c4c 887862 a5967a bcae90 d0c4a6 e0d7bd eee8d4"},
}


## Ruined walls, one tile thick, from west to east: the height at each half metre along the run. A run is as long as its
## list says, and stands over pillar tiles.
const RUNS := {
	"back_a": [1.9, 2.5, 2.7, 2.7, 2.7, 2.7, 2.7, 2.4, 1.8, 1.6, 1.3, 0.9],
	"back_b": [2.1, 2.2, 1.7, 1.2, 1.0, 0.9, 1.0, 0.9, 1.4, 1.9, 2.4, 2.4, 2.4, 2.1],
	"side_a": [2.2, 1.7, 1.2, 0.8],
	"side_b": [0.8, 1.0, 1.5, 1.2],
	"cross_a": [2.3, 2.3, 1.8, 1.4, 1.0, 0.8],
	"low_2": [0.7, 0.95, 0.95, 0.7],
	"low_3": [0.7, 0.95, 0.95, 0.95, 0.95, 0.75],
	"low_5": [0.75, 0.95, 0.95, 0.7, 0.7, 0.95, 0.95, 0.95, 0.95, 0.7],
}


## "-- walls" builds only the ruined walls.
func _initialize() -> void:
	for name: String in RUNS:
		save("outer_run_" + name, run.bind(RUNS[name], hash(name) % 1000))
	if "walls" in OS.get_cmdline_user_args():
		quit()
		return
	for look in RAMPS:
		material(look, RAMPS[look])
	save("outer_column", column.bind(2.3, 241))
	save("outer_column_broken", column.bind(1.35, 242))
	save("outer_rubble", rubble.bind(230))
	save("outer_step_stone", step_stone.bind(240))
	save("outer_road_marker", road_marker.bind(250))
	save("outer_banner_pole", banner_pole.bind(255))
	save("outer_banner_cloth", banner_cloth.bind(256))
	save("outer_bridge_west", bridge_stub.bind(1.0, 260))
	save("outer_bridge_east", bridge_stub.bind(-1.0, 261))
	save("outer_bridge_fallen", bridge_fallen.bind(262))
	for i in 3:
		save("outer_grave_" + "abc"[i], gravestone.bind(i, 270 + i))
	save("outer_grave_cross", grave_cross.bind(280))
	save("outer_grave_slab", grave_slab.bind(281))
	save("outer_crypt", crypt.bind(290))
	quit()


func material(look: String, rows: Dictionary) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "palette_summer.png"))
	image.convert(Image.FORMAT_RGBA8)
	for row: int in rows:
		var colours: PackedStringArray = rows[row].split(" ")
		for i in 8:
			image.set_pixel(i, row, Color.html(colours[i]))
	var path := OUT + "palette_%s.res" % look
	ResourceSaver.save(ImageTexture.create_from_image(image), path, ResourceSaver.FLAG_COMPRESS)
	var made := ShaderMaterial.new()
	made.shader = load("res://assets/shaders/scenery.gdshader")
	made.set_shader_parameter("atlas", load(OUT + "atlas.res"))
	made.set_shader_parameter("palette", ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE))
	ResourceSaver.save(made, OUT + "scenery_%s.tres" % look)


# ---------------------------------------------------------------- blocks

## A cut block whose corners have worn, shaded a little lighter or darker than the next one. No face is over a metre.
## A "moss" block is a stone one that moss has taken hold of.
func block(at: Vector3, size: Vector3, turn := Basis.IDENTITY, region := "stone", shade := -1.0, worn := 0.02) -> void:
	var h := size * 0.5
	var c := []
	for i in 8:
		var p := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
		p -= p.sign() * Vector3(rnd.randf(), rnd.randf(), rnd.randf()) * worn
		c.append(at + turn * p)
	var dim := rnd.randf_range(0.0, 0.3) if shade < 0 else shade
	var mossy := region == "moss"
	if mossy:
		region = "stone"
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [2, 3, 7, 6], [0, 1, 5, 4]]:
		facet(c[f[0]], c[f[1]], c[f[2]], region, at, dim)
		facet(c[f[0]], c[f[2]], c[f[3]], region, at, dim)
		if region == "stone":
			creep(c[f[0]], c[f[1]], c[f[2]], c[f[3]], at, 0.16 if mossy else 0.0)


const CELL := 0.0625
var damp := FastNoiseLite.new()


## Moss on one face, in cells of four pixels a side. One field of damp runs through the whole model, so a patch crosses
## from stone to stone. hold is how much more a stone's own middle has; it fades out before the stone's edge.
func creep(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, hold: float) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + b + c + d) * 0.25 - middle) < 0:
		n = -n
	if n.y < -0.3:
		return
	damp.seed = 7
	damp.frequency = 0.75
	damp.fractal_octaves = 4
	var wide := maxi(1, roundi(a.distance_to(b) / CELL))
	var tall := maxi(1, roundi(a.distance_to(d) / CELL))
	var at := func(u: float, v: float) -> Vector3: return a.lerp(b, u).lerp(d.lerp(c, u), v) + n * 0.012
	for j in tall:
		var from := -1
		for i in wide + 1:
			var grown := false
			if i < wide:
				var u := (i + 0.5) / wide
				var v := (j + 0.5) / tall
				var inner := minf(1.0, 3.2 * minf(minf(u, 1.0 - u), minf(v, 1.0 - v)))
				grown = damp.get_noise_3dv(at.call(u, v) + Vector3(rnd.seed % 97, 0, 0)) + hold * inner + 0.08 * n.y > 0.2
			if grown and from < 0:
				from = i
			elif not grown and from >= 0:
				var p := [at.call(from / float(wide), j / float(tall)), at.call(i / float(wide), j / float(tall)), at.call(i / float(wide), (j + 1.0) / tall), at.call(from / float(wide), (j + 1.0) / tall)]
				var dim := 0.42 if tall - j < 3 or j < 1 else 0.3
				facet(p[0], p[1], p[2], "moss", middle, dim)
				facet(p[0], p[2], p[3], "moss", middle, dim)
				from = -1


## Courses of blocks from x0 to x1, each up to the height that top gives at its middle. Joints show the dark core behind.
func courses(x0: float, x1: float, thick: float, z: float, top: Callable, foot := 0.0, course := 0.26, length := 0.44) -> void:
	var row := 0
	var y := foot
	while y < 6.0:
		var x := x0 - (length * 0.5 if row % 2 else 0.0)
		var any := false
		while x < x1 - 0.01:
			var a := maxf(x, x0)
			var b := minf(x + length * rnd.randf_range(0.85, 1.15), x1)
			if x1 - b < 0.1:
				b = x1
			var mid := (a + b) * 0.5
			if y + course * 0.55 < top.call(mid):
				any = true
				block(Vector3(mid, y + course * 0.5, z + rnd.randf_range(-0.012, 0.012)), Vector3(b - a - 0.018, course - 0.018, thick), Basis.IDENTITY, "moss" if y < foot + 0.1 and rnd.randf() < 0.22 or y + course * 1.6 > top.call(mid) and rnd.randf() < 0.2 else "stone")
			x = b if a == x0 and row % 2 else maxf(b, x + 0.05)
		if not any:
			return
		y += course
		row += 1


## A ruined wall along x, with its middle at the origin. Above the pillar tiles it is thinner. Its foot wraps the tiles:
## the dark core stands 3 cm outside them and the stones outside that, so no two faces share a plane.
func run(tops: Array, seed: int) -> void:
	rnd.seed = seed
	var half := tops.size() * 0.25
	var top := func(x: float) -> float: return tops[clampi(int((x + half) * 2.0), 0, tops.size() - 1)]
	for i in tops.size():
		block(Vector3((-half + 0.25 + i * 0.5) * (half + 0.03) / half, 0.33, 0), Vector3(0.5 * (half + 0.03) / half, 0.68, 1.06), Basis.IDENTITY, "stone", 0.8, 0.0)
	courses(-half - 0.1, half + 0.1, 1.15, 0.0, func(x: float): return minf(top.call(x), 0.8))
	courses(-half - 0.02, half + 0.02, 0.62, 0.0, top, 0.78)


func column(high: float, seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.1, 0), Vector3(0.78, 0.24, 0.78), Basis.IDENTITY, "stone", 0.12, 0.03)
	var y := 0.2
	while y < high - 0.2:
		var tall := minf(0.52, high - y)
		drum(Vector3(rnd.randf_range(-0.02, 0.02), y, rnd.randf_range(-0.02, 0.02)), tall - 0.015, 0.27)
		y += tall
	if high > 2.0:
		block(Vector3(0, y + 0.08, 0), Vector3(0.74, 0.18, 0.74), Basis.IDENTITY, "stone", 0.05, 0.03)
	else:
		for i in 2:
			block(Vector3(0.75 + i * 0.5, 0.2, 0.35 - i * 0.2), Vector3(0.46, 0.4, 0.42), Basis(Vector3.UP, 0.4 + i), "stone", -1.0, 0.1)


func drum(at: Vector3, tall: float, radius: float) -> void:
	prism_at(at, [[0.0, radius], [tall, radius * 0.97]], 8)
	var middle := at + Vector3.UP * tall
	for s in 8:
		facet(middle, middle + Vector3(cos(TAU * s / 8), 0, sin(TAU * s / 8)) * radius * 0.97, middle + Vector3(cos(TAU * (s + 1) / 8), 0, sin(TAU * (s + 1) / 8)) * radius * 0.97, "stone", at, 0.0)


## A cart down on one axle, its other wheel beside it.
func cart(seed: int) -> void:
	rnd.seed = seed
	var lean := Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, 0.24)
	var up := Vector3.UP * 0.5
	for i in 5:
		if i != 3:
			block(up + lean * Vector3(0, 0, (i - 2) * 0.2), Vector3(0.99, 0.05, 0.185), lean, "bark", rnd.randf_range(-0.0, 0.25), 0.01)
			block(up + lean * Vector3(0.95, 0, (i - 2) * 0.2), Vector3(0.9 - 0.12 * i, 0.05, 0.185), lean, "bark", rnd.randf_range(-0.0, 0.25), 0.01)
	for side in [-1.0, 1.0]:
		for y in 2:
			if side > 0 and y == 1:
				continue
			block(up + lean * Vector3(0.0, 0.14 + y * 0.18, side * 0.52), Vector3(0.98, 0.16, 0.05), lean, "bark", 0.1, 0.01)
			block(up + lean * Vector3(0.75, 0.14 + y * 0.18, side * 0.52), Vector3(0.5, 0.16, 0.05), lean, "bark", 0.2, 0.01)
		for x in [-0.47, 0.98]:
			block(up + lean * Vector3(x, 0.16, side * 0.5), Vector3(0.09, 0.5, 0.09), lean, "bark", 0.3, 0.01)
		block(up + lean * Vector3(-1.0, -0.08, side * 0.36), Vector3(0.98, 0.08, 0.08), lean, "bark", 0.1, 0.01)
	wheel(up + lean * Vector3(0.35, -0.02, -0.68), lean * Basis(Vector3.RIGHT, PI / 2))
	wheel(Vector3(0.5, 0.08, 1.35), Basis(Vector3.RIGHT, 0.1))


## A wheel that lies flat before turn.
func wheel(at: Vector3, turn: Basis) -> void:
	for i in 10:
		var a := TAU * i / 10
		var spin := turn * Basis(Vector3.UP, -a)
		block(at + spin * Vector3(0.48, 0, 0), Vector3(0.09, 0.09, 0.33), spin, "bark", 0.15, 0.01)
		if i % 2 == 0:
			block(at + spin * Vector3(0.25, 0, 0), Vector3(0.42, 0.05, 0.05), spin, "bark", 0.0, 0.005)
	block(at, Vector3(0.16, 0.18, 0.16), turn, "bark", 0.3, 0.02)


func rubble(seed: int) -> void:
	rnd.seed = seed
	for i in 9:
		var a := rnd.randf() * TAU
		var r := sqrt(rnd.randf()) * 0.75
		var size := Vector3(rnd.randf_range(0.24, 0.44), rnd.randf_range(0.16, 0.26), rnd.randf_range(0.2, 0.32))
		var lean := Basis(Vector3(cos(a), 0, sin(a)), rnd.randf_range(-0.5, 0.5)) * Basis(Vector3.UP, rnd.randf() * TAU)
		block(Vector3(cos(a) * r, size.y * 0.35 + (0.18 if r < 0.3 else 0.0), sin(a) * r), size, lean, "moss" if i % 4 == 0 else "stone")


## A flat-topped stone that stands out of the shallows.
func step_stone(seed: int) -> void:
	rnd.seed = seed
	prism([[-0.2, 0.5], [0.24, 0.44], [0.34, 0.36]], 8, 0.12, Vector2(1.0, 0.82))


## A tapering solid through [height, radius] rings, with its top closed.
func prism(rings: Array, sides: int, rough: float, squash := Vector2.ONE, region := "stone") -> void:
	var pts := []
	for r in rings:
		var ring := []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			ring.append(Vector3(cos(a) * squash.x, 0, sin(a) * squash.y) * r[1] * (1.0 + rnd.randf_range(-rough, rough)) + Vector3.UP * r[0])
		pts.append(ring)
	var middle: Vector3 = Vector3.UP * (rings[0][0] + rings[-1][0]) * 0.5
	for i in rings.size() - 1:
		for s in sides:
			var j := (s + 1) % sides
			facet(pts[i][s], pts[i][j], pts[i + 1][j], region, middle, 0.08)
			facet(pts[i][s], pts[i + 1][j], pts[i + 1][s], region, middle, 0.08)
	var tip: Vector3 = Vector3.UP * rings[-1][0]
	for s in sides:
		facet(tip, pts[-1][s], pts[-1][(s + 1) % sides], region, middle - Vector3.UP, 0.0)


## A worn round-topped post with a cut panel, set in a mossy collar.
func road_marker(seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.02, 0), Vector3(0.66, 0.2, 0.6), Basis.IDENTITY, "moss", 0.1, 0.08)
	prism([[0.0, 0.29], [0.5, 0.26], [1.02, 0.25], [1.2, 0.2], [1.29, 0.08]], 8, 0.05, Vector2(1.0, 0.85))
	block(Vector3(0, 0.78, 0.18), Vector3(0.26, 0.34, 0.08), Basis.IDENTITY, "stone", 0.55, 0.015)


## A pole that leans to -x, with a crossbar. Its cloth is a model of its own, for its own colours.
func banner_pole(seed: int) -> void:
	rnd.seed = seed
	var top := Vector3(-0.55, 5.1, 0)
	for i in 6:
		var a := Vector3.DOWN * 0.2 + (top - Vector3.DOWN * 0.2) * i / 6.0
		var b := Vector3.DOWN * 0.2 + (top - Vector3.DOWN * 0.2) * (i + 1) / 6.0
		beam(a, b, 0.13)
	var hang := Vector3.ZERO.lerp(top, 0.94)
	beam(hang + Vector3(0.2, -0.02, 0.08), hang + Vector3(-0.55, 0.03, 0.08), 0.1)
	beam(hang + Vector3(-0.55, 0.03, 0.08), hang + Vector3(-1.35, 0.1, 0.08), 0.09)


func beam(a: Vector3, b: Vector3, thick: float) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	block((a + b) * 0.5, Vector3(thick, a.distance_to(b) + 0.02, thick), Basis(side, up, side.cross(up)), "bark", 0.1, 0.01)


## What 150 years have left of the cloth: four short strips of uneven length with holes, and a few threads. Any longer and
## it hides whoever walks the road behind it from the camera.
func banner_cloth(seed: int) -> void:
	rnd.seed = seed
	var hang := Vector3(-0.55, 5.1, 0) * 0.94 + Vector3(0, -0.02, 0.1)
	var drops := [0.75, 0.4, 0.85, 0.5]
	var wide := 1.24 / drops.size()
	for s in drops.size():
		var x0: float = -0.04 - wide * s
		var rows := maxi(2, roundi(drops[s] / 0.24))
		var left := 0.0
		var right := wide
		for k in rows:
			var y0: float = -drops[s] * k / rows
			var y1: float = -drops[s] * (k + 1) / rows
			var left1 := clampf(left + rnd.randf_range(-0.03, 0.05), 0.0, wide * 0.5)
			var right1 := clampf(right + rnd.randf_range(-0.07, 0.03), left1 + 0.05, wide)
			if k == rows - 1:
				left1 = lerpf(left, right, rnd.randf_range(0.2, 0.7))
				right1 = left1 + 0.03
			var p := []
			for q in [[left, y0], [right, y0], [right1, y1], [left1, y1]]:
				p.append(hang + Vector3(x0 - q[0], q[1], 0.05 * sin((x0 - q[0]) * 9.0) - 0.12 * q[1] * sin(q[1] * 2.4 + s)))
			var dim := 0.08 + 0.12 * k / rows + rnd.randf_range(0.0, 0.22)
			var parts := [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]
			if k > 0 and k < rows - 1 and rnd.randf() < 0.45:
				# A hole, with a strip of cloth left on each side.
				parts = [[p[0], p[0].lerp(p[1], 0.3), p[3]], [p[1].lerp(p[0], 0.3), p[1], p[2]]]
			for part in parts:
				facet(part[0], part[1], part[2], "stone", part[0] + Vector3.FORWARD, dim)
			left = left1
			right = right1
	for i in 4:
		var top := hang + Vector3(-0.1 - 0.3 * i, -0.05, 0.02)
		facet(top, top + Vector3(0.018, 0, 0), top + Vector3(rnd.randf_range(-0.05, 0.05), -rnd.randf_range(0.5, 0.95), 0.05), "stone", top + Vector3.FORWARD, 0.3)


# ---------------------------------------------------------------- the bridge

const DECK := 3.6

## What still stands on one bank: an abutment, the first stones of the arch, a broken deck and its parapets. The bank's lip
## is at x 0 and the gully lies along +side. The origin is the road's height.
func bridge_stub(side: float, seed: int) -> void:
	rnd.seed = seed
	# The abutment goes down to the water.
	for y in 8:
		for i in 6:
			var z := (i - 2.5) * DECK / 6.0
			block(Vector3(side * (0.35 + 0.02 * y), -0.16 - 0.27 * y, z), Vector3(1.0, 0.255, DECK / 6.0 - 0.015), Basis.IDENTITY, "moss" if y > 4 and rnd.randf() < 0.4 else "stone")
	# Arch stones that reach out from it, each row a little shorter than the one above.
	for y in 4:
		for i in 6:
			var reach: float = [0.62, 0.42, 0.26, 0.12][y] * rnd.randf_range(0.75, 1.1)
			var z := (i - 2.5) * DECK / 6.0
			block(Vector3(side * (0.82 + reach * 0.5), -0.16 - 0.25 * y, z), Vector3(reach, 0.24, DECK / 6.0 - 0.02), Basis.IDENTITY)
	# Deck slabs over both, broken off along the edge.
	for i in 6:
		var z := (i - 2.5) * DECK / 6.0
		var out: float = [1.15, 0.8, 1.0, 0.62, 0.9, 1.25][i]
		var x := -1.3
		while x < out:
			var b := minf(x + 0.62, out)
			if b - x > 0.12:
				block(Vector3(side * (x + b) * 0.5, -0.045, z), Vector3(b - x - 0.02, 0.12, DECK / 6.0 - 0.02), Basis.IDENTITY, "stone", rnd.randf_range(0.1, 0.22), 0.008)
			x = b
	# Parapets, with an end post on the bank.
	for edge in [-1.0, 1.0]:
		var z: float = edge * (DECK * 0.5 + 0.05)
		block(Vector3(side * -1.35, 0.42, z), Vector3(0.46, 1.0, 0.46), Basis.IDENTITY, "stone", 0.0, 0.03)
		block(Vector3(side * -1.35, 0.98, z), Vector3(0.58, 0.14, 0.58), Basis.IDENTITY, "stone", 0.1, 0.03)
		for i in 5:
			var x := -0.88 + i * 0.5
			var tall: float = [0.74, 0.74, 0.7, 0.42, 0.0][i] if edge < 0 else [0.74, 0.7, 0.44, 0.3, 0.0][i]
			if tall > 0:
				block(Vector3(side * x, 0.05 + tall * 0.5, z), Vector3(0.48, tall, 0.32), Basis.IDENTITY, "moss" if i == 3 else "stone")
	# Fallen parapet stones lie across the way, so the edge is shut.
	for p in [[-0.15, -1.0, 0.3], [0.1, -0.15, -0.5], [-0.3, 0.75, 0.9]]:
		block(Vector3(side * p[0], 0.25, p[1]), Vector3(0.62, 0.36, 0.4), Basis(Vector3.UP, p[2]) * Basis(Vector3.RIGHT, 0.12))


## The middle span in the gully: two broken slabs of deck, the foot of a pier and loose stones. The origin is the water's bed level 0.
func bridge_fallen(seed: int) -> void:
	rnd.seed = seed
	for part in [[Vector3(-0.75, 0.32, -0.35), 0.2, -0.42, 5], [Vector3(0.85, 0.2, 0.75), -0.3, 0.34, 4]]:
		var turn := Basis(Vector3.UP, part[1]) * Basis(Vector3.BACK, part[2])
		for i in part[3]:
			for j in 3:
				if j == 2 and i % 2:
					continue
				block(part[0] + turn * Vector3((j - 1) * 0.55, 0, (i - (part[3] - 1) * 0.5) * 0.58), Vector3(0.53, 0.3, 0.56), turn, "moss" if rnd.randf() < 0.15 else "stone")
	for y in 3:
		for k in 4:
			if y == 2 and k == 1:
				continue
			block(Vector3(0.1 + (k % 2 - 0.5) * 0.5, y * 0.3 - 0.05, -1.75 + (k / 2 - 0.5) * 0.5), Vector3(0.48, 0.29, 0.48), Basis(Vector3.UP, rnd.randf_range(-0.05, 0.05)))
	for i in 10:
		var a := rnd.randf() * TAU
		block(Vector3(cos(a) * 1.5, 0.02, sin(a) * 2.7), Vector3(0.5, 0.34, 0.4) * rnd.randf_range(0.7, 1.1), Basis(Vector3(sin(a), 0, cos(a)), rnd.randf_range(-0.7, 0.7)) * Basis(Vector3.UP, a * 3.0))


# ---------------------------------------------------------------- the graveyard

## The outline of a headstone, cut from a slab: 0 round, 1 pointed, 2 square with its corner gone.
func gravestone(kind: int, seed: int) -> void:
	rnd.seed = seed
	var plan: Array = [
		[Vector2(-0.3, -0.2), Vector2(0.3, -0.2), Vector2(0.31, 0.62), Vector2(0.22, 0.82), Vector2(0.0, 0.92), Vector2(-0.22, 0.82), Vector2(-0.31, 0.62)],
		[Vector2(-0.26, -0.2), Vector2(0.26, -0.2), Vector2(0.27, 0.72), Vector2(0.0, 1.06), Vector2(-0.27, 0.72)],
		[Vector2(-0.34, -0.2), Vector2(0.34, -0.2), Vector2(0.35, 0.36), Vector2(0.12, 0.52), Vector2(0.06, 0.66), Vector2(-0.34, 0.7)],
	][kind]
	slab(plan, 0.17)
	# The cut panel.
	var panel := [Vector2(-0.19, 0.2), Vector2(0.19 if kind < 2 else 0.1, 0.2), Vector2(0.19 if kind < 2 else 0.02, 0.56), Vector2(-0.19, 0.56)]
	for q in [[0, 1, 2], [0, 2, 3]]:
		facet(front(panel[q[0]]), front(panel[q[1]]), front(panel[q[2]]), "stone", Vector3(0, 0.4, 0), 0.5)
	block(Vector3(0, 0.02, 0.0), Vector3(0.8, 0.16, 0.36), Basis.IDENTITY, "moss", 0.1, 0.05)


func front(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, 0.09)


func slab(plan: Array, thick: float) -> void:
	var middle := Vector2.ZERO
	for p: Vector2 in plan:
		middle += p / plan.size()
	var m := Vector3(middle.x, middle.y, 0)
	for i in plan.size():
		var a: Vector2 = plan[i]
		var b: Vector2 = plan[(i + 1) % plan.size()]
		var z := Vector3.BACK * thick * 0.5
		var a3 := Vector3(a.x, a.y, 0)
		var b3 := Vector3(b.x, b.y, 0)
		facet(m + z, a3 + z, b3 + z, "stone", m, 0.0)
		facet(m - z, a3 - z, b3 - z, "stone", m, 0.1)
		facet(a3 - z, b3 - z, b3 + z, "stone", m, 0.05)
		facet(a3 - z, b3 + z, a3 + z, "stone", m, 0.05)
		if a.y > 0.6 and b.y > 0.6:
			creep(a3 - z, b3 - z, b3 + z, a3 + z, m, 0.3 if i % 2 == 0 else 0.0)


func grave_cross(seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.05, 0), Vector3(0.56, 0.3, 0.42), Basis.IDENTITY, "moss", 0.1, 0.05)
	block(Vector3(0, 0.68, 0), Vector3(0.2, 1.0, 0.18), Basis.IDENTITY, "stone", 0.05, 0.02)
	block(Vector3(0, 0.84, 0), Vector3(0.66, 0.2, 0.16), Basis.IDENTITY, "stone", 0.0, 0.03)


## A flat stone over a grave, its two halves out of line.
func grave_slab(seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.05, -0.42), Vector3(0.78, 0.2, 0.84), Basis(Vector3.UP, 0.05), "stone", 0.05, 0.05)
	block(Vector3(0.04, 0.04, 0.42), Vector3(0.78, 0.18, 0.8), Basis(Vector3.UP, -0.09) * Basis(Vector3.RIGHT, 0.06), "stone", 0.15, 0.06)


## A stone house for the dead, 5 wide and 4 deep: a shut door to the south under a gable, two posts and three steps.
## It stands over pillar tiles.
func crypt(seed: int) -> void:
	rnd.seed = seed
	var high := func(_x: float) -> float: return 2.75
	block(Vector3(0, 0.15, 0), Vector3(1, 0.1, 1))
	# Plinth.
	for x in 6:
		for side in [-1.0, 1.0]:
			block(Vector3((x - 2.5) * 0.87, 0.12, side * 1.75), Vector3(0.85, 0.4, 0.5), Basis.IDENTITY, "moss" if rnd.randf() < 0.3 else "stone", 0.15)
	for z in 4:
		for side in [-1.0, 1.0]:
			block(Vector3(side * 2.35, 0.12, (z - 1.5) * 0.78), Vector3(0.5, 0.4, 0.76), Basis.IDENTITY, "moss" if rnd.randf() < 0.3 else "stone", 0.15)
	# Walls: the front leaves room for the door.
	courses(-2.4, -0.72, 0.4, 1.7, high, 0.3, 0.29, 0.56)
	courses(0.72, 2.4, 0.4, 1.7, high, 0.3, 0.29, 0.56)
	courses(-2.4, 2.4, 0.4, -1.7, high, 0.3, 0.29, 0.56)
	for side in [-1.0, 1.0]:
		var y := 0.3
		var row := 0
		while y < 2.7:
			for k in 6:
				block(Vector3(side * 2.2, y + 0.145, (k - 2.5) * 0.56 + (0.1 if row % 2 else -0.1)), Vector3(0.4, 0.272, 0.54))
			y += 0.29
			row += 1
	# The door: dark reveal, two leaves of old wood with iron-dark bands.
	block(Vector3(0, 1.3, 1.42), Vector3(0.98, 0.98, 0.06), Basis.IDENTITY, "petal_b", 0.0, 0.0)
	for side in [-1.0, 1.0]:
		for y in 2:
			block(Vector3(side * 0.33, 0.78 + y * 0.98, 1.72), Vector3(0.64, 0.98, 0.12), Basis.IDENTITY, "bark", 0.15, 0.0)
		for y in [0.75, 1.95]:
			block(Vector3(side * 0.33, y, 1.79), Vector3(0.62, 0.12, 0.05), Basis.IDENTITY, "stone", 0.85, 0.01)
		block(Vector3(side * 0.12, 1.3, 1.8), Vector3(0.07, 0.24, 0.06), Basis.IDENTITY, "stone", 0.7, 0.01)
		block(Vector3(side * 0.8, 0.52, 1.82), Vector3(0.26, 0.56, 0.36), Basis.IDENTITY, "stone", 0.1)
		block(Vector3(side * 0.8, 2.02, 1.82), Vector3(0.24, 0.52, 0.36), Basis.IDENTITY, "stone", 0.05)
		block(Vector3(side * 0.8, 1.28, 1.82), Vector3(0.24, 0.98, 0.36), Basis.IDENTITY, "stone", 0.0)
	for x in [-0.5, 0.5]:
		block(Vector3(x, 2.45, 1.82), Vector3(0.98, 0.34, 0.42), Basis.IDENTITY, "stone", 0.05)
	# Posts at the corners of the front.
	for side in [-1.0, 1.0]:
		block(Vector3(side * 1.95, 0.4, 2.12), Vector3(0.54, 0.4, 0.54), Basis.IDENTITY, "stone", 0.1)
		for y in 2:
			prism_at(Vector3(side * 1.95, 0.55 + y * 0.98, 2.12), [[0.0, 0.21], [0.98, 0.2]], 8)
		block(Vector3(side * 1.95, 2.6, 2.12), Vector3(0.56, 0.2, 0.56), Basis.IDENTITY, "stone", 0.05)
	# Beam and gables.
	for z in [2.1, -1.75]:
		for x in 6:
			block(Vector3((x - 2.5) * 0.87, 2.83, z), Vector3(0.86, 0.26, 0.56), Basis.IDENTITY, "stone", 0.08)
		for row in 3:
			var half: float = 2.0 - row * 0.72
			var n := maxi(1, int(round(half * 2.0 / 0.7)))
			for i in n:
				block(Vector3((i - (n - 1) * 0.5) * half * 2.0 / n, 3.1 + row * 0.27, z), Vector3(half * 2.0 / n - 0.02, 0.26, 0.4))
	# Roof slabs in three rows a side, laid over each other, and a ridge.
	for side in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, -side * 0.37)
		for row in 3:
			for k in 6:
				if side > 0 and row == 0 and k == 4:
					continue
				var out := 2.45 - row * 0.86
				block(Vector3(side * out, 3.01 + row * 0.335 + 0.03, (k - 2.5) * 0.82 + 0.15), Vector3(0.96, 0.14, 0.8), turn, "moss" if rnd.randf() < 0.25 else "stone")
	for k in 6:
		block(Vector3(0, 4.0, (k - 2.5) * 0.82 + 0.15), Vector3(0.34, 0.2, 0.8), Basis.IDENTITY, "stone", 0.05)
	# Steps.
	for i in 3:
		for x in 3:
			block(Vector3((x - 1) * 0.74, 0.16 - i * 0.08, 2.05 + i * 0.3), Vector3(0.73, 0.14, 0.34), Basis.IDENTITY, "stone")


func prism_at(at: Vector3, rings: Array, sides: int) -> void:
	for i in rings.size() - 1:
		for s in sides:
			var p := []
			for q in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
				var a: float = TAU * q[1] / sides
				p.append(at + Vector3(cos(a), 0, sin(a)) * rings[q[0]][1] + Vector3.UP * rings[q[0]][0])
			facet(p[0], p[1], p[2], "stone", at + Vector3.UP * 0.4, 0.08)
			facet(p[0], p[2], p[3], "stone", at + Vector3.UP * 0.4, 0.08)
