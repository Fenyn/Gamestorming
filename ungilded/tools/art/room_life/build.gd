extends "res://tools/art/sewer_details/build_deep.gd"
## Models for the Freeplay rooms, saved in assets/models/scenery/rooms/ with their atlas and two materials: prop.tres for solid things and
## film.tres for thin marks that let the floor show.
##   python tools/art/room_life/draw_atlas.py
##   Godot --headless --path . -s res://tools/art/room_life/build.gd
## Origin at the centre of the base, front to +Z.

const MY := "res://tools/art/room_life/"
const ROOMS := "res://assets/models/scenery/rooms/"
const FILMS := {"moss_edge_0": true, "moss_edge_1": true, "moss_edge_2": true, "moss_patch_0": true, "moss_patch_1": true, "scorch": true, "crack_0": true, "crack_1": true,
	"gap": true, "gap_dry": true, "dust": true, "ash": true, "stain_a": false, "stain_b": false, "rust_run": false, "tideline": false,
	"ice_hole": true, "ice_crack_0": true, "ice_crack_1": true, "dug": true}


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(MY + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(MY + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), ROOMS + "atlas.res", ResourceSaver.FLAG_COMPRESS)
	for kind in ["prop", "film"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/detail_%s.gdshader" % kind)
		m.set_shader_parameter("albedo_tex", ResourceLoader.load(ROOMS + "atlas.res", "", ResourceLoader.CACHE_MODE_REPLACE))
		m.set_shader_parameter("tint", Color.WHITE)
		m.set_shader_parameter("grey", 0.0)
		ResourceSaver.save(m, ROOMS + "%s.tres" % kind)
	# The rock door out of doors, in the stone of each land.
	for land: Array in [["desert", Color(1.45, 1.12, 0.78)], ["snow", Color(1.3, 1.5, 1.6)], ["swamp", Color(0.72, 0.85, 0.66)]]:
		var stone: ShaderMaterial = load(ROOMS + "prop.tres").duplicate()
		stone.set_shader_parameter("tint", land[1])
		ResourceSaver.save(stone, ROOMS + "prop_%s.tres" % land[0])
	for n in ["sluice", "gauge_post", "kerb_a", "kerb_b", "kerb_c", "bedroll", "dead_weed", "tuft", "coffin_burst", "lid_thrown", "offering_table", "monument", "niche",
		"column_cracked", "urn_shelf", "urn_tall", "urn_round", "urn_smashed", "wreath", "earth_fall", "bone_a", "bone_b", "chips", "toolbox",
		"stook", "reed_knot", "decoy", "cairn", "stakes", "sled", "roof_ice", "catch", "strong_niche", "niche_bars", "niche_bars_up", "climb_rope", "rock_door", "spoil", "stubs", "niche_casket", "wreath_flat", "cocoon", "cocoon_small", "rails"]: keep(n, "prop", Callable(self, n))
	for n: String in FILMS: keep(n, "film", func() -> void: flat(n, FILMS[n]))
	quit()


func keep(name: String, paint: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	xf = Transform3D.IDENTITY
	tint = 1.0
	rnd.seed = hash(name)
	build.call()
	st.index()
	# This atlas is twice as high as the 512 pixels the shapes reckon with.
	var arrays := st.commit_to_arrays()
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in uv.size(): uv[i].y *= 0.5
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, load(ROOMS + "%s.tres" % paint))
	mesh.resource_name = name
	ResourceSaver.save(mesh, ROOMS + "%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	var b := mesh.get_aabb()
	print("%-16s %4d tris  %.2f x %.2f x %.2f" % [name, tris, b.size.x, b.size.y, b.size.z])


## A mark. On the floor its middle is the origin. On a wall it hangs down from the origin.
func flat(region: String, on_floor: bool) -> void:
	var r: Array = regions[region]
	mark(region, Vector3(-r[2] / PPM / 2, 0, -r[3] / PPM / 2 if on_floor else 0.0), on_floor)


# Cistern

func ring(at: Vector3, radius: float, r: float, region: String, steps := 14, lift := 0.0) -> void:
	tube(arc(0, TAU, steps, func(a: float) -> Vector3: return at + Vector3(cos(a) * radius, sin(a) * radius, lift)), r, region, 5, false)


## Two stone piers with a timber head. The gate board runs between them, and a wheel in front winds it up by a chain.
func sluice() -> void:
	for s in [-1, 1]:
		box(Vector3(s * 0.78 - 0.17, 0, -0.18), Vector3(s * 0.78 + 0.17, 0.32, 0.24), "stone", "", 0.02)
		box(Vector3(s * 0.78 - 0.13, 0.32, -0.15), Vector3(s * 0.78 + 0.13, 1.5, 0.15), "stone", "", 0.012)
		box(Vector3(s * 0.78 - 0.16, 1.5, -0.18), Vector3(s * 0.78 + 0.16, 1.62, 0.18), "stone", "", 0.02)
		box(Vector3(s * 0.6 - 0.05, 0, -0.06), Vector3(s * 0.6 + 0.05, 1.5, 0.06), "iron")
	tint = 0.35
	box(Vector3(-0.56, 0, -0.14), Vector3(0.56, 1.5, -0.1), "void")
	tint = 1.0
	box(Vector3(-0.55, 0.12, -0.05), Vector3(0.55, 1.12, 0.03), "rust")
	for y in [0.22, 0.6, 0.98]: box(Vector3(-0.55, y, 0.03), Vector3(0.55, y + 0.09, 0.055), "iron")
	for x in [-0.4, 0.0, 0.4]:
		for y in [0.265, 0.645, 1.025]: box(Vector3(x - 0.02, y - 0.02, 0.055), Vector3(x + 0.02, y + 0.02, 0.075), "iron")
	plank(Vector3(-1.02, 1.74, 0), Vector3(1.02, 1.74, 0), 0.22, 0.26, "wood")
	# The drum on the head, the chain down to the gate, and the slack that hangs to the wheel.
	tube([Vector3(-0.32, 1.92, 0.02), Vector3(0.32, 1.92, 0.02)], 0.085, "iron", 8)
	for s in [-1, 1]: box(Vector3(s * 0.38 - 0.05, 1.84, -0.08), Vector3(s * 0.38 + 0.05, 2.03, 0.1), "iron")
	links(Vector3(-0.12, 1.86, 0.1), Vector3(-0.12, 1.1, 0.07))
	links(Vector3(0.12, 1.86, 0.1), Vector3(0.12, 1.1, 0.07))
	# The pedestal and its wheel stand out in front, so the wheel is the first thing seen.
	box(Vector3(0.98, 0, 0.2), Vector3(1.32, 0.12, 0.54), "stone", "", 0.02)
	tube([Vector3(1.15, 0.1, 0.37), Vector3(1.15, 0.98, 0.37)], 0.06, "iron", 6)
	box(Vector3(1.05, 0.88, 0.27), Vector3(1.25, 1.1, 0.5), "iron", "", 0.02)
	tube([Vector3(1.15, 1.0, 0.5), Vector3(1.15, 1.0, 0.62)], 0.045, "iron", 6)
	put(Vector3(1.15, 1.0, 0.62))
	ring(Vector3.ZERO, 0.4, 0.034, "rust", 16)
	for i in 6:
		var a := TAU * i / 6 + 0.2
		tube([Vector3(cos(a) * 0.05, sin(a) * 0.05, 0), Vector3(cos(a + 0.18) * 0.22, sin(a + 0.18) * 0.22, 0.015), Vector3(cos(a) * 0.4, sin(a) * 0.4, 0)], 0.022, "rust", 4, false)
	turned_z(0.08, 0.05, "iron")
	put(Vector3.ZERO)
	links(Vector3(0.36, 1.88, 0.08), Vector3(1.08, 1.12, 0.36), 0.16)


func turned_z(r: float, deep: float, region: String) -> void:
	tube([Vector3(0, 0, -deep), Vector3(0, 0, deep)], r, region, 8)


## A chain of flat links between two points, with sag metres of slack.
func links(a: Vector3, b: Vector3, sag := 0.0) -> void:
	var n := int(a.distance_to(b) / 0.065)
	for i in n:
		var at := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * sag * sin(t * PI)
		var p: Vector3 = at.call(float(i) / n)
		var q: Vector3 = at.call((i + 1.15) / n)
		var way := (q - p).normalized()
		var side := way.cross(Vector3.BACK).normalized() if i % 2 == 0 else Vector3.BACK
		side *= 0.026
		tube([p, (p + q) / 2 + side, q], 0.011, "iron", 4, false)
		tube([p, (p + q) / 2 - side, q], 0.011, "iron", 4, false)


func gauge_post() -> void:
	box(Vector3(-0.32, 0, -0.2), Vector3(0.32, 0.16, 0.2), "stone", "", 0.03)
	var r: Array = regions["gauge"]
	box(Vector3(-0.21, 0.16, -0.11), Vector3(0.21, 1.9, 0.1), "stone", "", 0.0)
	poly([Vector3(-0.203, 1.9, 0.104), Vector3(0.203, 1.9, 0.104), Vector3(0.203, 0.15, 0.104), Vector3(-0.203, 0.15, 0.104)], Vector3.BACK, "gauge", Vector2.ZERO,
		[Vector2(0, 0), Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])])
	box(Vector3(-0.25, 1.9, -0.15), Vector3(0.25, 2.0, 0.14), "stone", "", 0.05)
	# The iron pointer, stuck at the last reading.
	box(Vector3(-0.27, 0.98, 0.1), Vector3(0.27, 1.02, 0.135), "rust")
	box(Vector3(0.2, 0.9, 0.1), Vector3(0.29, 1.1, 0.15), "iron", "", 0.01)


func kerb(cuts: Array) -> void:
	for c in cuts:
		tint = rnd.randf_range(0.8, 1.0)
		put(Vector3(c[0] + c[1] / 2.0, 0, 0), rnd.randf_range(-0.03, 0.03) + (c[2] if c.size() > 2 else 0.0))
		box(Vector3(-c[1] / 2.0 + 0.012, 0, -0.1), Vector3(c[1] / 2.0 - 0.012, rnd.randf_range(0.09, 0.13), 0.1), "stone", "", 0.022)


func kerb_a() -> void: kerb([[-0.5, 0.42], [-0.08, 0.3], [0.22, 0.28]])
func kerb_b() -> void: kerb([[-0.5, 0.3], [-0.2, 0.44], [0.3, 0.2, 0.3]])
func kerb_c() -> void: kerb([[-0.5, 0.36], [0.16, 0.34, -0.12]])


func bedroll() -> void:
	tube([Vector3(-0.34, 0.13, 0), Vector3(0.34, 0.13, 0)], 0.13, "roll", 9)
	for x in [-0.2, 0.2]: tube([Vector3(x - 0.025, 0.13, 0), Vector3(x + 0.025, 0.13, 0)], 0.142, "wood", 9)


func toolbox() -> void:
	box(Vector3(-0.3, 0, -0.14), Vector3(0.3, 0.2, 0.14), "wood")
	tint = 0.3
	box(Vector3(-0.27, 0.19, -0.11), Vector3(0.27, 0.205, 0.11), "void")
	tint = 1.0
	for s in [-1, 1]: box(Vector3(s * 0.28 - 0.02, 0.2, -0.03), Vector3(s * 0.28 + 0.02, 0.36, 0.03), "wood")
	tube([Vector3(-0.28, 0.34, 0), Vector3(0.28, 0.34, 0)], 0.018, "wood")
	tube([Vector3(-0.2, 0.2, 0.05), Vector3(0.14, 0.27, 0.06)], 0.016, "iron", 4)
	box(Vector3(0.1, 0.23, 0.02), Vector3(0.24, 0.31, 0.1), "iron")


func stalks(region: String, count: int, tall: float, droop: float) -> void:
	for i in count:
		var a := rnd.randf() * TAU
		var long := tall * rnd.randf_range(0.6, 1.0)
		var root := Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.0, 0.1)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.05
		var col := i % 4 * 8.0
		tint = rnd.randf_range(0.7, 1.0)
		var at := func(t: float) -> Vector3: return root + Vector3(cos(a), 0, sin(a)) * droop * t * t + Vector3.UP * long * (t - 0.45 * droop * t * t * t)
		for s in 3:
			var t0 := s / 3.0
			var t1 := (s + 1) / 3.0
			poly([at.call(t0) - side, at.call(t0) + side, at.call(t1) + side, at.call(t1) - side], Vector3(0, 0.2, 1), region, Vector2.ZERO,
				[Vector2(col, t0 * 40), Vector2(col + 8, t0 * 40), Vector2(col + 8, t1 * 40), Vector2(col, t1 * 40)])


func dead_weed() -> void: stalks("dead", 11, 0.42, 0.34)
func tuft() -> void: stalks("dead", 8, 0.26, 0.16)


# Burial hall

func coffin_burst() -> void:
	## A stone chest whose lid has gone. The front corner broke with it.
	box(Vector3(-0.82, 0, -0.42), Vector3(0.82, 0.1, 0.42), "crypt", "", 0.02)
	for w in [[Vector3(-0.74, 0.1, -0.35), Vector3(0.74, 0.66, -0.25)], [Vector3(-0.74, 0.1, 0.25), Vector3(0.4, 0.66, 0.35)], [Vector3(0.4, 0.1, 0.25), Vector3(0.74, 0.4, 0.35)],
			[Vector3(-0.74, 0.1, -0.25), Vector3(-0.64, 0.66, 0.25)], [Vector3(0.64, 0.1, -0.25), Vector3(0.74, 0.58, 0.25)]]:
		box(w[0], w[1], "crypt", "crypt_pale", 0.012)
	for x in [-0.58, -0.3, -0.02, 0.26]: box(Vector3(x - 0.03, 0.14, 0.35), Vector3(x + 0.03, 0.6, 0.38), "crypt_dark")
	tint = 0.6
	box(Vector3(-0.64, 0.1, -0.25), Vector3(0.64, 0.2, 0.25), "void", "earth")
	tint = 1.0
	# The torn shroud hangs over the broken corner.
	cloth(5, 5, 0.5, 0.62, "cloth", func(u: float, v: float) -> Vector3:
		var y := 0.42 + 0.06 * sin(v * PI) - maxf(0.0, v - 0.42) * 0.62
		return Vector3(0.3 + u * 0.38 + sin(v * 5 + u * 3) * 0.03, maxf(0.115, y + sin(u * 9) * 0.012), 0.08 + v * 0.46), Vector3(0, 1, 0.6))


func lid_thrown() -> void:
	## The lid on its back, one edge up on a broken piece. Its inner face shows, clawed.
	xf = Transform3D(Basis(Vector3.RIGHT, 0.34) , Vector3(0, 0.14, 0))
	box(Vector3(-0.78, 0, -0.37), Vector3(0.78, 0.1, 0.37), "crypt")
	var r: Array = regions["scratched"]
	poly([Vector3(-0.72, 0.104, -0.33), Vector3(0.72, 0.104, -0.33), Vector3(0.72, 0.104, 0.33), Vector3(-0.72, 0.104, 0.33)], Vector3.UP, "scratched", Vector2.ZERO,
		[Vector2(0, 0), Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])])
	for e in [[Vector3(-0.78, 0.1, -0.37), Vector3(0.78, 0.13, -0.33)], [Vector3(-0.78, 0.1, 0.33), Vector3(0.5, 0.13, 0.37)], [Vector3(-0.78, 0.1, -0.33), Vector3(-0.73, 0.13, 0.33)], [Vector3(0.73, 0.1, -0.33), Vector3(0.78, 0.13, 0.2)]]:
		box(e[0], e[1], "crypt_pale")
	put(Vector3(0.1, 0, -0.3), 0.4)
	box(Vector3(-0.2, 0, -0.1), Vector3(0.2, 0.22, 0.12), "crypt", "", 0.04)


func chips() -> void:
	for i in 7:
		var a := rnd.randf() * TAU
		var s := rnd.randf_range(0.03, 0.085)
		tint = rnd.randf_range(0.75, 1.0)
		put(Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.05, 0.42), rnd.randf() * TAU)
		box(Vector3(-s, 0, -s * 0.7), Vector3(s, s * 1.1, s * 0.7), "crypt", "crypt_pale", s * 0.35)


func offering_table() -> void:
	for s in [-1, 1]:
		box(Vector3(s * 0.58 - 0.16, 0, -0.24), Vector3(s * 0.58 + 0.16, 0.08, 0.24), "crypt", "", 0.015)
		box(Vector3(s * 0.58 - 0.12, 0.08, -0.2), Vector3(s * 0.58 + 0.12, 0.62, 0.2), "crypt_dark")
	box(Vector3(-0.92, 0.62, -0.32), Vector3(0.92, 0.74, 0.32), "crypt", "crypt_pale", 0.012)
	# A red runner with a gold edge, over the front.
	poly([Vector3(-0.26, 0.746, -0.3), Vector3(0.26, 0.746, -0.3), Vector3(0.26, 0.746, 0.325), Vector3(-0.26, 0.746, 0.325)], Vector3.UP, "runner")
	poly([Vector3(-0.26, 0.746, 0.328), Vector3(0.26, 0.746, 0.328), Vector3(0.25, 0.33, 0.35), Vector3(-0.25, 0.36, 0.35)], Vector3.BACK, "runner")


func monument() -> void:
	## The family's standing stone: a shield over a name plate, between two half columns.
	box(Vector3(-1.0, 0, -0.2), Vector3(1.0, 0.22, 0.24), "crypt", "", 0.03)
	box(Vector3(-0.8, 0.22, -0.16), Vector3(0.8, 1.95, 0.08), "crypt_dark")
	for s in [-1, 1]:
		put(Vector3(s * 0.84, 0.22, 0.06))
		turned([[0, 0.15], [0.1, 0.15], [0.14, 0.11], [1.52, 0.1], [1.58, 0.15], [1.7, 0.16], [1.7, 0.0]], "crypt", 8)
	put(Vector3.ZERO)
	box(Vector3(-1.06, 1.92, -0.2), Vector3(1.06, 2.08, 0.24), "crypt", "crypt_pale", 0.02)
	loft([[Vector3(-0.86, 2.08, -0.14), Vector3(0.86, 2.08, -0.14), Vector3(0, 2.46, -0.14)], [Vector3(-0.86, 2.08, 0.14), Vector3(0.86, 2.08, 0.14), Vector3(0, 2.46, 0.14)]], "crypt")
	face("crest", Vector3(0, 1.36, 0.095), 1.35)
	box(Vector3(-0.64, 0.4, 0.08), Vector3(0.64, 0.84, 0.1), "crypt_pale")
	face("plaque", Vector3(0, 0.62, 0.108), 1.15)


func face(region: String, mid: Vector3, size: float) -> void:
	var r: Array = regions[region]
	mark(region, mid + Vector3(-r[2] / PPM * size / 2, r[3] / PPM * size / 2, 0), false, size)


func niche() -> void:
	## Origin at the wall's foot. The slab that closed the hole has slipped and leans to one side.
	poly([Vector3(-0.42, 1.36, 0.012), Vector3(0.42, 1.36, 0.012), Vector3(0.42, 0.24, 0.012), Vector3(-0.42, 0.24, 0.012)], Vector3.BACK, "void", Vector2.ZERO, [Vector2(0, 0), Vector2(16, 0), Vector2(16, 16), Vector2(0, 16)])
	for f in [[Vector3(-0.54, 0.12, 0), Vector3(-0.4, 1.42, 0.1)], [Vector3(0.4, 0.12, 0), Vector3(0.54, 1.42, 0.1)], [Vector3(-0.6, 1.36, 0), Vector3(0.6, 1.52, 0.13)], [Vector3(-0.6, 0.12, 0), Vector3(0.6, 0.26, 0.2)]]:
		box(f[0], f[1], "crypt", "crypt_pale", 0.008)
	xf = Transform3D(Basis(Vector3.BACK, -0.2) * Basis(Vector3.RIGHT, -0.2), Vector3(0.34, 0.03, 0.44))
	box(Vector3(-0.38, 0, -0.045), Vector3(0.38, 1.18, 0.045), "crypt", "crypt_pale", 0.01)
	for y in [0.3, 0.86]: box(Vector3(-0.26, y, 0.045), Vector3(0.26, y + 0.05, 0.06), "crypt_dark")


func niche_casket() -> void:
	## A small gilt casket that shows past the niche's slab. Origin as the niche.
	box(Vector3(-0.32, 0.26, 0.03), Vector3(-0.04, 0.42, 0.17), "wood")
	box(Vector3(-0.33, 0.42, 0.025), Vector3(-0.03, 0.47, 0.175), "plaque", "", 0.03)
	box(Vector3(-0.21, 0.36, 0.17), Vector3(-0.15, 0.43, 0.185), "plaque")


func column_cracked() -> void:
	## The upper drum has slid and tips over the crack.
	box(Vector3(-0.36, 0, -0.36), Vector3(0.36, 0.16, 0.36), "crypt", "", 0.02)
	box(Vector3(-0.28, 0.16, -0.28), Vector3(0.28, 0.3, 0.28), "crypt", "", 0.03)
	turned([[0.3, 0.25], [0.95, 0.235], [1.0, 0.12]], "cracked", 8, 1.0, 0.03)
	xf = Transform3D(Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, 0.07), Vector3(-0.075, 0.96, 0.05))
	turned([[0.0, 0.1], [0.03, 0.23], [0.92, 0.21], [0.95, 0.25], [1.0, 0.25]], "cracked", 8, 1.0, 0.02)
	box(Vector3(-0.35, 1.0, -0.35), Vector3(0.35, 1.2, 0.35), "crypt", "crypt_pale", 0.02)
	for c in [[0.42, 0.3, 0.1], [0.5, -0.12, 0.07], [-0.46, 0.34, 0.12], [0.2, 0.52, 0.06]]:
		put(Vector3(c[0], 0, c[1]), c[0] * 5)
		box(Vector3(-c[2], 0, -c[2] * 0.7), Vector3(c[2], c[2] * 1.1, c[2] * 0.7), "cracked", "crypt_pale", c[2] * 0.3)
	# A wedge of timber someone knocked in under it, long ago.
	put(Vector3.ZERO)
	plank(Vector3(-0.78, 0.0, 0.2), Vector3(-0.2, 1.24, 0.06), 0.12, 0.1, "wood")


func urn(at: Vector3, size: float, round := false) -> void:
	put(at, rnd.randf() * TAU, 0.0, size)
	tint = rnd.randf_range(0.72, 1.0)
	if round: turned([[0, 0.07], [0.03, 0.08], [0.16, 0.16], [0.26, 0.13], [0.3, 0.09], [0.33, 0.11], [0.35, 0.1], [0.4, 0.0]], "clay", 9)
	else: turned([[0, 0.075], [0.03, 0.06], [0.2, 0.13], [0.34, 0.12], [0.42, 0.06], [0.47, 0.085], [0.5, 0.075], [0.56, 0.0]], "clay" if rnd.randf() < 0.6 else "crypt", 9)
	tint = 1.0
	put(Vector3.ZERO)


func urn_tall() -> void: urn(Vector3.ZERO, 1.0)
func urn_round() -> void: urn(Vector3.ZERO, 1.0, true)


func urn_shelf() -> void:
	## Three stone shelves, 1.5 m high, filled with the lesser dead. One place is empty.
	for s in [-1, 1]: box(Vector3(s * 0.78 - 0.07, 0, -0.02), Vector3(s * 0.78 + 0.07, 1.62, 0.36), "crypt", "crypt_pale")
	box(Vector3(-0.71, 0, -0.02), Vector3(0.71, 1.62, 0.03), "crypt_dark")
	for y in [0.06, 0.56, 1.06, 1.56]: box(Vector3(-0.74, y, 0), Vector3(0.74, y + 0.07, 0.35), "crypt", "crypt_pale")
	for row in 3:
		for i in 4:
			if row == 1 and i == 2: continue
			urn(Vector3(-0.53 + i * 0.35 + rnd.randf_range(-0.03, 0.03), 0.13 + row * 0.5, 0.19), rnd.randf_range(0.66, 0.78), (i + row) % 3 == 0)


func urn_smashed() -> void:
	turned([[0, 0.075], [0.03, 0.06], [0.14, 0.12], [0.16, 0.105], [0.05, 0.05]], "clay", 9, 1.0, 0.14, 0.05)
	for i in 8:
		var a := rnd.randf() * TAU
		var d := rnd.randf_range(0.16, 0.36)
		put(Vector3(cos(a) * d, 0.012, sin(a) * d), rnd.randf() * TAU)
		tint = rnd.randf_range(0.7, 1.0)
		poly([Vector3(-0.06, 0.0, -0.03), Vector3(0.05, 0.02, -0.05), Vector3(0.04, 0.005, 0.05)], Vector3.UP, "clay")


func wreath() -> void:
	## Hangs or lies flat against +Z. Leaves round a hoop, some dropped, with a faded ribbon.
	for i in 26:
		var a := TAU * i / 26 + rnd.randf_range(-0.05, 0.05)
		var r := 0.2 + rnd.randf_range(-0.03, 0.03)
		var at := Vector3(cos(a) * r, sin(a) * r, 0.02 + rnd.randf_range(0.0, 0.03))
		var way := Vector3(-sin(a), cos(a), 0.25).normalized() * 0.075 + Vector3(cos(a), sin(a), 0) * rnd.randf_range(-0.04, 0.05)
		var side := Vector3(cos(a), sin(a), 0.3) * 0.026
		tint = rnd.randf_range(0.65, 1.0)
		poly([at - way, at + side, at + way, at - side], Vector3.BACK, "leaf", Vector2(rnd.randi_range(0, 20), 0))
	tint = 1.0
	for s in [-1, 1]: poly([Vector3(0, -0.19, 0.06), Vector3(s * 0.05, -0.2, 0.06), Vector3(s * 0.13, -0.42, 0.05), Vector3(s * 0.06, -0.4, 0.05)], Vector3.BACK, "runner", Vector2(8, 4))


func wreath_flat() -> void:
	## The wreath, laid on the floor.
	xf = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.005, 0))
	wreath()


func earth_fall() -> void:
	## Origin at the wall's foot. Earth and stones that spilled over a low broken wall, with roots down its face.
	var high := func(x: float, z: float) -> float: return 0.74 * maxf(0.0, 1.0 - x * x) ** 0.8 * (1.0 - (z + 1.0) / 2.0) ** 1.2 + 0.02
	heap(2.6, 1.7, "earth", high, 0.0, true)
	var on := func(x: float, z: float) -> Vector3: return Vector3(x, high.call(x / 1.3, z / 0.85), z)
	for c in [[-0.7, 0.35, 0.17], [0.35, 0.45, 0.15], [0.8, 0.1, 0.2], [-0.2, 0.75, 0.11], [-0.95, 0.75, 0.1], [0.62, 0.8, 0.09], [0.0, 0.05, 0.2], [-0.45, -0.35, 0.22], [0.45, -0.4, 0.2]]:
		put(on.call(c[0], c[1]) + Vector3(0, -c[2] * 0.3, 0.0), c[0] * 4, 0.25)
		tint = rnd.randf_range(0.8, 1.0)
		box(Vector3(-c[2], 0, -c[2] * 0.65), Vector3(c[2], c[2], c[2] * 0.65), "crypt", "crypt_pale", 0.02)
	tint = 1.0
	put(Vector3.ZERO)
	for i in 6:
		var x := -0.75 + i * 0.3
		var line := []
		for s in 7:
			var t := s / 6.0
			line.append(on.call(x + sin(t * 6 + i * 2) * 0.09 + t * 0.1 * (i - 2.5), lerpf(-0.8, rnd.randf_range(0.35, 0.8), t)) + Vector3.UP * 0.03)
		bent(line, 0.036, 0.008, "roots")


func bone(long: float) -> void:
	tube([Vector3(-long / 2, 0.025, 0), Vector3(long / 2, 0.025, 0)], 0.016, "bone", 5)
	for s in [-1, 1]: box(Vector3(s * long / 2 - 0.02, 0.005, -0.032), Vector3(s * long / 2 + 0.02, 0.05, 0.032), "bone", "", 0.008)


func bone_a() -> void: bone(0.3)
func bone_b() -> void:
	for i in 3:
		put(Vector3(i * 0.09 - 0.1, 0, sin(i * 2.0) * 0.08), i * 1.3)
		bone(0.14)


# Reeds

func reeds(count: int, foot: float, neck: float, high: float, flare: float) -> void:
	## Stalks that lean in to a tie at neck and spread again above it.
	for i in count:
		var a := TAU * i / count + rnd.randf_range(-0.12, 0.12)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * foot * 2.6 / count
		var top := high * rnd.randf_range(0.84, 1.0)
		var u := rnd.randi_range(0, 7) * 8.0
		tint = rnd.randf_range(0.7, 1.0)
		var line := [out * foot * rnd.randf_range(0.85, 1.05), out * foot * 0.3 + Vector3.UP * neck, out * foot * flare + Vector3.UP * top]
		for s in 2:
			poly([line[s] - side, line[s] + side, line[s + 1] + side * 0.7, line[s + 1] - side * 0.7], out + Vector3.UP * 0.3, "reed", Vector2.ZERO,
				[Vector2(u, s * 24), Vector2(u + 8, s * 24), Vector2(u + 8, s * 24 + 24), Vector2(u, s * 24 + 24)])
	tint = 1.0


func stook() -> void:
	reeds(18, 0.36, 0.72, 1.12, 0.6)
	reeds(11, 0.2, 0.72, 1.2, 0.5)
	turned([[0.68, 0.125], [0.7, 0.15], [0.76, 0.15], [0.78, 0.125]], "wood", 8)


func reed_knot() -> void:
	## Two standing bunches drawn together, with a strip of red cloth on the tie.
	for s in [-1, 1]:
		for i in 7:
			var x: float = s * (0.3 + i * 0.03)
			var z := rnd.randf_range(-0.08, 0.08)
			tint = rnd.randf_range(0.7, 1.0)
			bent([Vector3(x, 0, z), Vector3(x * 0.9, 0.5, z), Vector3(s * 0.05, 1.0, z * 0.3), Vector3(-s * 0.16, 1.3 + rnd.randf_range(-0.1, 0.1), z)], 0.016, 0.007, "reed")
	tint = 1.0
	tube([Vector3(-0.08, 0.99, 0), Vector3(0.08, 0.99, 0)], 0.06, "runner", 6)
	for s in [-1, 1]: poly([Vector3(0, 1.02, 0.05), Vector3(s * 0.06, 0.98, 0.06), Vector3(s * 0.15, 0.72, 0.08), Vector3(s * 0.06, 0.74, 0.08)], Vector3.BACK, "runner", Vector2(8, 4))


func decoy() -> void:
	## A carved duck, sat at the water line.
	loft([[Vector3(-0.1, 0.0, 0.07), Vector3(-0.1, 0.1, 0.05), Vector3(-0.1, 0.1, -0.05), Vector3(-0.1, 0.0, -0.07)], [Vector3(0.1, 0.0, 0.08), Vector3(0.1, 0.11, 0.05), Vector3(0.1, 0.11, -0.05), Vector3(0.1, 0.0, -0.08)]], "wood")
	box(Vector3(-0.2, 0.05, -0.03), Vector3(-0.1, 0.12, 0.03), "wood")
	box(Vector3(0.07, 0.08, -0.03), Vector3(0.13, 0.2, 0.03), "wood")
	box(Vector3(0.06, 0.17, -0.035), Vector3(0.16, 0.24, 0.035), "leaf", "", 0.015)
	box(Vector3(0.16, 0.185, -0.02), Vector3(0.22, 0.205, 0.02), "plaque")


# Cave and dig

func cairn() -> void:
	## Stones over someone, long along x, with a stave at the head.
	for i in 34:
		var a := rnd.randf() * TAU
		var d := sqrt(rnd.randf())
		var x := cos(a) * d * 0.8
		var z := sin(a) * d * 0.33
		var s := rnd.randf_range(0.09, 0.17)
		put(Vector3(x, 0.3 * (1.0 - d * d) * rnd.randf_range(0.6, 1.0), z), rnd.randf() * TAU, rnd.randf_range(-0.3, 0.3))
		tint = rnd.randf_range(0.7, 1.0)
		box(Vector3(-s, -0.03, -s * 0.7), Vector3(s, s * 0.95, s * 0.7), "rock", "", s * 0.3)
	tint = 1.0
	put(Vector3.ZERO)
	tube([Vector3(-0.8, 0, 0), Vector3(-0.86, 1.05, 0.04)], 0.025, "wood")
	tube([Vector3(-1.02, 0.78, 0.05), Vector3(-0.66, 0.86, 0.03)], 0.02, "wood")
	links(Vector3(-0.85, 0.82, 0.07), Vector3(-0.8, 0.5, 0.09))


func stubs() -> void:
	## Three tallow ends in the pools they made.
	for one: Array in [[-0.07, -0.03, 0.045, 0.16], [0.07, -0.05, 0.04, 0.09], [0.01, 0.08, 0.05, 0.12]]:
		var at := Vector3(one[0], 0, one[1])
		put(at, rnd.randf() * TAU)
		turned([[0.0, one[2] * 2.0], [0.012, one[2] * 1.8], [0.02, one[2]], [one[3], one[2] * 0.85], [one[3] - 0.012, 0.001]], "bone", 8)
		tube([Vector3(0, one[3] - 0.015, 0), Vector3(0.008, one[3] + 0.025, 0)], 0.006, "soot" if regions.has("soot") else "void", 4)
	put(Vector3.ZERO)


func spoil() -> void:
	## Dug earth, tipped in a peak with a loose foot of clods and stones.
	heap(1.5, 1.2, "soil", func(x: float, z: float) -> float: return 0.52 * maxf(0.0, 1.0 - sqrt(x * x + z * z)) + 0.02)
	for i in 26:
		var a := rnd.randf() * TAU
		var d := rnd.randf_range(0.5, 1.12)
		put(Vector3(cos(a) * 0.75 * d, 0.5 * maxf(0.0, 1.0 - d) - 0.01, sin(a) * 0.6 * d), rnd.randf() * TAU)
		var s := rnd.randf_range(0.03, 0.09)
		tint = rnd.randf_range(0.75, 1.0)
		box(Vector3(-s, 0, -s * 0.8), Vector3(s, s * 0.9, s * 0.8), "rock" if i % 4 == 0 else "soil", "", s * 0.35)
	tint = 1.0
	put(Vector3.ZERO)


func stakes() -> void:
	## A cord a hand off the ground between two pegs, 2 m apart.
	for x in [-1.0, 1.0]: tube([Vector3(x, 0, 0), Vector3(x + 0.03, 0.34, 0.01)], 0.022, "wood", 4)
	var line := []
	for i in 9: line.append(Vector3(lerpf(-0.98, 1.02, i / 8.0), 0.28 - 0.04 * sin(PI * i / 8.0), 0.01))
	tube(line, 0.009, "cloth", 4, false)
	poly([Vector3(0.3, 0.25, 0.015), Vector3(0.36, 0.25, 0.015), Vector3(0.35, 0.12, 0.02), Vector3(0.29, 0.14, 0.02)], Vector3.BACK, "runner", Vector2(8, 4))


func climb_rope() -> void:
	## Hangs 1.5 m down a face from an iron pin. Origin at the foot, the wall behind.
	tube([Vector3(0, 1.52, -0.16), Vector3(0.02, 1.6, 0.0)], 0.025, "iron", 5)
	var line := []
	for i in 10: line.append(Vector3(sin(i * 0.9) * 0.02, 1.52 - i * 0.16, 0.05 + sin(i * 1.3) * 0.012))
	tube(line, 0.022, "rope", 5, false)
	for i in [2, 5, 8]:
		put(line[i])
		box(Vector3(-0.04, -0.035, -0.04), Vector3(0.04, 0.035, 0.04), "rope", "", 0.015)
	put(Vector3.ZERO)
	tube(arc(0, TAU * 1.6, 16, func(a: float) -> Vector3: return Vector3(cos(a) * (0.12 + a * 0.012), 0.02, 0.2 + sin(a) * (0.12 + a * 0.012))), 0.02, "rope", 5, false)


func rock_door() -> void:
	## The way down out of doors: steps that go in under a slab between two rocks. Front to +Z.
	for s in [-1, 1]:
		for r: Array in [[0.78, 0, 0.3, 0.34, 0.95], [0.86, 0, -0.42, 0.4, 1.25], [1.12, 0, -0.05, 0.3, 0.6], [0.74, 0.85, -0.05, 0.3, 0.55]]:
			put(Vector3(s * r[0], r[1], r[2]), s * r[0] * 3 + r[2], rnd.randf_range(-0.06, 0.06))
			tint = rnd.randf_range(0.75, 1.0)
			box(Vector3(-r[3], -0.05, -r[3]), Vector3(r[3], r[4], r[3]), "rock", "", 0.1)
	put(Vector3(0, 1.28, -0.12), 0.05, 0.05)
	tint = 1.0
	box(Vector3(-1.15, 0, -0.68), Vector3(1.15, 0.32, 0.6), "rock", "", 0.1)
	put(Vector3(0.2, 1.55, -0.25), 0.5)
	box(Vector3(-0.55, 0, -0.4), Vector3(0.5, 0.24, 0.4), "rock", "", 0.09)
	put(Vector3.ZERO)
	tint = 0.5
	box(Vector3(-0.62, 0, -0.7), Vector3(0.62, 1.32, 0.12), "void")
	for i in 3:
		tint = 1.0 - i * 0.28
		box(Vector3(-0.56, 0, 0.34 - i * 0.2), Vector3(0.56, 0.15 - i * 0.05, 0.56 - i * 0.2), "rock", "", 0.02)
	tint = 1.0


## Something a spider has put by, lying long along x.
func wrapped(long: float, thick: float) -> void:
	var shape := [[0.0, 0.25], [0.08, 0.55], [0.2, 0.8], [0.35, 0.95], [0.55, 1.0], [0.72, 0.8], [0.85, 0.72], [0.94, 0.5], [1.0, 0.12]]
	xf = Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(-long / 2, thick * 0.86, 0))
	turned(shape.map(func(one: Array) -> Array: return [one[0] * long, one[1] * thick]), "ash", 9)
	for i in 11:
		var at := long * (0.06 + i * 0.088)
		var r := thick * 0.0
		for k in shape.size() - 1:
			if at / long >= shape[k][0] and at / long <= shape[k + 1][0]: r = thick * lerpf(shape[k][1], shape[k + 1][1], inverse_lerp(shape[k][0], shape[k + 1][0], at / long))
		var lean := rnd.randf_range(-0.3, 0.3)
		tube(arc(0, TAU, 9, func(a: float) -> Vector3: return Vector3(cos(a) * r * 1.03, at + cos(a) * r * lean, sin(a) * r * 1.03)), 0.008, "bone", 3, false)
	xf = Transform3D.IDENTITY
	# Threads that hold it to the ground.
	for i in 9:
		var x := rnd.randf_range(-0.45, 0.45) * long
		var s := -1.0 if i % 2 else 1.0
		tube([Vector3(x, thick * 1.2, s * thick * 0.7), Vector3(x + rnd.randf_range(-0.15, 0.15), 0.0, s * (thick + rnd.randf_range(0.12, 0.35)))], 0.006, "bone", 3, false)


func cocoon() -> void: wrapped(1.35, 0.24)
func cocoon_small() -> void: wrapped(0.5, 0.13)


func rails() -> void:
	## Two metres of narrow track along x.
	for i in 4:
		tint = rnd.randf_range(0.7, 1.0)
		put(Vector3(-0.75 + i * 0.5, 0, rnd.randf_range(-0.03, 0.03)), rnd.randf_range(-0.05, 0.05))
		box(Vector3(-0.07, 0, -0.4), Vector3(0.07, 0.045, 0.4), "wood", "", 0.01)
	tint = 1.0
	put(Vector3.ZERO)
	for s in [-1, 1]: box(Vector3(-1.0, 0.045, s * 0.25 - 0.022), Vector3(1.0, 0.09, s * 0.25 + 0.022), "rust")


# Ice

func sled() -> void:
	for s in [-1, 1]:
		tube([Vector3(-0.6, 0.03, s * 0.24), Vector3(0.5, 0.03, s * 0.24), Vector3(0.68, 0.12, s * 0.24), Vector3(0.74, 0.28, s * 0.24)], 0.03, "wood")
		for x in [-0.4, 0.05, 0.42]: box(Vector3(x - 0.025, 0.03, s * 0.24 - 0.025), Vector3(x + 0.025, 0.2, s * 0.24 + 0.025), "wood")
	for i in 5: box(Vector3(-0.56, 0.2, -0.3 + i * 0.122), Vector3(0.52, 0.235, -0.19 + i * 0.122), "wood", "", 0.006)
	tube([Vector3(0.74, 0.26, -0.24), Vector3(1.05, 0.06, -0.05), Vector3(1.25, 0.015, 0.05), Vector3(1.05, 0.015, 0.16), Vector3(0.74, 0.26, 0.24)], 0.014, "rope", 4, false)


func catch() -> void:
	## Three fish, stiff with frost.
	for i in 3:
		put(Vector3(i * 0.05 - 0.05, 0.02, i * 0.11 - 0.11), i * 0.35 - 0.3)
		loft([[Vector3(-0.17, 0.03, 0.03), Vector3(-0.17, 0.05, 0), Vector3(-0.17, 0.03, -0.03)], [Vector3(-0.05, 0.02, 0.05), Vector3(-0.05, 0.09, 0), Vector3(-0.05, 0.02, -0.05)], [Vector3(0.12, 0.03, 0.015), Vector3(0.12, 0.055, 0), Vector3(0.12, 0.03, -0.015)]], "fish")
		poly([Vector3(0.11, 0.045, 0), Vector3(0.2, 0.045, 0.06), Vector3(0.17, 0.045, 0), Vector3(0.2, 0.045, -0.06)], Vector3.UP, "fish")
	put(Vector3.ZERO)


func roof_ice() -> void:
	## The ridge of a fishing hut that went through the ice, tipped to one side, with its stove pipe.
	xf = Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, 0.13), Vector3(0, -0.12, 0))
	loft([[Vector3(-0.95, 0, -0.7), Vector3(-0.95, 0.68, 0), Vector3(-0.95, 0, 0.7)], [Vector3(0.95, 0, -0.7), Vector3(0.95, 0.68, 0), Vector3(0.95, 0, 0.7)]], "wood")
	for s in [-1, 1]:
		poly([Vector3(-1.02, 0.72, 0), Vector3(1.02, 0.72, 0), Vector3(1.02, -0.02, s * 0.77), Vector3(-1.02, -0.02, s * 0.77)], Vector3(0, 1, s), "slate")
		# What snow has not slid off yet lies along the ridge, with a ragged foot.
		tint = 0.72
		var low := [0.2, 0.34, 0.22, 0.42, 0.3, 0.16, 0.25, 0.14]
		for i in 7:
			var x := -0.98 + i * 0.28
			poly([Vector3(x, 0.76, 0), Vector3(x + 0.28, 0.76, 0), Vector3(x + 0.28, 0.76 - low[i + 1] * 0.96, s * low[i + 1]), Vector3(x, 0.76 - low[i] * 0.96, s * low[i])], Vector3(0, 1, s), "snow", Vector2(i * 8, 0))
		tint = 1.0
	plank(Vector3(-1.05, 0.73, 0), Vector3(1.05, 0.73, 0), 0.09, 0.05, "wood")
	tube([Vector3(0.55, 0.3, 0.24), Vector3(0.55, 0.98, 0.24)], 0.06, "rust", 7)
	tube([Vector3(0.55, 0.98, 0.24), Vector3(0.55, 1.03, 0.24)], 0.095, "rust", 7)


# The keepers' strong place

func strong_niche() -> void:
	## A hole in the wall's foot with a frame round it. Origin at the wall's foot.
	poly([Vector3(-0.5, 0.86, 0.01), Vector3(0.5, 0.86, 0.01), Vector3(0.5, 0.1, 0.01), Vector3(-0.5, 0.1, 0.01)], Vector3.BACK, "void", Vector2.ZERO, [Vector2(0, 0), Vector2(16, 0), Vector2(16, 16), Vector2(0, 16)])
	for s in [-1, 1]: box(Vector3(s * 0.59 - 0.11, 0, 0), Vector3(s * 0.59 + 0.11, 0.9, 0.62), "stone", "", 0.02)
	box(Vector3(-0.78, 0.88, 0), Vector3(0.78, 1.08, 0.68), "stone", "", 0.03)
	box(Vector3(-0.5, 0, 0), Vector3(0.5, 0.1, 0.62), "stone", "", 0.01)
	# The chain that goes along the wall to the wheel.
	links(Vector3(0.0, 1.12, 0.5), Vector3(0.0, 1.5, 0.06))
	tube([Vector3(-0.06, 1.52, 0.07), Vector3(0.06, 1.52, 0.07)], 0.07, "iron", 7)


func bars(low: float) -> void:
	for i in 6: tube([Vector3(-0.4 + i * 0.16, low, 0.55), Vector3(-0.4 + i * 0.16, 0.9, 0.55)], 0.022, "iron", 5)
	for y in [low + 0.08, 0.84]: box(Vector3(-0.48, y, 0.525), Vector3(0.48, y + 0.05, 0.575), "iron")


func niche_bars() -> void: bars(0.1)
func niche_bars_up() -> void: bars(0.68)
