extends SceneTree
## Shapes for the household things: boxes, turned things, tubes, bent sheets. 64 pixels to a metre from one atlas.
## Every face is flat, and its winding is put right from the side it should face.

const OUT := "res://assets/models/scenery/ward/"
const HERE := "res://tools/art/lower_ward/household/"
const PPM := 64.0
const ATLAS := 512.0

var regions := {}
var st: SurfaceTool
var tris := 0
var xf := Transform3D.IDENTITY
## Darkens the paint, 0 to 1. It can't lighten it.
var tint := 1.0
var rnd := RandomNumberGenerator.new()
var lit: Material


func start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_household.res", ResourceSaver.FLAG_COMPRESS)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ResourceLoader.load(OUT + "atlas_household.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(m, OUT + "household_solid.tres")
	lit = ResourceLoader.load(OUT + "household_solid.tres", "", ResourceLoader.CACHE_MODE_REPLACE)


func save(name: String, build: Callable) -> void:
	# "-- boots pot_" builds only the models whose names begin so. Without names it builds all of them.
	var wanted := OS.get_cmdline_user_args()
	if not wanted.is_empty() and not Array(wanted).any(func(s: String) -> bool: return name.begins_with(s)): return
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	xf = Transform3D.IDENTITY
	tint = 1.0
	rnd.seed = hash(name)
	build.call()
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, lit)
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var b := mesh.get_aabb()
	print("%-18s %4d tris  size %.2f x %.2f x %.2f  from %s" % [name, tris, b.size.x, b.size.y, b.size.z, b.position.snapped(Vector3.ONE * 0.01)])


## Three or four corners in order round the face, which looks toward out. at is the texture's corner in pixels.
func poly(p: Array, out: Vector3, region: String, at := Vector2.ZERO, uvs := []) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if n.length() < 1e-9 and p.size() > 3: n = (p[2] - p[0]).cross(p[3] - p[0])
	if n.length() < 1e-9: return
	n = n.normalized()
	var flip := n.dot(out) > 0.0
	if not flip: n = -n
	var u: Vector3 = (p[1] - p[0]).normalized()
	var v := u.cross(n).normalized()
	if v.y > 0.01: v = -v
	var r: Array = regions[region]
	var uv := []
	if uvs.is_empty():
		var low := Vector2.INF
		for q in p: low = low.min(Vector2(u.dot(q - p[0]), v.dot(q - p[0])))
		for q in p: uv.append((Vector2(u.dot(q - p[0]), v.dot(q - p[0])) - low) * PPM + at)
	else: uv = uvs
	for t in ([[0, 1, 2]] if p.size() == 3 else [[0, 1, 2], [0, 2, 3]]):
		if (p[t[1]] - p[t[0]]).cross(p[t[2]] - p[t[0]]).length() < 1e-9: continue
		tris += 1
		# The renderer takes a clockwise face as the front.
		for i in ([t[0], t[2], t[1]] if flip else t):
			st.set_normal((xf.basis * n).normalized())
			st.set_color(Color(tint, tint, tint))
			st.set_uv((Vector2(r[0], r[1]) + uv[i].clamp(Vector2.ONE * 0.05, Vector2(r[2], r[3]) - Vector2.ONE * 0.05)) / ATLAS)
			st.add_vertex(xf * p[i])


func box(a: Vector3, b: Vector3, region: String, top := "", slim := 0.0) -> void:
	## slim draws the upper face in by that much on each side.
	var lo := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)]
	var hi := [Vector3(a.x + slim, b.y, a.z + slim), Vector3(b.x - slim, b.y, a.z + slim), Vector3(b.x - slim, b.y, b.z - slim), Vector3(a.x + slim, b.y, b.z - slim)]
	var at := Vector2(rnd.randi_range(0, 6), rnd.randi_range(0, 3))
	for i in 4:
		var j := (i + 1) % 4
		poly([hi[i], hi[j], lo[j], lo[i]], [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][i], region, at)
	poly(hi, Vector3.UP, top if top != "" else region, at)
	poly(lo, Vector3.DOWN, region, at)


## A turned thing on the y axis. rings: [height, radius], outside from the foot up, then down inside if it is hollow; a ring
## may name the region for the band above it, and how light the band is. oval squeezes it along z; rough moves each corner by that share.
## chip breaks that much out of the two front corners of a ring whose height lies at the rim.
func turned(rings: Array, region: String, sides := 10, oval := 1.0, rough := 0.0, chip := 0.0) -> void:
	var rim: float = rings.map(func(q: Array) -> float: return q[0]).max()
	var held := tint
	var pts := []
	for ring in rings:
		var row := []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			var r: float = ring[1] * (1.0 + rnd.randf_range(-rough, rough))
			var broken := chip if ring[0] > rim - 0.02 and s in [sides / 4, sides / 4 + 1] else 0.0
			row.append(Vector3(cos(a) * r, ring[0] - broken * (1.0 if s == sides / 4 else 0.6), sin(a) * r * oval))
		pts.append(row)
	var down := 0.0
	var now := region
	for i in rings.size() - 1:
		if rings[i].size() > 2 and rings[i][2] != "": now = rings[i][2]; down = 0.0
		tint = held * (rings[i][3] if rings[i].size() > 3 else 1.0)
		var d := Vector2(rings[i + 1][1] - rings[i][1], rings[i + 1][0] - rings[i][0])
		var tall := d.length() * PPM
		var r: Array = regions[now]
		if down + tall > r[3]: down = 0.0
		var w := TAU * maxf(rings[i][1], rings[i + 1][1]) / sides * PPM
		for s in sides:
			var j := (s + 1) % sides
			var a := TAU * (s + 1.0) / sides
			var out := Vector3(cos(a) * d.y, -d.x, sin(a) * d.y)
			var u := fposmod(roundf(s * w), maxf(1.0, r[2] - w))
			poly([pts[i][s], pts[i][j], pts[i + 1][j], pts[i + 1][s]], out, now, Vector2.ZERO,
				[Vector2(u, down + tall), Vector2(u + w, down + tall), Vector2(u + w, down), Vector2(u, down)])
		down += tall
	tint = held


## A round bar along a line of points.
func tube(line: Array, r: float, region: String, sides := 5, ends := true, flat := 1.0) -> void:
	var rows := []
	var side := Vector3.ZERO
	for i in line.size():
		var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - way * side.dot(way)).normalized()
		var up := side.cross(way)
		var row := []
		for s in sides:
			var a := TAU * s / sides
			row.append(line[i] + (side * cos(a) * flat + up * sin(a)) * r)
		rows.append(row)
	var along := 0.0
	for i in line.size() - 1:
		var long: float = line[i].distance_to(line[i + 1]) * PPM
		var wrap := fposmod(along, 8.0)
		for s in sides:
			var j := (s + 1) % sides
			var mid: Vector3 = (rows[i][s] + rows[i][j] + rows[i + 1][s] + rows[i + 1][j]) / 4.0 - (line[i] + line[i + 1]) / 2.0
			poly([rows[i][s], rows[i + 1][s], rows[i + 1][j], rows[i][j]], mid, region, Vector2.ZERO,
				[Vector2(wrap, s * 1.5), Vector2(wrap + long, s * 1.5), Vector2(wrap + long, s * 1.5 + 1.5), Vector2(wrap, s * 1.5 + 1.5)])
		along += long
	if ends:
		for e in [0, line.size() - 1]:
			var out: Vector3 = line[0] - line[1] if e == 0 else line[-1] - line[-2]
			for s in range(1, sides - 1): poly([rows[e][0], rows[e][s], rows[e][s + 1]], out, region)


## Skins a row of loops with the same number of corners, from the first to the last, and closes the ends.
func loft(loops: Array, region: String, ends := [true, true], shades := []) -> void:
	var held := tint
	var mids := loops.map(func(l: Array) -> Vector3: return l.reduce(func(a: Vector3, b: Vector3) -> Vector3: return a + b) / l.size())
	for i in loops.size() - 1:
		if not shades.is_empty(): tint = held * shades[i]
		var n: int = loops[i].size()
		var u := 0.0
		for s in n:
			var j := (s + 1) % n
			var q := [loops[i][s], loops[i][j], loops[i + 1][j], loops[i + 1][s]]
			poly(q, (q[0] + q[1] + q[2] + q[3]) / 4.0 - (mids[i] + mids[i + 1]) / 2.0, region, Vector2(fposmod(u, 20.0), i * 4 % 16))
			u += q[0].distance_to(q[1]) * PPM
	tint = held
	for e in 2:
		if not ends[e]: continue
		var l: Array = loops[0] if e == 0 else loops[-1]
		var out: Vector3 = mids[0] - mids[1] if e == 0 else mids[-1] - mids[-2]
		for s in range(1, l.size() - 1): poly([l[0], l[s], l[s + 1]], out, region)


## A hanging cloth of cols by rows. point takes u and v, 0 to 1, from the top left, and gives the place. wide and tall are its size in metres.
func cloth(cols: int, rows: int, wide: float, tall: float, region: String, point: Callable, out := Vector3.BACK, at := Vector2.ZERO) -> void:
	for i in cols:
		for j in rows:
			var u0 := float(i) / cols
			var u1 := float(i + 1) / cols
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			var size := Vector2(wide, tall) * PPM
			poly([point.call(u0, v0), point.call(u1, v0), point.call(u1, v1), point.call(u0, v1)], out, region, Vector2.ZERO,
				[at + Vector2(u0, v0) * size, at + Vector2(u1, v0) * size, at + Vector2(u1, v1) * size, at + Vector2(u0, v1) * size])


func put(at: Vector3, turn := 0.0, lean := 0.0, size := 1.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, lean) * Basis.from_scale(Vector3.ONE * size), at)


func arc(from: float, to: float, steps: int, point: Callable) -> Array:
	return range(steps + 1).map(func(i: int) -> Vector3: return point.call(lerpf(from, to, float(i) / steps)))
