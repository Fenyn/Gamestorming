extends SceneTree
## Builds the rooms and furniture of the story sets into assets/models/scenery/story/, with their atlas and two materials.
##   python tools/art/story_sets/draw_atlas.py
##   Godot --headless --path . -s tools/art/story_sets/build_sets.gd
## Rooms run from x 0 east and z 0 south, in metres, and have no wall on the camera's side. People are about 1.2 m tall.
## Everything is saved as .res and .tres, so nothing waits for the editor's import.

const OUT := "res://assets/models/scenery/story/"
const HERE := "res://tools/art/story_sets/"
const PPM := 64.0
const ATLAS := 512.0

var regions := {}
var st: SurfaceTool
var glow: SurfaceTool
var glows := 0
var tris := 0
var xf := Transform3D.IDENTITY
var tint := 1.0
## Metres over which a wall darkens toward the floor, and how far.
var grime := 0.0
var rnd := RandomNumberGenerator.new()
var lit: Material
var shining: Material


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	materials()
	save("court_room", court_room)
	save("court_bench", court_bench)
	save("court_chair", court_chair)
	save("court_table", court_table)
	save("court_rail", court_rail)
	save("court_pew", court_pew)
	save("court_hearth", court_hearth)
	save("court_door", court_door)
	save("court_candlestick", court_candlestick)
	save("court_clerk_desk", court_clerk_desk)
	save("court_quill", court_quill)
	save("court_map", court_map)
	save("tavern_room", tavern_room)
	save("tavern_door", tavern_door)
	save("tavern_door_arch", tavern_door_arch)
	save("tavern_door_frame", tavern_door_frame)
	save("tavern_window", tavern_window)
	save("tavern_lantern", lantern.bind(0.5))
	save("tavern_lantern_short", lantern.bind(0.4))
	save("tavern_bar", tavern_bar)
	save("tavern_shelf", tavern_shelf)
	save("tavern_table", tavern_table)
	save("tavern_barrel_table", barrel_table)
	save("tavern_stool", stool)
	save("tavern_bench", bench)
	save("tavern_hearth", tavern_hearth)
	save("tavern_notice", tavern_notice)
	save("tavern_helmet", tavern_helmet)
	save("tavern_lamp", lamp.bind(0.5))
	save("tavern_lamp_short", lamp.bind(0.4))
	save("store_room", store_room)
	save("store_shelf", store_shelf)
	save("cell_room", cell_room)
	save("cell_gate", cell_gate)
	save("cell_chains", chains)
	save("cell_straw", straw)
	save("cell_bucket", bucket)
	save("candle", candle)
	save("tankard", tankard)
	save("bottle", bottle.bind("green"))
	save("jug", jug)
	save("dagger", dagger)
	picture("court_lattice", [Rect2(1.65, 1.5, 1.5, 2.5), Rect2(5.75, 1.5, 1.5, 2.5), Rect2(9.85, 1.5, 1.5, 2.5)], -0.2, true)
	picture("court_skyline", [Rect2(-8, -4, 29, 10)], -3.0, false)
	quit()


## Upright sheets at one depth, each showing the whole of <name>.png from draw_skyline.py. They shine as painted. The picture and
## the material are kept inside the mesh.
func picture(name: String, places: Array, z: float, cutout: bool) -> void:
	var wanted := OS.get_cmdline_user_args()
	if not wanted.is_empty() and not Array(wanted).any(func(start: String) -> bool: return name.begins_with(start)): return
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + name + ".png"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Late at night: the smog over the city gives off less than the paint holds.
	m.albedo_color = Color(0.5, 0.5, 0.5).linear_to_srgb()
	if cutout: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Rect2 in places:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_normal(Vector3.BACK)
			tool.set_uv(c)
			tool.add_vertex(Vector3(r.position.x + r.size.x * c.x, r.end.y - r.size.y * c.y, z))
	var mesh := tool.commit()
	mesh.surface_set_material(0, m)
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-20s %s" % [name, mesh.get_aabb()])


func materials() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	for shines in [false, true]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.vertex_color_use_as_albedo = true
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if shines:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var path := OUT + ("story_glow.tres" if shines else "story_set.tres")
		ResourceSaver.save(m, path)
		var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if shines: shining = loaded
		else: lit = loaded


func save(name: String, build: Callable) -> void:
	# "-- court_ candle" builds only the meshes whose names begin so. Without names it builds all of them.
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
func wall(x0: float, x1: float, h: float, region: String, holes := [], y0 := 0.0, thick := 0.3) -> void:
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
			if o[2] > y0: slab(a, b, y0, o[2], region, thick)
			if o[3] < h: slab(a, b, o[3], h, region, thick)


func slab(x0: float, x1: float, y0: float, y1: float, region: String, thick: float) -> void:
	var at := Vector2(x0, -y1) * PPM
	face(Vector3(x0, y1, 0), Vector3(x1 - x0, 0, 0), Vector3(0, y0 - y1, 0), Vector3.BACK, region, false, at)
	face(Vector3(x0, y1, -thick), Vector3(0, 0, thick), Vector3(0, y0 - y1, 0), Vector3.LEFT, region)
	face(Vector3(x1, y1, 0), Vector3(0, 0, -thick), Vector3(0, y0 - y1, 0), Vector3.RIGHT, region)
	face(Vector3(x0, y0, 0), Vector3(x1 - x0, 0, 0), Vector3(0, 0, -thick), Vector3.DOWN, region)
	# The cut top of the wall is black, like the rooms' edges in the field.
	face(Vector3(x0, y1, -thick), Vector3(x1 - x0, 0, 0), Vector3(0, 0, thick), Vector3.UP, "ashlar" if y1 < 1.0 else "dark")
	# Its back too, so no light comes through.
	face(Vector3(x1, y1, -thick), Vector3(x0 - x1, 0, 0), Vector3(0, y0 - y1, 0), Vector3.FORWARD, "dark")


## Stand on the west wall (inside faces east) or the east wall (inside faces west); x runs north to south, or south to north.
func west(depth: float) -> void:
	xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, depth))


func east(width: float) -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(width, 0, 0))


func north() -> void:
	xf = Transform3D.IDENTITY


func floor_of(w: float, d: float, region: String) -> void:
	# Each metre a little lighter or darker than the next.
	for x in ceili(w):
		for z in ceili(d):
			tint = rnd.randf_range(0.82, 1.0)
			face(Vector3(x, 0, z), Vector3(minf(1, w - x), 0, 0), Vector3(0, 0, minf(1, d - z)), Vector3.UP, region, false, Vector2(rnd.randi_range(0, 1) * 32, 0))
	tint = 1.0


## Boards of 25 cm along x, 1.5 to 3.5 m long. Every board has one shade, and no two ends meet side by side.
## stone: a part, x and z on the 25 cm grid, laid with flagstones instead.
func plank_floor(w: float, d: float, stone := Rect2()) -> void:
	var own := RandomNumberGenerator.new()
	own.seed = 72018
	var last: Array = []
	for row in ceili(d / 0.25):
		var z := row * 0.25
		var cuts: Array = []
		var x: float = own.randi_range(4, 12) * 0.25
		while x < w - 0.7:
			if last.all(func(c: float) -> bool: return absf(c - x) >= 0.74):
				cuts.append(x)
				x += own.randi_range(6, 14) * 0.25
			else:
				x += 0.25
		last = cuts
		var ends: Array = [0.0] + cuts + [w]
		for i in ends.size() - 1:
			tint = own.randf_range(0.84, 0.97)
			var from: float = ends[i]
			var to: float = ends[i + 1]
			var at := Vector2(own.randi_range(0, 127), own.randi_range(0, 3) * 16)
			if stone.has_area() and z >= stone.position.y - 0.01 and z < stone.end.y - 0.01: to = minf(to, stone.position.x)
			if to - from < 0.01: continue
			var nailed := to - from > 0.3
			if nailed:
				if from > 0.0:
					face(Vector3(from, 0, z), Vector3(0.125, 0, 0), Vector3(0, 0, 0.25), Vector3.UP, "tavstart", false, Vector2(0, at.y))
					from += 0.125
				if to < w:
					to -= 0.125
					face(Vector3(to, 0, z), Vector3(0.125, 0, 0), Vector3(0, 0, 0.25), Vector3.UP, "tavstop", false, Vector2(0, at.y))
			face(Vector3(from, 0, z), Vector3(to - from, 0, 0), Vector3(0, 0, 0.25), Vector3.UP, "tavfloor", false, at)
	tint = 0.9
	if stone.has_area():
		face(Vector3(stone.position.x, 0, stone.position.y), Vector3(stone.size.x, 0, 0), Vector3(0, 0, stone.size.y), Vector3.UP, "flag")
	tint = 1.0


# ---------------------------------------------------------------- the court

const COURT_W := 13.0
const COURT_D := 11.0
const COURT_H := 4.6
const DAIS := 0.3


func court_room() -> void:
	floor_of(COURT_W, COURT_D, "flag")
	# The dais across the north end, two steps up from the floor.
	box(Vector3(0, 0, 0), Vector3(COURT_W, DAIS, 3.9), "oakbeam", "oakfloor")
	box(Vector3(4.6, 0, 3.9), Vector3(8.4, DAIS * 0.5, 4.3), "oakbeam", "oakfloor")
	# The carpet, from the south door up the steps to the bench.
	for z in range(4, 11):
		sheet(Vector3(5.75, 0.012, z + 0.35), Vector3(1.5, 0, 0), Vector3(0, 0, 1), "carpet")
	sheet(Vector3(5.75, DAIS * 0.5 + 0.012, 3.9), Vector3(1.5, 0, 0), Vector3(0, 0, 0.42), "carpet")
	var holes := []
	for x in [2.4, 6.5, 10.6]: holes.append([x - 0.75, x + 0.75, 1.5, 4.0])
	grime = 1.2
	wall(0, COURT_W, COURT_H, "ashlar", holes)
	for x in [2.4, 6.5, 10.6]: court_window(x)
	panelling(0, COURT_W)
	for x in [0.35, 4.45, 8.55, 12.65]: pilaster(x)
	for x in [4.45, 8.55]:
		sheet(Vector3(x - 0.5, 3.75, 0.36), Vector3(1.0, 0, 0), Vector3(0, -2.0, 0), "banner")
		box(Vector3(x - 0.56, 3.74, 0.3), Vector3(x + 0.56, 3.79, 0.38), "gold")
	west(COURT_D)
	# The door the guard comes in by stands at z 6.2 to 7.4: x runs from the south here.
	wall(0, COURT_D, COURT_H, "ashlar", [[COURT_D - 7.4, COURT_D - 6.2, 0, 1.9]])
	panelling(COURT_D - 6.1, COURT_D)
	panelling(0, COURT_D - 7.5)
	door_frame(COURT_D - 7.4, COURT_D - 6.2, 1.9, "ashlar_a")
	tint = 0.35
	face(Vector3(COURT_D - 7.4, 0.01, -1.2), Vector3(1.2, 0, 0), Vector3(0, 0, 1.2), Vector3.UP, "flag")
	face(Vector3(COURT_D - 7.4, 1.9, -1.2), Vector3(1.2, 0, 0), Vector3(0, -1.9, 0), Vector3.BACK, "ashlar")
	tint = 1.0
	pilaster(COURT_D - 5.4)
	pilaster(COURT_D - 8.2)
	east(COURT_W)
	wall(0, COURT_D, COURT_H, "ashlar")
	panelling(0, 5.0)
	panelling(7.5, COURT_D)
	pilaster(4.6)
	pilaster(7.9)
	north()
	grime = 0.0
	# A dark cornice ties the three walls.
	box(Vector3(0, COURT_H - 0.22, 0), Vector3(COURT_W, COURT_H, 0.16), "oakbeam", "dark")
	box(Vector3(0, COURT_H - 0.22, 0), Vector3(0.16, COURT_H, COURT_D), "oakbeam", "dark")
	box(Vector3(COURT_W - 0.16, COURT_H - 0.22, 0), Vector3(COURT_W, COURT_H, COURT_D), "oakbeam", "dark")


func court_window(x: float) -> void:
	# The opening is empty: court_lattice stands in it and court_skyline behind the wall.
	# The head is cut to a pointed arch by stepped stones.
	for i in 5:
		var rise := i * 0.13
		var w := 0.75 * pow(float(i + 1) / 5.0, 1.6)
		for side in [-1, 1]:
			var x0: float = x + side * 0.75
			var x1: float = x + side * (0.75 - w)
			box(Vector3(minf(x0, x1), 3.35 + rise, -0.22), Vector3(maxf(x0, x1), 3.35 + rise + 0.131, 0.05), "ashlar_a")
	box(Vector3(x - 0.9, 1.38, -0.1), Vector3(x + 0.9, 1.5, 0.16), "ashlar_a")
	for side in [-1, 1]:
		box(Vector3(x + side * 0.82 - 0.08, 1.5, -0.1), Vector3(x + side * 0.82 + 0.08, 4.0, 0.09), "ashlar_a")


func panelling(x0: float, x1: float) -> void:
	var held := grime
	grime = 0.5
	face(Vector3(x0, 1.3, 0.05), Vector3(x1 - x0, 0, 0), Vector3(0, -1.0, 0), Vector3.BACK, "panel")
	face(Vector3(x0, 0.3, 0.05), Vector3(x1 - x0, 0, 0), Vector3(0, -0.3, 0), Vector3.BACK, "oakbeam")
	grime = 0.0
	box(Vector3(x0, 1.28, 0), Vector3(x1, 1.36, 0.1), "oakbeam")
	grime = held


func pilaster(x: float) -> void:
	box(Vector3(x - 0.28, 0, 0), Vector3(x + 0.28, 0.5, 0.34), "ashlar_a")
	box(Vector3(x - 0.2, 0.5, 0), Vector3(x + 0.2, COURT_H - 0.5, 0.26), "ashlar_b")
	box(Vector3(x - 0.28, COURT_H - 0.5, 0), Vector3(x + 0.28, COURT_H - 0.2, 0.34), "ashlar_a")


func door_frame(x0: float, x1: float, h: float, region: String, w := 0.16) -> void:
	box(Vector3(x0 - w, 0, -0.32), Vector3(x0, h + w, 0.06), region)
	box(Vector3(x1, 0, -0.32), Vector3(x1 + w, h + w, 0.06), region)
	box(Vector3(x0 - w, h, -0.32), Vector3(x1 + w, h + w, 0.07), region)


## The Magistrate's high desk. Its front is 3 m wide; the origin is the middle of its foot.
func court_bench() -> void:
	box(Vector3(-1.5, 0, -0.3), Vector3(1.5, 0.09, 0.34), "oakbeam")
	box(Vector3(-1.42, 0.09, -0.26), Vector3(1.42, 0.68, 0.28), "panel", "oakfloor")
	for x in [-1.42, -0.47, 0.47, 1.42]:
		box(Vector3(x - 0.06, 0.09, 0.24), Vector3(x + 0.06, 0.68, 0.33), "oakbeam")
	box(Vector3(-1.55, 0.68, -0.36), Vector3(1.55, 0.75, 0.38), "oakbeam", "oakfloor")
	xf = Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.35, 0.752, 0.02))
	sheet(Vector3(-0.16, 0.004, -0.12), Vector3(0.32, 0, 0), Vector3(0, 0, 0.26), "paper")
	xf = Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.1, 0.752, 0.0))
	sheet(Vector3(-0.14, 0.006, -0.12), Vector3(0.28, 0, 0), Vector3(0, 0, 0.24), "paper")
	xf = Transform3D(Basis(Vector3.UP, 0.05), Vector3(0.95, 0.75, 0))
	box(Vector3(-0.17, 0, -0.12), Vector3(0.17, 0.06, 0.12), "leather")
	box(Vector3(-0.15, 0.06, -0.11), Vector3(0.16, 0.11, 0.1), "blue")


## The desk's candle, a piece of its own because it jumps when the Magistrate strikes the desk.
func court_candlestick() -> void:
	turned(0, 0, [[0, 0.08], [0.02, 0.08], [0.03, 0.025], [0.1, 0.025], [0.12, 0.05]], "gold", "", 8)
	turned(0, 0, [[0.12, 0.028], [0.26, 0.026]], "wax", "", 6)
	sheet(Vector3(-0.022, 0.33, 0), Vector3(0.044, 0, 0), Vector3(0, -0.07, 0), "flame", true)


## One leaf of the hall's doors, 0.6 m along x from its hinge.
func court_door() -> void:
	box(Vector3(0, 0.02, -0.04), Vector3(0.6, 1.88, 0.04), "panel")
	for y in [0.02, 0.9, 1.78]:
		box(Vector3(0, y, -0.055), Vector3(0.6, y + 0.1, 0.055), "oakbeam")
	for x in [0.0, 0.52]:
		box(Vector3(x, 0.02, -0.055), Vector3(x + 0.08, 1.88, 0.055), "oakbeam")
	box(Vector3(0.53, 0.78, -0.085), Vector3(0.58, 0.9, 0.085), "gold")


## The clerk's writing desk, 1.2 m wide, with the slope to the north, where he stands. The top is 0.62 m high.
func court_clerk_desk() -> void:
	for x in [-0.54, 0.54]:
		for z in [-0.2, 0.2]:
			box(Vector3(x - 0.04, 0, z - 0.04), Vector3(x + 0.04, 0.69, z + 0.04), "oakbeam")
	box(Vector3(-0.54, 0.24, 0.16), Vector3(0.54, 0.69, 0.2), "panel")
	box(Vector3(-0.62, 0.69, -0.28), Vector3(0.62, 0.75, 0.28), "oakbeam", "oakfloor")
	# The open record, a second book and the ink.
	xf = Transform3D(Basis(Vector3.UP, 0.08), Vector3(-0.36, 0.75, 0))
	box(Vector3(-0.22, 0, -0.14), Vector3(0.22, 0.025, 0.14), "leather")
	sheet(Vector3(-0.2, 0.03, -0.12), Vector3(0.19, 0, 0), Vector3(0, 0, 0.24), "paper")
	sheet(Vector3(0.01, 0.03, -0.12), Vector3(0.19, 0, 0), Vector3(0, 0, 0.24), "paper")
	xf = Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.12, 0.75, 0.06))
	box(Vector3(-0.1, 0, -0.13), Vector3(0.1, 0.05, 0.13), "leather")
	box(Vector3(-0.09, 0.05, -0.12), Vector3(0.1, 0.1, 0.12), "blue")
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.06, 0.75, -0.17))
	turned(0, 0, [[0, 0.035], [0.04, 0.03], [0.055, 0.018]], "iron", "dark", 6)


## The clerk's pen. The origin is its nib, so a swing makes it write.
func court_quill() -> void:
	xf = Transform3D(Basis(Vector3.BACK, -0.45), Vector3.ZERO)
	box(Vector3(-0.004, 0, -0.004), Vector3(0.004, 0.07, 0.004), "wax")
	box(Vector3(-0.02, 0.06, -0.003), Vector3(0.012, 0.2, 0.003), "paper")


func court_chair() -> void:
	box(Vector3(-0.28, 0, -0.26), Vector3(0.28, 0.36, 0.26), "oakbeam", "carpet")
	box(Vector3(-0.3, 0.36, -0.3), Vector3(0.3, 1.45, -0.2), "panel")
	for x in [-0.3, 0.3]:
		box(Vector3(x - 0.05, 0, -0.32), Vector3(x + 0.05, 1.55, -0.2), "oakbeam")
		box(Vector3(x - 0.05, 0.36, -0.2), Vector3(x + 0.05, 0.62, 0.26), "oakbeam")
		turned(x, -0.26, [[1.55, 0.05], [1.6, 0.07], [1.68, 0.02]], "gold", "", 6)
	box(Vector3(-0.25, 1.45, -0.3), Vector3(0.25, 1.53, -0.2), "gold")


func court_table() -> void:
	for x in [-0.78, 0.78]:
		for z in [-0.3, 0.3]:
			turned(x, z, [[0, 0.05], [0.1, 0.07], [0.2, 0.045], [0.48, 0.06]], "oakbeam", "", 6)
	box(Vector3(-0.86, 0.12, -0.05), Vector3(0.86, 0.17, 0.05), "oakbeam")
	box(Vector3(-0.92, 0.46, -0.44), Vector3(0.92, 0.54, 0.44), "oakbeam", "oakfloor")


func court_rail() -> void:
	# 1 m of rail along x.
	box(Vector3(0, 0.0, -0.06), Vector3(1, 0.08, 0.06), "oakbeam")
	box(Vector3(0, 0.56, -0.07), Vector3(1, 0.64, 0.07), "oakbeam")
	for i in 4:
		turned(0.125 + i * 0.25, 0, [[0.08, 0.03], [0.2, 0.05], [0.32, 0.028], [0.56, 0.035]], "oakbeam", "", 6)


func court_pew() -> void:
	# A bench 2 m long along z, its back to the west.
	box(Vector3(0, 0, -1), Vector3(0.08, 0.72, 1), "panel")
	box(Vector3(-0.02, 0.7, -1.02), Vector3(0.1, 0.76, 1.02), "oakbeam")
	box(Vector3(0.08, 0.26, -1), Vector3(0.44, 0.32, 1), "oakbeam", "oakfloor")
	for z in [-0.98, 0.92]:
		box(Vector3(0.08, 0, z), Vector3(0.42, 0.26, z + 0.06), "oakbeam")


## Faces west. The origin is the middle of its foot, on the wall.
func court_hearth() -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO)
	for side in [-1, 1]:
		box(Vector3(side * 0.98 - 0.22, 0, 0), Vector3(side * 0.98 + 0.22, 1.25, 0.55), "ashlar_a")
		box(Vector3(side * 0.98 - 0.28, 0, 0), Vector3(side * 0.98 + 0.28, 0.16, 0.62), "ashlar_a")
	box(Vector3(-1.3, 1.25, 0), Vector3(1.3, 1.5, 0.68), "ashlar_a")
	box(Vector3(-1.38, 1.5, 0), Vector3(1.38, 1.6, 0.74), "ashlar_b")
	for i in 5:
		var t := i / 5.0
		box(Vector3(-1.2 + t * 0.35, 1.6 + i * 0.45, 0), Vector3(1.2 - t * 0.35, 1.6 + (i + 1) * 0.45, 0.56 - t * 0.3), "ashlar_b" if i % 2 else "ashlar_a")
	hearth_mouth(0.76, 1.25)
	embers(0.6)


func hearth_mouth(half: float, h: float) -> void:
	sheet(Vector3(-half, h, 0.02), Vector3(half * 2, 0, 0), Vector3(0, -h, 0), "soot")
	box(Vector3(-half - 0.1, 0, 0), Vector3(half + 0.1, 0.05, 0.8), "ashlar_b")


func embers(half: float) -> void:
	for i in 11:
		var x := rnd.randf_range(-half, half)
		var z := rnd.randf_range(0.14, 0.42)
		var s := rnd.randf_range(0.04, 0.09)
		box(Vector3(x - s, 0.05, z - s), Vector3(x + s, 0.05 + s * 1.3, z + s), "ember", "", i % 3 != 0)
	for i in 3:
		xf = xf * Transform3D(Basis(Vector3.UP, 0.25 - i * 0.2), Vector3.ZERO)
		box(Vector3(-half * 0.8, 0.09 + i * 0.05, 0.22 + i * 0.03), Vector3(half * 0.7, 0.19 + i * 0.05, 0.32 + i * 0.03), "soot")


# ---------------------------------------------------------------- the tavern

const TAV_W := 10.0
const TAV_D := 8.0
const TAV_H := 2.75


func tavern_room() -> void:
	plank_floor(TAV_W, TAV_D, Rect2(8.75, 3.25, 1.25, 2.75))
	# The walls draw from here, as they did after the old floor.
	rnd.state = -272810604212157973
	grime = 1.5
	# The street door is in the north wall, x 1.0 to 2.4, under a round arch. The window beside it is a mesh of its own.
	wall(0, TAV_W, TAV_H, "plaster", [[1.0, 2.4, 0, 1.96875], [3.5 - WINDOW.x / 2, 3.5 + WINDOW.x / 2, 0.84375, 0.84375 + WINDOW.y]])
	for i in 90:
		var x := i / PPM
		var low := arch(minf(x, 1.4 - x))
		face(Vector3(1.0 + x, 1.96875, 0), Vector3(minf(1 / PPM, 1.4 - x), 0, 0), Vector3(0, low - 1.96875, 0), Vector3.BACK, "plaster_a", false, Vector2(i, 0))
	timber_front(0, TAV_W, [0.12, 0.8, 2.6, 4.4, 6.65, 8.95, 9.88], [1.0, 2.4], "rubble")
	pipes()
	# The street outside: wet stones, a wall, and a far lit window.
	tint = 0.5
	face(Vector3(-0.2, 0, -2.2), Vector3(4.6, 0, 0), Vector3(0, 0, 2.2), Vector3.UP, "flag")
	face(Vector3(-0.2, 2.4, -2.2), Vector3(4.6, 0, 0), Vector3(0, -2.4, 0), Vector3.BACK, "brick")
	tint = 1.0
	sheet(Vector3(1.25, 1.4, -2.18), Vector3(0.26, 0, 0), Vector3(0, -0.34, 0), "glow", true)
	box(Vector3(1.37, 1.04, -2.18), Vector3(1.39, 1.42, -2.14), "beam")
	box(Vector3(1.22, 1.22, -2.18), Vector3(1.54, 1.245, -2.14), "beam")
	box(Vector3(1.2, 1.02, -2.18), Vector3(1.56, 1.07, -2.1), "beam")
	# West wall, x from its south end. The door to the back room is at z 4.6 to 5.3.
	west(TAV_D)
	wall(0, TAV_D, TAV_H, "plaster", [[2.7, 3.4, 0, 1.75]])
	timber_front(0, TAV_D, [0.12, 1.3, 2.5, 3.6, 5.4, 6.9, 7.88], [2.7, 3.4], "rubble")
	door_frame(2.7, 3.4, 1.75, "beam", 0.12)
	# The passage behind it.
	tint = 0.35
	face(Vector3(2.5, 0, -1.2), Vector3(1.1, 0, 0), Vector3(0, 0, 1.2), Vector3.UP, "tavfloor")
	for i in 4: rnd.randf()
	face(Vector3(2.5, 2.0, -1.2), Vector3(1.1, 0, 0), Vector3(0, -2.0, 0), Vector3.BACK, "boards")
	tint = 1.0
	east(TAV_W)
	wall(0, TAV_D, TAV_H, "plaster")
	timber_front(0, TAV_D, [0.12, 1.6, 3.1, 6.1, 7.88], [0.0, 0.0], "rubble")
	north()
	grime = 0.0
	# Boards nailed over the worst of the wall by the west corner.
	west(TAV_D)
	for i in 3:
		box(Vector3(5.6, 0.35 + i * 0.27, 0), Vector3(6.7 - (i % 2) * 0.3, 0.58 + i * 0.27, 0.05), "boards")
	north()
	# Ceiling beams over the back of the room only, clear of the camera.
	for x in [2.9, 4.5, 7.2]:
		box(Vector3(x - 0.11, TAV_H - 0.24, 0), Vector3(x + 0.11, TAV_H, 2.6), "beam")
	box(Vector3(0, TAV_H - 0.42, 2.44), Vector3(TAV_W, TAV_H - 0.2, 2.66), "beam")
	# The arm that holds the lamp over the floor: a beam run out past the post, with a strut under it.
	box(Vector3(4.39, TAV_H - 0.24, 2.6), Vector3(4.61, TAV_H, 4.9), "beam")
	xf = Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(4.5, TAV_H - 1.0, 2.62))
	box(Vector3(-0.05, 0, -0.05), Vector3(0.05, 1.08, 0.05), "beam")
	north()
	for x in [4.5, 9.65]:
		post(x, 2.55, TAV_H - 0.4, 0.2)
		brace(x, 2.55, 1)
		brace(x, 2.55, -1)
	north()


func brace(x: float, z: float, side: int) -> void:
	var held := xf
	xf = Transform3D(Basis(Vector3.BACK, -side * 0.8), Vector3(x + side * 0.03, TAV_H - 1.0, z))
	box(Vector3(-0.06, 0, -0.06), Vector3(0.06, 0.72, 0.06), "beam")
	xf = held


## The foot beam leaves out the gap `door`, from x to x.
func timber_front(x0: float, x1: float, posts: Array, door := [0.0, 0.0], foot := "beam") -> void:
	for x in posts:
		box(Vector3(x - 0.1, 0, 0), Vector3(x + 0.1, TAV_H, 0.09), "beam")
	box(Vector3(x0, TAV_H - 0.2, 0), Vector3(x1, TAV_H, 0.12), "beam", "dark")
	for i in posts.size() - 1:
		if posts[i] < door[1] and posts[i + 1] > door[0]: continue
		box(Vector3(posts[i], 0, 0), Vector3(posts[i + 1], 0.2 if foot == "beam" else 0.34, 0.07), foot)


## The street window's glass, 84 by 54 pixels. The mesh stands on the middle of its sill, in the wall's inner face, and has a frame on
## both sides of the 0.3 m wall, so that the street can use it too.
const WINDOW := Vector2(1.3125, 0.84375)


func tavern_window() -> void:
	var h := WINDOW.x / 2
	sheet(Vector3(-h, WINDOW.y, -0.14), Vector3(WINDOW.x, 0, 0), Vector3(0, -WINDOW.y, 0), "leaded", true)
	sheet(Vector3(h, WINDOW.y, -0.16), Vector3(-WINDOW.x, 0, 0), Vector3(0, -WINDOW.y, 0), "leaded", true)
	for x in [-h - 0.08, h]:
		box(Vector3(x, 0, -0.35), Vector3(x + 0.08, WINDOW.y, 0.05), "beam")
	box(Vector3(-h - 0.12, -0.09, -0.4), Vector3(h + 0.12, 0, 0.11), "beam")
	box(Vector3(-h - 0.12, WINDOW.y, -0.36), Vector3(h + 0.12, WINDOW.y + 0.1, 0.07), "beam")


## The height of the street door's arch at x from its nearer side: a half circle of 0.7 m on sides 1.25 m high, in whole pixels.
func arch(x: float) -> float:
	return roundf((1.25 + sqrt(maxf(0.0, 0.49 - pow(0.7 - x, 2)))) * PPM) / PPM


## One leaf of the street door, hinged at x 0, with half of a round coloured pane at its free edge. Two of them make the arch.
func tavern_door_arch() -> void:
	var last := 0.02
	for i in 45:
		var a := i / PPM
		var w := minf(1 / PPM, 0.7 - a)
		var top := arch(a + w)  - 0.015
		var down := Vector3(0, 0.02 - top, 0)
		var at := Vector2(i, (2.0 - top) * PPM)
		face(Vector3(a, top, 0.03), Vector3(w, 0, 0), down, Vector3.BACK, "boards", false, at)
		face(Vector3(a + w, top, -0.03), Vector3(-w, 0, 0), down, Vector3.FORWARD, "boards", false, at)
		face(Vector3(a, top, -0.03), Vector3(w, 0, 0), Vector3(0, 0, 0.06), Vector3.UP, "boards", false, at)
		face(Vector3(a, top, -0.03), Vector3(0, 0, 0.06), Vector3(0, last - top, 0), Vector3.LEFT, "boards")
		last = top
	face(Vector3(0.7, last, 0.03), Vector3(0, 0, -0.06), Vector3(0, 0.02 - last, 0), Vector3.RIGHT, "boards")
	for y in [0.3, 1.08]:
		box(Vector3(0.02, y, -0.045), Vector3(0.6, y + 0.09, 0.045), "iron")
	box(Vector3(0.6, 0.76, -0.07), Vector3(0.65, 0.9, 0.07), "iron")
	half_round(11, 0.034, "iron", false)
	half_round(9, 0.037, "roundel", true)


## The left half of a disc of so many pixels at the leaf's free edge, on both faces.
func half_round(pixels: int, z: float, region: String, shines: bool) -> void:
	for i in pixels:
		var h := roundf(sqrt(pixels * pixels - pow(i + 0.5, 2)))
		var x := 0.7 - (i + 1) / PPM
		var at := Vector2(pixels - 1 - i, pixels - h)
		face(Vector3(x, 1.5 + h / PPM, z), Vector3(1 / PPM, 0, 0), Vector3(0, -2 * h / PPM, 0), Vector3.BACK, region, shines, at)
		face(Vector3(x + 1 / PPM, 1.5 + h / PPM, -z), Vector3(-1 / PPM, 0, 0), Vector3(0, -2 * h / PPM, 0), Vector3.FORWARD, region, shines, at)


## Rough stones round the arch, on both sides of the 0.3 m wall. It stands on the middle of the doorstep, in the wall's inner face.
func tavern_door_frame() -> void:
	for side in [-1, 1]:
		var y := 0.0
		for i in 6:
			var h := 1.25 / 6
			var out := 0.7 + (0.17 if i % 2 == 0 else 0.13)
			tint = rnd.randf_range(0.8, 1.0)
			var z := rnd.randf_range(0.095, 0.12)
			box(Vector3(minf(side * 0.7, side * out), y, -0.3 - z), Vector3(maxf(side * 0.7, side * out), y + h - 0.01, z), "rough")
			y += h
	for i in 9:
		xf = Transform3D(Basis(Vector3.BACK, PI * (i + 0.5) / 9 - PI / 2), Vector3(0, 1.25, 0))
		tint = rnd.randf_range(0.8, 1.0)
		var z := rnd.randf_range(0.095, 0.125)
		box(Vector3(-0.138, 0.7, -0.3 - z), Vector3(0.138, 0.85 + rnd.randf_range(0, 0.03) + (0.03 if i == 4 else 0.0), z), "rough")
	xf = Transform3D.IDENTITY
	tint = 1.0


## Copper pipes along the street wall under the ceiling, one of them down to the floor in the corner.
func pipes() -> void:
	pipe(Vector3(0.36, 2.36, 0.17), 9.6, true, 0.045)
	pipe(Vector3(0.36, 2.23, 0.15), 2.3, true, 0.03)
	pipe(Vector3(0.36, 0.0, 0.17), 2.38, false, 0.045)
	pipe(Vector3(2.62, 2.2, 0.15), 0.2, false, 0.03)


func pipe(from: Vector3, long: float, level: bool, r: float) -> void:
	xf = Transform3D(Basis(Vector3.BACK, -PI / 2) if level else Basis.IDENTITY, from)
	var y := 0.0
	while y < long:
		var next := minf(y + 0.8, long)
		turned(0, 0, [[y, r], [next, r]], "copper", "", 8)
		turned(0, 0, [[y, r * 1.35], [y + 0.05, r * 1.35]], "copper", "", 8)
		y = next
	north()


## A six-sided lantern of amber glass in iron, on a rod.
func lantern(rod: float) -> void:
	box(Vector3(-0.012, -rod, -0.012), Vector3(0.012, 0, 0.012), "iron")
	xf = Transform3D(Basis(Vector3.UP, PI / 6), Vector3(0, 0.5 - rod, 0))
	turned(0, 0, [[-0.56, 0.115], [-0.53, 0.105], [-0.47, 0.03]], "iron", "", 6)
	turned(0, 0, [[-0.74, 0.066], [-0.56, 0.088]], "glow", "", 6, true)
	turned(0, 0, [[-0.79, 0.03], [-0.765, 0.085], [-0.74, 0.085]], "iron", "", 6)
	for i in 6:
		var way := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6)) * 0.082
		box(way + Vector3(-0.009, -0.75, -0.009), way + Vector3(0.009, -0.55, 0.009), "iron")
	xf = Transform3D.IDENTITY


## One leaf, 0.7 m wide, hinged at the origin and running east. Shut, it lies along x.
func tavern_door() -> void:
	box(Vector3(0, 0.02, -0.03), Vector3(0.7, 1.73, 0.03), "boards")
	for y in [0.3, 1.35]:
		box(Vector3(0.02, y, -0.045), Vector3(0.62, y + 0.09, 0.045), "iron")
	box(Vector3(0.58, 0.82, -0.07), Vector3(0.63, 0.96, 0.07), "iron")


## The bar, 4.2 m along x and 0.6 m deep. The origin is the middle of its foot.
func tavern_bar() -> void:
	grime = 0.4
	box(Vector3(-2.05, 0, -0.24), Vector3(2.05, 0.6, 0.22), "boards")
	grime = 0.0
	for x in [-2.04, -1.02, 0, 1.02, 2.04]:
		box(Vector3(x - 0.06, 0, 0.2), Vector3(x + 0.06, 0.6, 0.28), "beam")
	box(Vector3(-2.1, 0.6, -0.32), Vector3(2.1, 0.68, 0.34), "beam", "poorfloor_a")
	box(Vector3(-2.06, 0.08, 0.3), Vector3(2.06, 0.12, 0.34), "iron")
	# Things that live on the bar.
	xf = Transform3D(Basis.IDENTITY, Vector3(-1.8, 0.68, -0.08))
	turned(0, 0, [[0, 0.09], [0.12, 0.13], [0.26, 0.07], [0.32, 0.08]], "clay", "dark", 8)
	xf = Transform3D(Basis.IDENTITY, Vector3(1.45, 0.68, -0.14))
	turned(0, 0, [[0, 0.055], [0.13, 0.05]], "pewter", "dark", 8)
	xf = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.68, 0.05))
	sheet(Vector3(-0.14, 0.006, -0.1), Vector3(0.3, 0, 0.05), Vector3(0.02, 0, 0.2), "cloth")


## Two shelves of bottles, 1.9 m wide, on the wall behind the bar.
func tavern_shelf() -> void:
	for y in [0.85, 1.35, 1.85]:
		box(Vector3(-0.95, y, 0), Vector3(0.95, y + 0.05, 0.26), "beam", "poorfloor_a")
	for x in [-0.95, 0.95]:
		box(Vector3(x - 0.04, 0.6, 0), Vector3(x + 0.04, 2.1, 0.22), "beam")
	for y in [0.9, 1.4]:
		var x := -0.82
		while x < 0.82:
			var pick := rnd.randf()
			xf = Transform3D(Basis.IDENTITY, Vector3(x, y, 0.13))
			if pick < 0.3: bottle("green")
			elif pick < 0.5: bottle("blue")
			elif pick < 0.75: turned(0, 0, [[0, 0.06], [0.1, 0.085], [0.2, 0.045], [0.25, 0.055]], "clay", "dark", 7)
			elif pick < 0.92: turned(0, 0, [[0, 0.05], [0.12, 0.045]], "pewter", "dark", 7)
			x += rnd.randf_range(0.14, 0.24)
	for x in [-0.6, -0.1, 0.45]:
		xf = Transform3D(Basis.IDENTITY, Vector3(x, 1.9, 0.13))
		turned(0, 0, [[0, 0.1], [0.12, 0.13], [0.22, 0.09]], "clay" if x < 0 else "iron", "dark", 8)
	north()


func tavern_table() -> void:
	for x in [-0.6, 0.6]:
		box(Vector3(x - 0.05, 0, -0.26), Vector3(x + 0.05, 0.44, 0.26), "boards")
	box(Vector3(-0.6, 0.16, -0.04), Vector3(0.6, 0.22, 0.04), "beam")
	box(Vector3(-0.8, 0.44, -0.38), Vector3(0.8, 0.5, 0.38), "beam", "poorfloor_a")
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.35, 0.5, 0.1)); tankard()
	xf = Transform3D(Basis.IDENTITY, Vector3(0.42, 0.5, -0.12)); tankard()
	xf = Transform3D(Basis.IDENTITY, Vector3(0.05, 0.5, -0.05)); candle()
	xf = Transform3D(Basis.IDENTITY, Vector3(0.25, 0.5, 0.2))
	turned(0, 0, [[0, 0.09], [0.025, 0.12]], "pewter", "leather", 8)


func barrel_table() -> void:
	turned(0, 0, [[0, 0.2], [0.12, 0.24], [0.26, 0.25], [0.4, 0.22], [0.46, 0.21]], "boards", "boards", 10)
	for y in [0.07, 0.35]:
		turned(0, 0, [[y, 0.245 if y > 0.2 else 0.228], [y + 0.04, 0.24]], "iron", "dark", 10)
	turned(0, 0, [[0.45, 0.4], [0.5, 0.4]], "beam", "poorfloor_a", 12)
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.16, 0.5, 0.08)); tankard()
	xf = Transform3D(Basis.IDENTITY, Vector3(0.14, 0.5, -0.1)); jug()


func stool() -> void:
	for a in 3:
		var d := Vector3(cos(a * TAU / 3), 0, sin(a * TAU / 3)) * 0.12
		box(d + Vector3(-0.025, 0, -0.025), d + Vector3(0.025, 0.27, 0.025), "beam")
	turned(0, 0, [[0.27, 0.18], [0.32, 0.18]], "beam", "poorfloor_a", 9)


func bench() -> void:
	for x in [-0.58, 0.58]:
		box(Vector3(x - 0.04, 0, -0.12), Vector3(x + 0.04, 0.27, 0.12), "boards")
	box(Vector3(-0.72, 0.27, -0.15), Vector3(0.72, 0.32, 0.15), "beam", "poorfloor_a")


## Faces west. A stone and brick chimney with a low fire.
func tavern_hearth() -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO)
	for side in [-1, 1]:
		box(Vector3(side * 0.92 - 0.26, 0, 0), Vector3(side * 0.92 + 0.26, 0.95, 0.6), "cell_a")
	box(Vector3(-1.3, 0.95, -0.02), Vector3(1.3, 1.12, 0.7), "beam")
	box(Vector3(-1.05, 1.12, 0), Vector3(1.05, TAV_H, 0.5), "brick", "dark")
	xf = xf * Transform3D(Basis.IDENTITY, Vector3(-0.7, 1.12, 0.52)); jug()
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.6, 1.12, 0.55)); candle()
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3.ZERO)
	hearth_mouth(0.66, 0.95)
	turned(0.05, 0.3, [[0.42, 0.12], [0.5, 0.19], [0.66, 0.2], [0.68, 0.18]], "iron", "dark", 9)
	box(Vector3(0.04, 0.66, 0.29), Vector3(0.06, 0.95, 0.31), "iron")
	embers(0.45)


## A sheet of paper on one nail, 31 x 41 cm, its foot curled off the wall. The origin is its middle; it faces z.
func tavern_notice() -> void:
	sheet(Vector3(-0.156, 0.203, 0.012), Vector3(0.3125, 0, 0), Vector3(0, -0.28, 0.004), "notice_top")
	sheet(Vector3(-0.156, -0.077, 0.016), Vector3(0.3125, 0, 0), Vector3(0, -0.12, 0.035), "notice_foot")
	box(Vector3(-0.012, 0.168, 0.01), Vector3(0.012, 0.192, 0.035), "iron")


## An open iron helmet on a peg, 29 cm across, with a dent over one brow. The origin is the peg's root in the wall; it faces z.
func tavern_helmet() -> void:
	box(Vector3(-0.02, -0.02, 0), Vector3(0.02, 0.02, 0.17), "beam")
	xf = Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(0, -0.115, 0.17))
	var rings := [[-0.02, 0.146], [0.03, 0.144], [0.09, 0.134], [0.15, 0.102], [0.19, 0.055], [0.205, 0.0]]
	var at := func(ring: Array, a: float) -> Vector3:
		var r: float = ring[1]
		var h: float = ring[0]
		var off := Vector2(wrapf(a - 1.0, -PI, PI) / 0.45, (h - 0.1) / 0.05)
		r *= 1.0 - 0.45 * exp(-off.length_squared())
		return Vector3(cos(a) * r * 0.9, h, sin(a) * r)
	for i in rings.size() - 1:
		for s in 14:
			var a0 := TAU * s / 14
			var a1 := TAU * (s + 1) / 14
			var p := [at.call(rings[i + 1], a1), at.call(rings[i + 1], a0), at.call(rings[i], a0), at.call(rings[i], a1)]
			var n: Vector3 = ((p[1] as Vector3) - p[3]).cross((p[0] as Vector3) - p[2]).normalized()
			if n.dot((p[2] as Vector3) + p[3]) < 0.0: n = -n
			var u := absi(s - 7) * 4
			quad(p, n, "oldiron", Vector2(u, i * 5), Vector2(u + 4, i * 5 + 4), 1.0, false)
	turned(0, 0, [[-0.02, 0.149], [0.004, 0.148]], "iron", "dark", 14)
	box(Vector3(-0.018, -0.115, 0.138), Vector3(0.018, 0.06, 0.157), "oldiron")
	north()


## Hangs from the origin.
## The lamp hangs from its own origin, on a rod this long.
func lamp(rod: float) -> void:
	box(Vector3(-0.012, -rod, -0.012), Vector3(0.012, 0, 0.012), "iron")
	xf = Transform3D(Basis.IDENTITY, Vector3(0, 0.5 - rod, 0))
	box(Vector3(-0.09, -0.56, -0.09), Vector3(0.09, -0.5, 0.09), "iron")
	box(Vector3(-0.065, -0.74, -0.065), Vector3(0.065, -0.56, 0.065), "glow", "", true)
	box(Vector3(-0.09, -0.78, -0.09), Vector3(0.09, -0.74, 0.09), "iron")
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		box(Vector3(c.x * 0.075 - 0.012, -0.75, c.y * 0.075 - 0.012), Vector3(c.x * 0.075 + 0.012, -0.55, c.y * 0.075 + 0.012), "iron")


# ---------------------------------------------------------------- the back room

const STORE_W := 6.5
const STORE_D := 7.0


func store_room() -> void:
	plank_floor(STORE_W, STORE_D)
	rnd.state = -3527456118359554401
	grime = 1.3
	# The door to the tavern is in the north wall, x 0.9 to 1.8.
	wall(0, STORE_W, 2.4, "boards", [[0.9, 1.8, 0, 1.7]])
	door_frame(0.9, 1.8, 1.7, "beam", 0.12)
	for x in [2.6, 4.6, 6.38]: box(Vector3(x - 0.1, 0, 0), Vector3(x + 0.1, 2.4, 0.1), "beam")
	# A warm strip of the tavern through it.
	face(Vector3(0.2, 0, -1.6), Vector3(2.4, 0, 0), Vector3(0, 0, 1.6), Vector3.UP, "tavfloor")
	face(Vector3(0.2, 2.2, -1.6), Vector3(2.4, 0, 0), Vector3(0, -2.2, 0), Vector3.BACK, "plaster_a")
	west(STORE_D)
	wall(0, STORE_D, 2.4, "brick")
	east(STORE_W)
	wall(0, STORE_D, 2.4, "plaster")
	for x in [0.1, 2.4, 5.4]: box(Vector3(x - 0.1, 0, 0), Vector3(x + 0.1, 2.4, 0.1), "beam")
	north()
	grime = 0.0
	box(Vector3(0, 2.2, 0), Vector3(STORE_W, 2.4, 0.13), "beam", "dark")
	box(Vector3(3.1, 2.18, 0), Vector3(3.3, 2.4, 2.4), "beam")


func store_shelf() -> void:
	for y in [0.05, 0.6, 1.15, 1.7]:
		box(Vector3(-0.9, y, 0), Vector3(0.9, y + 0.05, 0.4), "beam", "poorfloor_a")
	for x in [-0.9, 0.9]:
		for z in [0.03, 0.37]: box(Vector3(x - 0.03, 0, z - 0.03), Vector3(x + 0.03, 1.85, z + 0.03), "beam")
	for y in [0.1, 0.65, 1.2]:
		var x := -0.7
		while x < 0.75:
			xf = Transform3D(Basis.IDENTITY, Vector3(x, y, 0.2))
			var pick := rnd.randf()
			if pick < 0.35: box(Vector3(-0.12, 0, -0.12), Vector3(0.12, 0.24, 0.12), "boards")
			elif pick < 0.7: turned(0, 0, [[0, 0.09], [0.14, 0.13], [0.26, 0.08], [0.31, 0.09]], "clay", "dark", 8)
			else: turned(0, 0, [[0, 0.12], [0.16, 0.14], [0.24, 0.05]], "cloth", "", 7)
			x += rnd.randf_range(0.28, 0.4)
	north()


# ---------------------------------------------------------------- the cell

const CELL_W := 5.5
const CELL_D := 5.0
const PASSAGE := 2.5
## The gate in the bars is the only way in.
const GATE_WEST := 3.55
const GATE_EAST := 4.75


func cell_room() -> void:
	floor_of(CELL_W, CELL_D, "cellfloor")
	grime = 1.6
	wall(0, CELL_W, 3.0, "cell", [[2.6, 4.9, 0.0, 2.1]])
	west(CELL_D)
	wall(0, CELL_D, 3.0, "cell")
	east(CELL_W)
	wall(0, CELL_D, 3.0, "cell")
	north()
	grime = 0.0
	cell_bars(2.6, 4.9, 2.1)
	# A stone ledge, and the drain.
	box(Vector3(0, 0, 0), Vector3(1.9, 0.26, 0.62), "cell_a", "cellfloor")
	for i in 5: box(Vector3(3.55 + i * 0.09, 0.004, 3.2), Vector3(3.59 + i * 0.09, 0.02, 3.62), "iron")
	sheet(Vector3(3.5, 0.004, 3.17), Vector3(0.5, 0, 0), Vector3(0, 0, 0.48), "dark")


## Bars across an opening in the north wall, with a gap for the gate, and the passage behind. It runs on east and west past the opening.
func cell_bars(x0: float, x1: float, h: float) -> void:
	for x in range(-1, 9):
		for z in 3:
			tint = rnd.randf_range(0.8, 1.0)
			face(Vector3(x, 0, -PASSAGE + z), Vector3(1, 0, 0), Vector3(0, 0, minf(1, PASSAGE - z)), Vector3.UP, "cellfloor", false, Vector2(rnd.randi_range(0, 1) * 32, 0))
	tint = 1.0
	# A gutter along the middle of the passage.
	sheet(Vector3(-1, 0.006, -1.72), Vector3(10, 0, 0), Vector3(0, 0, 0.14), "dark")
	xf = Transform3D(Basis.IDENTITY, Vector3(0, 0, -PASSAGE))
	grime = 1.2
	wall(-1, 9, 3.0, "cell")
	grime = 0.0
	for x in [0.6, 2.75, 4.9, 7.05]:
		box(Vector3(x - 0.15, 0, 0), Vector3(x + 0.15, 3.0, 0.24), "cell_a")
		box(Vector3(x - 0.21, 0, 0), Vector3(x + 0.21, 0.3, 0.31), "cell_a")
	north()
	var n := roundi((GATE_WEST - x0) / 0.19)
	for i in range(1, n):
		var x := lerpf(x0, GATE_WEST, float(i) / n)
		box(Vector3(x - 0.02, 0, -0.17), Vector3(x + 0.02, h, -0.13), "iron")
	for y in [0.1, 1.05]: box(Vector3(x0, y, -0.185), Vector3(GATE_WEST, y + 0.06, -0.115), "iron")
	box(Vector3(x0, h - 0.08, -0.185), Vector3(x1, h, -0.115), "iron")
	# The gate's two posts, and the keep its lock shoots into.
	for x in [GATE_WEST, GATE_EAST]: box(Vector3(x - 0.045, 0, -0.2), Vector3(x + 0.045, h, -0.1), "iron")
	box(Vector3(GATE_WEST - 0.07, 0.95, -0.21), Vector3(GATE_WEST + 0.05, 1.17, -0.09), "iron")


## The gate hangs from its east edge at the origin, reaches west and swings into the cell.
func cell_gate() -> void:
	var w := GATE_EAST - GATE_WEST - 0.06
	var h := 1.98
	for i in range(1, 6):
		var x := -lerpf(0.09, w, i / 6.0)
		box(Vector3(x - 0.02, 0.05, -0.02), Vector3(x + 0.02, h, 0.02), "iron")
	for y in [0.05, 1.05, h - 0.06]: box(Vector3(-w, y, -0.035), Vector3(-0.06, y + 0.06, 0.035), "iron")
	for x in [-0.085, -w + 0.025]: box(Vector3(x - 0.025, 0.05, -0.03), Vector3(x + 0.025, h, 0.03), "iron")
	for y in [0.3, 1.62]: box(Vector3(-0.1, y, -0.05), Vector3(0.05, y + 0.12, 0.06), "iron")
	box(Vector3(-w, 0.92, -0.05), Vector3(-w + 0.26, 1.2, 0.07), "iron")
	box(Vector3(-w + 0.1, 1.0, 0.071), Vector3(-w + 0.14, 1.1, 0.076), "dark")


func chains() -> void:
	for side in [-1, 1]:
		var x: float = side * 0.32
		turned(x, 0.03, [[1.32, 0.05], [1.42, 0.05]], "iron", "", 6)
		for i in 9 if side < 0 else 6:
			var y := 1.3 - i * 0.085
			var w := 0.032 if i % 2 else 0.014
			var d := 0.014 if i % 2 else 0.032
			box(Vector3(x - w, y - 0.09, 0.05 - d), Vector3(x + w, y, 0.05 + d), "iron")
	turned(-0.32, 0.05, [[0.44, 0.07], [0.52, 0.07]], "iron", "dark", 8)


func straw() -> void:
	for i in 46:
		var a := rnd.randf() * TAU
		var r := sqrt(rnd.randf()) * 0.75
		xf = Transform3D(Basis(Vector3.UP, rnd.randf() * TAU) * Basis(Vector3.RIGHT, rnd.randf_range(-0.25, 0.25)), Vector3(cos(a) * r * 1.3, 0.02 + (0.75 - r) * 0.09, sin(a) * r * 0.7))
		tint = rnd.randf_range(0.6, 1.0)
		face(Vector3(-0.17, 0, -0.04), Vector3(0.34, 0, 0), Vector3(0, 0, 0.09), Vector3.UP, "straw")


func bucket() -> void:
	turned(0, 0, [[0, 0.11], [0.24, 0.15]], "boards", "dark", 9)
	turned(0, 0, [[0.18, 0.146], [0.21, 0.15]], "iron", "dark", 9)


# ---------------------------------------------------------------- small things

func candle() -> void:
	turned(0, 0, [[0, 0.06], [0.015, 0.06]], "iron", "", 7)
	turned(0, 0, [[0.015, 0.028], [0.1, 0.024]], "wax", "", 6)
	sheet(Vector3(-0.02, 0.17, 0), Vector3(0.04, 0, 0), Vector3(0, -0.065, 0), "flame", true)
	sheet(Vector3(0, 0.17, -0.02), Vector3(0, 0, 0.04), Vector3(0, -0.065, 0), "flame", true)


func tankard() -> void:
	turned(0, 0, [[0, 0.06], [0.02, 0.052], [0.13, 0.048], [0.145, 0.052]], "pewter", "ale", 8)
	box(Vector3(0.05, 0.03, -0.01), Vector3(0.09, 0.045, 0.01), "pewter")
	box(Vector3(0.05, 0.1, -0.01), Vector3(0.09, 0.115, 0.01), "pewter")
	box(Vector3(0.078, 0.03, -0.01), Vector3(0.092, 0.115, 0.01), "pewter")


func bottle(region: String) -> void:
	turned(0, 0, [[0, 0.045], [0.14, 0.045], [0.19, 0.017], [0.25, 0.017]], region, "leather", 7)


func jug() -> void:
	turned(0, 0, [[0, 0.055], [0.08, 0.08], [0.17, 0.045], [0.21, 0.055]], "clay", "dark", 8)


## Lies on its side along x: point to the west, 0.42 m long, a plain smith's blade with a leather grip.
func dagger() -> void:
	# The Father's blade from the sewer, after seeker_dagger.png: 28 pixels long, gold guard and pommel, leather grip.
	box(Vector3(-0.17, 0, -0.03), Vector3(0.05, 0.012, 0.03), "blade")
	box(Vector3(-0.21, 0.001, -0.015), Vector3(-0.17, 0.011, 0.015), "blade")
	box(Vector3(0.05, -0.002, -0.062), Vector3(0.076, 0.02, 0.062), "gold")
	box(Vector3(0.076, 0, -0.018), Vector3(0.144, 0.022, 0.018), "leather")
	box(Vector3(0.144, -0.002, -0.034), Vector3(0.17, 0.024, 0.034), "gold")


## The map of the sewers, laid flat with one corner up. The table holds this and the dagger, which is all that the soldiers brought.
func court_map() -> void:
	sheet(Vector3(-0.24, 0.004, -0.17), Vector3(0.48, 0, 0), Vector3(0, 0, 0.34), "map")
	box(Vector3(-0.25, 0, -0.185), Vector3(0.25, 0.02, -0.165), "paper")