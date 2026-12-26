extends SceneTree
## Builds the scenery meshes, atlas and materials into assets/models/scenery/.
##   python tools/art/scenery/draw_scenery_atlas.py
##   Godot --headless --path . -s tools/art/scenery/build_scenery.gd
## Everything is saved as .res/.tres, so nothing waits for the editor's import.

const OUT := "res://assets/models/scenery/"
const HERE := "res://tools/art/scenery/"
const PPM := 64.0
const ATLAS := 256.0
const REGIONS := {
	"leaf_a": Rect2(0, 0, 64, 64), "leaf_b": Rect2(64, 0, 64, 64), "leaf_fill": Rect2(128, 0, 64, 64),
	"bough": Rect2(192, 0, 32, 64), "needle_fill": Rect2(224, 0, 32, 64),
	"bark": Rect2(0, 64, 64, 64), "stone": Rect2(64, 64, 64, 64), "moss": Rect2(128, 64, 64, 64),
	"blade": Rect2(0, 128, 8, 32), "petal_a": Rect2(8, 128, 8, 8), "petal_b": Rect2(16, 128, 8, 8), "stem": Rect2(24, 128, 8, 32),
	"spike": Rect2(32, 128, 8, 16), "heart": Rect2(40, 128, 8, 8), "cap": Rect2(48, 128, 16, 16),
}
const SEASONS := ["summer", "autumn", "swamp", "snow", "dead"]

var st: SurfaceTool
var rnd := RandomNumberGenerator.new()
var tris := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	materials()
	for i in 2:
		save("tree_round_%s" % "ab"[i], func(): tree_round(1.0, 40 + i))
	save("tree_great", func(): tree_round(1.55, 57))
	for i in 2:
		save("conifer_%s" % "ab"[i], func(): conifer([5.0, 4.3][i], [1.3, 1.2][i], 60 + i))
	save("bush", func(): bush(1.3, 0.95, 70))
	save("bush_low", func(): bush(0.52, 0.4, 71))
	for i in 2:
		save("boulder_%s" % "ab"[i], func(): rock(Vector3(0.46, 0.42, 0.42), 80 + i, 2, 0.3))
	save("rock", func(): rock(Vector3(0.17, 0.2, 0.15), 84, 1, 0.3))
	save("pebble", func(): rock(Vector3(0.12, 0.08, 0.1), 85, 1, 0.2))
	save("standing_stone", func(): standing_stone(90))
	for i in 2:
		save("grass_low_%s" % "ab"[i], func(): tuft(15, 0.4, 0.08, 100 + i))
		save("grass_tall_%s" % "ab"[i], func(): tuft(18, 0.6, 0.085, 110 + i))
	save("fireweed", func(): fireweed(120))
	save("flowers_red", func(): flowers(["petal_b"], 130))
	save("flowers_mixed", func(): flowers(["petal_b", "petal_a"], 131))
	save("mushroom", func(): mushrooms(140))
	quit()


func materials() -> void:
	var atlas := texture("atlas")
	for season in SEASONS:
		var palette := texture("palette_" + season)
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/scenery.gdshader")
		material.set_shader_parameter("atlas", atlas)
		material.set_shader_parameter("palette", palette)
		ResourceSaver.save(material, OUT + "scenery_%s.tres" % season)


func texture(name: String) -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + name + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	var path := OUT + name + ".res"
	var saved := ImageTexture.create_from_image(image)
	ResourceSaver.save(saved, path, ResourceSaver.FLAG_COMPRESS)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)


func save(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	build.call()
	st.index()
	var mesh := st.commit()
	mesh.resource_name = name
	mesh.surface_set_material(0, load(OUT + "scenery_summer.tres"))
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-16s %4d tris  %s" % [name, tris, mesh.get_aabb()])


# ---------------------------------------------------------------- faces

func vert(p: Vector3, n: Vector3, region: String, uv: Vector2, shade: float) -> void:
	var r: Rect2 = REGIONS[region]
	st.set_normal(n.normalized())
	st.set_color(Color(clampf(shade, 0.0, 1.0), 0, 0))
	# A hair inside the region, so a rounded lookup never lands on the neighbour.
	st.set_uv((r.position + uv.clamp(Vector2.ONE * 0.02, r.size - Vector2.ONE * 0.02)) / ATLAS)
	st.add_vertex(p)


func tri(p: Array, n: Array, region: String, uv: Array, shade: Array) -> void:
	tris += 1
	for i in 3:
		vert(p[i], n[i], region, uv[i], shade[i])


## A flat facet with the texture laid on its main axis at 64 pixels a metre.
func facet(a: Vector3, b: Vector3, c: Vector3, region: String, centre: Vector3, shade := 0.0) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0:
		n = -n
	var uv := []
	for p in [a, b, c]:
		if absf(n.y) > 0.7:
			uv.append(Vector2(p.x, p.z) * PPM)
		elif absf(n.x) > absf(n.z):
			uv.append(Vector2(p.z, -p.y) * PPM)
		else:
			uv.append(Vector2(p.x, -p.y) * PPM)
	var lo: Vector2 = uv[0].min(uv[1]).min(uv[2])
	var hi: Vector2 = uv[0].max(uv[1]).max(uv[2])
	var size: Vector2 = REGIONS[region].size
	var shift := (lo / size).floor() * size
	for k in 2:
		if hi[k] - shift[k] > size[k]:
			shift[k] = maxf(lo[k] - 0.0, hi[k] - size[k]) if hi[k] - lo[k] <= size[k] else lo[k]
	tri([a, b, c], [n, n, n], region, uv.map(func(u): return u - shift), [shade, shade, shade])


## A tube through rings of [centre, radius], bark up its sides.
func tube(rings: Array, sides: int, region: String, shade := 0.0) -> void:
	var down := 0.0
	for r in range(rings.size() - 1):
		var a: Vector3 = rings[r][0]
		var b: Vector3 = rings[r + 1][0]
		var length := a.distance_to(b) * PPM
		if down + length > REGIONS[region].size.y:
			down = 0.0
		for s in sides:
			var u0 := float(s) / sides
			var u1 := float(s + 1) / sides
			var d0 := Vector3(cos(u0 * TAU), 0, sin(u0 * TAU))
			var d1 := Vector3(cos(u1 * TAU), 0, sin(u1 * TAU))
			var ra: float = rings[r][1]
			var rb: float = rings[r + 1][1]
			var wide: float = minf(TAU * maxf(ra, rb) * PPM, REGIONS[region].size.x)
			var p := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
			var t := [Vector2(u0 * wide, down + length), Vector2(u1 * wide, down + length), Vector2(u1 * wide, down), Vector2(u0 * wide, down)]
			var n := [d0, d1, d1, d0]
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), q.map(func(i): return n[i]), region, q.map(func(i): return t[i]), [shade, shade, shade])
		down += length


# ---------------------------------------------------------------- leaves

## A crown of round lobes [centre, radius]: a dark filled core in each, and domed leaf cards over it that face out.
func crown(lobes: Array, middle: Vector3, card: float, per_metre: float) -> void:
	var low := INF
	var high := -INF
	for lobe in lobes:
		low = minf(low, lobe[0].y - lobe[1])
		high = maxf(high, lobe[0].y + lobe[1])
	var shade := func(p: Vector3, n: Vector3) -> float:
		return 0.5 * (1.0 - (p.y - low) / (high - low)) + 0.22 * (1.0 - n.y) * 0.5
	for index in lobes.size():
		var at: Vector3 = lobes[index][0]
		var radius: float = lobes[index][1]
		core(at, radius * 0.84, middle, shade)
		var count := int(per_metre * radius * radius)
		for i in count:
			var y := 1.0 - 2.0 * (i + 0.5) / count
			var around := i * 2.39996 + index
			var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
			out = (out + Vector3(rnd.randf_range(-0.15, 0.15), 0.12, rnd.randf_range(-0.15, 0.15))).normalized()
			var p := at + out * radius * 0.93
			var buried := false
			for other in lobes.size():
				if other != index and p.distance_to(lobes[other][0]) < lobes[other][1] * 0.86:
					buried = true
			if not buried:
				leaf_card(p, out, card * rnd.randf_range(0.88, 1.08), middle, shade)


func core(at: Vector3, radius: float, middle: Vector3, shade: Callable) -> void:
	var around := 7
	var up := 4
	for j in up:
		for i in around:
			var quad := []
			for k in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var phi: float = PI * k[1] / up
				var theta: float = TAU * k[0] / around
				quad.append(Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)))
			for q in [[0, 1, 2], [0, 2, 3]]:
				if quad[q[0]].is_equal_approx(quad[q[1]]) or quad[q[1]].is_equal_approx(quad[q[2]]) or quad[q[0]].is_equal_approx(quad[q[2]]):
					continue
				var corners := [[0, 0], [1, 0], [1, 1], [0, 1]]
				var p: Array = q.map(func(k): return at + quad[k] * radius)
				var n: Array = q.map(func(k): return quad[k] + (at - middle) * 0.5)
				var uv: Array = q.map(func(k): return Vector2(corners[k][0] * radius * TAU / around, corners[k][1] * radius * PI / up).min(Vector2.ONE) * 64.0)
				tri(p, n, "leaf_fill", uv, q.map(func(k): return shade.call(at + quad[k] * radius, quad[k]) + 0.12))


## Four faces that rise to a point in the middle, so a card has depth when it is seen from the side.
func leaf_card(p: Vector3, out: Vector3, size: float, middle: Vector3, shade: Callable) -> void:
	var up := (Vector3.UP - out * out.y)
	up = up.normalized() if up.length() > 0.2 else Vector3.FORWARD.rotated(Vector3.UP, rnd.randf() * TAU)
	var side := up.cross(out).normalized()
	var spin := rnd.randf_range(-0.35, 0.35)
	up = up.rotated(out, spin)
	side = side.rotated(out, spin)
	var region: String = ["leaf_a", "leaf_b"][rnd.randi() % 2]
	var half := size * 0.5
	var px := size * PPM * 0.5
	var corners := [[-1, 1], [1, 1], [1, -1], [-1, -1]]
	var rim := corners.map(func(c): return p + side * c[0] * half + up * c[1] * half - out * half * 0.34)
	var uv := corners.map(func(c): return Vector2(32 + c[0] * minf(px, 32), 32 - c[1] * minf(px, 32)))
	var normal := func(at: Vector3) -> Vector3: return (at - middle).normalized() * 0.6 + out * 0.5 + Vector3.UP * 0.15
	var tip := p + out * half * 0.12
	var dim: float = shade.call(p, out) + rnd.randf_range(-0.05, 0.05)
	for i in 4:
		var j := (i + 1) % 4
		tri([tip, rim[i], rim[j]], [normal.call(tip), normal.call(rim[i]), normal.call(rim[j])], region, [Vector2(32, 32), uv[i], uv[j]], [dim, dim, dim])


## A broad oak: a short trunk that forks low into limbs, each under its own shelf of leaves. The crown leans to one side.
func tree_round(size: float, seed: int) -> void:
	rnd.seed = seed
	var bend := Vector3(rnd.randf_range(-0.18, 0.18), 0, rnd.randf_range(-0.18, 0.18)) * size
	var up := Vector3.UP * size
	var fork := up * 1.5 + bend
	tube([[Vector3.DOWN * 0.15, 0.36 * size], [up * 0.16, 0.24 * size], [up * 0.75 + bend * 0.7, 0.18 * size], [fork, 0.17 * size]], 7, "bark", 0.1)
	var turn := rnd.randf() * TAU
	var shelves := []
	# Each shelf: its bearing, how far out, how high, its radius. The broad ones hang on one side.
	for spot in [[0.4, 0.22, 3.62, 0.46], [2.7, 0.62, 3.16, 0.66], [5.2, 0.6, 3.0, 0.36], [1.2, 0.88, 2.86, 0.46], [3.6, 1.06, 2.62, 0.46], [2.2, 1.08, 2.4, 0.44], [4.7, 0.78, 2.4, 0.4], [6.1, 0.72, 2.56, 0.34]]:
		var a: float = turn + spot[0] + rnd.randf_range(-0.25, 0.25)
		var way := Vector3(cos(a), 0, sin(a))
		var at: Vector3 = up * (spot[2] + rnd.randf_range(-0.08, 0.08)) + bend + way * spot[1] * size
		shelves.append([at, spot[3] * rnd.randf_range(0.93, 1.07) * size, way * minf(spot[1], 0.6)])
		# Few limbs: they stay behind when the leaves fade in front of a fight.
		if spot[0] in [2.7, 1.2, 4.7]:
			tube([[fork - up * 0.1, 0.09 * size], [fork.lerp(at, 0.5) + (way - Vector3.UP) * 0.12 * size, 0.06 * size], [at, 0.03 * size]], 5, "bark", 0.2)
	oak_crown(shelves, minf(0.6 * sqrt(size), 1.0))


## Shelves of leaves [centre, radius, way it tilts]. Each is a thin dark plate with leaf cards that lie on it and stick out past
## its rim, so the outline is leafy from above. A shelf under another one is dark.
func oak_crown(shelves: Array, card: float) -> void:
	var low := INF
	var high := -INF
	for shelf in shelves:
		low = minf(low, shelf[0].y)
		high = maxf(high, shelf[0].y)
	for index in shelves.size():
		var at: Vector3 = shelves[index][0]
		var radius: float = shelves[index][1]
		var tilt: Vector3 = (Vector3.UP + shelves[index][2] * 0.9).normalized()
		var side := tilt.cross(Vector3.FORWARD).normalized()
		var ahead := side.cross(tilt)
		var lean := rnd.randf() * TAU
		var spread := func(a: float, out: float, rise: float) -> Vector3:
			var bump := 1.0 + 0.2 * cos(2.0 * a + lean) + 0.13 * sin(3.0 * a + lean * 2.0)
			return at + (side * cos(a) + ahead * sin(a)) * out * bump * radius + tilt * rise * radius
		var base := 0.34 * (1.0 - (at.y - low) / (high - low)) + rnd.randf_range(-0.06, 0.06)
		var shade := func(p: Vector3, _n: Vector3) -> float:
			var over := 0.0
			for other in shelves.size():
				var gap: Vector3 = p - shelves[other][0]
				if other != index and shelves[other][0].y > at.y + 0.05:
					over = maxf(over, 1.0 - smoothstep(0.9, 1.7, Vector2(gap.x, gap.z).length() / shelves[other][1]))
			return base + 0.1 + 0.6 * over
		# The plate: a low dome over a flat dark underside.
		var around := 8
		for i in around:
			var a0 := TAU * i / around
			var a1 := TAU * (i + 1) / around
			for face in [[0.54, 0.3, tilt], [-0.3, 0.55, Vector3.DOWN]]:
				var p := [spread.call(0.0, 0.0, face[0]), spread.call(a0, 0.86, 0.0), spread.call(a1, 0.86, 0.0)]
				var dark: float = face[1]
				tri(p, [face[2], face[2], face[2]], "leaf_fill", [Vector2(32, 0), Vector2(8, 60), Vector2(56, 60)], p.map(func(q): return shade.call(q, tilt) + dark))
		var middle: Vector3 = at - tilt * radius * 6.0
		var rim := maxi(7, int(TAU * radius / (card * 0.62)))
		for i in rim:
			var a := TAU * (i + rnd.randf_range(-0.25, 0.25)) / rim
			var p: Vector3 = spread.call(a, rnd.randf_range(0.78, 1.02), rnd.randf_range(-0.05, 0.08))
			var away: Vector3 = (p - at).normalized()
			leaf_card(p, (tilt + away * rnd.randf_range(0.25, 0.75)).normalized(), card * rnd.randf_range(0.8, 1.15), middle, shade)
		var inner := maxi(3, int(PI * radius * radius * 0.55 / (card * card * 0.3)))
		for i in inner:
			var a := i * 2.39996 + lean
			var out := sqrt((i + 0.4) / inner) * 0.66
			var p: Vector3 = spread.call(a, out, 0.58 * (1.0 - out * out))
			leaf_card(p, (tilt + Vector3(rnd.randf_range(-0.3, 0.3), 0, rnd.randf_range(-0.3, 0.3))).normalized(), card * rnd.randf_range(0.65, 1.0), middle, shade)


func bush(width: float, height: float, seed: int) -> void:
	rnd.seed = seed
	var lobes := [[Vector3(0, height * 0.52, 0), height * 0.5]]
	for i in 4:
		var a := TAU * i / 4 + rnd.randf_range(-0.35, 0.35)
		var r := height * rnd.randf_range(0.36, 0.44)
		lobes.append([Vector3(cos(a) * (width * 0.5 - r * 0.8), r * 0.85, sin(a) * (width * 0.5 - r * 0.8)), r])
	crown(lobes, Vector3(0, -height * 0.1, 0), clampf(height * 0.85, 0.36, 0.7), 60.0 if height > 0.6 else 190.0)


## Rings of drooping boughs, each a folded blade, round a dark cone.
func conifer(height: float, radius: float, seed: int) -> void:
	rnd.seed = seed
	tube([[Vector3.DOWN * 0.15, 0.24], [Vector3.UP * 0.2, 0.17], [Vector3.UP * height * 0.5, 0.11]], 7, "bark", 0.1)
	var foot := height * 0.17
	var tiers := int(round((height - foot) / 0.5))
	for t in tiers:
		var f := float(t) / (tiers - 1)
		var y := lerpf(foot + 0.35, height - 0.38, f)
		var reach := radius * lerpf(1.0, 0.2, pow(f, 0.9))
		var cone_top := minf(y + 0.75, height - 0.05)
		for s in 7:
			var a0 := TAU * s / 7
			var a1 := TAU * (s + 1) / 7
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var wide := minf(TAU / 7 * reach * 0.62 * PPM, 32)
			var skirt := Vector3.UP * (y - 0.2)
			tri([Vector3.UP * cone_top, skirt + d0 * reach * 0.66, skirt + d1 * reach * 0.66], [Vector3.UP, d0, d1], "needle_fill", [Vector2(16, 0), Vector2(16 - wide * 0.5, 60), Vector2(16 + wide * 0.5, 60)], [0.1, 0.35, 0.35])
		var count := maxi(5, int(round(TAU * reach / 0.62)))
		for i in count:
			var a := TAU * (i + 0.5 * (t % 2)) / count + rnd.randf_range(-0.1, 0.1)
			bough(Vector3.UP * y, a, reach * rnd.randf_range(0.92, 1.08), minf(0.62, reach * 0.9), 0.32 * (1.0 - f))
	bough(Vector3.UP * (height - 0.3), 0.0, 0.12, 0.2, 0.0)


func bough(at: Vector3, angle: float, reach: float, width: float, dim: float) -> void:
	var d := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3.UP.cross(d)
	var droop := 0.2 + reach * 0.24
	# Spine points, from the trunk to the tip: [distance, height, half width]
	var spine := [[reach * 0.08, 0.26, width * 0.36], [reach * 0.6, 0.1, width * 0.5], [reach, -droop, width * 0.4]]
	var pts := []
	for s in spine:
		var mid: Vector3 = at + d * s[0] + Vector3.UP * s[1]
		var fold: Vector3 = Vector3.DOWN * s[2] * 0.42
		pts.append([mid - side * s[2] + fold, mid, mid + side * s[2] + fold])
	var length := minf(63.0, (reach * 1.15 + droop) * PPM)
	for k in 2:
		var v0: float = 64.0 - length + length * [0.0, 0.52, 1.0][k]
		var v1: float = 64.0 - length + length * [0.0, 0.52, 1.0][k + 1]
		for half in 2:
			var p := [pts[k][half], pts[k][half + 1], pts[k + 1][half + 1], pts[k + 1][half]]
			var u := [half * 16.0, half * 16.0 + 16.0]
			var uv := [Vector2(u[0], v0), Vector2(u[1], v0), Vector2(u[1], v1), Vector2(u[0], v1)]
			var lean := side * (half * 2 - 1) * 0.35
			var n0 := Vector3.UP * 0.8 + d * 0.4 + lean
			var n1 := Vector3.UP * 0.45 + d * 0.8 + lean
			var n := [n0, n0, n1, n1]
			var s := [dim + 0.45, dim + 0.35, dim, dim]
			if k == 0:
				s = [dim + 0.6, dim + 0.6, dim + 0.12, dim + 0.12]
			else:
				s = [dim + 0.12, dim + 0.12, dim, dim]
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), q.map(func(i): return n[i]), "bough", q.map(func(i): return uv[i]), q.map(func(i): return s[i]))


# ---------------------------------------------------------------- grass and flowers

## A blade that bends over: two folded halves in two lengths.
func blade(foot: Vector3, angle: float, height: float, lean: float, width: float, region := "blade") -> void:
	var d := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3.UP.cross(d)
	var mid := foot + d * lean * 0.35 + Vector3.UP * height * 0.62
	var tip := foot + d * lean + Vector3.UP * height
	var fold := d * width * 0.3
	var rows := [[foot - side * width * 0.32, foot + fold * 0.6, foot + side * width * 0.32], [mid - side * width * 0.5, mid + fold, mid + side * width * 0.5]]
	var n := Vector3.UP * 0.8 + d * 0.35
	for half in 2:
		var nh := n + side * (half * 2 - 1) * 0.3
		var u := [half * 4.0, half * 4.0 + 4.0]
		var a: Vector3 = rows[0][half]
		var b: Vector3 = rows[0][half + 1]
		var c: Vector3 = rows[1][half + 1]
		var e: Vector3 = rows[1][half]
		tri([a, b, c], [nh, nh, nh], region, [Vector2(u[0], 32), Vector2(u[1], 32), Vector2(u[1], 13)], [0.2, 0.2, 0.0])
		tri([a, c, e], [nh, nh, nh], region, [Vector2(u[0], 32), Vector2(u[1], 13), Vector2(u[0], 13)], [0.2, 0.0, 0.0])
		tri([e, c, tip], [nh, nh, nh], region, [Vector2(u[0], 13), Vector2(u[1], 13), Vector2(4, 0)], [0.0, 0.0, 0.0])


## Thin blades from a loose patch of ground, not from one root, or the tuft reads as an aloe.
func tuft(count: int, height: float, width: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := TAU * i / count * 3.0 + rnd.randf_range(-0.5, 0.5)
		var out := sqrt((i + 0.5) / count)
		var h := height * (1.05 - 0.45 * out) * rnd.randf_range(0.85, 1.1)
		var lean := height * (0.08 + 0.34 * out) * rnd.randf_range(0.7, 1.2)
		blade(Vector3(cos(a), 0, sin(a)) * 0.17 * out + Vector3.DOWN * 0.03, a + rnd.randf_range(-0.6, 0.6), h + 0.03, lean, width * rnd.randf_range(0.85, 1.2))


func fireweed(seed: int) -> void:
	rnd.seed = seed
	for i in 6:
		blade(Vector3.DOWN * 0.03, TAU * i / 6 + rnd.randf_range(-0.2, 0.2), rnd.randf_range(0.13, 0.2), 0.17, 0.09)
	for i in 2:
		var at := Vector3([-0.05, 0.06][i], 0, [0.02, -0.04][i])
		var top: float = [0.52, 0.42][i]
		var lean := Vector3([-0.03, 0.04][i], 0, 0.01)
		tube([[at, 0.012], [at + lean + Vector3.UP * (top - 0.18), 0.01]], 4, "stem")
		tube([[at + lean + Vector3.UP * (top - 0.2), 0.02], [at + lean + Vector3.UP * (top - 0.12), 0.036], [at + lean + Vector3.UP * top, 0.008]], 5, "spike")


func flowers(kinds: Array, seed: int) -> void:
	rnd.seed = seed
	for i in 5:
		var a := TAU * i / 5 + rnd.randf_range(-0.4, 0.4)
		var at := Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.12, 0.26)
		var height := rnd.randf_range(0.1, 0.17)
		tube([[at, 0.01], [at + Vector3.UP * height, 0.008]], 3, "stem")
		blade(at, a + 1.0, 0.07, 0.07, 0.05)
		blade(at, a + 3.6, 0.06, 0.07, 0.05)
		var tilt := Vector3(rnd.randf_range(-0.3, 0.3), 1, rnd.randf_range(-0.3, 0.3)).normalized()
		var side := tilt.cross(Vector3.RIGHT).normalized().rotated(tilt, rnd.randf() * TAU)
		var kind: String = kinds[i % kinds.size()]
		var head := at + Vector3.UP * height
		for k in 4:
			var d := side.rotated(tilt, TAU * k / 4)
			var w := d.cross(tilt) * 0.03
			var out := head + d * 0.062 + tilt * 0.02
			var mid := head + d * 0.035 + tilt * 0.006
			tri([head, mid - w, out], [tilt, tilt, tilt], kind, [Vector2(4, 8), Vector2(0, 4), Vector2(4, 0)], [0, 0, 0])
			tri([head, out, mid + w], [tilt, tilt, tilt], kind, [Vector2(4, 8), Vector2(4, 0), Vector2(8, 4)], [0, 0, 0])
		for k in 4:
			var d0 := side.rotated(tilt, TAU * k / 4) * 0.018
			var d1 := side.rotated(tilt, TAU * (k + 1) / 4) * 0.018
			tri([head + tilt * 0.022, head + d0 + tilt * 0.008, head + d1 + tilt * 0.008], [tilt, tilt, tilt], "heart", [Vector2(4, 4), Vector2(1, 4), Vector2(4, 1)], [0, 0, 0])


func mushrooms(seed: int) -> void:
	rnd.seed = seed
	for i in 3:
		var a := TAU * i / 3
		var at := Vector3(cos(a), 0, sin(a)) * 0.08
		var h: float = [0.2, 0.13, 0.1][i]
		tube([[at + Vector3.DOWN * 0.02, h * 0.14], [at + Vector3.UP * h * 0.75, h * 0.11]], 5, "cap", 0.0)
		tube([[at + Vector3.UP * h * 0.62, h * 0.46], [at + Vector3.UP * h * 0.85, h * 0.34], [at + Vector3.UP * h, h * 0.02]], 6, "cap", 0.3)


# ---------------------------------------------------------------- stone

func rock(half: Vector3, seed: int, detail: int, moss: float) -> void:
	rnd.seed = seed
	var phi := (1.0 + sqrt(5.0)) / 2.0
	var v := []
	for p in [[-1, phi, 0], [1, phi, 0], [-1, -phi, 0], [1, -phi, 0], [0, -1, phi], [0, 1, phi], [0, -1, -phi], [0, 1, -phi], [phi, 0, -1], [phi, 0, 1], [-phi, 0, -1], [-phi, 0, 1]]:
		v.append(Vector3(p[0], p[1], p[2]).normalized())
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var soup := []
	for f in faces:
		soup.append([v[f[0]], v[f[1]], v[f[2]]])
	for d in detail - 1:
		var next := []
		for f in soup:
			var m := [(f[0] + f[1]).normalized(), (f[1] + f[2]).normalized(), (f[2] + f[0]).normalized()]
			next.append_array([[f[0], m[0], m[2]], [f[1], m[1], m[0]], [f[2], m[2], m[1]], m])
		soup = next
	# Broad cuts give it flat faces; what lies past a cut is pushed back onto it.
	var cuts := []
	for i in 9:
		cuts.append([Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-0.2, 1), rnd.randf_range(-1, 1)).normalized(), rnd.randf_range(0.68, 0.88)])
	var shape := func(p: Vector3) -> Vector3:
		for cut in cuts:
			var past: float = p.dot(cut[0]) - cut[1]
			if past > 0:
				p -= cut[0] * past
		var o := p * half
		return Vector3(o.x, maxf(o.y + half.y * 0.55, -0.05), o.z)
	for f in soup:
		var a: Vector3 = shape.call(f[0])
		var b: Vector3 = shape.call(f[1])
		var c: Vector3 = shape.call(f[2])
		if (b - a).cross(c - a).length() < 1e-6 or maxf(a.y, maxf(b.y, c.y)) <= -0.04:
			continue
		var n := (b - a).cross(c - a).normalized()
		facet(a, b, c, "moss" if absf(n.y) > 1.0 - moss * 0.5 else "stone", Vector3(0, half.y * 0.4, 0), 0.0)


## A rough slab set in the ground, narrower and slanted at the top.
func standing_stone(seed: int) -> void:
	rnd.seed = seed
	var plan := [Vector2(-0.36, -0.12), Vector2(-0.24, -0.2), Vector2(0.2, -0.22), Vector2(0.37, -0.1), Vector2(0.35, 0.13), Vector2(0.16, 0.21), Vector2(-0.22, 0.2), Vector2(-0.37, 0.09)]
	var levels := [[-0.15, 1.08], [0.35, 1.0], [0.95, 0.95], [1.5, 0.86], [1.92, 0.7]]
	var rings := []
	for i in levels.size():
		var ring := []
		for p in plan:
			var y: float = levels[i][0] + (p.x * 0.55 if i == levels.size() - 1 else 0.0)
			ring.append(Vector3(p.x * levels[i][1] + y * 0.05 + rnd.randf_range(-0.025, 0.025), y + (rnd.randf_range(-0.05, 0.05) if i > 0 else 0.0), p.y * levels[i][1] + rnd.randf_range(-0.025, 0.025)))
		rings.append(ring)
	var top := Vector3.ZERO
	for p in rings[-1]:
		top += p / plan.size()
	for i in rings.size() - 1:
		for k in plan.size():
			var j := (k + 1) % plan.size()
			var mid: Vector3 = Vector3.UP * (levels[i][0] + levels[i + 1][0]) * 0.5
			var skin := "moss" if i == 0 and k % 3 != 1 or i == 1 and k == 6 else "stone"
			facet(rings[i][k], rings[i][j], rings[i + 1][j], skin, mid, 0.12 if i == 0 else 0.0)
			facet(rings[i][k], rings[i + 1][j], rings[i + 1][k], skin, mid, 0.12 if i == 0 else 0.0)
	for k in plan.size():
		facet(top + Vector3.UP * 0.05, rings[-1][k], rings[-1][(k + 1) % plan.size()], "moss" if k in [6, 7] else "stone", Vector3.UP, 0.0)
