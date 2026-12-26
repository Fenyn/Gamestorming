extends SceneTree
## Shared shapes for the lower ward's rooms: boxes, walls with openings, turned things, laid at 64 pixels a metre from one atlas.
## After tools/art/story_sets/build_sets.gd, so inside and outside agree.

const OUT := "res://assets/models/scenery/ward/"
const HERE := "res://tools/art/lower_ward/rooms/"
const PPM := 64.0
const ATLAS := 512.0

var regions := {}
var st: SurfaceTool
var glow: SurfaceTool
var glows := 0
var tris := 0
var xf := Transform3D.IDENTITY
var tint := 1.0
## Metres over which a wall darkens toward the floor.
var grime := 0.0
var rnd := RandomNumberGenerator.new()
var lit: Material
var shining: Material


func start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_rooms.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_rooms.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	lit = material(atlas, "rooms_solid.tres", false)
	shining = material(atlas, "rooms_glow.tres", true)


func material(atlas: Texture2D, name: String, shines: bool) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_texture = atlas
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if shines: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ResourceSaver.save(m, OUT + name)
	return ResourceLoader.load(OUT + name, "", ResourceLoader.CACHE_MODE_REPLACE)


func save(name: String, build: Callable) -> void:
	# "-- loft_ forge_" builds only the meshes whose names begin so. Without names it builds all of them.
	var wanted := OS.get_cmdline_user_args()
	if not wanted.is_empty() and not Array(wanted).any(func(start: String) -> bool: return name.begins_with(start)): return
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow = SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	glows = 0
	tris = 0
	xf = Transform3D.IDENTITY
	tint = 1.0
	grime = 0.0
	rnd.seed = hash(name)
	build.call()
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, lit)
	if glows > 0:
		glow.index()
		glow.commit(mesh)
		mesh.surface_set_material(1, shining)
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-20s %5d tris  %s" % [name, tris, mesh.get_aabb()])


# ---------------------------------------------------------------- faces

func quad(p: Array, n: Vector3, region: String, uv0: Vector2, uv1: Vector2, shade: float, shines: bool) -> void:
	var r: Array = regions[region]
	var tool := glow if shines else st
	# Where a room is cut open it is nearly black, however bright the room.
	if region == "dark": shade *= 0.35
	if shines: glows += 2
	tris += 2
	var uv := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		var v: Vector3 = xf * p[i]
		var s := shade
		if grime > 0.0 and absf(n.y) < 0.5:
			s *= lerpf(0.55, 1.0, smoothstep(0.0, grime, p[i].y))
		tool.set_normal((xf.basis * n).normalized())
		tool.set_color(Color(s, s, s))
		var t: Vector2 = uv[i].clamp(Vector2.ONE * 0.02, Vector2(r[2], r[3]) - Vector2.ONE * 0.02)
		tool.set_uv((Vector2(r[0], r[1]) + t) / ATLAS)
		tool.add_vertex(v)


## A flat face from corner o along u and v, laid with the region at 64 pixels a metre and repeated.
func face(o: Vector3, u: Vector3, v: Vector3, n: Vector3, region: String, shines := false, at := Vector2.ZERO) -> void:
	var size := Vector2(u.length(), v.length()) * PPM
	if size.x < 0.5 or size.y < 0.5: return
	var pick := region
	var span := Vector2(regions[region if regions.has(region) else region + "_a"][2], regions[region if regions.has(region) else region + "_a"][3])
	var y := 0.0
	while y < size.y - 0.01:
		var oy := fposmod(at.y + y, span.y)
		var h := minf(span.y - oy, size.y - y)
		var x := 0.0
		while x < size.x - 0.01:
			var ox := fposmod(at.x + x, span.x)
			var w := minf(span.x - ox, size.x - x)
			if not regions.has(region): pick = region + ("_a" if rnd.randf() < 0.62 else "_b")
			var a := o + u * (x / size.x) + v * (y / size.y)
			var b := u * (w / size.x)
			var c := v * (h / size.y)
			quad([a, a + b, a + b + c, a + c], n, pick, Vector2(ox, oy), Vector2(ox + w, oy + h), tint, shines)
			x += w
		y += h


## A block between two corners. top names another region for its upper face; along turns the grain to its long side.
func box(a: Vector3, b: Vector3, region: String, top := "", shines := false) -> void:
	var s := b - a
	var at := Vector2(rnd.randi_range(0, 3), rnd.randi_range(0, 3)) * 16.0
	var t := top if top != "" else region
	face(Vector3(a.x, b.y, b.z), Vector3(s.x, 0, 0), Vector3(0, -s.y, 0), Vector3.BACK, region, shines, at)
	face(Vector3(b.x, b.y, a.z), Vector3(-s.x, 0, 0), Vector3(0, -s.y, 0), Vector3.FORWARD, region, shines, at)
	face(Vector3(b.x, b.y, b.z), Vector3(0, 0, -s.z), Vector3(0, -s.y, 0), Vector3.RIGHT, region, shines, at)
	face(Vector3(a.x, b.y, a.z), Vector3(0, 0, s.z), Vector3(0, -s.y, 0), Vector3.LEFT, region, shines, at)
	if s.x >= s.z:
		face(Vector3(a.x, b.y, a.z), Vector3(s.x, 0, 0), Vector3(0, 0, s.z), Vector3.UP, t, shines, at)
	else:
		face(Vector3(a.x, b.y, b.z), Vector3(0, 0, -s.z), Vector3(s.x, 0, 0), Vector3.UP, t, shines, at)
	face(Vector3(a.x, a.y, b.z), Vector3(s.x, 0, 0), Vector3(0, 0, -s.z), Vector3.DOWN, region, shines, at)


## A beam whose grain runs along its length, upright or level.
func post(x: float, z: float, h: float, w := 0.2, region := "beam") -> void:
	var a := Vector3(x - w / 2, 0, z - w / 2)
	for f in [[Vector3(0, 0, w), Vector3(w, 0, 0), Vector3.BACK], [Vector3(w, 0, w), Vector3(0, 0, -w), Vector3.RIGHT],
			[Vector3(0, 0, 0), Vector3(0, 0, w), Vector3.LEFT], [Vector3(w, 0, 0), Vector3(-w, 0, 0), Vector3.FORWARD]]:
		face(a + f[0], Vector3(0, h, 0), f[1], f[2], region, false, Vector2(rnd.randi_range(0, 60), 4))


## The whole region stretched over one sheet that faces n.
func sheet(o: Vector3, u: Vector3, v: Vector3, region: String, shines := false) -> void:
	var r: Array = regions[region]
	quad([o, o + u, o + u + v, o + v], v.cross(u).normalized(), region, Vector2.ZERO, Vector2(r[2], r[3]), tint, shines)


## A round thing standing at x, z. rings: [height, radius] from the foot up.
func turned(x: float, z: float, rings: Array, region: String, cap := "", sides := 10, shines := false) -> void:
	var r: Array = regions[region]
	for i in rings.size() - 1:
		var y0: float = rings[i][0]
		var y1: float = rings[i + 1][0]
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var foot := Vector3(x, 0, z)
			var w := TAU * maxf(rings[i][1], rings[i + 1][1]) / sides * PPM
			var u0 := fposmod(s * w, maxf(1.0, r[2] - w))
			var h := minf(absf(y1 - y0) * PPM + absf(rings[i][1] - rings[i + 1][1]) * PPM, r[3])
			# d1 before d0, so that the outside is the front. The other way round the renderer turns the normal inwards and the side is black.
			quad([foot + d1 * rings[i + 1][1] + Vector3.UP * y1, foot + d0 * rings[i + 1][1] + Vector3.UP * y1,
				foot + d0 * rings[i][1] + Vector3.UP * y0, foot + d1 * rings[i][1] + Vector3.UP * y0],
				(d0 + d1).normalized(), region, Vector2(u0, 0), Vector2(minf(u0 + w, r[2]), h), tint, shines)
	var top: Array = rings[-1]
	var cr: String = cap if cap != "" else region
	var c: Array = regions[cr]
	for s in sides:
		var a0 := TAU * s / sides
		var a1 := TAU * (s + 1) / sides
		var m := Vector3(x, top[0], z)
		var p0: Vector3 = m + Vector3(cos(a0), 0, sin(a0)) * top[1]
		var p1: Vector3 = m + Vector3(cos(a1), 0, sin(a1)) * top[1]
		quad([m, p0, p1, m], Vector3.UP, cr, Vector2.ONE * 2, Vector2(minf(c[2], 16), minf(c[3], 16)) - Vector2.ONE * 2, tint, shines)


## A wall in the plane z = 0 of the current transform, from x0 to x1, with openings [x0, x1, y0, y1]. Inside faces south.
func wall(x0: float, x1: float, h: float, region: String, holes := [], y0 := 0.0, thick := 0.24) -> void:
	var xs := [x0]
	for o in holes: xs.append_array([o[0], o[1]])
	xs.append(x1)
	for i in xs.size() - 1:
		var a: float = xs[i]
		var b: float = xs[i + 1]
		if b - a < 0.001: continue
		if i % 2 == 0:
			slab(a, b, y0, h, region, thick)
		else:
			var o: Array = holes[(i - 1) / 2]
			if o[2] > y0: slab(a, b, y0, o[2], region, thick, false)
			if o[3] < h: slab(a, b, o[3], h, region, thick)


func slab(x0: float, x1: float, y0: float, y1: float, region: String, thick: float, cut := true, ends := "") -> void:
	if ends == "": ends = region
	var at := Vector2(x0, -y1) * PPM
	face(Vector3(x0, y1, 0), Vector3(x1 - x0, 0, 0), Vector3(0, y0 - y1, 0), Vector3.BACK, region, false, at)
	face(Vector3(x0, y1, -thick), Vector3(0, 0, thick), Vector3(0, y0 - y1, 0), Vector3.LEFT, ends)
	face(Vector3(x1, y1, 0), Vector3(0, 0, -thick), Vector3(0, y0 - y1, 0), Vector3.RIGHT, ends)
	face(Vector3(x0, y0, 0), Vector3(x1 - x0, 0, 0), Vector3(0, 0, -thick), Vector3.DOWN, region)
	# The top of a wall is black where the room is cut open, and plain on a sill.
	face(Vector3(x0, y1, -thick), Vector3(x1 - x0, 0, 0), Vector3(0, 0, thick), Vector3.UP, "dark" if cut else region)
	# Its back too, so no light comes through.
	face(Vector3(x1, y1, -thick), Vector3(x0 - x1, 0, 0), Vector3(0, y0 - y1, 0), Vector3.FORWARD, "dark")


## Stand on the west wall (inside faces east) or the east wall (inside faces west); x runs north to south, or south to north.
func west(depth: float) -> void:
	xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, depth))


func east(width: float) -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(width, 0, 0))


func north() -> void:
	xf = Transform3D.IDENTITY


## A side wall under a roof that slopes up from the north: slope is [height at the north wall, rise, run].
## On the west x runs north from the south end, on the east it runs south.
func gable(depth: float, slope: Array, region: String, holes: Array, rises_left: bool) -> void:
	var run: float = slope[2]
	wall(run if rises_left else 0.0, depth if rises_left else depth - run, slope[0] + slope[1], region, holes)
	var n := 26
	for i in n:
		var x0 := run * i / n
		var h: float = slope[0] + x0 * slope[1] / run + 0.05
		if rises_left: slab(x0, x0 + run / n, 0, h, region, 0.24, true, "dark")
		else: slab(depth - x0 - run / n, depth - x0, 0, h, region, 0.24, true, "dark")


func floor_of(w: float, d: float, region: String) -> void:
	# Each metre a little lighter or darker than the next.
	for x in ceili(w):
		for z in ceili(d):
			tint = rnd.randf_range(0.82, 1.0)
			face(Vector3(x, 0, z), Vector3(minf(1, w - x), 0, 0), Vector3(0, 0, minf(1, d - z)), Vector3.UP, region, false, Vector2(rnd.randi_range(0, 1) * 32, 0))
	tint = 1.0


func put(p: Vector3, turn := 0.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn), p)


## A board nailed over others, on the wall of the current transform.
func patch(x: float, y: float, w: float, h: float, lean := 0.0, z := 0.0) -> void:
	var held := xf
	xf = xf * Transform3D(Basis(Vector3.BACK, lean), Vector3(x, y, z))
	box(Vector3(-w / 2, -h / 2, 0), Vector3(w / 2, h / 2, 0.035), "patch")
	for s in [-1, 1]:
		box(Vector3(s * (w / 2 - 0.05) - 0.012, -0.012, 0.035), Vector3(s * (w / 2 - 0.05) + 0.012, 0.012, 0.045), "iron")
	xf = held


## The end of a side wall where the room is cut open: black, like its top.
func cut_end(x: float, h: float, side: int) -> void:
	face(Vector3(x + side * 0.004, h, -0.242), Vector3(0, 0, 0.243), Vector3(0, -h - 0.18, 0), Vector3(side, 0, 0), "dark")


func leak_bucket() -> void:
	turned(0, 0, [[0, 0.11], [0.24, 0.15]], "patch", "water", 10)
	for y in [0.05, 0.19]: turned(0, 0, [[y, 0.12 + y * 0.17], [y + 0.03, 0.126 + y * 0.17]], "iron", "water", 10)
	turned(0, 0, [[0.235, 0.153], [0.245, 0.15]], "patch", "water", 10)


## A tavern barrel, 0.62 high and 0.5 across, standing.
func barrel() -> void:
	turned(0, 0, [[0, 0.19], [0.16, 0.235], [0.31, 0.25], [0.46, 0.235], [0.62, 0.19]], "stave", "barrel_top", 12)
	for y in [0.03, 0.15, 0.43, 0.55]:
		var r := 0.253 - absf(y + 0.02 - 0.31) * 0.17
		turned(0, 0, [[y, r], [y + 0.04, r]], "iron", "barrel_top", 12)


## A slatted crate on its foot, w wide, h high, d deep.
func crate(w: float, h: float, d: float, lid := true) -> void:
	var a := Vector3(-w / 2, 0, -d / 2)
	if not lid: tint = 0.6
	box(a + Vector3(0.02, 0, 0.02), Vector3(w / 2 - 0.02, h - 0.03, d / 2 - 0.02), "floor_b", "patch" if lid else "straw")
	if not lid:
		# Packing straw, up to the brim.
		for i in 14:
			xf = Transform3D(Basis(Vector3.UP, rnd.randf() * TAU), Vector3(rnd.randf_range(-w / 2 + 0.16, w / 2 - 0.16), h - 0.035, rnd.randf_range(-d / 2 + 0.14, d / 2 - 0.14)))
			tint = rnd.randf_range(0.55, 0.8)
			box(Vector3(-0.09, 0, -0.03), Vector3(0.09, 0.02, 0.03), "straw")
		tint = 1.0
		xf = Transform3D.IDENTITY
	for x in [-w / 2, w / 2 - 0.06]:
		for z in [-d / 2, d / 2 - 0.06]: box(Vector3(x, 0, z), Vector3(x + 0.06, h, z + 0.06), "beam")
	for y in [0.0, h - 0.07]:
		box(Vector3(-w / 2, y, d / 2 - 0.03), Vector3(w / 2, y + 0.07, d / 2 + 0.005), "patch")
		box(Vector3(-w / 2, y, -d / 2 - 0.005), Vector3(w / 2, y + 0.07, -d / 2 + 0.03), "patch")
		box(Vector3(-w / 2 - 0.005, y, -d / 2), Vector3(-w / 2 + 0.03, y + 0.07, d / 2), "patch")
		box(Vector3(w / 2 - 0.03, y, -d / 2), Vector3(w / 2 + 0.005, y + 0.07, d / 2), "patch")
