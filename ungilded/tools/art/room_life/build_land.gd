extends "res://tools/art/room_life/build.gd"
## Models for the crypt, the tomb and the rooms out of doors, on the same atlas and materials as build.gd. Run that one first after a change to its materials.
##   Godot --headless --path . -s res://tools/art/room_life/build_land.gd
## Origin at the centre of the base, front to +Z. Those with "at the wall's foot" have the wall behind them at z 0.

const LAND := ["cloth_rolls", "canopic", "paint_pots", "scaffold", "litter", "salt_heap", "sand_heap", "gifts_small", "marker_stones", "bier", "bone_shelf", "skull_row", "tent_cloth", "rule_stone",
	"bale", "bale_open", "mail_bag", "marker_staff", "long_pole", "bell_cord", "doll", "clawed_trunk", "beaver_dam", "fence_post", "fire_ring", "grave_new", "rope_line", "harness_rail", "broken_axle",
	"tea_mat", "spoil_sand", "lantern_out"]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(MY + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(MY + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), ROOMS + "atlas.res", ResourceSaver.FLAG_COMPRESS)
	for n: String in LAND: keep(n, "prop", Callable(self, n))
	keep("mural", "film", func() -> void: flat("mural", false))
	keep("prints", "film", func() -> void: flat("prints", true))
	for n: String in ["carpet_a", "carpet_b", "carpet_end", "ice_rim"]: keep(n, "film", func() -> void: flat(n, true))
	# For marks that lie on water: drawn after it.
	var afloat: ShaderMaterial = load(ROOMS + "film.tres").duplicate()
	afloat.render_priority = 3
	ResourceSaver.save(afloat, ROOMS + "film_afloat.tres")
	quit()


func shade(low := 0.75, high := 1.0) -> void: tint = rnd.randf_range(low, high)


# Tomb and crypt

func cloth_rolls() -> void:
	## Rolls of linen in a stack, one unrolled in front.
	for spot: Array in [[-0.27, 0.13], [0.0, 0.13], [0.27, 0.13], [-0.14, 0.35], [0.14, 0.35]]:
		shade(0.8)
		tube([Vector3(spot[0], spot[1], -0.36), Vector3(spot[0], spot[1], 0.34 + rnd.randf() * 0.06)], 0.13, "linen", 9)
		tint = 0.45
		tube([Vector3(spot[0], spot[1], 0.34), Vector3(spot[0], spot[1], 0.415)], 0.03, "wood", 5)
	tint = 1.0
	cloth(2, 6, 0.4, 0.8, "linen", func(u: float, v: float) -> Vector3: return Vector3(0.24 + (u - 0.5) * 0.42 + v * 0.1, 0.02 + 0.2 * maxf(0.0, 0.3 - v) + 0.012 * sin(v * 14 + u * 2), 0.42 + v * 0.7), Vector3.UP)


func canopic() -> void:
	## Four jars in a row. Each has the head of its own guard for a lid.
	for i in 4:
		put(Vector3(i * 0.34 - 0.51, 0, 0), rnd.randf_range(-0.2, 0.2))
		shade(0.85)
		turned([[0, 0.1], [0.03, 0.1], [0.3, 0.15], [0.4, 0.12], [0.42, 0.13], [0.45, 0.0]], ["linen", "clay", "linen", "clay"][i], 9)
		box(Vector3(-0.045, 0.1, 0.105), Vector3(0.045, 0.3, 0.15), "paint_blue")
		tint = 1.0
		var skin: String = ["clay", "void", "gilt", "leather"][i]
		box(Vector3(-0.075, 0.43, -0.075), Vector3(0.075, 0.6, 0.06), skin, "", 0.025)
		if i == 1 or i == 3:
			box(Vector3(-0.035, 0.45, 0.05), Vector3(0.035, 0.52, 0.16), skin, "", 0.01)
			for s in [-1, 1]: box(Vector3(s * 0.05 - 0.02, 0.58, -0.03), Vector3(s * 0.05 + 0.02, 0.7, 0.01), skin, "", 0.012)
		if i == 2: box(Vector3(-0.02, 0.48, 0.05), Vector3(0.02, 0.52, 0.12), "void")
		for s in [-1, 1]: box(Vector3(s * 0.035 - 0.012, 0.535, 0.055), Vector3(s * 0.035 + 0.012, 0.56, 0.066), "bone" if i != 0 else "void")


func paint_pots() -> void:
	## Red, blue and gold, with the brush where the painter dropped it.
	for one: Array in [[-0.2, -0.05, 0.11, "paint_red"], [0.05, -0.12, 0.12, "paint_blue"], [0.24, 0.06, 0.09, "gilt"]]:
		put(Vector3(one[0], 0, one[1]))
		shade()
		turned([[0, one[2] * 0.75], [0.1, one[2]], [0.17, one[2] * 0.9], [0.17, one[2] * 0.72]], "clay", 9)
		turned([[0.15, one[2] * 0.75], [0.155, 0.0]], one[3], 9)
		box(Vector3(one[2] * 0.7, 0.07, -0.02), Vector3(one[2] * 1.02, 0.16, 0.02), one[3])
	put(Vector3.ZERO)
	tint = 1.0
	tube([Vector3(-0.25, 0.015, 0.24), Vector3(0.02, 0.015, 0.19)], 0.011, "wood", 4)
	tube([Vector3(0.02, 0.015, 0.19), Vector3(0.08, 0.012, 0.18)], 0.017, "paint_red", 4)
	poly([Vector3(0.03, 0.004, 0.13), Vector3(0.2, 0.004, 0.12), Vector3(0.23, 0.004, 0.24), Vector3(0.06, 0.004, 0.25)], Vector3.UP, "paint_red")


func scaffold() -> void:
	## Two boards high, tied with cord. Stands at the wall.
	for x in [-1.05, 1.05]:
		for z in [0.12, 0.78]:
			shade()
			tube([Vector3(x, 0, z), Vector3(x + rnd.randf_range(-0.04, 0.04), 2.2, z)], 0.04, "wood", 5)
			for y in [0.95, 1.75]: tube([Vector3(x, y - 0.05, z), Vector3(x, y + 0.05, z)], 0.058, "rope", 6, false)
		for y in [0.95, 1.75]: tube([Vector3(x, y, 0.02), Vector3(x, y, 0.88)], 0.032, "wood", 5)
	tube([Vector3(-1.05, 0.12, 0.12), Vector3(1.05, 0.95, 0.12)], 0.028, "wood", 5)
	for i in 3:
		shade()
		plank(Vector3(-1.25, 1.0, 0.24 + i * 0.21), Vector3(1.2 - rnd.randf() * 0.2, 1.0, 0.24 + i * 0.21), 0.19, 0.04, "wood", Vector3.UP)
	for i in 2:
		shade()
		plank(Vector3(-1.2, 1.8, 0.28 + i * 0.21), Vector3(0.5 + i * 0.5, 1.8, 0.28 + i * 0.21), 0.19, 0.04, "wood", Vector3.UP)
	tint = 1.0


func litter() -> void:
	## The king's chair on two long poles, set down on its feet. Poles along x, the seat looks to +Z.
	for z in [-0.42, 0.42]:
		tube([Vector3(-1.75, 0.42, z), Vector3(1.75, 0.42, z)], 0.045, "wood", 6)
		for s in [-1, 1]:
			tube([Vector3(s * 1.4, 0.42, z), Vector3(s * 1.74, 0.42, z)], 0.052, "leather", 6)
			tube([Vector3(s * 1.74, 0.42, z), Vector3(s * 1.8, 0.42, z)], 0.065, "gilt", 6)
	for x in [-0.55, 0.55]:
		for z in [-0.46, 0.46]: box(Vector3(x - 0.05, 0, z - 0.05), Vector3(x + 0.05, 0.4, z + 0.05), "gilt")
	box(Vector3(-0.62, 0.38, -0.52), Vector3(0.62, 0.5, 0.52), "wood", "", 0.01)
	box(Vector3(-0.63, 0.43, 0.5), Vector3(0.63, 0.48, 0.54), "gilt")
	# The seat, its cushion, its back with a sun on it, and an arm at each side.
	box(Vector3(-0.36, 0.5, -0.4), Vector3(0.36, 0.76, 0.22), "gilt")
	box(Vector3(-0.32, 0.76, -0.3), Vector3(0.32, 0.84, 0.24), "bale", "", 0.03)
	box(Vector3(-0.38, 0.5, -0.5), Vector3(0.38, 1.42, -0.4), "gilt", "", 0.02)
	box(Vector3(-0.3, 0.86, -0.4), Vector3(0.3, 1.34, -0.385), "paint_blue")
	xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.12, -0.385))
	turned([[0, 0.13], [0.02, 0.12], [0.025, 0.0]], "paint_red", 10)
	xf = Transform3D.IDENTITY
	for s in [-1, 1]: box(Vector3(s * 0.36 - 0.05, 0.76, -0.4), Vector3(s * 0.36 + 0.05, 1.02, 0.2), "gilt", "", 0.01)
	# Four posts and a cloth roof that has torn at one corner.
	for x in [-0.55, 0.55]:
		for z in [-0.44, 0.44]: tube([Vector3(x, 0.5, z), Vector3(x, 1.86, z)], 0.025, "gilt", 5)
	cloth(5, 4, 1.3, 1.05, "bale", func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 1.3, 1.9 + 0.12 * sin(u * PI) - 0.28 * maxf(0.0, u + v - 1.45) - 0.03 * sin(v * 9), (v - 0.5) * 1.06), Vector3.UP)
	cloth(5, 1, 1.3, 0.16, "runner", func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 1.3, 1.9 + 0.12 * sin(u * PI) - 0.28 * maxf(0.0, u - 0.45) - v * (0.12 + 0.05 * sin(u * 25)), 0.53), Vector3.BACK)


func heap_of(region: String, wide: float, deep: float, high: float) -> void:
	heap(wide, deep, region, func(x: float, z: float) -> float: return high * maxf(0.0, 1.0 - sqrt(x * x + z * z)) ** 0.85 + 0.015)
	for i in 12:
		var a := rnd.randf() * TAU
		var d := rnd.randf_range(0.7, 1.1)
		var s := rnd.randf_range(0.015, 0.045)
		put(Vector3(cos(a) * wide / 2 * d, 0, sin(a) * deep / 2 * d), rnd.randf() * TAU)
		shade()
		box(Vector3(-s, 0, -s), Vector3(s, s, s), region, "", s * 0.35)
	tint = 1.0
	put(Vector3.ZERO)


func salt_heap() -> void:
	heap_of("salt", 1.1, 0.95, 0.42)
	# The wooden scoop.
	tube([Vector3(0.1, 0.36, 0.1), Vector3(0.42, 0.5, 0.26)], 0.02, "wood", 4)
	box(Vector3(-0.06, 0.28, 0.0), Vector3(0.12, 0.38, 0.14), "wood", "", 0.02)


func sand_heap() -> void: heap_of("sand", 1.6, 1.2, 0.46)
func spoil_sand() -> void: heap_of("sand", 2.4, 1.5, 0.8)


func gifts_small() -> void:
	## A carved box, a clay cow, a bowl of beads and a folded cloth, in a row.
	box(Vector3(-0.72, 0, -0.12), Vector3(-0.4, 0.18, 0.12), "wood")
	box(Vector3(-0.735, 0.18, -0.135), Vector3(-0.385, 0.23, 0.135), "gilt", "", 0.015)
	put(Vector3(-0.12, 0, 0), 0.25)
	for x in [-0.08, 0.08]:
		for z in [-0.035, 0.035]: box(Vector3(x - 0.018, 0, z - 0.018), Vector3(x + 0.018, 0.1, z + 0.018), "clay")
	box(Vector3(-0.12, 0.09, -0.055), Vector3(0.12, 0.2, 0.055), "clay", "", 0.025)
	box(Vector3(0.1, 0.16, -0.035), Vector3(0.2, 0.26, 0.035), "clay", "", 0.015)
	for s in [-1, 1]: tube([Vector3(0.13, 0.25, s * 0.03), Vector3(0.14, 0.31, s * 0.08)], 0.01, "bone", 4)
	put(Vector3(0.24, 0, 0.02))
	turned([[0, 0.05], [0.06, 0.13], [0.06, 0.11], [0.04, 0.0]], "clay", 9)
	for i in 6: box(Vector3(cos(i * 1.05) * 0.06 - 0.02, 0.045, sin(i * 1.05) * 0.06 - 0.02), Vector3(cos(i * 1.05) * 0.06 + 0.02, 0.085, sin(i * 1.05) * 0.06 + 0.02), ["paint_blue", "paint_red", "gilt"][i % 3], "", 0.01)
	put(Vector3(0.6, 0, 0), -0.15)
	box(Vector3(-0.15, 0, -0.11), Vector3(0.15, 0.09, 0.11), "bale", "", 0.02)
	put(Vector3.ZERO)


func marker_stones() -> void:
	## Nine flat stones on edge, one for each name.
	for i in 9:
		put(Vector3(i * 0.27 - 1.08, 0, rnd.randf_range(-0.05, 0.05)), rnd.randf_range(-0.2, 0.2), rnd.randf_range(-0.1, 0.1))
		shade(0.8)
		var w := rnd.randf_range(0.075, 0.1)
		var h := rnd.randf_range(0.18, 0.31)
		box(Vector3(-w, 0, -0.035), Vector3(w, h, 0.035), "sand", "", 0.02)
		tint = 1.0
		for k in 2: box(Vector3(-w * 0.55, h * (0.45 + k * 0.22), 0.034), Vector3(w * (0.2 + rnd.randf() * 0.4), h * (0.45 + k * 0.22) + 0.018, 0.038), "void")
	put(Vector3.ZERO)


func bier() -> void:
	## A litter for the dead on two trestles, its cloth pulled half off.
	for x in [-0.6, 0.6]:
		for s in [-1, 1]:
			tube([Vector3(x, 0, s * 0.3), Vector3(x, 0.52, s * 0.12)], 0.03, "wood", 4)
		tube([Vector3(x, 0.52, -0.34), Vector3(x, 0.52, 0.34)], 0.035, "wood", 5)
	for z in [-0.28, 0.28]: tube([Vector3(-1.15, 0.58, z), Vector3(1.15, 0.58, z)], 0.032, "wood", 5)
	for i in 7:
		shade()
		box(Vector3(-0.84 + i * 0.25, 0.585, -0.31), Vector3(-0.7 + i * 0.25, 0.615, 0.31), "wood")
	tint = 0.9
	cloth(4, 6, 0.9, 1.0, "linen", func(u: float, v: float) -> Vector3:
		var z := -0.3 + v * 0.95
		return Vector3(0.05 + u * 0.8 + v * 0.05, (0.635 if z < 0.33 else 0.635 - (z - 0.33) * 1.5) + 0.012 * sin(u * 11 + v * 5), minf(z, 0.35 + 0.03 * sin(u * 9))), Vector3(0, 1, 0.5))
	tint = 1.0


func bone_shelf() -> void:
	## At the wall's foot. Leg bones stacked by the hundred, a row of skulls on each shelf, and a plate for the street and the year.
	for s in [-1, 1]: box(Vector3(s * 0.82 - 0.08, 0, 0), Vector3(s * 0.82 + 0.08, 1.75, 0.42), "crypt", "crypt_pale", 0.01)
	box(Vector3(-0.96, 1.7, 0), Vector3(0.96, 1.84, 0.48), "crypt", "crypt_pale", 0.02)
	for y in [0.0, 0.62, 1.2]:
		box(Vector3(-0.76, y, 0), Vector3(0.76, y + 0.08, 0.4), "crypt", "crypt_pale")
		var top: float = 0.3 if y < 1.2 else 0.24
		poly([Vector3(-0.75, y + 0.08 + top, 0.33), Vector3(0.75, y + 0.08 + top, 0.33), Vector3(0.75, y + 0.08, 0.35), Vector3(-0.75, y + 0.08, 0.35)], Vector3.BACK, "bone_ends", Vector2.ZERO,
			[Vector2(0, 32 - top * 64), Vector2(96, 32 - top * 64), Vector2(96, 32), Vector2(0, 32)])
		poly([Vector3(-0.75, y + 0.08 + top, 0.05), Vector3(0.75, y + 0.08 + top, 0.05), Vector3(0.75, y + 0.08 + top, 0.33), Vector3(-0.75, y + 0.08 + top, 0.33)], Vector3.UP, "bone")
		if y < 1.2:
			for i in 7:
				if y > 0.5 and i == 4: continue
				head(Vector3(-0.63 + i * 0.21 + rnd.randf_range(-0.015, 0.015), y + 0.08 + top, 0.24), rnd.randf_range(-0.25, 0.25))
	box(Vector3(-0.28, 1.72, 0.48), Vector3(0.28, 1.83, 0.5), "plaque")


func head(at: Vector3, turn: float) -> void:
	## A skull 0.15 m wide that looks to +Z.
	put(at, turn)
	shade(0.8)
	box(Vector3(-0.07, 0.03, -0.09), Vector3(0.07, 0.16, 0.06), "bone", "", 0.03)
	box(Vector3(-0.045, 0.0, -0.01), Vector3(0.045, 0.05, 0.06), "bone")
	tint = 1.0
	for s in [-1, 1]: box(Vector3(s * 0.032 - 0.018, 0.07, 0.055), Vector3(s * 0.032 + 0.018, 0.105, 0.064), "void")
	put(Vector3.ZERO)


func skull_row() -> void:
	## A low wall of bones with skulls along the top, 1.5 m, laid by hand. The middle skull has a name across its brow.
	poly([Vector3(-0.75, 0.42, 0.14), Vector3(0.75, 0.42, 0.14), Vector3(0.75, 0, 0.18), Vector3(-0.75, 0, 0.18)], Vector3.BACK, "bone_ends", Vector2.ZERO, [Vector2(0, 5), Vector2(96, 5), Vector2(96, 32), Vector2(0, 32)])
	poly([Vector3(-0.75, 0.42, -0.14), Vector3(0.75, 0.42, -0.14), Vector3(0.75, 0.42, 0.14), Vector3(-0.75, 0.42, 0.14)], Vector3.UP, "bone")
	for s in [-1, 1]: poly([Vector3(s * 0.75, 0.42, -0.14), Vector3(s * 0.75, 0.42, 0.14), Vector3(s * 0.75, 0, 0.18), Vector3(s * 0.75, 0, -0.14)], Vector3(s, 0, 0), "bone_ends", Vector2.ZERO, [Vector2(0, 5), Vector2(18, 5), Vector2(18, 32), Vector2(0, 32)])
	for i in 7: head(Vector3(-0.63 + i * 0.21, 0.42 if i != 3 else 0.47, 0.02), rnd.randf_range(-0.2, 0.2) if i != 3 else 0.0)
	box(Vector3(-0.06, 0.6, 0.082), Vector3(0.06, 0.615, 0.086), "void")
	box(Vector3(-0.1, 0.41, -0.1), Vector3(0.1, 0.48, 0.1), "wood")


# Camps and roads

func tent_cloth() -> void:
	## A cloth on two poles with its back edge pegged down. Open to +Z.
	for s in [-1, 1]:
		tube([Vector3(s * 0.95, 0, 0.55), Vector3(s * 0.95, 1.3, 0.5)], 0.028, "wood", 5)
		tube([Vector3(s * 0.95, 1.25, 0.5), Vector3(s * 1.15, 0.02, 1.2)], 0.008, "rope", 3, false)
		tube([Vector3(s * 1.15, 0, 1.2), Vector3(s * 1.17, 0.14, 1.24)], 0.02, "wood", 4)
	cloth(7, 5, 2.1, 1.7, "cloth", func(u: float, v: float) -> Vector3:
		var fall := 0.1 * sin(u * PI) * sin(v * PI) + 0.02 * sin(u * 17)
		return Vector3((u - 0.5) * 2.1, lerpf(1.28, 0.03, v) - fall - 0.05 * sin(u * PI) * (1 - v), lerpf(0.55, -0.6, v)), Vector3(0, 1, -0.6))


func rule_stone() -> void:
	## A standing slab with one rule cut in it in three hands.
	box(Vector3(-0.5, 0, -0.24), Vector3(0.5, 0.16, 0.24), "sand", "", 0.04)
	box(Vector3(-0.38, 0.16, -0.12), Vector3(0.38, 1.52, 0.1), "sand", "", 0.03)
	loft([[Vector3(-0.38, 1.52, -0.12), Vector3(-0.2, 1.68, -0.12), Vector3(0.2, 1.68, -0.12), Vector3(0.38, 1.52, -0.12)], [Vector3(-0.38, 1.52, 0.1), Vector3(-0.2, 1.68, 0.1), Vector3(0.2, 1.68, 0.1), Vector3(0.38, 1.52, 0.1)]], "sand")
	poly([Vector3(-0.34, 1.5, 0.104), Vector3(0.34, 1.5, 0.104), Vector3(0.34, 0.26, 0.104), Vector3(-0.34, 0.26, 0.104)], Vector3.BACK, "script", Vector2.ZERO, [Vector2(0, 0), Vector2(44, 0), Vector2(44, 80), Vector2(0, 80)])


func bale() -> void:
	box(Vector3(-0.36, 0, -0.25), Vector3(0.36, 0.42, 0.25), "bale", "", 0.05)
	for x in [-0.18, 0.18]: box(Vector3(x - 0.02, 0, -0.26), Vector3(x + 0.02, 0.43, 0.26), "rope")


func bale_open() -> void:
	## Cut open, its cloth pulled out over the ground.
	box(Vector3(-0.36, 0, -0.3), Vector3(0.3, 0.3, 0.12), "bale", "", 0.06)
	cloth(5, 7, 0.8, 1.2, "bale", func(u: float, v: float) -> Vector3:
		return Vector3(-0.3 + u * 0.66 + v * v * 0.5, 0.31 * maxf(0.0, 1.0 - v * 1.6) + 0.025 + 0.03 * absf(sin(v * 9 + u * 6)), -0.1 + v * 1.1 + 0.05 * sin(u * 7)), Vector3(0, 1, 0.4))
	tube([Vector3(0.34, 0.02, -0.3), Vector3(0.5, 0.015, -0.1), Vector3(0.42, 0.015, 0.1), Vector3(0.62, 0.015, 0.18)], 0.014, "rope", 4, false)


func mail_bag() -> void:
	## On its side with the flap open. Three letters have slid out.
	box(Vector3(-0.3, 0, -0.2), Vector3(0.26, 0.24, 0.18), "leather", "", 0.07)
	cloth(3, 3, 0.5, 0.35, "leather", func(u: float, v: float) -> Vector3: return Vector3(-0.27 + u * 0.5, 0.23 - v * v * 0.2, 0.15 + v * 0.24), Vector3(0, 1, 0.5))
	tube(arc(0.0, PI, 7, func(a: float) -> Vector3: return Vector3(cos(a) * 0.3 - 0.02, 0.05 + sin(a) * 0.04, -0.2 - sin(a) * 0.22)), 0.018, "leather", 4, false)
	for l: Array in [[0.05, 0.46, 0.3], [0.3, 0.4, -0.5], [-0.2, 0.52, 1.1]]:
		put(Vector3(l[0], 0.01, l[1]), l[2])
		box(Vector3(-0.09, 0, -0.06), Vector3(0.09, 0.012, 0.06), "salt")
		box(Vector3(-0.018, 0.012, -0.018), Vector3(0.018, 0.02, 0.018), "paint_red")
	put(Vector3.ZERO)


func marker_staff() -> void:
	## A stave driven in at a slant with a red rag at its head.
	tube([Vector3(0, 0, 0), Vector3(0.16, 1.75, 0.0)], 0.028, "wood", 5)
	tube([Vector3(0.138, 1.5, 0), Vector3(0.147, 1.6, 0)], 0.042, "runner", 6)
	cloth(4, 2, 0.5, 0.25, "paint_red", func(u: float, v: float) -> Vector3: return Vector3(0.15 + u * 0.46, 1.59 - v * (0.2 - u * 0.07) - u * u * 0.16, 0.03 + 0.05 * sin(u * 8)), Vector3.BACK)


func long_pole() -> void:
	## Three and a half metres of ash with a hook, on two forked posts.
	for x in [-1.0, 1.0]:
		tube([Vector3(x, 0, 0), Vector3(x, 0.8, 0)], 0.045, "wood", 5)
		for s in [-1, 1]: tube([Vector3(x, 0.78, 0), Vector3(x, 0.98, s * 0.09)], 0.026, "wood", 4)
	tube([Vector3(-1.75, 0.88, 0), Vector3(1.7, 0.88, 0)], 0.03, "wood", 6)
	tint = 0.6
	tube([Vector3(-1.72, 0.88, 0), Vector3(-1.2, 0.88, 0)], 0.036, "leather", 6)
	tint = 1.0
	tube([Vector3(1.66, 0.88, 0), Vector3(1.86, 0.88, 0), Vector3(1.94, 0.83, 0), Vector3(1.9, 0.76, 0), Vector3(1.82, 0.77, 0)], 0.018, "iron", 5)


func bell_cord() -> void:
	## A post with an arm and a brass bell. The cord goes down to the planks.
	tube([Vector3(0, 0, 0), Vector3(0, 1.75, 0)], 0.05, "wood", 6)
	tube([Vector3(0, 1.62, 0), Vector3(0.48, 1.7, 0)], 0.03, "wood", 5)
	tube([Vector3(0, 1.3, 0), Vector3(0.3, 1.66, 0)], 0.022, "wood", 4)
	put(Vector3(0.4, 1.36, 0))
	turned([[0, 0.12], [0.04, 0.1], [0.15, 0.065], [0.21, 0.04], [0.22, 0.0]], "gilt", 9)
	turned([[0, 0.12], [0.03, 0.0]], "void", 9)
	put(Vector3.ZERO)
	tube([Vector3(0.4, 1.56, 0), Vector3(0.4, 1.69, 0)], 0.014, "iron", 4)
	tube([Vector3(0.4, 1.38, 0), Vector3(0.41, 0.9, 0.03), Vector3(0.55, 0.35, 0.02), Vector3(0.95, 0.04, 0.0)], 0.01, "rope", 4, false)
	box(Vector3(0.9, 0.0, -0.05), Vector3(1.0, 0.07, 0.05), "wood")


func doll() -> void:
	## A straw doll in a red dress that sits.
	turned([[0, 0.11], [0.16, 0.055], [0.18, 0.0]], "runner", 8)
	put(Vector3(0, 0.17, 0))
	box(Vector3(-0.05, 0, -0.045), Vector3(0.05, 0.1, 0.045), "linen", "", 0.02)
	box(Vector3(-0.055, 0.07, -0.05), Vector3(0.055, 0.12, 0.05), "dead" if false else "leather", "", 0.02)
	for s in [-1, 1]:
		box(Vector3(s * 0.022 - 0.008, 0.045, 0.043), Vector3(s * 0.022 + 0.008, 0.062, 0.05), "void")
		tube([Vector3(s * 0.04, -0.03, 0), Vector3(s * 0.12, -0.08, 0.05)], 0.018, "linen", 4)
	put(Vector3.ZERO)
	for s in [-1, 1]: tube([Vector3(s * 0.04, 0.025, 0.06), Vector3(s * 0.06, 0.02, 0.18)], 0.02, "linen", 4)


func tea_mat() -> void:
	## A low brass tray on a mat, a pot and three glasses, and a cushion at each side.
	box(Vector3(-0.8, 0, -0.45), Vector3(0.8, 0.015, 0.45), "bale")
	turned([[0.015, 0.05], [0.12, 0.05], [0.12, 0.3], [0.145, 0.31], [0.145, 0.28], [0.135, 0.0]], "gilt", 12)
	put(Vector3(0.03, 0.136, -0.05))
	turned([[0, 0.05], [0.05, 0.085], [0.1, 0.06], [0.13, 0.03], [0.17, 0.012], [0.18, 0.0]], "gilt", 8)
	tube([Vector3(0.07, 0.05, 0), Vector3(0.13, 0.08, 0), Vector3(0.15, 0.14, 0)], 0.014, "gilt", 4)
	put(Vector3.ZERO)
	for g: Array in [[-0.16, 0.06], [-0.05, 0.17], [0.18, 0.1]]:
		put(Vector3(g[0], 0.136, g[1]))
		turned([[0, 0.022], [0.07, 0.032], [0.07, 0.024], [0.055, 0.0]], "paint_blue", 7)
		turned([[0.056, 0.024], [0.057, 0.0]], "leather", 7)
	for s in [-1, 1]:
		put(Vector3(s * 0.56, 0.015, 0.05), s * 0.2)
		box(Vector3(-0.17, 0, -0.17), Vector3(0.17, 0.09, 0.17), "runner" if s > 0 else "linen", "", 0.045)
	put(Vector3.ZERO)


func broken_axle() -> void:
	## An axle snapped by its hub, one wheel still on.
	tube([Vector3(-0.75, 0.05, 0.1), Vector3(0.1, 0.33, 0)], 0.045, "wood", 6)
	for i in 4: tube([Vector3(-0.72, 0.06, 0.1), Vector3(-0.84 - rnd.randf() * 0.08, 0.04 + i * 0.02, 0.06 + i * 0.03)], 0.012, "sawn", 3)
	xf = Transform3D(Basis(Vector3.BACK, -PI / 2 + 0.32), Vector3(0.14, 0.34, 0))
	turned([[-0.09, 0.0], [-0.09, 0.07], [0.09, 0.07], [0.09, 0.0]], "wood", 8)
	tube(arc(0, TAU, 14, func(a: float) -> Vector3: return Vector3(cos(a) * 0.33, 0, sin(a) * 0.33)), 0.04, "wood", 5, false)
	for i in 7: tube([Vector3.ZERO, Vector3(cos(TAU * i / 7), 0, sin(TAU * i / 7)) * 0.32], 0.018, "wood", 4, false)
	xf = Transform3D.IDENTITY


func harness_rail() -> void:
	## A rail between two posts with the collars and straps of six horses.
	for x in [-1.1, 1.1]: tube([Vector3(x, 0, 0), Vector3(x, 1.1, 0)], 0.045, "wood", 5)
	tube([Vector3(-1.2, 1.05, 0), Vector3(1.2, 1.05, 0)], 0.035, "wood", 5)
	for i in 6:
		var x := -0.85 + i * 0.34
		shade(0.8)
		tube(arc(0.35, TAU + 0.2, 10, func(a: float) -> Vector3: return Vector3(x + 0.03 * sin(a * 3), 0.8 + cos(a) * 0.23, 0.07 + sin(a) * 0.13)), 0.035, "leather", 5, false)
		tube([Vector3(x + 0.05, 1.08, 0.04), Vector3(x + 0.07, 0.7, 0.09), Vector3(x + 0.05, 0.38 - i % 2 * 0.16, 0.06)], 0.012, "leather", 3, false)
		box(Vector3(x + 0.03, 0.34 - i % 2 * 0.16, 0.05), Vector3(x + 0.07, 0.4 - i % 2 * 0.16, 0.07), "iron")
	tint = 1.0


func rope_line() -> void:
	## A hand rope through three posts, 3 m along x.
	for x in [-1.5, 0.0, 1.5]:
		shade()
		tube([Vector3(x, 0, 0), Vector3(x, 0.95, 0)], 0.045, "wood", 5)
	tint = 1.0
	for s in [-1.5, 0.0]:
		var line := []
		for i in 7: line.append(Vector3(s + i * 0.25, 0.84 - 0.14 * sin(PI * i / 6.0), 0.045))
		tube(line, 0.02, "rope", 5, false)
	for x in [-1.5, 0.0, 1.5]: tube([Vector3(x, 0.8, 0), Vector3(x, 0.87, 0)], 0.06, "rope", 6, false)


# Woods and marsh

func clawed_trunk() -> void:
	## What a storm left of a great trunk, 2.9 m high, torn by claws on the side that looks to +Z.
	var rings := [[0.0, 0.62], [0.18, 0.46], [0.6, 0.4], [1.4, 0.37], [2.2, 0.35]]
	turned(rings.map(func(r: Array) -> Array: return [r[0], r[1]]), "bark", 9, 1.0, 0.06)
	for i in 7:
		var a := TAU * i / 7
		var at := Vector3(cos(a), 0, sin(a)) * 0.2
		loft([range(4).map(func(k: int) -> Vector3: return at + Vector3(cos(TAU * k / 4 + a), 0, sin(TAU * k / 4 + a)) * 0.15 + Vector3.UP * 2.1), range(4).map(func(k: int) -> Vector3: return at * 1.05 + Vector3(cos(TAU * k / 4 + a), 0, sin(TAU * k / 4 + a)) * 0.025 + Vector3.UP * (2.45 + rnd.randf() * 0.55))], "bark")
	for i in 5:
		var a := TAU * i / 5 + 0.3
		bent([Vector3(cos(a) * 0.35, 0.22, sin(a) * 0.35), Vector3(cos(a) * 0.65, 0.08, sin(a) * 0.65), Vector3(cos(a + 0.2) * 0.95, 0.0, sin(a + 0.2) * 0.95)], 0.12, 0.04, "bark")
	for k in 3:
		var a0 := PI / 2 + 0.5 - k * 0.34
		var a1 := a0 - 0.34
		var q := []
		for c: Array in [[a0, 2.15, 0.4], [a1, 2.15, 0.4], [a1, 0.5, 0.46], [a0, 0.5, 0.46]]: q.append(Vector3(cos(c[0]) * c[2], c[1], sin(c[0]) * c[2]))
		poly(q, Vector3(cos(a0 - 0.17), 0, sin(a0 - 0.17)), "claw", Vector2.ZERO, [Vector2(k * 16, 0), Vector2(k * 16 + 16, 0), Vector2(k * 16 + 16, 128), Vector2(k * 16, 128)])


func beaver_dam() -> void:
	## Four metres of sticks and mud along x. The dry side looks to +Z.
	heap(4.2, 1.5, "earth", func(x: float, z: float) -> float: return 0.5 * maxf(0.0, 1.0 - z * z) * (1.0 - 0.5 * x * x) + 0.02)
	for i in 74:
		var x := rnd.randf_range(-1.9, 1.9)
		var z := rnd.randf_range(-0.5, 0.65)
		var high := 0.46 * (1.0 - z * z * 1.6) * (1.0 - 0.13 * x * x) + rnd.randf_range(0.0, 0.12)
		var a := rnd.randf_range(-0.75, 0.75) + (PI / 2 if i % 3 == 0 else 0.0)
		var long := rnd.randf_range(0.3, 0.62)
		var way := Vector3(cos(a), rnd.randf_range(-0.35, 0.25), sin(a)) * long
		var mid := Vector3(x, maxf(0.06, high), z)
		shade(0.7)
		bent([mid - way, mid + Vector3(0, 0.03, 0), mid + way], rnd.randf_range(0.022, 0.05), 0.016, "bark" if i % 4 else "linen")
	tint = 1.0


func fence_post() -> void:
	## Leans, with a bit of rail still in it.
	xf = Transform3D(Basis(Vector3.BACK, -0.2), Vector3.ZERO)
	plank(Vector3(0, -0.3, 0), Vector3(0, 1.15, 0), 0.13, 0.13, "wood")
	plank(Vector3(-0.1, 0.8, 0.08), Vector3(0.62, 0.62, 0.1), 0.1, 0.045, "wood")
	tube([Vector3(0, 0.74, 0), Vector3(0, 0.84, 0)], 0.1, "rope", 6, false)
	xf = Transform3D.IDENTITY


func fire_ring() -> void:
	## A cold fire: nine stones, black ends of wood and ash.
	for i in 9:
		var a := TAU * i / 9 + rnd.randf_range(-0.1, 0.1)
		put(Vector3(cos(a), 0, sin(a)) * 0.42, rnd.randf() * TAU)
		shade(0.7)
		var s := rnd.randf_range(0.075, 0.11)
		box(Vector3(-s, -0.02, -s * 0.8), Vector3(s, s * 1.25, s * 0.8), "rock", "", s * 0.3)
	put(Vector3.ZERO)
	tint = 0.55
	turned([[0.0, 0.36], [0.03, 0.25], [0.05, 0.0]], "salt", 9)
	tint = 0.45
	for i in 5:
		var a := i * 1.3
		tube([Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3), Vector3(-cos(a) * 0.04, 0.12, -sin(a) * 0.04)], 0.035, "bark", 5)
	tint = 1.0


func grave_new() -> void:
	## A long mound of fresh earth, 1.9 m along x, with a plain board at the head.
	heap(2.0, 0.95, "earth", func(x: float, z: float) -> float: return 0.3 * maxf(0.0, 1.0 - x * x * x * x) * maxf(0.0, 1.0 - z * z) + 0.015)
	for i in 20:
		var a := rnd.randf() * TAU
		var d := rnd.randf_range(0.8, 1.15)
		var s := rnd.randf_range(0.025, 0.07)
		put(Vector3(cos(a) * 1.0 * d, 0, sin(a) * 0.48 * d), rnd.randf() * TAU)
		shade()
		box(Vector3(-s, 0, -s * 0.8), Vector3(s, s, s * 0.8), "earth", "", s * 0.35)
	tint = 1.0
	put(Vector3.ZERO)
	plank(Vector3(-1.05, 0, 0), Vector3(-1.09, 0.62, 0), 0.3, 0.05, "wood", Vector3.RIGHT)


func lantern_out() -> void:
	## A hand lantern nobody has lit for a long time: grey glass, rust, the handle fallen to one side.
	turned([[0.0, 0.0], [0.0, 0.075], [0.035, 0.075], [0.045, 0.05]], "iron", 6)
	turned([[0.045, 0.045], [0.17, 0.058], [0.18, 0.0]], "slate", 6)
	turned([[0.175, 0.075], [0.19, 0.08], [0.235, 0.035], [0.25, 0.0]], "rust", 6)
	for i in 6:
		var d := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6))
		tube([d * 0.055 + Vector3(0, 0.035, 0), d * 0.066 + Vector3(0, 0.18, 0)], 0.007, "rust", 3)
	tube(arc(0, PI, 7, func(a: float) -> Vector3: return Vector3(cos(a) * 0.075, 0.185 + sin(a) * 0.03, sin(a) * 0.09)), 0.006, "iron", 3, false)
