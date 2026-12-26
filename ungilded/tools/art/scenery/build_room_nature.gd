extends "res://tools/art/scenery/build_scenery.gd"
## Builds the rooms' own stones and oasis plants into assets/models/scenery/, with the shapes and faces of build_scenery.gd.
## draw_room_nature.py has the commands. No sprite is read.

const OWN := {"frond": Rect2(0, 160, 16, 48), "petal": Rect2(16, 160, 16, 32),
	"thread": Rect2(32, 160, 8, 8), "glow_cap": Rect2(40, 160, 24, 24), "glow_stem": Rect2(64, 160, 8, 24),
	"snow_leaf_a": Rect2(128, 128, 64, 64), "snow_leaf_b": Rect2(192, 128, 64, 64), "fresh_snow": Rect2(64, 192, 64, 64)}
const LOOKS := ["snowstone", "desert", "swampstone", "glow", "glow_cave", "snowtree", "deadwood", "swampwood", "drywood"]

var look := ""
## The middle of a load of snow that is shaded round, not in flat faces.
var soft := Vector3.INF


func _initialize() -> void:
	var atlas := texture("rooms_nature_atlas")
	for name: String in LOOKS:
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/scenery.gdshader")
		material.set_shader_parameter("atlas", atlas)
		material.set_shader_parameter("palette", texture("palette_rooms_" + name))
		ResourceSaver.save(material, OUT + "scenery_rooms_%s.tres" % name)
	look = "snowstone"
	save("rooms_snow_rock_a", snow_rock_a)
	save("rooms_snow_rock_b", snow_rock_b)
	save("rooms_snow_rock_c", snow_rock_c)
	save("rooms_snow_rock_low", snow_rock_low)
	look = "desert"
	save("rooms_desert_rock_a", desert_rock_a)
	save("rooms_desert_rock_b", desert_rock_b)
	save("rooms_desert_stone_a", desert_stone_a)
	save("rooms_desert_stone_b", desert_stone_b)
	save("rooms_desert_grass_a", func(): fronds(9, 0.4, 0.3, 200))
	save("rooms_desert_grass_b", func(): fronds(12, 0.56, 0.34, 201))
	save("rooms_desert_grass_c", func(): fronds(10, 0.5, 0.38, 202))
	save("rooms_desert_red_flower", red_flower)
	look = "swampstone"
	save("rooms_swamp_rock", swamp_rock)
	look = "glow"
	save("rooms_glow_shroom_a", func(): glow_shrooms([[Vector2(-0.04, 0.0), 0.44, 0.0], [Vector2(0.1, 0.05), 0.3, 0.05], [Vector2(-0.02, 0.12), 0.18, -0.03]], 401))
	save("rooms_glow_shroom_b", func(): glow_shrooms([[Vector2(0.03, -0.02), 0.4, -0.04], [Vector2(-0.12, 0.03), 0.25, -0.05], [Vector2(0.12, 0.08), 0.2, 0.05], [Vector2(0.0, 0.13), 0.13, 0.0]], 402))
	save("rooms_cave_web_a", func(): web(411))
	save("rooms_cave_web_b", func(): web(412))
	save("rooms_cave_web_tuft", func(): web_tent(413))
	save("rooms_cave_web_strand", func(): web_strand(414))
	quit()


func save(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	build.call()
	st.index()
	var mesh := st.commit()
	mesh.resource_name = name
	mesh.surface_set_material(0, load(OUT + "scenery_rooms_%s.tres" % look))
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-24s %4d tris  %s" % [name, tris, mesh.get_aabb()])


func tri(p: Array, n: Array, region: String, uv: Array, shade: Array) -> void:
	if soft != Vector3.INF:
		n = p.map(func(at): return (at - soft).normalized() + Vector3.UP * 0.3)
	super.tri(p, n, region, uv, shade)


func vert(p: Vector3, n: Vector3, region: String, uv: Vector2, shade: float) -> void:
	if region == "moss" and look.begins_with("snow"):
		region = "fresh_snow"
	if not OWN.has(region):
		super.vert(p, n, region, uv, shade)
		return
	var r: Rect2 = OWN[region]
	st.set_normal(n.normalized())
	st.set_color(Color(clampf(shade, 0.0, 1.0), 0, 0))
	st.set_uv((r.position + uv.clamp(Vector2.ONE * 0.02, r.size - Vector2.ONE * 0.02)) / ATLAS)
	st.add_vertex(p)


# ---------------------------------------------------------------- stone

## A stone of flat faces with its middle at `at`. Faces that look up more than `cap` take the second skin: snow, moss or
## sunlit rock. Nothing goes far below the ground.
## With a `crust` it is the snow lying on that stone: only the part above that share of its height, with a wavy lower edge.
func lump(at: Vector3, half: Vector3, seed: int, cap: float, detail := 2, cut_low := 0.66, crust := -9.0, top := 9.0) -> void:
	rnd.seed = seed
	var phi := (1.0 + sqrt(5.0)) / 2.0
	var corner := []
	for p in [[-1, phi, 0], [1, phi, 0], [-1, -phi, 0], [1, -phi, 0], [0, -1, phi], [0, 1, phi], [0, -1, -phi], [0, 1, -phi], [phi, 0, -1], [phi, 0, 1], [-phi, 0, -1], [-phi, 0, 1]]:
		corner.append(Vector3(p[0], p[1], p[2]).normalized())
	var points := []
	for f in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		points.append_array(f.map(func(i): return corner[i]))
	for d in detail - 1:
		var next := []
		for i in range(0, points.size(), 3):
			var f := points.slice(i, i + 3)
			var m := [(f[0] + f[1]).normalized(), (f[1] + f[2]).normalized(), (f[2] + f[0]).normalized()]
			next.append_array([f[0], m[0], m[2], f[1], m[1], m[0], f[2], m[2], m[1], m[0], m[1], m[2]])
		points = next
	var cuts := []
	for i in 7:
		var around := TAU * i * 0.382 + rnd.randf_range(-0.5, 0.5)
		var up := rnd.randf_range(-0.05, 0.6)
		cuts.append([Vector3(cos(around) * sqrt(1 - up * up), up, sin(around) * sqrt(1 - up * up)), rnd.randf_range(cut_low, 0.84)])
	cuts.append([Vector3(rnd.randf_range(-0.35, 0.35), 1, rnd.randf_range(-0.35, 0.35)).normalized(), rnd.randf_range(cut_low - 0.06, 0.72)])
	var spin := rnd.randf() * TAU
	var shape := func(p: Vector3) -> Vector3:
		p = p.rotated(Vector3.UP, spin)
		for cut in cuts:
			var past: float = p.dot(cut[0]) - cut[1]
			if past > 0:
				p -= cut[0] * past
		p.y = minf(p.y, top)
		if crust > -9.0:
			p = p * Vector3(1.07, 1.0, 1.07) + Vector3.UP * 0.1
			var edge := crust + 0.13 * sin(atan2(p.z, p.x) * 3.0 + seed)
			if p.y < edge:
				p = Vector3(p.x * 0.97, edge, p.z * 0.97)
		p = at + p * half
		return Vector3(p.x, maxf(p.y, -0.05), p.z)
	for i in range(0, points.size(), 3):
		var a: Vector3 = shape.call(points[i])
		var b: Vector3 = shape.call(points[i + 1])
		var c: Vector3 = shape.call(points[i + 2])
		if (b - a).cross(c - a).length() < 1e-6 or maxf(a.y, maxf(b.y, c.y)) <= -0.04:
			continue
		var n := (b - a).cross(c - a).normalized()
		if n.dot((a + b + c) / 3.0 - at) < 0:
			n = -n
		if crust > -9.0:
			facet(a, b, c, "moss", at, clampf(0.45 - n.y * 0.45, 0.0, 0.6))
			continue
		var foot := clampf(1.0 - (a.y + b.y + c.y) / 3.0 / 0.25, 0.0, 1.0)
		facet(a, b, c, "moss" if n.y > cap else "stone", at, 0.0 if n.y > cap else 0.28 * foot)


## Snow that has drifted against the foot of a stone.
func drift(width: float, depth: float, seed: int) -> void:
	lump(Vector3(0.02, -0.02, 0.03), Vector3(width, 0.13, depth), seed, -1.0, 2, 0.8)


## A stone, the thick snow on it and nothing else.
func snowy(at: Vector3, half: Vector3, seed: int, crust: float) -> void:
	lump(at, half, seed, 2.0, 2, 0.6, -9.0, 0.6)
	soft = at + Vector3.UP * half.y * crust
	lump(at, half * Vector3(1.02, 1.12, 1.02), seed, 2.0, 2, 0.6, crust, 0.56)
	soft = Vector3.INF


## Snow heaped round the foot, thicker in some places than in others.
func skirt(width: float, depth: float, seed: int, tall := 0.15) -> void:
	soft = Vector3.DOWN * 0.1
	drift(width, depth, seed)
	rnd.seed = seed + 50
	var spots := []
	for i in 6:
		var a := TAU * i / 6 + rnd.randf_range(-0.3, 0.3)
		spots.append([Vector3(cos(a) * width * 0.74, -0.03, sin(a) * depth * 0.74), rnd.randf_range(0.75, 1.15)])
	for i in 6:
		lump(spots[i][0], Vector3(width * 0.34, tall, depth * 0.34) * spots[i][1], seed + i, -1.0, 1, 0.8)
	soft = Vector3.INF


func snow_rock_a() -> void:
	snowy(Vector3(-0.06, 0.18, -0.04), Vector3(0.42, 0.54, 0.38), 301, 0.18)
	snowy(Vector3(0.28, 0.1, 0.12), Vector3(0.22, 0.28, 0.22), 302, 0.15)
	snowy(Vector3(-0.27, 0.07, 0.24), Vector3(0.2, 0.22, 0.18), 303, 0.1)
	skirt(0.5, 0.46, 304)


func snow_rock_b() -> void:
	snowy(Vector3(-0.08, 0.36, -0.06), Vector3(0.38, 0.82, 0.36), 311, 0.34)
	snowy(Vector3(0.24, 0.2, 0.1), Vector3(0.26, 0.46, 0.26), 312, 0.2)
	snowy(Vector3(-0.16, 0.08, 0.3), Vector3(0.2, 0.22, 0.17), 313, 0.1)
	skirt(0.48, 0.46, 314)


func snow_rock_c() -> void:
	snowy(Vector3(-0.12, 0.2, 0.0), Vector3(0.42, 0.56, 0.42), 321, 0.15)
	snowy(Vector3(0.26, 0.15, 0.06), Vector3(0.26, 0.4, 0.32), 322, 0.15)
	skirt(0.5, 0.45, 323)


func snow_rock_low() -> void:
	snowy(Vector3(0, 0.1, 0), Vector3(0.22, 0.2, 0.18), 331, 0.25)
	skirt(0.25, 0.21, 332, 0.07)


func desert_rock_a() -> void:
	lump(Vector3(0.02, 0.22, -0.12), Vector3(0.38, 0.64, 0.34), 341, 0.6, 2, 0.6)
	lump(Vector3(-0.24, 0.1, 0.12), Vector3(0.3, 0.36, 0.3), 342, 0.6, 2, 0.6)
	lump(Vector3(0.24, 0.08, 0.12), Vector3(0.28, 0.32, 0.28), 343, 0.6, 2, 0.6)


func desert_rock_b() -> void:
	lump(Vector3(-0.08, 0.12, -0.04), Vector3(0.44, 0.46, 0.4), 351, 0.6, 2, 0.6)
	lump(Vector3(0.26, 0.06, 0.12), Vector3(0.28, 0.3, 0.28), 352, 0.6, 2, 0.6)


func desert_stone_a() -> void:
	lump(Vector3(-0.1, 0.02, 0.06), Vector3(0.21, 0.11, 0.16), 361, 0.4, 2, 0.6)
	lump(Vector3(0.12, 0.02, 0.02), Vector3(0.18, 0.1, 0.15), 362, 0.4, 2, 0.6)
	lump(Vector3(0.0, 0.03, -0.1), Vector3(0.17, 0.15, 0.13), 363, 0.4, 2, 0.6)


func desert_stone_b() -> void:
	lump(Vector3(0, 0.02, 0), Vector3(0.19, 0.11, 0.15), 371, 0.4, 2, 0.6)
	lump(Vector3(0.12, 0.0, 0.1), Vector3(0.08, 0.09, 0.07), 372, 0.6, 1, 0.6)


func swamp_rock() -> void:
	lump(Vector3(0, 0.2, 0), Vector3(0.48, 0.66, 0.46), 381, 0.5, 2, 0.62)
	lump(Vector3(0.24, 0.06, 0.2), Vector3(0.2, 0.24, 0.18), 382, 0.55)
	rnd.seed = 383
	for i in 14:
		var a := TAU * i / 14 + rnd.randf_range(-0.15, 0.15)
		var foot := Vector3(cos(a) * 0.38, -0.02, sin(a) * 0.36)
		frond(foot, a + rnd.randf_range(-0.5, 0.5), rnd.randf_range(0.1, 0.2), 0.13, 0.09, 0.1)


# ---------------------------------------------------------------- oasis plants

## A broad leaf on a bent spine, folded along its middle. `droop` pulls the tip below the top of the bend.
func frond(foot: Vector3, angle: float, height: float, reach: float, width: float, droop: float, region := "frond", twist := 0.0) -> void:
	var d := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3.UP.cross(d).rotated(d, twist)
	var size: Vector2 = OWN[region].size
	var rows := []
	for k in 5:
		var t := k / 4.0
		var up := height * (1.0 - pow(1.0 - t, 2.0)) - droop * height * t * t * t
		var mid := foot + d * reach * pow(t, 1.5) + Vector3.UP * up
		var half: float = width * [0.26, 0.46, 0.5, 0.36, 0.0][k]
		rows.append([mid - side * half + Vector3.UP * half * 0.35, mid, mid + side * half + Vector3.UP * half * 0.35, half])
	for k in 4:
		var v0 := size.y * (1.0 - k / 4.0)
		var v1 := size.y * (1.0 - (k + 1) / 4.0)
		for s in 2:
			var n := Vector3.UP * 0.8 + d * 0.3 + side * (0.4 if s == 0 else -0.4)
			var edge: int = s * 2
			var u := size.x * s
			var dim0 := 0.25 * (1.0 - k / 4.0)
			var dim1 := 0.25 * (1.0 - (k + 1) / 4.0)
			var m := size.x * 0.5
			tri([rows[k][edge], rows[k][1], rows[k + 1][1]], [n, n, n], region, [Vector2(u, v0), Vector2(m, v0), Vector2(m, v1)], [dim0, dim0, dim1])
			if k < 3:
				tri([rows[k][edge], rows[k + 1][1], rows[k + 1][edge]], [n, n, n], region, [Vector2(u, v0), Vector2(m, v1), Vector2(u, v1)], [dim0, dim1, dim1])


func fronds(count: int, height: float, reach: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var out := sqrt((i + 0.4) / count)
		var a := i * 2.39996 + rnd.randf_range(-0.25, 0.25)
		var tall := height * (1.1 - 0.5 * out) * rnd.randf_range(0.9, 1.1)
		frond(Vector3(cos(a), 0, sin(a)) * 0.08 * out + Vector3.DOWN * 0.03, a, tall + 0.03, reach * (0.2 + 0.8 * out), 0.13 * rnd.randf_range(0.9, 1.15), 0.35 * out)


func red_flower() -> void:
	rnd.seed = 220
	for i in 7:
		var a := TAU * i / 7 + rnd.randf_range(-0.2, 0.2)
		frond(Vector3(cos(a), 0, sin(a)) * 0.05 + Vector3.DOWN * 0.03, a, rnd.randf_range(0.2, 0.3), 0.28, 0.13, 0.4)
	for bloom in [[Vector3(-0.02, 0.0, 0.0), 0.44, 1.0], [Vector3(0.12, 0.0, 0.08), 0.3, 0.72]]:
		var head: Vector3 = bloom[0] * 1.4 + Vector3.UP * bloom[1]
		tube([[bloom[0], 0.028], [head, 0.02]], 5, "stem", 0.1)
		for i in 6:
			var a := TAU * i / 6 + rnd.randf_range(-0.12, 0.12)
			var size: float = bloom[2] * rnd.randf_range(0.9, 1.1)
			frond(head, a, 0.17 * size, 0.25 * size, 0.13 * size, 0.9, "petal")
		for i in 3:
			frond(head, TAU * i / 3 + 0.5, 0.2 * bloom[2], 0.08 * bloom[2], 0.09 * bloom[2], 0.0, "petal")


# ---------------------------------------------------------------- glowing mushrooms

## Tall closed caps on thin stems. Each is [foot, height, lean].
func glow_shrooms(each: Array, seed: int) -> void:
	rnd.seed = seed
	for one in each:
		var foot := Vector3(one[0].x, -0.02, one[0].y)
		var h: float = one[1]
		var top := foot + Vector3(one[2], h, one[2] * 0.4)
		var wide := h * 0.17 + 0.012
		var neck := foot.lerp(top, 0.5)
		tube([[foot, wide * 0.42], [foot.lerp(top, 0.28), wide * 0.3], [neck + Vector3.UP * h * 0.06, wide * 0.26]], 6, "glow_stem")
		tube([[neck - Vector3.UP * h * 0.03, wide * 0.95], [neck + Vector3.UP * h * 0.06, wide * 1.08], [neck.lerp(top, 0.45), wide * 0.92], [neck.lerp(top, 0.8), wide * 0.55], [top, wide * 0.06]], 7, "glow_cap")
		# The dark hollow under the cap.
		tube([[neck - Vector3.UP * h * 0.03, wide * 0.95], [neck + Vector3.UP * h * 0.05, wide * 0.2]], 7, "glow_stem", 0.3)


func tube(rings: Array, sides: int, region: String, shade := 0.0) -> void:
	if not OWN.has(region):
		super.tube(rings, sides, region, shade)
		return
	var size: Vector2 = OWN[region].size
	for r in range(rings.size() - 1):
		for s in sides:
			var p := []
			var n := []
			var uv := []
			for corner in [[r, s], [r, s + 1], [r + 1, s + 1], [r + 1, s]]:
				var turn: float = TAU * corner[1] / sides
				var out := Vector3(cos(turn), 0, sin(turn))
				p.append(rings[corner[0]][0] + out * rings[corner[0]][1])
				n.append(out + Vector3.UP * 0.35)
				uv.append(Vector2(size.x * corner[1] / sides, size.y * (1.0 - float(corner[0]) / (rings.size() - 1))))
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), q.map(func(i): return n[i]), region, q.map(func(i): return uv[i]), [shade, shade, shade])


# ---------------------------------------------------------------- webs

## One thread between two points: two thin strips, one lying and one standing.
func thread(a: Vector3, b: Vector3, width := 0.015) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	var length := minf(a.distance_to(b) * PPM, 8.0)
	for d in [side, side.cross(along)]:
		var w: Vector3 = d * width * 0.5
		var n := Vector3.UP
		tri([a - w, a + w, b + w], [n, n, n], "thread", [Vector2(3, 0), Vector2(4, 0), Vector2(4, length)], [0, 0, 0])
		tri([a - w, b + w, b - w], [n, n, n], "thread", [Vector2(3, 0), Vector2(4, length), Vector2(3, length)], [0, 0, 0])


## A sheet web over one square. Its spokes hang from a raised rim, sag to the middle and run down to the ground outside.
func web(seed: int) -> void:
	rnd.seed = seed
	var spokes := 11
	var middle := Vector3(rnd.randf_range(-0.06, 0.06), 0.02, rnd.randf_range(-0.06, 0.06))
	var ends := []
	for i in spokes:
		var a := TAU * i / spokes + rnd.randf_range(-0.12, 0.12)
		ends.append(Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.3, 0.42) + Vector3.UP * rnd.randf_range(0.05, 0.13))
	var at := func(i: int, t: float) -> Vector3:
		var p: Vector3 = middle.lerp(ends[i % spokes], t)
		p.y = middle.y + (ends[i % spokes].y - middle.y) * t * t
		return p
	for i in spokes:
		for k in 3:
			thread(at.call(i, k / 3.0), at.call(i, (k + 1) / 3.0), 0.012)
		var out := Vector3(ends[i].x, 0, ends[i].z).normalized()
		thread(ends[i], Vector3(ends[i].x, -0.01, ends[i].z) + out * 0.13, 0.009)
		for ring in [0.2, 0.38, 0.56, 0.74, 0.92]:
			if rnd.randf() < 0.1:
				continue
			var a: Vector3 = at.call(i, ring)
			var b: Vector3 = at.call(i + 1, ring)
			var sag := a.lerp(b, 0.5).lerp(middle, 0.07) + Vector3.DOWN * 0.012
			thread(a, sag, 0.01)
			thread(sag, b, 0.01)


## Threads drawn up into a few low peaks.
func web_tent(seed: int) -> void:
	rnd.seed = seed
	for peak: Vector3 in [Vector3(-0.13, 0.27, 0.0), Vector3(0.12, 0.2, 0.06), Vector3(0.02, 0.15, -0.14)]:
		for i in 6:
			var a := TAU * i / 6 + rnd.randf_range(-0.3, 0.3)
			var foot: Vector3 = Vector3(peak.x, -0.01, peak.z) + Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.12, 0.24)
			var mid: Vector3 = peak.lerp(foot, 0.5) + Vector3.DOWN * 0.035
			thread(peak, mid)
			thread(mid, foot)
	thread(Vector3(-0.13, 0.27, 0.0), Vector3(0.12, 0.2, 0.06))
	thread(Vector3(0.12, 0.2, 0.06), Vector3(0.02, 0.15, -0.14))


## A thread that rises from the ground and frays out on every side.
func web_strand(seed: int) -> void:
	rnd.seed = seed
	var stem := [Vector3(0, -0.01, 0), Vector3(0.02, 0.35, 0.01), Vector3(0.0, 0.62, -0.02)]
	thread(stem[0], stem[1], 0.02)
	thread(stem[1], stem[2], 0.018)
	for i in 7:
		var a := TAU * i / 7 + rnd.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var from: Vector3 = stem[1].lerp(stem[2], rnd.randf_range(0.0, 1.0))
		var mid: Vector3 = from + out * 0.12 + Vector3.UP * rnd.randf_range(0.18, 0.3)
		thread(from, mid, 0.014)
		for turn in [-0.5, 0.45]:
			thread(mid, mid + out.rotated(Vector3.UP, turn) * rnd.randf_range(0.08, 0.17) + Vector3.UP * rnd.randf_range(0.14, 0.26), 0.012)
