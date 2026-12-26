extends "res://tools/art/lower_ward/household/kit.gd"
## Builds the sewer's own detail models into assets/models/scenery/sewer/, with their atlas and materials.
##   python tools/art/sewer_details/draw_atlas.py
##   Godot --headless --path . -s tools/art/sewer_details/build_details.gd
## It uses the lower ward's shape kit and changes none of the ward's files. The materials for borrowed ward models
## (ward_*.tres) draw the ward's own atlases through the sewer's shader, a little darker and greyer.
## Origin at the centre of the base and front to +Z. What hangs on a wall has its origin on the wall.

const SEWER := "res://assets/models/scenery/sewer/"
const MINE := "res://tools/art/sewer_details/"
const SHADER := "res://assets/shaders/detail_prop.gdshader"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SEWER))
	regions = JSON.parse_string(FileAccess.get_file_as_string(MINE + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(MINE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), SEWER + "atlas.res", ResourceSaver.FLAG_COMPRESS)
	lit = material("detail", SEWER + "atlas.res", Color(0.95, 0.97, 0.92), 0.05)
	for ward: String in ["household", "street", "rooms"]:
		material("ward_" + ward, "res://assets/models/scenery/ward/atlas_%s.res" % ward, Color(0.98, 1.0, 0.95), 0.1)
	for name: String in ["sieve", "rubbish_wad", "scrap_straw", "scrap_bark", "scrap_rag", "branch", "gilt_corner", "cask_half",
			"lime_wall", "lime_floor", "rat_hole", "rag_crumbs", "lye_stain"]:
		save_here(name, Callable(self, name))
	quit()


func material(name: String, atlas: String, tint_by: Color, grey: float) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("albedo_tex", ResourceLoader.load(atlas, "", ResourceLoader.CACHE_MODE_REPLACE))
	m.set_shader_parameter("tint", tint_by)
	m.set_shader_parameter("grey", grey)
	ResourceSaver.save(m, SEWER + name + ".tres")
	return ResourceLoader.load(SEWER + name + ".tres", "", ResourceLoader.CACHE_MODE_REPLACE)


func save_here(name: String, build: Callable) -> void:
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
	ResourceSaver.save(mesh, SEWER + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var b := mesh.get_aabb()
	print("%-14s %4d tris  size %.2f x %.2f x %.2f" % [name, tris, b.size.x, b.size.y, b.size.z])


## A raker's round sieve: a bent wooden hoop with woven wire near its foot, and what the last pan left on it.
func sieve() -> void:
	turned([[0.0, 0.225, "turned_wood", 0.8], [0.085, 0.23, "turned_wood"], [0.085, 0.212, "wood_in", 0.7], [0.022, 0.208]], "turned_wood", 14)
	tube(arc(0.0, TAU, 14, func(t: float) -> Vector3: return Vector3(cos(t) * 0.229, 0.045, sin(t) * 0.229)), 0.008, "cane", 4, false)
	poly([Vector3(-0.2, 0.024, -0.2), Vector3(0.2, 0.024, -0.2), Vector3(0.2, 0.024, 0.2), Vector3(-0.2, 0.024, 0.2)], Vector3.UP, "wire")
	for i in 6:
		var a := rnd.randf() * TAU
		put(Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.03, 0.14) + Vector3.UP * 0.026, rnd.randf() * TAU)
		if i < 2: tube([Vector3.ZERO, Vector3(0.07, 0.008, 0)], 0.007, "rust", 4)
		else: turned([[0.0, 0.026], [0.018, 0.018], [0.02, 0.0]], ["chip", "leather", "chip", "dark"][i - 2], 5, 0.8, 0.2)
	put(Vector3(-0.05, 0.026, 0.09), 0.6)
	turned([[0.0, 0.017], [0.006, 0.017], [0.007, 0.0]], "gilt", 7)


## Straw, cane and a torn cloth that the water has rolled into one lump. It floats: the water line is at zero.
func rubbish_wad() -> void:
	tint = 0.75
	turned([[-0.07, 0.12], [-0.01, 0.24], [0.05, 0.2], [0.085, 0.09], [0.09, 0.0]], "straw", 9, 0.7, 0.2)
	tint = 1.0
	for i in 22:
		var a := rnd.randf() * TAU
		var mid := Vector3(cos(a) * rnd.randf() * 0.17, rnd.randf_range(0.01, 0.09), sin(a) * rnd.randf() * 0.11)
		var way := Vector3(cos(a + rnd.randf_range(-0.9, 0.9)), rnd.randf_range(-0.25, 0.3), sin(a + rnd.randf_range(-0.9, 0.9)) * 0.7) * rnd.randf_range(0.08, 0.2)
		tint = rnd.randf_range(0.65, 1.0)
		tube([mid - way, mid + Vector3.UP * 0.012, mid + way], 0.008 if i % 5 else 0.013, "straw" if i % 5 else "cane", 3)
	tint = 0.9
	cloth(4, 3, 0.34, 0.2, "cloth_brick", func(u: float, v: float) -> Vector3:
		return Vector3(-0.2 + u * 0.32, 0.095 - v * v * 0.12 + sin(u * 9.0) * 0.012, 0.0 + v * 0.17 + sin(u * 5.0) * 0.02), Vector3(0, 1, 0.5))


func scrap_straw() -> void:
	for i in 4:
		tint = rnd.randf_range(0.75, 1.0)
		var a := rnd.randf_range(-0.7, 0.7)
		tube([Vector3(-0.1, 0.004, i * 0.02 - 0.03), Vector3(-0.1, 0.004, i * 0.02 - 0.03) + Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.12, 0.2)], 0.007, "straw", 3)


func scrap_bark() -> void:
	box(Vector3(-0.09, -0.01, -0.028), Vector3(0.1, 0.012, 0.026), "wet_bark", "bark", 0.008)


func scrap_rag() -> void:
	cloth(3, 2, 0.2, 0.13, "linen_dark", func(u: float, v: float) -> Vector3:
		return Vector3(-0.1 + u * 0.2 + v * 0.03, 0.008 + sin(u * 7.0 + v * 3.0) * 0.008, -0.06 + v * 0.13), Vector3.UP)


## A long bough with its twigs broken short.
func branch() -> void:
	var line := [Vector3(-0.62, 0.0, 0.03), Vector3(-0.3, 0.05, -0.02), Vector3(0.05, 0.045, 0.03), Vector3(0.36, 0.1, -0.01), Vector3(0.66, 0.2, 0.05)]
	for i in 4: tube([line[i], line[i + 1]], 0.036 - i * 0.007, "wet_bark", 5)
	tube([line[1], Vector3(-0.2, 0.17, 0.13), Vector3(-0.08, 0.25, 0.16)], 0.014, "wet_bark", 4)
	tube([line[2], Vector3(0.17, 0.12, -0.16), Vector3(0.32, 0.16, -0.21)], 0.015, "wet_bark", 4)
	tube([line[3], Vector3(0.45, 0.22, 0.12)], 0.011, "wet_bark", 4)
	put(line[0], 0, 0)
	turned([[0.0, 0.0], [0.004, 0.03], [0.02, 0.0]], "log_end", 5)


## One corner of a big carved picture frame from the high town, snapped off both ways. It lies flat with its face up.
func gilt_corner() -> void:
	var steps := [[0.0, 0.03], [0.03, 0.055], [0.055, 0.045], [0.085, 0.02], [0.1, 0.012]]
	for side in 2:
		var long: float = [0.5, 0.34][side]
		for k in steps.size() - 1:
			var a: Array = steps[k]
			var b: Array = steps[k + 1]
			# Mitred at the corner, ragged at the far end.
			var row := func(s: Array, end: float) -> Vector3:
				var p := Vector3(s[0] if end == 0.0 else long + (0.03 if (steps.find(s) % 2) else -0.02), s[1], s[0])
				return p if side == 0 else Vector3(p.z, p.y, p.x)
			poly([row.call(a, 0.0), row.call(a, 1.0), row.call(b, 1.0), row.call(b, 0.0)], Vector3.UP, "gilt" if k != 2 else "gilt_side")
		var o := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) if side == 0 else Vector3(z, y, x)
		poly([o.call(0.0, 0.0, 0.0), o.call(long, 0.0, 0.0), o.call(long, 0.03, 0.0), o.call(0.0, 0.03, 0.0)], Vector3.FORWARD if side == 0 else Vector3.LEFT, "gilt_side")
		poly([o.call(0.1, 0.0, 0.1), o.call(long, 0.0, 0.1), o.call(long, 0.012, 0.1), o.call(0.1, 0.012, 0.1)], Vector3.BACK if side == 0 else Vector3.RIGHT, "wet_wood")
		poly([o.call(0.0, 0.0, 0.0), o.call(long, 0.0, 0.0), o.call(long, 0.0, 0.1), o.call(0.1, 0.0, 0.1)], Vector3.DOWN, "wet_wood")
		poly([o.call(long, 0.0, 0.0), o.call(long + 0.03, 0.055, 0.03), o.call(long, 0.045, 0.055), o.call(long, 0.0, 0.1)], Vector3.RIGHT if side == 0 else Vector3.BACK, "log_end")


## A small cask on its side with staves gone from the top, so its dark inside shows. The axis runs along X.
func cask_half() -> void:
	const SIDES := 12
	var rings := [[-0.24, 0.15], [-0.12, 0.18], [0.0, 0.19], [0.12, 0.18], [0.24, 0.15]]
	for s in SIDES:
		if s in [2, 3, 4]: continue
		var a0 := TAU * s / SIDES
		var a1 := TAU * (s + 1) / SIDES
		tint = 0.8 + 0.2 * float(s % 3) / 2.0
		for i in rings.size() - 1:
			var p := func(r: Array, a: float, k: float) -> Vector3: return Vector3(r[0], sin(a) * r[1] * k, cos(a) * r[1] * k)
			var out := Vector3(0, sin((a0 + a1) / 2), cos((a0 + a1) / 2))
			poly([p.call(rings[i], a0, 1.0), p.call(rings[i + 1], a0, 1.0), p.call(rings[i + 1], a1, 1.0), p.call(rings[i], a1, 1.0)], out, "wet_wood")
			poly([p.call(rings[i], a0, 0.9), p.call(rings[i + 1], a0, 0.9), p.call(rings[i + 1], a1, 0.9), p.call(rings[i], a1, 0.9)], -out, "dark")
	tint = 1.0
	for x: float in [-0.15, 0.15]:
		tube(arc(TAU * 5.0 / 12, TAU * 14.0 / 12, 9, func(t: float) -> Vector3: return Vector3(x, sin(t) * 0.18, cos(t) * 0.18)), 0.014, "rust", 4, true)
	# The one head still in place, with a bite out of its upper edge.
	for s in range(5, 13): poly([Vector3(0.225, 0, 0), Vector3(0.225, sin(TAU * s / SIDES) * 0.145, cos(TAU * s / SIDES) * 0.145), Vector3(0.225, sin(TAU * (s + 1) / SIDES) * 0.145, cos(TAU * (s + 1) / SIDES) * 0.145)], Vector3.RIGHT, "wet_wood")
	# A stave sprung loose.
	put(Vector3(-0.04, 0.12, 0.13), 0.2, 0.5)
	box(Vector3(-0.2, 0, -0.035), Vector3(0.2, 0.018, 0.035), "wet_wood", "", 0.004)


## A thin crust of lime that ground water has left down a pier, flat on the brick. It starts at the joint at 1.19 m.
func lime_wall() -> void:
	poly([Vector3(-0.25, 1.22, 0.008), Vector3(0.25, 1.22, 0.008), Vector3(0.25, 0.2825, 0.008), Vector3(-0.25, 0.2825, 0.008)], Vector3.BACK, "lime_wall", Vector2.ZERO,
		[Vector2(0, 0), Vector2(32, 0), Vector2(32, 60), Vector2(0, 60)])


## The same crust on the floor at the pier's foot.
func lime_floor() -> void:
	poly([Vector3(-0.25, 0.01, 0.0), Vector3(0.25, 0.01, 0.0), Vector3(0.25, 0.01, 0.28), Vector3(-0.25, 0.01, 0.28)], Vector3.UP, "lime_floor", Vector2.ZERO,
		[Vector2(0, 0), Vector2(32, 0), Vector2(32, 18), Vector2(0, 18)])


func rat_hole() -> void:
	poly([Vector3(-0.25, 0.3, 0.012), Vector3(0.25, 0.3, 0.012), Vector3(0.25, 0.0, 0.012), Vector3(-0.25, 0.0, 0.012)], Vector3.BACK, "rat_gap", Vector2.ZERO,
		[Vector2(0, 0), Vector2(32, 0), Vector2(32, 19.5), Vector2(0, 19.5)])
	for i in 9:
		var s := rnd.randf_range(0.018, 0.045)
		put(Vector3(rnd.randf_range(-0.3, 0.32), 0, rnd.randf_range(0.05, 0.26)), rnd.randf() * TAU)
		tint = rnd.randf_range(0.75, 1.0)
		box(Vector3(-s, 0, -s * 0.7), Vector3(s, s * 0.9, s * 0.7), "chip", "", s * 0.25)


## Shreds of chewed cloth, flat on the floor.
func rag_crumbs() -> void:
	for i in 8:
		put(Vector3(rnd.randf_range(-0.22, 0.22), 0.008, rnd.randf_range(-0.12, 0.14)), rnd.randf() * TAU)
		var w := rnd.randf_range(0.03, 0.08)
		cloth(2, 1, w, 0.04, ["linen", "cloth_brick", "blue_cloth"][i % 3], func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * w, sin(u * PI) * 0.014, (v - 0.5) * 0.04 * (1.4 - u)), Vector3.UP)


## Lye that ran down from an outlet. The origin is the wall's foot; the top is at 0.98 m, under the pipe's lip.
func lye_stain() -> void:
	poly([Vector3(-0.35, 0.98, 0.0), Vector3(0.35, 0.98, 0.0), Vector3(0.35, 0.0, 0.0), Vector3(-0.35, 0.0, 0.0)], Vector3.BACK, "lye_stain", Vector2.ZERO,
		[Vector2(0, 0), Vector2(40, 0), Vector2(40, 92), Vector2(0, 92)])
