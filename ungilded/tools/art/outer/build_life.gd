extends "res://tools/art/outer/build_road_maps.gd"
## Builds the plants, dead wood, farm ruin and pond things of the outside maps (life_*), and their materials.
## They use the scenery's own atlas. A look changes rows of the summer palette.

var out := "res://assets/models/scenery/"
## Everything a shape lays goes through this, so one model can hold a shape several times.
var place := Transform3D.IDENTITY
var look := "summer"

const LOOKS := {
	# Rushes, reeds, lilies: olive stems, brown heads (petal_a row), pale flowers (petal_b row).
	"life_wet": {4: "26351f 32452a 40552f 526836 677c40 80914d 9ba65f b8b878", 5: "2c1a14 3c241a 4e3022 623e2a 785036 8e6444 a67c58 c09a74", 6: "5a6a50 8a9478 b0b49a ccccb4 dedcc8 ecead8 f6f4e8 fffdf4", 7: "1f3a26 2a4a2e 355a36 426c3e 527e48 659054 7ea466 9cba80"},
	"life_iris": {4: "26402a 305034 3b623e 4a7648 5b8a52 70a05e 8ab670 a8ca8a", 5: "5c3c10 7c5414 a07018 c48e20 dcaa30 ecc44c f6da74 fcecaa"},
	# Old farm: pale stone, silvered timber, soot (petal_b row), roof tile (petal_a row).
	"life_farm": {2: "26262a 343437 454446 585656 6c6967 807c78 96918b aea8a0", 3: "37322f 4a443e 5c554c 6f675b 837a6b 978d7c aba18f c0b7a6", 5: "3a1f1a 502a22 68382c 804838 965a46 a86e58 ba866e cca08a", 6: "0c0d14 0c0d14 10111a 10111a 14151f 14151f 181924 181924"},
	"life_wood": {2: "2b2724 38332d 47413a 595148 6c6357 80766a 968b7d ada293"},
	"life_apple": {1: "1a3024 223e28 2e502c 3c6430 4e7838 648c42 7ea054 c8482f"},
	"life_thorn": {1: "14282f 17363c 16484a 125a4a 14704e 1d8850 3a9c56 62b468"},
	"life_willow": {1: "24382a 304a30 3f5e36 51733e 668848 7e9c56 9ab06c b8c68a", 0: "24382a 304a30 3f5e36 51733e 668848 7e9c56 9ab06c b8c68a"},
	"life_fern": {7: "1a3324 22422a 2c5230 386438 487642 5a8a4c 70a05c 8cb674", 0: "16362a 1c4430 245436 2e663a 3a7840 4a8a48 5e9c54 7ab06c", 4: "1f3f28 28502e 336335 41763c 528a45 689e52 84b268 a4c688"},
	"life_bark": {7: "1c3322 24402a 2d4e31 375d38 436c40 507a48 5f8852 70965e"},
	# Wood that has stood dead for years: silver outside, brown where it broke.
	"life_dead": {2: "2e2a2a 403a38 544d49 69615b 7e766e 948b81 aaa196 c0b7ab", 7: "1c3322 24402a 2d4e31 375d38 436c40 507a48 5f8852 70965e", 5: "2a1c16 3a281e 4c3527 604432 74543e 88664c 9c7a5e b09074"},
	# Birch: white bark with dark bars, light leaves (on the needle row, see low_leaves).
	"life_birch": {1: "203a22 2c4c28 3c6230 507a38 689242 82a94e 9dbe5e bcd27a", 2: "26231f 5a544c 8c867a aca698 c4bfb2 d6d2c6 e6e2d8 f2efe6"},
	# The Old Road: broken roof tiles (stone row), a cart's weathered boards (bark row).
	# The graveyard: a yew's near-black green over red-brown bark, and last year's leaves (petal_a row).
	"life_yew": {1: "0c1a1c 10241f 163026 1d3d2c 264b32 325b3a 436e46 5a8456", 3: "2c2220 40332e 54453d 68564b 7c6859 8e7a68 a08c78 b49f8a", 2: "2a1a18 3c2622 50332c 654338 7b5546 926a58 a8806c be9a84"},
	"life_leaves": {5: "2e1e16 422a1c 5a3a24 744c2c 8a5e36 9c7244 ac8856 bc9e6c"},
	"life_tile": {3: "2c1a16 3a231d 4b2d25 5c3a2f 6d483b 7e5848 906a58 a47f6b"},
	"life_fence": {2: "33343a 4a4b4e 636463 7c7c78 94938c a9a79f bcb9b0 cfccc3"},
	"life_cart": {2: "2c2b2a 3f3d3b 54514d 6a6660 807b74 96918a aca79f c2bdb4"},
	# The wolf's den: trodden earth (stone row), dry grass (blade row), grey hair (petal_a row), wood under torn bark (petal_b row).
	"life_den": {3: "33271c 463627 5b4835 705a44 846b52 957a5f a68a6e b89d82", 4: "3a3320 4c4328 625632 786a3e 8e7e4c a2925c b6a670 cabc88", 5: "3a3a40 4a4a50 5c5c62 707076 84848a 98989e acacb0 c2c2c4", 6: "5a4634 705842 886c50 a08262 b69878 c8ac8c d8c0a2 e6d2b8"},
	# Mud a boar rolls in: wet and dark in the middle, turned earth round it (stone row), torn grass (moss row), brown water (petal_b row).
	"life_mud": {3: "1c1510 281e16 36291d 463626 584531 6b553e 7f684e 947c60", 7: "2a3e1c 324a20 3b5625 45632a 4e6f2f 587a35 65883f 749650", 6: "2c221a 3c2f24 4e3e30 60503f 74624e 887560 a08c76 bcaa94"},
	# Shells and fish bones (stone row), the dark insides (petal_b row).
	"life_shell": {3: "4a4a50 64666c 80838a 9a9c9e b2b2ae c8c5bc dcd8ce eeebe2", 6: "3a4252 4a5668 5c6a7e 708096 8698aa 9eb0be b8c6d0 d2dce2"},
	# Wheel tracks: a shade darker than the road's earth, and than the old paving.
	"life_rut": {3: "4a3828 523e2c 5a4531 634c36 6c543c 745b42 7b6147 82684d"},
	"life_groove": {3: "333337 37373b 3b3b3f 3f3f43 434347 47474b 4a4a4e 4e4e52"},
	"life_shrine": {3: "4a4742 5e5a53 726d64 868075 9a9386 aea698 c2baaa d6cfc0", 6: "1c1c22 1c1c22 24242a 24242a 2c2c32 2c2c32 34343a 34343a", 5: "7a4a22 96602a b27a34 cc9844 e0b45a eecb78 f8de9c fff0c4"},
	# Brambles: leaves a shade yellower than the forest, weathered stump (bark row) with a paler cut face (stone row), berries red and black, canes in the browns above the black.
	"life_thicket": {0: "15302a 1d4030 275234 346539 45793f 5b8d47 76a253 95b768", 2: "2c2826 3c3733 504943 665e55 7c7468 938a7c aaa191 c2b9a8", 7: "1c3322 24402a 2d4e31 3a6038 4a7440 5c884a 74a058 92b86c", 3: "4a4038 62564a 786a5a 8c7e6b a09280 b2a591 c4b8a4 d4cab8", 5: "5a141a 741a20 902428 aa3230 c0443c d05c50 dc7c6e e8a090", 6: "0e0a16 140f1c 1e1622 2e1e26 40282a 54342e 684438 7e5646"},
	"life_water": {7: "464a42 50564c 5a6258 646e64 6e7a72 788680 84938e 92a09c", 3: "2e2a20 3a3428 4a4132 5c503c 6a5c44 786a50 86785c 94866a", 5: "4a7890 5a88a2 6a98b0 7ea8bc 94b8c8 aac8d4 c0d6de d4e2e6", 6: "2a4a5a 2e5264 345c70 3a667c 42728a 5a8a9e 84aab4 b8d0d0"},
}


func _initialize() -> void:
	# -- <folder>  Writes the models there and not into the project, for a draft.
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	for name: String in LOOKS:
		dress(name, LOOKS[name])
	look = "life_wet"
	for i in 3:
		keep("rush_" + "abc"[i], rushes.bind([26, 18, 34][i], [0.8, 0.62, 0.95][i], [0.2, 0.15, 0.3][i], 500 + i, true))
		keep("reed_" + "abc"[i], reeds.bind([13, 9, 17][i], [1.5, 1.2, 1.65][i], [0.32, 0.24, 0.42][i], 510 + i))
		keep("lily_" + "abc"[i], lilies.bind([7, 5, 10][i], [0.7, 0.5, 0.95][i], [2, 0, 1][i], 520 + i))
	look = "life_water"
	keep("foam", foam.bind(529))
	keep("foam_ring", foam_ring.bind(710))
	keep("puddle_a", puddle.bind(1.5, 527))
	keep("puddle_b", puddle.bind(0.6, 528))
	look = "life_iris"
	for i in 2:
		keep("iris_" + "ab"[i], iris.bind([11, 8][i], [3, 2][i], 530 + i))
	look = "life_fern"
	for i in 3:
		keep("fern_" + "abc"[i], fern.bind([9, 7, 11][i], [0.52, 0.4, 0.66][i], 540 + i))
	for i in 2:
		keep("nettle_" + "ab"[i], nettles.bind([9, 14][i], [0.62, 0.75][i], [0.26, 0.4][i], 550 + i))
		keep("bramble_" + "ab"[i], bramble.bind([9, 13][i], [0.75, 1.1][i], 555 + i))
	for i in 2:
		keep("sapling_" + "ab"[i], sapling.bind([1.5, 1.05][i], 560 + i))
		keep("road_grass_" + "ab"[i], road_grass.bind(565 + i))
	look = "summer"
	keep("stone_fallen", stone_fallen.bind(569))
	look = "life_bark"
	keep("oak_fallen", oak_fallen.bind(570))
	keep("log_old", log_old.bind(571))
	look = "life_dead"
	keep("oak_dead", oak_dead.bind(572))
	look = "summer"
	keep("thorn_a", thorn.bind(1.0, 573))
	keep("thorn_b", thorn.bind(0.72, 574))
	look = "life_bark"
	keep("bough_shelter", bough_shelter.bind(575))
	keep("slabs_loose", slabs_loose.bind(576))
	look = "outer_bone"
	keep("deer_bones", deer_bones.bind(526))
	look = "life_thicket"
	keep("thicket", thicket.bind(579))
	look = "life_willow"
	keep("willow", willow.bind(578))
	look = "life_apple"
	for i in 3:
		keep("apple_" + "abc"[i], apple.bind([0.9, 0.84, 0.96][i], 580 + i))
	keep("windfalls", windfalls.bind(583))
	look = "life_farm"
	keep("farm_north_a", wall_run.bind([1.5, 2.1, 2.5, 2.6, 2.6, 2.4, 1.9, 1.3], 590))
	keep("farm_north_b", wall_run.bind([1.1, 1.5, 1.7, 1.5, 1.2, 0.9], 591))
	keep("farm_west", wall_run.bind([1.6, 1.4, 1.2, 1.1, 0.9, 0.8], 592))
	keep("farm_low_1", wall_run.bind([0.8, 0.9], 593))
	keep("farm_low_2", wall_run.bind([0.9, 0.85, 0.7, 0.8], 594))
	keep("farm_low_3", wall_run.bind([0.75, 0.9, 0.9, 0.8, 0.7, 0.85], 595))
	keep("hearth", hearth.bind(596))
	keep("beams", beams.bind(597))
	keep("tiles", tiles.bind(598))
	keep("well", well.bind(599))
	keep("bridge_foot", bridge_foot.bind(600))
	for i in 3:
		keep("field_wall_" + "abc"[i], field_wall.bind([2.0, 1.6, 1.0][i], [0.72, 0.6, 0.4][i], 601 + i))
	look = "life_shrine"
	keep("shrine", shrine.bind(605))
	look = "life_wood"
	keep("stage", stage.bind(610))
	look = "life_den"
	keep("eel_trap", eel_trap.bind(611))
	look = "life_fern"
	for i in 2:
		keep("ivy_" + "ab"[i], ivy.bind([1.3, 0.8][i], [0.95, 0.7][i], 620 + i))
	# The Old Road.
	look = "life_dead"
	keep("driftwood", driftwood.bind(630))
	look = "life_shell"
	keep("shells", shells.bind(631))
	look = "life_farm"
	keep("trough", trough.bind(632))
	keep("ring_post", ring_post.bind(633))
	keep("slabs_lifted", slabs_lifted.bind(634))
	look = "life_birch"
	keep("birch_a", birch.bind(4.0, 635))
	keep("birch_b", birch.bind(2.7, 636))
	look = "life_bark"
	keep("log_pile", log_pile.bind(637))
	look = "life_tile"
	keep("tile_heap", tile_heap.bind(711))
	look = "life_cart"
	keep("cart", cart.bind(712))
	look = "life_den"
	keep("den_apron", den_apron.bind(701))
	keep("den_drag", den_drag.bind(702))
	keep("den_bed", den_bed.bind(703))
	keep("den_snag", den_snag.bind(704))
	keep("den_bramble", den_bramble.bind(705))
	look = "summer"
	keep("den_roots", den_roots.bind(706))
	# The graveyard.
	look = "life_yew"
	keep("yew", yew.bind(720))
	look = "life_fence"
	keep("fence_a", fence_old.bind(true, 726))
	keep("fence_b", fence_old.bind(false, 727))
	look = "life_farm"
	keep("gate_pier_a", gate_pier.bind(true, 721))
	keep("gate_pier_b", gate_pier.bind(false, 722))
	keep("gate_leaf", gate_leaf.bind(723))
	keep("bench", bench.bind(724))
	look = "life_leaves"
	keep("leaf_drift", leaf_drift.bind(725))
	look = "life_mud"
	keep("wallow", wallow.bind(638))
	keep("turf_dug_a", turf_dug.bind(9, 0.75, 639))
	keep("turf_dug_b", turf_dug.bind(5, 0.45, 640))
	look = "life_rut"
	keep("ruts_a", ruts.bind(641))
	keep("ruts_b", ruts.bind(642))
	look = "life_groove"
	keep("ruts_stone", ruts.bind(645, 0.6))
	quit()


# ---------------------------------------------------------------- frame

func vert(p: Vector3, n: Vector3, region: String, uv: Vector2, shade: float) -> void:
	super(place * p, place.basis * n, region, uv, shade)


func at_place(where: Transform3D, build: Callable) -> void:
	var before := place
	place = before * where
	build.call()
	place = before


func dress(name: String, rows: Dictionary) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "palette_summer.png"))
	image.convert(Image.FORMAT_RGBA8)
	for row: int in rows:
		var colours: PackedStringArray = rows[row].split(" ")
		for i in 8:
			image.set_pixel(i, row, Color.html(colours[i]))
	var path := out + "palette_%s.res" % name
	ResourceSaver.save(ImageTexture.create_from_image(image), path, ResourceSaver.FLAG_COMPRESS)
	var made := ShaderMaterial.new()
	made.shader = load("res://assets/shaders/scenery.gdshader")
	made.set_shader_parameter("atlas", low_leaves() if name in ["life_apple", "life_thorn", "life_birch", "life_yew"] else load(OUT + "atlas.res"))
	made.set_shader_parameter("palette", ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE))
	ResourceSaver.save(made, out + "scenery_%s.tres" % name)


var low: Texture2D


## The atlas with its leaves on the needle row. The scenery shader thins needles right down to the squares they cover, and
## a crown as low as an apple tree's needs that too, or it hides who stands behind it.
func low_leaves() -> Texture2D:
	if low == null:
		var image: Image = load(OUT + "atlas.res").get_image()
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.5 and c.g8 < 24:
					image.set_pixel(x, y, Color8(mini(c.r8, 192), 16, c.b8, c.a8))
		# Fruit fades with its leaves: it has the needle row's last step to itself.
		image.fill_rect(Rect2i(REGIONS["petal_b"]), Color8(224, 16, 0, 255))
		ResourceSaver.save(ImageTexture.create_from_image(image), out + "life_atlas_low.res", ResourceSaver.FLAG_COMPRESS)
		low = ResourceLoader.load(out + "life_atlas_low.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	return low


func keep(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	place = Transform3D.IDENTITY
	bare = false
	build.call()
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "life_" + name
	mesh.surface_set_material(0, load((OUT if look in ["summer", "outer_bone"] else out) + "scenery_%s.tres" % look))
	ResourceSaver.save(mesh, out + "life_" + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var box := mesh.get_aabb()
	print("SHOT %-16s %5d tris  %.2f x %.2f x %.2f" % [name, tris, box.size.x, box.size.y, box.size.z])


## True: no moss creeps over the blocks that follow.
var bare := false


func creep(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, hold: float) -> void:
	if not bare:
		super(a, b, c, d, middle, hold)


func ring(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## A crooked branch: a tube through points, thinner to its end.
func limb(points: Array, thick: float, thin: float, sides := 5, shade := 0.1, region := "bark") -> void:
	for i in points.size() - 1:
		var t0 := float(i) / (points.size() - 1)
		var t1 := float(i + 1) / (points.size() - 1)
		pipe(points[i], points[i + 1], lerpf(thick, thin, t0), lerpf(thick, thin, t1), sides, shade, region)
	cap(points[-1], points[-1] - points[-2], thin, sides, shade + 0.1, region)


## tube() keeps its rings level. This one turns them across the branch, so a branch may lie on the ground.
func pipe(a: Vector3, b: Vector3, ra: float, rb: float, sides: int, shade: float, region: String) -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := along.cross(u)
	for s in sides:
		var d0 := u * cos(TAU * s / sides) + v * sin(TAU * s / sides)
		var d1 := u * cos(TAU * (s + 1) / sides) + v * sin(TAU * (s + 1) / sides)
		var size: Vector2 = REGIONS[region].size
		var long := minf(a.distance_to(b) * PPM, size.y - 1.0)
		var wide := minf(TAU * maxf(ra, rb) / sides * PPM, size.x / 2.0)
		var u0 := fmod(s * wide, size.x - wide)
		var p := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		var n := [d0, d1, d1, d0]
		var t := [Vector2(u0, long), Vector2(u0 + wide, long), Vector2(u0 + wide, 0), Vector2(u0, 0)]
		for q in [[0, 1, 2], [0, 2, 3]]:
			tri(q.map(func(i): return p[i]), q.map(func(i): return n[i]), region, q.map(func(i): return t[i]), [shade, shade, shade])


## The cut or broken end of a branch.
func cap(at: Vector3, along: Vector3, radius: float, sides: int, shade: float, region: String) -> void:
	along = along.normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := along.cross(u)
	for s in sides:
		var p := [at, at + (u * cos(TAU * s / sides) + v * sin(TAU * s / sides)) * radius, at + (u * cos(TAU * (s + 1) / sides) + v * sin(TAU * (s + 1) / sides)) * radius]
		facet(p[0], p[1], p[2], region, at - along, shade)


# ---------------------------------------------------------------- water plants

func rushes(count: int, height: float, spread: float, seed: int, headed: bool) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996 + rnd.randf_range(-0.3, 0.3)
		var far := sqrt((i + 0.5) / count)
		var h := height * (1.08 - 0.42 * far) * rnd.randf_range(0.82, 1.12)
		var foot := ring(a) * spread * far + Vector3.DOWN * 0.05
		blade(foot, a + rnd.randf_range(-0.5, 0.5), h + 0.05, h * (0.05 + 0.22 * far), 0.045 * rnd.randf_range(0.8, 1.25))
		if headed and i % 5 == 0:
			var tip: Vector3 = foot + ring(a) * h * 0.1 + Vector3.UP * h * 0.8
			tube([[tip, 0.012], [tip + Vector3.UP * 0.05, 0.028], [tip + Vector3.UP * 0.1, 0.006]], 4, "spike", 0.1)


func reeds(count: int, height: float, spread: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996
		var foot := ring(a) * spread * sqrt((i + 0.5) / count) + Vector3.DOWN * 0.1
		var h := height * rnd.randf_range(0.72, 1.05)
		var lean := ring(a + rnd.randf_range(-0.8, 0.8)) * h * rnd.randf_range(0.03, 0.1)
		tube([[foot, 0.016], [foot + lean + Vector3.UP * h, 0.012]], 4, "stem", 0.1)
		for k in 3:
			blade(foot + Vector3.UP * 0.02 * k, a + k * 2.1 + rnd.randf(), h * rnd.randf_range(0.5, 0.86), h * rnd.randf_range(0.14, 0.3), 0.055)
		if i % 3 != 2:
			var top := foot + lean + Vector3.UP * (h - 0.02)
			tube([[top, 0.03], [top + Vector3.UP * 0.17, 0.036], [top + Vector3.UP * 0.2, 0.01]], 5, "spike", 0.05)


## Flat pads with a notch, low on the water, turned every way, and a few open flowers.
func lilies(count: int, spread: float, open: int, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996 + rnd.randf_range(-0.4, 0.4)
		var r := rnd.randf_range(0.11, 0.2)
		var at := ring(a) * spread * sqrt((i + 0.4) / count) + Vector3.UP * (0.015 + 0.004 * (i % 3))
		var notch := rnd.randf() * TAU
		var dim := rnd.randf_range(0.0, 0.35)
		for s in 7:
			var a0 := notch + 0.32 + (TAU - 0.64) * s / 7.0
			var a1 := notch + 0.32 + (TAU - 0.64) * (s + 1) / 7.0
			var p := [at, at + ring(a0) * r + Vector3.UP * 0.006, at + ring(a1) * r + Vector3.UP * 0.006]
			facet(p[0], p[1], p[2], "moss", at + Vector3.DOWN, dim + (0.12 if s % 2 else 0.0))
		if i < open:
			var head := at + ring(notch) * r * 0.7 + Vector3.UP * 0.03
			for ringed in 2:
				for k in 6:
					var d := ring(TAU * (k + 0.5 * ringed) / 6)
					var w := d.cross(Vector3.UP) * 0.035
					var tip: Vector3 = head + d * [0.1, 0.06][ringed] + Vector3.UP * [0.035, 0.075][ringed]
					tri([head, head + d * 0.05 - w, tip], [Vector3.UP, Vector3.UP, Vector3.UP], "petal_b", [Vector2(4, 8), Vector2(0, 4), Vector2(4, 0)], [0, 0, 0])
					tri([head, tip, head + d * 0.05 + w], [Vector3.UP, Vector3.UP, Vector3.UP], "petal_b", [Vector2(4, 8), Vector2(4, 0), Vector2(8, 4)], [0.1, 0.1, 0.1])


func iris(count: int, open: int, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996
		blade(ring(a) * 0.16 * sqrt((i + 0.5) / count) + Vector3.DOWN * 0.04, a, rnd.randf_range(0.5, 0.78), rnd.randf_range(0.05, 0.16), 0.07)
	for i in open:
		var foot := ring(i * 2.2) * 0.08
		var top := foot + ring(i * 2.2) * 0.07 + Vector3.UP * rnd.randf_range(0.66, 0.84)
		tube([[foot, 0.014], [top, 0.012]], 4, "stem", 0.1)
		for k in 3:
			var d := ring(TAU * k / 3 + i)
			var w := d.cross(Vector3.UP) * 0.045
			for part in [[0.12, -0.05, 0.0], [0.045, 0.11, 0.15]]:
				var tip: Vector3 = top + d * part[0] + Vector3.UP * part[1]
				var mid: Vector3 = top + d * part[0] * 0.6 + Vector3.UP * (part[1] * 0.4 + 0.03)
				tri([top, mid - w, tip], [Vector3.UP, d, d], "petal_a", [Vector2(4, 8), Vector2(0, 4), Vector2(4, 0)], [part[2], part[2], part[2]])
				tri([top, tip, mid + w], [Vector3.UP, d, d], "petal_a", [Vector2(4, 8), Vector2(4, 0), Vector2(8, 4)], [part[2], part[2], part[2]])


# ---------------------------------------------------------------- undergrowth

## Fronds from one crown that arch out and down, each a row of leaflet pairs along a rib.
func fern(count: int, reach: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := TAU * i / count + rnd.randf_range(-0.25, 0.25)
		var d := ring(a)
		var side := Vector3.UP.cross(d)
		var far := reach * rnd.randf_range(0.8, 1.1)
		var high := far * rnd.randf_range(0.62, 0.85)
		var at := func(t: float) -> Vector3: return d * far * t + Vector3.UP * high * (sin(t * 2.2) * 1.05 if t < 1.0 else 0.0)
		var steps := 6
		for s in steps:
			var t0 := 0.12 + 0.88 * s / steps
			var t1 := 0.12 + 0.88 * (s + 1) / steps
			var p0: Vector3 = d * far * t0 + Vector3.UP * high * sin(t0 * 2.35)
			var p1: Vector3 = d * far * t1 + Vector3.UP * high * sin(t1 * 2.35)
			var wide := far * 0.32 * sin(PI * (0.16 + 0.8 * (t0 + t1) * 0.5)) + 0.02
			for q in [-1.0, 1.0]:
				var n: Vector3 = (Vector3.UP + d * 0.4 + side * q * 0.3)
				var tip: Vector3 = (p0 + p1) * 0.5 + side * q * wide + d * far * 0.06 + Vector3.DOWN * wide * 0.3
				tri([p0, p1, tip], [n, n, n], "blade", [Vector2(1, 28), Vector2(7, 28), Vector2(4, 2)], [0.25, 0.15, 0.0])
			

func nettles(count: int, height: float, spread: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996
		var foot := ring(a) * spread * sqrt((i + 0.5) / count)
		var h := height * rnd.randf_range(0.65, 1.08)
		var lean := ring(a) * h * 0.12
		tube([[foot, 0.013], [foot + lean + Vector3.UP * h, 0.008]], 3, "stem", 0.2)
		for k in 5:
			var t := (k + 1.0) / 5.0
			var at := foot + lean * t + Vector3.UP * h * t
			var size := 0.17 * (1.15 - 0.6 * t)
			for q in 2:
				var d := ring(a + k * PI / 2 + q * PI)
				var w := d.cross(Vector3.UP) * size * 0.36
				var tip: Vector3 = at + d * size + Vector3.DOWN * size * 0.3
				tri([at, at + d * size * 0.45 - w, tip], [Vector3.UP, Vector3.UP, d], "blade", [Vector2(4, 26), Vector2(1, 16), Vector2(4, 4)], [0.3 - 0.3 * t, 0.3 - 0.3 * t, 0.2 - 0.2 * t])
				tri([at, tip, at + d * size * 0.45 + w], [Vector3.UP, d, Vector3.UP], "blade", [Vector2(4, 26), Vector2(4, 4), Vector2(7, 16)], [0.3 - 0.3 * t, 0.2 - 0.2 * t, 0.3 - 0.3 * t])


## Canes that arch over and root again, with leaves along them.
func bramble(count: int, reach: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := TAU * i / count + rnd.randf_range(-0.4, 0.4)
		var foot := ring(a + 2.0) * 0.12
		var far := reach * rnd.randf_range(0.6, 1.05)
		var high := far * rnd.randf_range(0.5, 0.8)
		var pts := []
		for k in 5:
			var t := k / 4.0
			pts.append(foot + ring(a) * far * t + Vector3.UP * (high * sin(PI * minf(t * 0.95 + 0.02, 1.0))))
		limb(pts, 0.016, 0.009, 3, 0.35)
		for k in 13:
			var t := (k + 0.6) / 13.0
			var p := foot + ring(a) * far * t + Vector3.UP * (high * sin(PI * minf(t * 0.95 + 0.02, 1.0)))
			var out_way := (Vector3.UP + ring(rnd.randf() * TAU) * 0.8).normalized()
			leaf_card(p + out_way * 0.03, out_way, rnd.randf_range(0.11, 0.18), Vector3.DOWN, func(q: Vector3, _n: Vector3) -> float: return clampf(0.45 - q.y * 0.6, 0.0, 0.5))


func sapling(height: float, seed: int) -> void:
	rnd.seed = seed
	var top := Vector3(0.08, height, 0.03)
	limb([Vector3.DOWN * 0.05, Vector3(0.05, height * 0.5, 0), top], 0.025, 0.01, 4, 0.1)
	for i in 9:
		var t := 0.35 + 0.65 * i / 8.0
		var a := i * 2.39996
		var far := (1.15 - t) * 0.42 * height
		var end := Vector3(0.05, height * t, 0) + ring(a) * far + Vector3.UP * far * 0.5
		limb([Vector3(0.05, height * t * 0.95, 0), end], 0.009, 0.005, 3, 0.1)
		for k in 3:
			var up := (Vector3.UP + ring(a + k * 1.3 - 1.3) * 0.7).normalized()
			leaf_card(end + ring(a + k * 2.1) * 0.09, up, rnd.randf_range(0.17, 0.23), Vector3(0, height * 0.4, 0), func(q: Vector3, _n: Vector3) -> float: return 0.35 * (1.0 - q.y / height))


## Short tufts and pebbles in a broken line 4 m long, for the middle of a road.
func road_grass(seed: int) -> void:
	rnd.seed = seed
	for i in 26:
		var x := rnd.randf_range(-2.0, 2.0)
		if absf(sin(x * 1.7 + seed)) < 0.35:
			continue
		var at := Vector3(x, 0, rnd.randfn(0.0, 0.11) + 0.08 * sin(x * 1.3))
		for k in rnd.randi_range(3, 6):
			var a := rnd.randf() * TAU
			var h := rnd.randf_range(0.07, 0.17)
			blade(at + ring(a) * 0.04 + Vector3.DOWN * 0.02, a, h + 0.02, h * 0.6, 0.035)


func ivy(width: float, drop: float, seed: int) -> void:
	rnd.seed = seed
	var shade := func(q: Vector3, _n: Vector3) -> float: return clampf(-q.y * 0.4, 0.0, 0.5) + 0.1
	# Over the top, then down the south face (+z). The origin is the wall's top edge.
	for i in int(width * 34):
		var x := rnd.randf_range(-0.5, 0.5) * width
		var hang := drop * (0.45 + 0.55 * absf(sin(x * 4.0 + seed))) * (1.0 - absf(x) / width)
		var p := Vector3(x, 0.03, -rnd.randf() * 0.35)
		var way := Vector3(rnd.randf_range(-0.3, 0.3), 1, 0.2).normalized()
		if i % 4:
			p = Vector3(x, -hang * rnd.randf(), 0.05)
			way = Vector3(rnd.randf_range(-0.3, 0.3), 0.35, 1).normalized()
		leaf_card(p, way, rnd.randf_range(0.14, 0.22), Vector3(0, -0.5, -2), shade)


# ---------------------------------------------------------------- wood

## A great oak that a storm threw: the root plate stands at -x, the trunk lies along +x and its broken limbs prop it.
func oak_fallen(seed: int) -> void:
	rnd.seed = seed
	var trunk := [Vector3(-2.5, 0.62, 0), Vector3(-1.3, 0.52, 0.06), Vector3(0.0, 0.46, 0.0), Vector3(1.2, 0.5, -0.1), Vector3(2.2, 0.62, -0.05)]
	limb(trunk, 0.5, 0.27, 9, 0.12)
	# Roots, spread like a wheel on its edge, with earth between them.
	var hub := Vector3(-2.6, 0.72, 0)
	for i in 13:
		var a := TAU * i / 13 + rnd.randf_range(-0.12, 0.12)
		var way := Vector3(-0.12, sin(a), cos(a))
		var far := rnd.randf_range(0.8, 1.25)
		if hub.y + way.y * far < -0.1:
			far = (hub.y + 0.1) / -way.y
		limb([hub, hub + way * far * 0.55 + Vector3(-0.08, 0, 0), hub + way * far + Vector3(rnd.randf_range(-0.35, 0.1), rnd.randf_range(-0.1, 0.1), 0)], 0.16, 0.035, 5, 0.3)
	at_place(Transform3D(Basis(Vector3.BACK, PI / 2 + 0.1), hub + Vector3(0.05, 0, 0)), func(): prism([[-0.12, 0.72], [0.1, 0.78], [0.26, 0.4]], 11, 0.16, Vector2.ONE, "bark"))
	# Limbs.
	for part in [[0.5, Vector3(0.5, 0.75, 0.9), 0.17], [1.3, Vector3(0.9, 0.35, -1.0), 0.15], [1.7, Vector3(0.7, 1.05, 0.25), 0.14], [2.2, Vector3(1.1, -0.35, 0.55), 0.17], [2.2, Vector3(1.0, 0.3, -0.45), 0.16]]:
		var from := Vector3(part[0], 0.5, 0)
		var to: Vector3 = from + part[1]
		var mid := from.lerp(to, 0.55) + Vector3(0, 0.12, 0)
		limb([from, mid, to], part[2], part[2] * 0.42, 6, 0.15)
		limb([mid, mid + (to - from) * 0.35 + Vector3(0.1, 0.2, 0.2) * rnd.randf_range(-1, 1)], part[2] * 0.45, part[2] * 0.16, 4, 0.15)
	# Moss along its upper side, and shelf fungus on the shaded one.
	for i in 9:
		var x := -2.1 + i * 0.46
		if i in [3, 6]:
			continue
		at_place(Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(1.1, 1.0, 0.8)), Vector3(x, 0.93 - 0.1 * absf(x + 1.5) * 0.3, 0.02)), func(): prism([[-0.12, 0.27], [0.0, 0.22], [0.045, 0.1]], 7, 0.3, Vector2.ONE, "moss"))
	for i in 5:
		fungus(Vector3(-1.4 + i * 0.32, 0.42 + 0.09 * (i % 2), 0.47 - 0.02 * i), 0.13 - 0.012 * i)


func fungus(at: Vector3, size: float) -> void:
	for s in 5:
		var a0 := PI * s / 5
		var a1 := PI * (s + 1) / 5
		var p := [at + Vector3.UP * 0.02, at + ring(a0) * size, at + ring(a1) * size]
		tri(p, [Vector3.UP, Vector3.UP, Vector3.UP], "cap", [Vector2(8, 1), Vector2(2, 10), Vector2(14, 10)], [0.05, 0.05, 0.05])
		tri([at + Vector3.DOWN * 0.04, p[1], p[2]], [Vector3.DOWN, ring(a0), ring(a1)], "cap", [Vector2(8, 1), Vector2(2, 10), Vector2(14, 10)], [0.5, 0.4, 0.4])


func log_old(seed: int) -> void:
	rnd.seed = seed
	limb([Vector3(-1.3, 0.2, 0.05), Vector3(-0.4, 0.22, 0), Vector3(0.5, 0.2, 0.04), Vector3(1.25, 0.15, -0.05)], 0.27, 0.2, 8, 0.15)
	cap(Vector3(-1.3, 0.2, 0.05), Vector3.LEFT, 0.25, 8, 0.45, "bark")
	limb([Vector3(0.3, 0.3, 0), Vector3(0.5, 0.55, 0.2)], 0.08, 0.05, 5, 0.1)
	for i in 4:
		at_place(Transform3D(Basis(Vector3.UP, i * 2.0), Vector3(-0.95 + i * 0.55, 0.4, 0)), func(): prism([[-0.08, 0.2], [0.0, 0.17], [0.035, 0.08]], 6, 0.3, Vector2.ONE, "moss"))
	for i in 4:
		fungus(Vector3(-0.8 + i * 0.4, 0.2 + 0.07 * (i % 2), 0.23), 0.1)


## A hollow oak that died standing: a broad trunk, a dark split, a few broken limbs, no leaves.
func oak_dead(seed: int) -> void:
	rnd.seed = seed
	tube([[Vector3.DOWN * 0.15, 0.78], [Vector3.UP * 0.25, 0.56], [Vector3(0.03, 1.1, 0), 0.46], [Vector3(0.1, 2.1, 0.02), 0.42], [Vector3(0.12, 2.8, 0), 0.34]], 9, "bark", 0.08)
	# The top broke off: tall splinters on the west side, short ones on the east, brown wood inside.
	for i in 11:
		var a := TAU * i / 11
		var b := TAU * (i + 1) / 11
		var foot := Vector3(0.12, 2.8, 0)
		var long: float = [0.35, 0.2, 0.5, 0.45, 0.95, 1.35, 0.8, 1.1, 0.4, 0.55, 0.2][i]
		var tip := foot + ring((a + b) * 0.5) * 0.33 + Vector3.UP * long
		facet(foot + ring(a) * 0.34, foot + ring(b) * 0.34, tip, "bark", foot, 0.0)
		facet(foot + ring(a) * 0.28, foot + ring(b) * 0.28, tip - ring((a + b) * 0.5) * 0.03, "petal_a", foot + ring((a + b) * 0.5) * 2.0, 0.3)
	for i in 6:
		var a := TAU * i / 6 + 0.3
		limb([Vector3.UP * 0.22 + ring(a) * 0.4, ring(a) * 0.95 + Vector3.UP * 0.02, ring(a + 0.2) * 1.3 + Vector3.DOWN * 0.1], 0.17, 0.05, 5, 0.15)
	# The split, seen from the south, and three woodpecker holes over it.
	for q in [[Vector3(-0.13, 0.12, 0.58), Vector3(0.16, 0.1, 0.58), Vector3(0.12, 1.15, 0.475), Vector3(-0.05, 1.3, 0.47)]]:
		facet(q[0], q[1], q[2], "bark", Vector3.ZERO, 1.0)
		facet(q[0], q[2], q[3], "bark", Vector3.ZERO, 1.0)
	for at in [Vector3(0.2, 1.75, 0.45), Vector3(0.06, 2.1, 0.45), Vector3(0.24, 2.4, 0.4)]:
		cap(at, Vector3(0.2, 0, 1), 0.055, 6, 1.0, "bark")
	for part in [[Vector3(0.1, 2.0, 0), Vector3(1.0, 0.7, 0.2), 0.17], [Vector3(0.1, 2.5, 0), Vector3(-0.95, 0.95, 0.15), 0.16], [Vector3(0.1, 1.6, 0), Vector3(-0.7, 0.35, -0.4), 0.12]]:
		var to: Vector3 = part[0] + part[1]
		limb([part[0], part[0].lerp(to, 0.5) + Vector3.UP * 0.12, to], part[2], 0.05, 6, 0.1)
		limb([part[0].lerp(to, 0.6) + Vector3.UP * 0.1, to + Vector3(part[1].x * 0.1, 0.5, 0.25)], 0.06, 0.02, 4, 0.1)
	for i in 5:
		at_place(Transform3D(Basis(Vector3.UP, i * 1.7), ring(i * 1.4 + 2.6) * 0.55 + Vector3.UP * 0.12), func(): prism([[-0.12, 0.2], [0.04, 0.16], [0.1, 0.05]], 6, 0.3, Vector2.ONE, "moss"))


## A hawthorn that the wind has pushed over to +x.
func thorn(size: float, seed: int) -> void:
	rnd.seed = seed
	var fork := Vector3(0.38, 0.75, 0.02) * size
	limb([Vector3.DOWN * 0.1, Vector3(0.05, 0.35, 0) * size, fork], 0.13 * size, 0.09 * size, 6, 0.1)
	var shelves := []
	for spot in [[Vector3(0.75, 1.42, 0.05), 0.44], [Vector3(1.15, 1.2, 0.3), 0.36], [Vector3(1.2, 1.28, -0.28), 0.34], [Vector3(0.42, 1.22, -0.2), 0.3], [Vector3(1.55, 1.02, 0.02), 0.27], [Vector3(0.35, 1.05, 0.3), 0.24]]:
		var at: Vector3 = spot[0] * size
		shelves.append([at, spot[1] * size, Vector3(0.45, 0, 0)])
		limb([fork, fork.lerp(at, 0.5) + Vector3.DOWN * 0.05, at], 0.05 * size, 0.02 * size, 4, 0.15)
	oak_crown(shelves, 0.42 * sqrt(size))


## Boughs leaned on a crossbar between two forked sticks. Half of it has come down.
func bough_shelter(seed: int) -> void:
	rnd.seed = seed
	var a := Vector3(-0.55, 0.85, 0)
	var b := Vector3(0.6, 0.6, 0.05)
	limb([Vector3(-0.6, -0.05, 0.05), a + Vector3(0, 0.08, 0)], 0.04, 0.03, 5, 0.15)
	limb([Vector3(0.72, -0.05, 0.1), b], 0.04, 0.03, 5, 0.15)
	limb([a + Vector3(-0.15, 0.03, 0), b + Vector3(0.15, -0.05, 0)], 0.035, 0.03, 5, 0.1)
	for i in 9:
		var t := i / 8.0
		var top := a.lerp(b, t) + Vector3.UP * 0.05
		if i in [5, 6]:
			top.y = 0.16
		limb([top + Vector3(0, 0.04, 0.05), Vector3(top.x + rnd.randf_range(-0.1, 0.1), 0.0, -0.75 + rnd.randf_range(-0.1, 0.1))], 0.028, 0.02, 4, rnd.randf_range(0.05, 0.35))
	limb([Vector3(-0.3, 0.05, 0.55), Vector3(0.5, 0.06, 0.4)], 0.035, 0.02, 4, 0.2)
	for i in 14:
		var p := Vector3(rnd.randf_range(-0.6, 0.6), rnd.randf_range(0.1, 0.62), 0)
		p.z = -0.72 + p.y * 0.85
		leaf_card(p, Vector3(rnd.randf_range(-0.3, 0.3), 0.7, -0.6).normalized(), rnd.randf_range(0.25, 0.36), Vector3.DOWN, func(_q: Vector3, _n: Vector3) -> float: return 0.42)


## Paving that frost has lifted out of line.
func slabs_loose(seed: int) -> void:
	rnd.seed = seed
	for part in [[Vector3(-0.35, 0.03, -0.15), 0.5, 0.14, 0.2], [Vector3(0.2, 0.05, -0.05), 0.46, -0.16, 0.9], [Vector3(-0.05, 0.02, 0.42), 0.4, 0.08, 1.7], [Vector3(0.62, 0.0, 0.3), 0.32, -0.1, 0.4]]:
		var turn := Basis(Vector3(cos(part[3]), 0, sin(part[3])), part[2]) * Basis(Vector3.UP, part[3])
		block(part[0], Vector3(part[1], 0.1, part[1] * 0.92), turn, "stone", rnd.randf_range(0.35, 0.55), 0.03)


## Brambles that have grown over an old stump: low mounds of leaf, 3.6 m from end to end, with long canes that arch out of
## them and root again. The mounds part low down on the south side, a little left of the middle.
func thicket(seed: int) -> void:
	rnd.seed = seed
	at_place(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.78, 0, 0.16)), stump)
	var mounds := [[-1.4, 0.05, 0.4], [-0.95, -0.3, 0.52], [-0.72, 0.28, 0.38], [-0.3, -0.35, 0.5], [0.12, -0.42, 0.5], [0.28, 0.24, 0.3], [0.6, -0.52, 0.44], [1.42, -0.18, 0.44], [1.5, 0.3, 0.3], [1.02, -0.48, 0.42]]
	var lobes := []
	for m in mounds:
		lobes.append([Vector3(m[0], m[2] * 0.4, m[1]), m[2] * 0.72])
	crown(lobes, Vector3(0, 0.9, 0), 0.24, 110.0)
	# Canes: they leave a mound, arch over its edge and come down in the grass. No two are alike, and the ends are bare.
	for i in 72:
		var m: Array = mounds[i % mounds.size()]
		var from := Vector3(m[0] + rnd.randf_range(-0.2, 0.2), m[2] * rnd.randf_range(0.35, 1.1), m[1] + rnd.randf_range(-0.15, 0.15))
		var a := rnd.randf() * TAU
		if absf(from.x) > 1.0 and rnd.randf() < 0.6:
			a = (0.0 if from.x > 0 else PI) + rnd.randf_range(-0.9, 0.9)
		var far := rnd.randf_range(0.45, 0.95)
		var high := rnd.randf_range(0.15, 0.42)
		var at := func(t: float) -> Vector3: return Vector3(from.x + cos(a) * far * t, maxf(from.y * (1.0 - t * t) + high * sin(PI * minf(t * 1.15, 1.0)), 0.01), from.z + sin(a) * far * t * 0.8)
		var pts := []
		for k in 7:
			pts.append(at.call(k / 6.0))
		limb(pts, 0.019, 0.009, 4, 0.0, "petal_b")
		var bare := rnd.randf_range(0.2, 0.7)
		for k in 9:
			var t := 0.08 + 0.84 * k / 8.0
			if absf(t - bare) < 0.12:
				continue
			var p: Vector3 = at.call(t)
			var way := (Vector3.UP + ring(a + (1.4 if k % 2 else -1.4)) * 0.8).normalized()
			leaf_card(p + way * 0.04, way, rnd.randf_range(0.12, 0.2), Vector3(0, -0.6, 0), func(q: Vector3, _n: Vector3) -> float: return clampf(0.62 - q.y * 0.8 + 0.12 * (i % 3), 0.0, 0.7))
		if i % 3 == 0:
			var tip: Vector3 = at.call(rnd.randf_range(0.35, 0.7))
			for k in rnd.randi_range(3, 5):
				berry(tip + Vector3(rnd.randf_range(-0.07, 0.07), rnd.randf_range(-0.02, 0.07), rnd.randf_range(0.0, 0.08)), 0.034, "petal_a" if (i + k) % 3 == 0 else "petal_b")
	# Long grass round its foot, thin where the mounds part.
	for i in 90:
		var a := rnd.randf() * TAU
		var p := Vector3(cos(a) * rnd.randf_range(1.45, 2.0), 0, sin(a) * rnd.randf_range(0.6, 0.95))
		if p.z > 0.0 and absf(p.x + 0.12) < 0.34:
			continue
		p.y = 0.05 - 0.13 * p.z
		blade(p, rnd.randf() * TAU, rnd.randf_range(0.18, 0.42), rnd.randf_range(0.05, 0.18), 0.05)


func berry(at: Vector3, radius: float, region: String) -> void:
	for s in 5:
		var d0 := ring(TAU * s / 5) * radius
		var d1 := ring(TAU * (s + 1) / 5) * radius
		tri([at + Vector3.UP * radius, at + d0, at + d1], [Vector3.UP, d0, d1], region, [Vector2(4, 1), Vector2(1, 5), Vector2(7, 5)], [0, 0.2, 0.2])
		tri([at + Vector3.DOWN * radius, at + d0, at + d1], [Vector3.DOWN, d0, d1], region, [Vector2(4, 7), Vector2(1, 5), Vector2(7, 5)], [0.5, 0.3, 0.3])


## A broad stump, sawn off long ago: grey, cracked, its roots spread out, moss on the north side and over the rim.
func stump() -> void:
	var sides := 12
	var rings := []
	for part in [[-0.34, 0.78], [0.06, 0.6], [0.2, 0.54], [0.5, 0.5]]:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var flare: float = 1.0 + (0.12 * maxf(sin(a * 4.0 + 0.6), 0.0) if part[0] < 0.1 else 0.04 * sin(a * 5.0))
			line.append(ring(a) * part[1] * flare + Vector3.UP * (part[0] + (0.05 * sin(a + 0.8) + 0.02 * sin(a * 4.0) if part[0] > 0.5 else 0.0)))
		rings.append(line)
	for r in 3:
		for s in sides:
			var t := (s + 1) % sides
			var region := "moss" if r > 0 and s in [7, 8, 9, 10] or (r == 0 and s % 4 == 1) else "bark"
			var dim := 0.62 + 0.14 * (s % 2) - 0.08 * r
			facet(rings[r][s], rings[r][t], rings[r + 1][t], region, Vector3(0, 0.2, 0), dim)
			facet(rings[r][s], rings[r + 1][t], rings[r + 1][s], region, Vector3(0, 0.2, 0), dim)
	for a in [0.35, 1.2, 1.95, 2.9, 4.4, 5.5]:
		limb([ring(a) * 0.42 + Vector3.UP * 0.26, ring(a) * 0.66 + Vector3.UP * 0.07, ring(a + 0.15) * 0.95 + Vector3.DOWN * 0.1, ring(a + 0.25) * 1.2 + Vector3.DOWN * 0.34], 0.17, 0.06, 6, 0.5)
	# The cut face: rings of growth, a dark heart that has rotted out, cracks from it to the rim.
	var bands := [1.0, 0.86, 0.68, 0.48, 0.24, 0.0]
	for b in 5:
		for s in sides:
			var t := (s + 1) % sides
			var mid := Vector3.UP * (0.5 - 0.02 * b - (0.1 if b == 4 else 0.0))
			var q := [mid.lerp(rings[3][s], bands[b]), mid.lerp(rings[3][t], bands[b]), mid.lerp(rings[3][t], bands[b + 1]), mid.lerp(rings[3][s], bands[b + 1])]
			var dim: float = [0.45, 0.05, 0.25, 0.1, 0.85][b] + (0.5 if s in [2, 7] and b in [1, 2, 3] else 0.0)
			facet(q[0], q[1], q[2], "stone", Vector3.ZERO, dim)
			if b < 4:
				facet(q[0], q[2], q[3], "stone", Vector3.ZERO, dim)
	for i in 5:
		var a := TAU * (0.56 + 0.075 * i)
		at_place(Transform3D(Basis(Vector3.UP, i * 1.9), ring(a) * 0.43 + Vector3.UP * 0.48), func(): prism([[-0.05, 0.17], [0.02, 0.14], [0.05, 0.06]], 6, 0.4, Vector2.ONE, "moss"))
	for f in [[1.35, 0.36, 0.15], [1.6, 0.26, 0.12], [1.4, 0.17, 0.1]]:
		at_place(Transform3D(Basis(Vector3.UP, PI / 2 - f[0]), ring(f[0]) * 0.52 + Vector3.UP * f[1]), func(): fungus(Vector3.ZERO, f[2]))


## A river willow: a leaning trunk, a loose dome, and long strands that hang nearly to the ground.
func willow(seed: int) -> void:
	rnd.seed = seed
	var fork := Vector3(-0.3, 1.5, 0.05)
	limb([Vector3(0.1, -0.15, 0), Vector3(0, 0.3, 0), Vector3(-0.12, 0.9, 0), fork], 0.36, 0.24, 8, 0.1)
	var ends := []
	for i in 6:
		var a := TAU * i / 6 + 0.3
		var to := fork + ring(a) * rnd.randf_range(0.7, 1.05) + Vector3.UP * rnd.randf_range(1.2, 1.7)
		limb([fork, fork.lerp(to, 0.5) + ring(a) * 0.12, to], 0.13, 0.04, 5, 0.15)
		ends.append(to)
	ends.append(fork + Vector3(0, 2.0, 0))
	var shelves := []
	for i in ends.size():
		shelves.append([ends[i], rnd.randf_range(0.6, 0.78), ring(TAU * i / 6 + 0.3) * 0.6 if i < 6 else Vector3.ZERO])
	oak_crown(shelves, 0.62)
	for i in 84:
		var a := i * 2.39996
		var out_far := rnd.randf_range(0.75, 1.0) if i % 3 else rnd.randf_range(0.35, 0.7)
		var top := Vector3(fork.x, 0, fork.z) + ring(a) * 1.75 * out_far + Vector3.UP * (3.35 - 0.75 * out_far * out_far + rnd.randf_range(-0.2, 0.2))
		var long := rnd.randf_range(1.0, 2.1) * (0.75 + 0.25 * out_far)
		strand(top, a, long, rnd.randf_range(0.0, 0.3) + (0.25 if out_far < 0.7 else 0.0))


func strand(top: Vector3, a: float, long: float, dim: float) -> void:
	var d := ring(a)
	var side := Vector3.UP.cross(d) * 0.13
	var before := top
	for k in 3:
		var t := (k + 1) / 3.0
		var here := top + d * 0.22 * sin(t * 1.8) + Vector3.DOWN * long * t
		var w0: Vector3 = side * [0.8, 1.0, 0.85][k]
		var w1: Vector3 = side * [1.0, 0.85, 0.25][k]
		var n := d + Vector3.UP * 0.35
		var s := dim + 0.12 * k
		var v0 := k * 21.0
		tri([before - w0, before + w0, here + w1], [n, n, n], "bough", [Vector2(6, v0), Vector2(26, v0), Vector2(26, v0 + 21)], [s, s, s + 0.1])
		tri([before - w0, here + w1, here - w1], [n, n, n], "bough", [Vector2(6, v0), Vector2(26, v0 + 21), Vector2(6, v0 + 21)], [s, s + 0.1, s + 0.1])
		before = here


## An old apple tree: a short leaning trunk, a wide low crown with gaps, red fruit under the leaves.
func apple(size: float, seed: int) -> void:
	rnd.seed = seed
	var way := rnd.randf() * TAU
	var fork := (ring(way) * 0.2 + Vector3.UP * 1.3) * size
	limb([Vector3.DOWN * 0.1, ring(way) * 0.02 + Vector3.UP * 0.6 * size, fork], 0.19 * size, 0.15 * size, 7, 0.1)
	var shelves := []
	for i in 6:
		var a := way + TAU * i / 6 + rnd.randf_range(-0.3, 0.3)
		var at := fork + (ring(a) * rnd.randf_range(0.5, 0.85) + Vector3.UP * rnd.randf_range(0.4, 1.1)) * size
		limb([fork, fork.lerp(at, 0.5) + Vector3.UP * 0.16 * size, at], 0.09 * size, 0.03 * size, 5, 0.15)
		shelves.append([at, rnd.randf_range(0.36, 0.5) * size, ring(a) * 0.4])
	shelves.append([fork + Vector3.UP * 1.4 * size, 0.42 * size, Vector3.ZERO])
	oak_crown(shelves, 0.5 * sqrt(size))
	for i in 22:
		var shelf: Array = shelves[i % shelves.size()]
		var a := i * 2.39996
		fruit(shelf[0] + ring(a) * shelf[1] * rnd.randf_range(0.7, 1.05) + Vector3.UP * rnd.randf_range(-0.1, 0.12), 0.052)


func fruit(at: Vector3, radius: float) -> void:
	for s in 5:
		var d0 := ring(TAU * s / 5) * radius
		var d1 := ring(TAU * (s + 1) / 5) * radius
		tri([at + Vector3.UP * radius, at + d0, at + d1], [Vector3.UP, d0, d1], "petal_b", [Vector2(4, 1), Vector2(1, 5), Vector2(7, 5)], [0, 0, 0])
		tri([at + Vector3.DOWN * radius, at + d0, at + d1], [Vector3.DOWN, d0, d1], "petal_b", [Vector2(4, 7), Vector2(1, 5), Vector2(7, 5)], [0, 0, 0])


func windfalls(seed: int) -> void:
	rnd.seed = seed
	for i in 11:
		fruit(ring(i * 2.39996) * sqrt(rnd.randf()) * 0.95 + Vector3.UP * 0.035, 0.05)


# ---------------------------------------------------------------- the farm

func wall_run(tops: Array, seed: int) -> void:
	run(tops, seed)


## The fire end of the house, against the north wall and open to the south: a hood of stone on two jambs, black inside.
func hearth(seed: int) -> void:
	rnd.seed = seed
	for side in [-1.0, 1.0]:
		for y in 3:
			block(Vector3(side * 0.6, 0.15 + y * 0.29, 0.02), Vector3(0.34, 0.28, 0.6))
	block(Vector3(0, 0.98, 0.05), Vector3(0.98, 0.22, 0.66), Basis.IDENTITY, "stone", 0.05)
	for side in [-1.0, 1.0]:
		block(Vector3(side * 0.64, 0.98, 0.05), Vector3(0.3, 0.22, 0.66), Basis.IDENTITY, "stone", 0.12)
	block(Vector3(0, 0.45, -0.12), Vector3(0.88, 0.86, 0.1), Basis.IDENTITY, "petal_b", 0.0, 0.0)
	block(Vector3(0, 0.05, 0.36), Vector3(0.95, 0.1, 0.42), Basis.IDENTITY, "stone", 0.3)
	# The chimney, thinner as it climbs, broken off.
	var wide := 0.62
	for y in 7:
		if wide < 0.4:
			break
		for k in 2:
			if y == 6 and k == 1:
				continue
			block(Vector3((k - 0.5) * wide, 1.23 + y * 0.26, -0.05), Vector3(wide - 0.02, 0.25, 0.5 - 0.015 * y), Basis.IDENTITY, "stone")
		wide *= 0.93
	for i in 4:
		block(Vector3(-0.2 + i * 0.13, 0.12, 0.2), Vector3(0.12, 0.06, 0.09), Basis(Vector3.UP, i), "petal_b", 0.0, 0.02)


## Two roof beams that came down across each other, one end still on the wall at -z, and a few rafters.
func beams(seed: int) -> void:
	rnd.seed = seed
	stick(Vector3(-1.1, 1.35, -0.85), Vector3(0.35, 0.1, 1.0), 0.19)
	stick(Vector3(1.15, 0.12, -0.5), Vector3(-0.95, 0.3, 0.75), 0.17)
	stick(Vector3(0.1, 0.1, -0.7), Vector3(0.95, 0.12, 0.6), 0.09)
	stick(Vector3(-0.6, 0.72, -0.3), Vector3(-1.2, 0.05, 0.55), 0.08)


## A squared timber in lengths of under a metre, as the texture needs.
func stick(a: Vector3, b: Vector3, thick: float) -> void:
	plank(a, b, thick, thick, 0.1)


## A timber whose grain runs along it, from a to b. wide lies level, thick stands up.
func plank(a: Vector3, b: Vector3, wide: float, thick: float, shade: float, worn := 0.01) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK).normalized() * wide * 0.5
	var up := side.cross(along).normalized() * thick * 0.5
	var u0 := rnd.randf_range(0.0, 40.0)
	var rings := []
	var parts := maxi(1, ceili(a.distance_to(b) / 0.9))
	for i in parts + 1:
		var at := a.lerp(b, i / float(parts)) + (side.normalized() + up.normalized()) * rnd.randf_range(-worn, worn)
		rings.append([at - side - up, at + side - up, at + side + up, at - side + up])
	for i in parts:
		var long := a.distance_to(b) / parts * PPM
		for f in 4:
			var g := (f + 1) % 4
			var w := (wide if f % 2 == 0 else thick) * PPM
			var n: Vector3 = [-up, side, up, -side][f]
			var q := [rings[i][f], rings[i][g], rings[i + 1][g], rings[i + 1][f]]
			var t := [Vector2(u0, 0), Vector2(u0 + w, 0), Vector2(u0 + w, long), Vector2(u0, long)]
			for k in [[0, 1, 2], [0, 2, 3]]:
				tri(k.map(func(j): return q[j]), [n, n, n], "bark", k.map(func(j): return t[j]), [shade, shade, shade])
	for e in [0, parts]:
		var c: Array = rings[e]
		facet(c[0], c[1], c[2], "bark", (a + b) * 0.5, 0.35)
		facet(c[0], c[2], c[3], "bark", (a + b) * 0.5, 0.35)


func tiles(seed: int) -> void:
	rnd.seed = seed
	for i in 24:
		var r := sqrt(rnd.randf()) * 0.8
		var a := i * 2.39996
		var turn := Basis(ring(a), rnd.randf_range(-0.5, 0.5)) * Basis(Vector3.UP, rnd.randf() * TAU)
		var at := ring(a) * r + Vector3.UP * (0.04 + 0.13 * (1.0 - r))
		block(at, Vector3(0.12, 0.03, 0.12), turn, "petal_a", rnd.randf_range(0.0, 0.5), 0.015)
		block(at + turn * Vector3(0.115, 0, 0), Vector3(0.12, 0.03, 0.12), turn, "petal_a", rnd.randf_range(0.0, 0.5), 0.015)


func well(seed: int) -> void:
	rnd.seed = seed
	for y in 3:
		for i in 9:
			if y == 2 and i in [6, 7]:
				continue
			var a := TAU * (i + 0.5 * (y % 2)) / 9
			block(ring(a) * 0.56 + Vector3.UP * (0.1 + y * 0.24), Vector3(0.24, 0.23, 0.4), Basis(Vector3.UP, -a), "moss" if y == 0 and i % 3 == 0 else "stone")
	for s in 10:
		facet(Vector3.UP * 0.16, ring(TAU * s / 10) * 0.5 + Vector3.UP * 0.16, ring(TAU * (s + 1) / 10) * 0.5 + Vector3.UP * 0.16, "petal_b", Vector3.DOWN, 0.9)
	# What is left of the cover: boards across the ring, one of them slipped in.
	for part in [[-0.34, 0.78, 0.78, 0.0], [-0.13, 0.78, 0.76, 0.05], [0.12, 0.79, 0.3, -0.12]]:
		plank(Vector3(-0.66, part[1], part[0]), Vector3(0.62, part[2], part[0] + part[3]), 0.19, 0.04, rnd.randf_range(0.0, 0.2))
	stick(Vector3(-0.78, -0.05, 0), Vector3(-0.7, 1.25, 0.03), 0.1)
	stick(Vector3(0.95, 0.06, 0.5), Vector3(1.05, 0.08, -0.6), 0.1)


## One corner of the older bridge: a low battered pier end for the bank beside the deck.
func bridge_foot(seed: int) -> void:
	rnd.seed = seed
	for y in 3:
		for i in 3 - y / 2:
			block(Vector3((i - 1) * 0.4 + 0.08 * y, 0.06 + y * 0.24 - 0.2, 0), Vector3(0.39, 0.235, 0.5 - 0.05 * y), Basis(Vector3.UP, rnd.randf_range(-0.05, 0.05)), "moss" if y == 0 else "stone")
	block(Vector3(0.75, -0.1, 0.25), Vector3(0.36, 0.24, 0.3), Basis(Vector3(1, 0.4, 0).normalized(), 0.5), "stone")


## A dry stone wall that has spread as it fell: field stones of every size laid as they fit, wider at the foot, the top broken
## down in places and the stones that came off lying in the grass.
func field_wall(long: float, high: float, seed: int) -> void:
	rnd.seed = seed
	var gap := rnd.randf_range(-0.3, 0.3) * long
	var top := func(x: float) -> float:
		var end := 1.0 - pow(absf(x) / (long * 0.5), 4.0) * 0.55
		return high * end * (1.0 - 0.42 * exp(-pow((x - gap) / 0.24, 2.0)) + 0.07 * sin(x * 7.0 + seed))
	for side in [-1.0, 1.0]:
		var y := -0.05
		var row := 0
		while y < high:
			var tall := rnd.randf_range(0.11, 0.2) * (1.15 if row == 0 else 1.0)
			var wave := rnd.randf_range(0.0, TAU)
			var bed := func(x: float, up: float) -> float: return up + 0.03 * sin(x * 4.3 + wave)
			var x := -long * 0.5 + rnd.randf_range(-0.04, 0.04)
			while x < long * 0.5 - 0.06:
				var wide := minf(rnd.randf_range(0.13, 0.27) if rnd.randf() < 0.55 else rnd.randf_range(0.27, 0.46), long * 0.5 - x + 0.03)
				var mid := x + wide * 0.5
				if y + tall * 0.6 < top.call(mid):
					var lift := rnd.randf_range(-0.02, 0.035)
					field_stone(Vector2(x, bed.call(x, y)), Vector2(x + wide, bed.call(x + wide, y) + tall + lift), side, 0.31 - 0.12 * y / high + rnd.randf_range(-0.03, 0.035), y > high * 0.45 and rnd.randf() < 0.4)
				x += wide
			y += tall
			row += 1
	var fallen := []
	for i in int(long * 4.5):
		var size := rnd.randf_range(0.06, 0.15)
		fallen.append([Vector3(rnd.randf_range(-0.5, 0.5) * long, 0, (0.4 + rnd.randf() * 0.4) * (1 if i % 2 else -1)), Vector3(size * 1.25, size * 0.62, size), rnd.randf() * TAU])
	for i in fallen.size():
		at_place(Transform3D(Basis(Vector3.UP, fallen[i][2]), fallen[i][0]), rock.bind(fallen[i][1], seed * 40 + i, 1, 0.45 if i % 3 == 0 else 0.0))


## One stone of a field wall, from the face at `out` metres back to the wall's middle. Low and high are its corners on the face.
## Its outline has no square corner, and its face stands proud of its joints.
func field_stone(low: Vector2, high: Vector2, side: float, out: float, mossy: bool) -> void:
	var middle := (low + high) * 0.5
	var half := (high - low) * 0.5
	var cut := rnd.randf_range(0.42, 0.72)
	var plan := []
	for p in [Vector2(-1, -cut), Vector2(-cut, -1), Vector2(cut, -1), Vector2(1, -cut), Vector2(1, cut), Vector2(cut, 1), Vector2(-cut, 1), Vector2(-1, cut)]:
		plan.append(p * (1.0 + rnd.randf_range(-0.16, 0.05)))
	var dim := rnd.randf_range(0.0, 0.42)
	var tilt := Vector2(rnd.randf_range(-0.03, 0.03), rnd.randf_range(-0.03, 0.03))
	var face := []
	var rim := []
	var back := []
	for p: Vector2 in plan:
		var at := middle + p * half
		var inner := middle + p * half * 0.72
		face.append(Vector3(inner.x, inner.y, side * (out + p.dot(tilt))))
		rim.append(Vector3(at.x, at.y, side * (out - 0.045)))
		back.append(Vector3(middle.x + p.x * half.x * 1.08, middle.y + p.y * half.y * 1.1, -side * 0.09))
	var core := Vector3(middle.x, middle.y, side * out * 0.5)
	for i in 8:
		var k := (i + 1) % 8
		if i > 0 and i < 7:
			facet(face[0], face[i], face[k], "stone", core, dim)
			facet(back[0], back[i], back[k], "stone", core, dim + 0.12)
		facet(face[i], rim[i], rim[k], "stone", core, dim)
		facet(face[i], rim[k], face[k], "stone", core, dim)
		facet(rim[i], back[i], back[k], "stone", core, dim + 0.12)
		facet(rim[i], back[k], rim[k], "stone", core, dim + 0.12)
		if mossy and i in [4, 5, 6]:
			creep(rim[i], back[i], back[k], rim[k], core, 0.3)


## A worn pillar with a small roofed niche. Under the roof, cut in the stone: a half sun over an open palm.
func shrine(seed: int) -> void:
	rnd.seed = seed
	# A stepped foot, a slim shaft, and a head wider than the shaft: as tall as a man.
	block(Vector3(0, 0.06, 0), Vector3(0.92, 0.24, 0.72), Basis.IDENTITY, "moss", 0.45, 0.05)
	block(Vector3(0, 0.24, 0), Vector3(0.66, 0.16, 0.54), Basis.IDENTITY, "stone", 0.4, 0.04)
	block(Vector3(0, 0.62, 0), Vector3(0.4, 0.62, 0.34), Basis.IDENTITY, "stone", 0.45, 0.03)
	block(Vector3(0, 0.99, 0), Vector3(0.94, 0.14, 0.52), Basis.IDENTITY, "stone", 0.3, 0.03)
	block(Vector3(0, 1.42, -0.12), Vector3(0.84, 0.76, 0.24), Basis.IDENTITY, "stone", 0.45, 0.02)
	block(Vector3(0, 1.42, 0.0), Vector3(0.68, 0.7, 0.03), Basis.IDENTITY, "petal_b", 0.4, 0.0)
	for side in [-1.0, 1.0]:
		block(Vector3(side * 0.39, 1.42, 0.05), Vector3(0.13, 0.76, 0.2), Basis.IDENTITY, "stone", 0.35, 0.02)
		block(Vector3(side * 0.28, 1.92, 0.02), Vector3(0.68, 0.11, 0.62), Basis(Vector3.BACK, -side * 0.42), "moss" if side < 0 else "stone", 0.3, 0.03)
	block(Vector3(0, 1.84, -0.04), Vector3(0.5, 0.14, 0.3), Basis.IDENTITY, "stone", 0.35, 0.02)
	# The sun rises behind the fingers: half a disc and seven rays, in worn gilt.
	var front := Vector3(0, 0, 0.045)
	var sun := Vector3(0, 1.5, 0) + front
	for s in 8:
		facet(sun, sun + Vector3(cos(PI * s / 8), sin(PI * s / 8), 0) * 0.13, sun + Vector3(cos(PI * (s + 1) / 8), sin(PI * (s + 1) / 8), 0) * 0.13, "petal_a", sun + Vector3.FORWARD, 0.0)
	for s in 7:
		var a := PI * s / 6.0
		block(sun + Vector3(cos(a), sin(a), 0) * 0.205, Vector3(0.1, 0.035, 0.02), Basis(Vector3.BACK, a), "petal_a", 0.0, 0.0)
	bare = true
	# The open palm under it: a heel, four fingers side by side, and a thumb set wide.
	block(Vector3(0, 1.2, 0) + front, Vector3(0.23, 0.15, 0.05), Basis.IDENTITY, "stone", 0.0, 0.02)
	for i in 4:
		block(Vector3((i - 1.5) * 0.062, 1.325 + [0.0, 0.022, 0.018, -0.008][i], 0) + front, Vector3(0.046, [0.13, 0.17, 0.16, 0.11][i], 0.05), Basis.IDENTITY, "stone", 0.0, 0.008)
	block(Vector3(0.165, 1.245, 0) + front, Vector3(0.13, 0.05, 0.05), Basis(Vector3.BACK, 0.7), "stone", 0.0, 0.008)


# ---------------------------------------------------------------- the pond

## A short plank stage along -x from the bank, low over the water, to wash, fish and fill a bucket from. The origin is the water.
func stage(seed: int) -> void:
	rnd.seed = seed
	# Three pairs of posts cut off level with the deck.
	for i in 3:
		for side in [-1.0, 1.0]:
			plank(Vector3(0.3 - i * 0.72, -0.5, side * 0.6), Vector3(0.3 - i * 0.72, 0.31 + rnd.randf_range(0.0, 0.05), side * 0.6), 0.13, 0.13, 0.08 + 0.05 * i)
	for side in [-1.0, 1.0]:
		plank(Vector3(0.65, 0.2, side * 0.48), Vector3(-1.32, 0.2, side * 0.48), 0.09, 0.1, 0.35)
	# The deck: one board gone, and one short at its near end.
	for i in 10:
		if i == 6:
			continue
		var x := 0.6 - i * 0.205
		plank(Vector3(x, 0.27, -0.68), Vector3(x + rnd.randf_range(-0.015, 0.015), 0.27, 0.42 if i == 3 else 0.68), 0.19, 0.045, [0.0, 0.12, 0.05, 0.2][i % 4])


## A wicker eel trap on its side along x: a long basket, hoops round it, a dark mouth at +x. The origin is what it lies on.
func eel_trap(seed: int) -> void:
	rnd.seed = seed
	# Split willow woven over and under, tighter to the tail.
	var wide := func(k: float) -> float: return 0.17 * sqrt(1.0 - k * 0.88)
	var spot := func(k: float, s: int) -> Vector3:
		var r: float = wide.call(k)
		return Vector3(0.42 - k * 0.86, 0.17 + r * sin(TAU * s / 12.0), r * cos(TAU * s / 12.0))
	for i in 12:
		var k0 := i / 12.0
		var k1 := (i + 1) / 12.0
		for s in 12:
			var q := [spot.call(k0, s), spot.call(k0, s + 1), spot.call(k1, s + 1), spot.call(k1, s)]
			var dim := (0.85 if (i + s) % 2 else 0.55) + rnd.randf_range(-0.06, 0.06)
			facet(q[0], q[1], q[2], "petal_b", Vector3(0.42 - k0 * 0.86, 0.17, 0), dim)
			facet(q[0], q[2], q[3], "petal_b", Vector3(0.42 - k0 * 0.86, 0.17, 0), dim)
	for k: float in [0.0, 0.5]:
		var at := Vector3(0.42 - k * 0.86, 0.17, 0)
		pipe(at + Vector3(0.016, 0, 0), at - Vector3(0.016, 0, 0), wide.call(k) + 0.014, wide.call(k) + 0.014, 12, 0.4, "petal_b")
	cap(Vector3(0.425, 0.17, 0), Vector3.RIGHT, 0.15, 12, 0.98, "petal_b")
	cap(Vector3(-0.44, 0.17, 0), Vector3.LEFT, 0.06, 12, 0.8, "petal_b")


## Broken water behind a stone: a few pale flecks drawn out along +z, flat on the surface.
func foam(seed: int) -> void:
	rnd.seed = seed
	# White water heaped against the stone's lee, and streaks that thin out downstream.
	for i in 20:
		var near := i < 7
		var at := Vector3(rnd.randfn(0.0, 0.13 if near else 0.19), 0.0015 * i, rnd.randf_range(-0.2, 0.05) if near else rnd.randf_range(0.0, 0.85))
		var long := rnd.randf_range(0.1, 0.18) if near else rnd.randf_range(0.14, 0.42)
		var wide := rnd.randf_range(0.022, 0.042) if near else rnd.randf_range(0.013, 0.026)
		var p := [at, at + Vector3(wide, 0, long * 0.3), at + Vector3(0, 0, long), at + Vector3(-wide, 0, long * 0.3)]
		var up := [Vector3.UP, Vector3.UP, Vector3.UP]
		var dim := 0.0 if near else clampf(at.z * 0.8, 0.1, 0.7)
		tri([p[0], p[1], p[2]], up, "petal_a", [Vector2(4, 1), Vector2(5, 4), Vector2(4, 7)], [dim, dim, dim])
		tri([p[0], p[2], p[3]], up, "petal_a", [Vector2(4, 1), Vector2(4, 7), Vector2(3, 4)], [dim, dim, dim])


## Clear rain water in a dip: a wet muddy rim, then water that is lighter where it lies deeper and mirrors the sky.
func puddle(size: float, seed: int) -> void:
	rnd.seed = seed
	var count := 30
	var edge := []
	var fray := []
	for s in count:
		var a := TAU * s / count
		edge.append(ring(a) * size * (0.76 + 0.15 * sin(a * 2.0 + seed) + 0.09 * sin(a * 3.0 + 1.0)) * Vector3(1.25, 1, 0.8))
		fray.append(rnd.randf_range(-1.0, 1.0))
	# Bare damp earth with a torn outline, wet mud, shallows over mud, then the water.
	for part in [[1.24, 0.13, 0.0, "stone", 0.0], [1.08, 0.1, 0.006, "stone", 0.15], [0.98, 0.06, 0.011, "stone", 0.35], [0.88, 0.03, 0.015, "moss", 0.45], [0.74, 0.04, 0.018, "petal_b", 0.75], [0.52, 0.05, 0.021, "petal_b", 0.5]]:
		var lift: Vector3 = Vector3.UP * part[2]
		for s in count:
			var t := (s + 1) % count
			facet(lift, edge[s] * (part[0] + part[1] * fray[s]) + lift, edge[t] * (part[0] + part[1] * fray[t]) + lift, part[3], Vector3.DOWN, part[4])

## What is left of a deer that lay on its side: the spine, a cage of ribs, the hip, two long leg bones, the skull with one antler.
func deer_bones(seed: int) -> void:
	rnd.seed = seed
	bare = true
	# It lies on its side with its back to the north. The ribs of the upper side stand in the air, the lower ones lie flat.
	var spine := func(t: float) -> Vector3: return Vector3(lerpf(-0.75, 0.55, t), 0.1 + 0.03 * sin(t * 7.0), -0.28 - 0.1 * sin(PI * t))
	for i in 12:
		var at: Vector3 = spine.call(i / 12.0)
		block(at, Vector3(0.095, 0.1, 0.09), Basis(Vector3.UP, 0.12 * sin(i * 2.0)), "stone", 0.05, 0.025)
		block(at + Vector3(0, 0.05, -0.06), Vector3(0.03, 0.09, 0.05), Basis.IDENTITY, "stone", 0.2, 0.01)
	for i in 9:
		var from: Vector3 = spine.call(0.3 + i * 0.075)
		var far := 0.52 * sin(PI * (0.3 + i * 0.065))
		if i != 6:
			var cut := 0.55 if i == 2 else 1.0
			limb([from, from + Vector3(0.02, far * 0.85, far * 0.25), from + Vector3(0.05, far * 1.12, far * 0.8 * cut), from + Vector3(0.09, far * (0.85 if cut == 1.0 else 1.1), far * 1.3 * cut)], 0.03, 0.017, 5, 0.0, "stone")
		if i % 2 == 0:
			limb([from, from + Vector3(0.0, 0.0, far * 0.7), from + Vector3(0.06, 0.02, far * 1.25)], 0.026, 0.015, 4, 0.45, "stone")
	# Hip and hind leg, a loose fore leg.
	block(Vector3(-0.82, 0.13, -0.24), Vector3(0.2, 0.17, 0.3), Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.3), "stone", 0.15, 0.06)
	limb([Vector3(-0.86, 0.09, -0.08), Vector3(-0.66, 0.06, 0.3)], 0.042, 0.03, 6, 0.1, "stone")
	limb([Vector3(-0.64, 0.05, 0.34), Vector3(-0.98, 0.04, 0.66)], 0.032, 0.024, 6, 0.1, "stone")
	limb([Vector3(0.18, 0.04, 0.72), Vector3(0.6, 0.04, 0.82)], 0.034, 0.026, 6, 0.1, "stone")
	# The neck in pieces, then the long skull.
	for i in 4:
		block(Vector3(0.66 + i * 0.1, 0.07, -0.22 + i * 0.07), Vector3(0.085, 0.09, 0.09), Basis(Vector3.UP, -0.5 + 0.2 * (i % 2)), "stone", 0.1, 0.025)
	at_place(Transform3D(Basis(Vector3.UP, -0.55), Vector3(1.16, 0.12, 0.1)), func():
		block(Vector3.ZERO, Vector3(0.22, 0.2, 0.19), Basis.IDENTITY, "stone", 0.0, 0.05)
		block(Vector3(0.19, -0.02, 0), Vector3(0.2, 0.13, 0.12), Basis.IDENTITY, "stone", 0.0, 0.03)
		block(Vector3(0.35, -0.045, 0), Vector3(0.16, 0.075, 0.085), Basis.IDENTITY, "stone", 0.05, 0.02)
		block(Vector3(0.06, 0.03, 0.088), Vector3(0.075, 0.07, 0.02), Basis.IDENTITY, "stone", 1.0, 0.01)
		for side in [-1.0, 1.0]:
			limb([Vector3(-0.05, 0.09, side * 0.06), Vector3(-0.22, 0.28, side * 0.16), Vector3(-0.16, 0.52, side * 0.22)], 0.027, 0.012, 5, 0.15, "stone")
			limb([Vector3(-0.17, 0.23, side * 0.13), Vector3(0.0, 0.36, side * 0.15)], 0.019, 0.009, 4, 0.15, "stone"))

## A ring stone that fell on its side and sank: solid stone, its broad end to -x, moss only along its foot.
func stone_fallen(seed: int) -> void:
	rnd.seed = seed
	var rings := []
	for part in [[-1.15, 0.3, 0.4], [-0.95, 0.47, 0.5], [-0.2, 0.44, 0.47], [0.55, 0.38, 0.4], [1.0, 0.27, 0.3], [1.2, 0.1, 0.15]]:
		var band := []
		for k in 7:
			var a: float = [-0.35, 0.25, 0.85, 1.55, 2.25, 2.9, 3.5][k]
			band.append(Vector3(part[0] + rnd.randf_range(-0.05, 0.05), maxf(sin(a), -0.3) * part[1] + 0.02, cos(a) * part[2]) + Vector3(0, rnd.randf_range(-0.02, 0.02), rnd.randf_range(-0.02, 0.02)))
		rings.append(band)
	for i in 5:
		for k in 6:
			var q := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var dim: float = [0.45, 0.25, 0.05, 0.0, 0.1, 0.3][k] + rnd.randf_range(-0.05, 0.08)
			var mid := Vector3((q[0].x + q[2].x) * 0.5, 0, 0)
			facet(q[0], q[1], q[2], "stone", mid, dim)
			facet(q[0], q[2], q[3], "stone", mid, dim)
	for e in [0, 5]:
		for k in 5:
			facet(rings[e][0], rings[e][k + 1], rings[e][k + 2] if k < 5 else rings[e][6], "stone", Vector3.ZERO, 0.45)
	for i in 7:
		at_place(Transform3D(Basis(Vector3.UP, i * 1.9), Vector3(-1.0 + i * 0.32, 0, 0.46 - 0.03 * i)), func(): prism([[-0.05, 0.16], [0.05, 0.12], [0.08, 0.05]], 6, 0.6, Vector2.ONE, "moss"))


# ---------------------------------------------------------------- the old road

## Branches a flood left across the shallows: two long limbs that lie along +x, thinner ones caught on them.
func driftwood(seed: int) -> void:
	rnd.seed = seed
	limb([Vector3(-1.3, 0.02, -0.1), Vector3(-0.4, 0.2, 0.05), Vector3(0.5, 0.18, 0.0), Vector3(1.35, 0.04, 0.2)], 0.15, 0.08, 7, 0.1)
	limb([Vector3(-0.9, 0.05, 0.45), Vector3(0.1, 0.26, 0.1), Vector3(0.95, 0.36, -0.4)], 0.1, 0.05, 6, 0.05)
	limb([Vector3(-0.4, 0.2, 0.05), Vector3(-0.65, 0.55, -0.2), Vector3(-0.55, 0.85, -0.25)], 0.06, 0.025, 5, 0.1)
	limb([Vector3(0.5, 0.18, 0.0), Vector3(0.75, 0.5, 0.15), Vector3(1.05, 0.62, 0.1)], 0.055, 0.02, 5, 0.1)
	for i in 12:
		var x := rnd.randf_range(-1.0, 1.0)
		var a := rnd.randf_range(-0.7, 0.7) + (PI if i % 2 else 0.0)
		var from := Vector3(x, rnd.randf_range(0.05, 0.25), rnd.randf_range(-0.35, 0.0))
		limb([from, from + ring(a) * 0.4 + Vector3.UP * rnd.randf_range(0.0, 0.14), from + ring(a + 0.2) * 0.8 + Vector3.UP * rnd.randf_range(-0.1, 0.18)], 0.028, 0.01, 4, rnd.randf_range(0.1, 0.4))


## Broken mussel shells and two fish spines on the mud. Flat.
func shells(seed: int) -> void:
	rnd.seed = seed
	bare = true
	for i in 26:
		var at := ring(i * 2.39996) * sqrt(rnd.randf()) * 0.6 * Vector3(1.2, 1, 0.8) + Vector3.UP * 0.02
		var turn := Basis(Vector3.UP, rnd.randf() * TAU) * Basis(Vector3.RIGHT, rnd.randf_range(-0.5, 0.5))
		var long := rnd.randf_range(0.07, 0.13)
		var region := "petal_b" if i % 3 == 0 else "stone"
		var rim := []
		for k in 7:
			var a := TAU * k / 7
			rim.append(at + turn * Vector3(cos(a) * long, 0.0, sin(a) * long * 0.5))
		for k in 7:
			facet(at + turn * Vector3(-long * 0.4, long * (-0.2 if region == "petal_b" else 0.45), 0), rim[k], rim[(k + 1) % 7], region, at + Vector3.DOWN, 0.1 if k < 4 else 0.35)
	for fish in [[Vector3(-0.35, 0.05, 0.42), 0.3], [Vector3(0.45, 0.05, -0.38), -0.7]]:
		at_place(Transform3D(Basis(Vector3.UP, fish[1]), fish[0]), func():
			limb([Vector3(-0.3, 0, 0), Vector3(0, 0.02, 0.02), Vector3(0.28, 0, 0)], 0.018, 0.01, 4, 0.0, "stone")
			block(Vector3(-0.36, 0.01, 0), Vector3(0.14, 0.07, 0.1), Basis.IDENTITY, "stone", 0.05, 0.02)
			for k in 7:
				var x := -0.22 + k * 0.065
				var far := 0.12 - 0.012 * k
				limb([Vector3(x, 0.01, 0), Vector3(x + 0.04, 0.0, far)], 0.01, 0.005, 3, 0.1, "stone")
				limb([Vector3(x, 0.01, 0), Vector3(x + 0.04, 0.03, -far)], 0.01, 0.005, 3, 0.1, "stone")
			for q in [-1.0, 1.0]:
				limb([Vector3(0.27, 0, 0), Vector3(0.4, 0, q * 0.08)], 0.012, 0.004, 3, 0.1, "stone"))


## A horse trough cut from blocks, one end cracked away, old rain in the rest. It lies along x.
func trough(seed: int) -> void:
	rnd.seed = seed
	for i in 4:
		var x := -0.68 + i * 0.45
		for side in [-1.0, 1.0]:
			if i == 3 and side > 0:
				continue
			block(Vector3(x, 0.3, side * 0.3), Vector3(0.445, 0.5 if i < 3 else 0.36, 0.13), Basis.IDENTITY, "stone", -1.0 if i == 1 else 0.05 * i, 0.03)
		block(Vector3(x, 0.09, 0), Vector3(0.445, 0.18, 0.5), Basis.IDENTITY, "stone", 0.35)
	block(Vector3(-0.87, 0.3, 0), Vector3(0.13, 0.5, 0.7), Basis.IDENTITY, "stone", 0.05, 0.03)
	block(Vector3(0.95, 0.12, 0.45), Vector3(0.42, 0.3, 0.14), Basis(Vector3(1, 0.3, 0).normalized(), 1.2), "stone", 0.0, 0.04)
	# Leaves and earth in the bottom.
	block(Vector3(-0.2, 0.24, 0), Vector3(1.15, 0.12, 0.46), Basis.IDENTITY, "moss", 0.5, 0.03)
	for i in 6:
		blade(Vector3(-0.6 + i * 0.17, 0.28, rnd.randf_range(-0.15, 0.15)), i * 2.4, rnd.randf_range(0.16, 0.3), 0.1, 0.04)


## A squat stone post with an iron ring on its south face.
func ring_post(seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.3, 0), Vector3(0.27, 0.72, 0.27), Basis(Vector3.BACK, 0.05), "stone", -1.0, 0.03)
	block(Vector3(-0.04, 0.78, 0), Vector3(0.24, 0.28, 0.24), Basis(Vector3.BACK, 0.05), "stone", 0.0, 0.05)
	block(Vector3(-0.03, 0.72, 0.13), Vector3(0.05, 0.05, 0.05), Basis.IDENTITY, "petal_b", 0.0, 0.0)
	var pts := []
	for k in 9:
		var a := TAU * k / 8 + PI / 2
		pts.append(Vector3(-0.03 + cos(a) * 0.08, 0.635 + sin(a) * 0.08, 0.165))
	limb(pts, 0.014, 0.014, 4, 0.0, "petal_b")


## Paving that a root pushed up: slabs that lean away from the middle.
func slabs_lifted(seed: int) -> void:
	rnd.seed = seed
	for i in 7:
		var a := TAU * i / 7 + rnd.randf_range(-0.2, 0.2)
		var out := ring(a)
		var tilt := rnd.randf_range(0.18, 0.42)
		block(out * rnd.randf_range(0.45, 0.62) + Vector3.UP * 0.06, Vector3(0.44, 0.09, 0.44), Basis(out.cross(Vector3.UP), -tilt) * Basis(Vector3.UP, -a), "moss" if i % 3 == 0 else "stone", 0.35, 0.03)


## A slim birch that leans a little: a white stem that forks high, small light sprays that let the sky through.
func birch(height: float, seed: int) -> void:
	rnd.seed = seed
	var size := height / 4.0
	var lean := ring(rnd.randf() * TAU) * 0.35 * size
	var stem := func(t: float) -> Vector3: return lean * t * t + Vector3.UP * height * 0.95 * t
	var thick := func(t: float) -> float: return lerpf(0.075 * size + 0.02, 0.015, t)
	limb([Vector3.DOWN * 0.1, stem.call(0.2), stem.call(0.45), stem.call(0.7), stem.call(1.0)], thick.call(0.0), 0.015, 6, 0.0)
	# Dark bars across the bark, thickest at the foot.
	for i in 13:
		var t := 0.02 + 0.045 * i
		var a := i * 2.39996
		var r: float = thick.call(t)
		block(stem.call(t) + ring(a) * r * 0.72, Vector3(r * 1.1, 0.03 + (0.07 if i < 3 else 0.0), r * 0.75), Basis(Vector3.UP, -a + PI / 2), "bark", 0.95, 0.005)
	# Thin branches that rise and then droop, each with a small spray at its end.
	var shelves := []
	var sprays := 15
	for i in sprays:
		var t := 0.36 + 0.6 * i / (sprays - 1.0)
		var a := i * 2.39996 + seed
		var far := (0.34 + 0.5 * sin(PI * clampf((t - 0.25) / 0.85, 0.0, 1.0))) * size * rnd.randf_range(0.8, 1.15)
		var from: Vector3 = stem.call(t - 0.1)
		var to: Vector3 = stem.call(t) + ring(a) * far + Vector3.UP * 0.05 * size
		limb([from, from.lerp(to, 0.55) + Vector3.UP * 0.16 * size, to], 0.02 * size + 0.004, 0.007, 4, 0.6)
		shelves.append([to, rnd.randf_range(0.17, 0.27) * size, ring(a) * 1.1])
	shelves.append([stem.call(1.0) + Vector3.UP * 0.06 * size, 0.16 * size, Vector3.ZERO])
	oak_crown(shelves, 0.27 * sqrt(size))


## Cut wood that nobody burned: rows of logs along x between two stakes. The front has rolled out and the bark hangs loose.
func log_pile(seed: int) -> void:
	rnd.seed = seed
	var spots := [[-0.42, 0.14, 0.16], [-0.1, 0.15, 0.17], [0.23, 0.14, 0.15], [-0.27, 0.41, 0.15], [0.07, 0.42, 0.16], [-0.12, 0.67, 0.14], [0.62, 0.11, 0.15], [0.98, 0.09, 0.13]]
	for i in spots.size():
		var z: float = spots[i][0]
		var y: float = spots[i][1]
		var r: float = spots[i][2]
		var slip := rnd.randf_range(-0.12, 0.12)
		var turn: float = 0.0 if i < 6 else [0.18, -0.35][i - 6]
		var d := Vector3(cos(turn), 0, sin(turn)) * 0.78
		var mid := Vector3(slip, y, z)
		limb([mid - d, mid + Vector3.DOWN * (0.02 if i % 2 else 0.0), mid + d], r, r * 0.92, 8, rnd.randf_range(0.0, 0.3))
		for e in [-1.0, 1.0]:
			cap(mid + d * e * 1.005, d * e, r * 0.86, 8, 0.0, "cap")
	for x in [-0.6, 0.6]:
		limb([Vector3(x, -0.1, -0.64), Vector3(x + 0.03, 0.95 if x < 0 else 0.6, -0.68)], 0.045, 0.04, 5, 0.2)
	for i in 5:
		fungus(Vector3(-0.55 + i * 0.26, 0.2 + 0.1 * (i % 2), 0.36), 0.1 - 0.008 * i)
	for i in 5:
		at_place(Transform3D(Basis(Vector3.UP, i * 2.1), Vector3(-0.6 + i * 0.3, 0.55 + 0.2 * (1 if i == 2 else 0) - 0.02 * i, 0.0 - 0.1 * (i % 2))), func(): prism([[-0.08, 0.2], [0.0, 0.17], [0.04, 0.08]], 6, 0.3, Vector2.ONE, "moss"))


## Where a boar rolls: a long bowl of wet mud in a torn rim, a little water in its middle, clods thrown out. Flat enough to walk over.
func wallow(seed: int) -> void:
	rnd.seed = seed
	var count := 26
	var edge := []
	var fray := []
	for s in count:
		var a := TAU * s / count
		edge.append(ring(a) * (0.82 + 0.12 * sin(a * 2.0 + 0.6) + 0.07 * sin(a * 5.0)) * Vector3(1.35, 1, 0.85))
		fray.append(rnd.randf_range(-1.0, 1.0))
	for part in [[1.32, 0.12, 0.012, "stone", 0.0], [1.1, 0.08, 0.018, "stone", 0.3], [0.9, 0.05, 0.023, "stone", 0.6], [0.7, 0.05, 0.027, "stone", 0.85], [0.56, 0.07, 0.031, "petal_b", 0.5], [0.42, 0.08, 0.034, "petal_b", 0.34], [0.17, 0.09, 0.037, "petal_b", 0.2]]:
		var lift: Vector3 = Vector3.UP * part[2]
		for s in count:
			var t := (s + 1) % count
			var p := [lift, edge[s] * (part[0] + part[1] * fray[s]) + lift, edge[t] * (part[0] + part[1] * fray[t]) + lift]
			if part[3] == "petal_b":
				tri(p, [Vector3.UP, Vector3.UP, Vector3.UP], "petal_b", [Vector2(4, 4), Vector2(4, 4), Vector2(4, 4)], [part[4], part[4], part[4]])
			else:
				facet(p[0], p[1], p[2], part[3], Vector3.DOWN, part[4])
	# The pressed-up rim, higher on the north side.
	for i in 24:
		var e: Vector3 = edge[(i * 11) % count] * rnd.randf_range(1.02, 1.26)
		clod(e, rnd.randf_range(0.1, 0.2) * (1.25 if e.z < 0 else 0.8), i % 5 == 0)


## A lump of turned earth, or a turf that lies with its grass on one side.
func clod(at: Vector3, size: float, turf: bool) -> void:
	at_place(Transform3D(Basis(ring(rnd.randf() * TAU), rnd.randf_range(-0.4, 0.4)) * Basis(Vector3.UP, rnd.randf() * TAU), at), func():
		prism([[-0.06, size], [size * 0.3, size * 0.8], [size * 0.55, size * 0.35]], 5, 0.35, Vector2(1.0, 0.75), "stone")
		if turf:
			for k in 5:
				blade(ring(k * 1.3) * size * 0.4 + Vector3.UP * size * 0.4, k * 1.3, size * 1.1, size * 0.7, 0.035))


## Turf a boar's snout has rolled up: a bare scrape with the sod heaped along its far side.
func turf_dug(count: int, reach: float, seed: int) -> void:
	rnd.seed = seed
	var n := 14
	var rim := []
	for s in n:
		var a := TAU * s / n
		rim.append(ring(a) * reach * rnd.randf_range(0.72, 1.05) * Vector3(1.2, 1, 0.7) + Vector3.UP * 0.014)
	for s in n:
		facet(Vector3.UP * 0.014, rim[s], rim[(s + 1) % n], "stone", Vector3.DOWN, 0.15)
		facet(Vector3.UP * 0.02, rim[s] * 0.62, rim[(s + 1) % n] * 0.62, "stone", Vector3.DOWN, 0.55)
	for i in count:
		var a := PI + PI * (i + 0.5) / count
		clod(ring(a) * reach * Vector3(1.15, 1, 0.75) * rnd.randf_range(0.85, 1.1), rnd.randf_range(0.12, 0.2), i % 2 == 0)
	for i in count:
		clod(ring(rnd.randf() * TAU) * reach * rnd.randf_range(0.2, 1.3), rnd.randf_range(0.04, 0.08), false)


## Two wheel tracks 4 m long, worn into road or paving. Broken in places, so no edge runs dead straight. Flat.
func ruts(seed: int, wide_by := 1.0) -> void:
	rnd.seed = seed
	for side in [-1.0, 1.0]:
		var parts := 20
		for layer in [[0.17, 0.006, 0.0], [0.1, 0.01, 0.22]]:
			var line := []
			for i in parts + 1:
				var x := -2.0 + 4.0 * i / parts
				var worn := clampf(sin(PI * i / parts) * 1.6 - 0.35 + 0.45 * sin(x * 3.7 + seed * side), 0.0, 1.0)
				var wide: float = layer[0] * wide_by * worn * rnd.randf_range(0.65, 1.2)
				var z: float = side * 0.62 + 0.05 * sin(x * 1.4 + seed) + rnd.randf_range(-0.02, 0.02)
				line.append([Vector3(x, layer[1], z - wide), Vector3(x, layer[1], z + wide)])
			for i in parts:
				var dim: float = layer[2] + rnd.randf_range(0.0, 0.1)
				facet(line[i][0], line[i][1], line[i + 1][1], "stone", Vector3.DOWN * 9, dim)
				facet(line[i][0], line[i + 1][1], line[i + 1][0], "stone", Vector3.DOWN * 9, dim)


# ---------------------------------------------------------------- the beast den

## Ground that paws have worn bare: narrow at the mouth, where z is -1.2, and wide where it runs out on the grass. Flat.
func den_apron(seed: int) -> void:
	rnd.seed = seed
	var n := 34
	var edge := []
	for s in n:
		var a := TAU * s / n
		var p := Vector3(cos(a) * lerpf(1.35, 2.7, (sin(a) + 1.0) * 0.5), 0, sin(a) * (1.75 if sin(a) > 0 else 1.2))
		edge.append(p * (1.0 + 0.12 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 7.0) + rnd.randf_range(-0.12, 0.12)))
	for part in [[1.0, 0.012, 0.0], [0.82, 0.017, 0.16], [0.55, 0.022, 0.3]]:
		var lift: Vector3 = Vector3.UP * part[1] + Vector3(0, 0, -0.5 * (1.0 - part[0]))
		for s in n:
			var t := (s + 1) % n
			facet(lift, edge[s] * part[0] * rnd.randf_range(0.94, 1.04) + lift, edge[t] * part[0] + lift, "stone", Vector3.DOWN * 9, part[2] + rnd.randf_range(0.0, 0.07))
	for i in 14:
		clod(edge[(i * 5) % n] * rnd.randf_range(0.75, 1.08), rnd.randf_range(0.04, 0.09), i % 4 == 0)


## The mark of something heavy that was pulled along: three furrows of uneven length, 4 m long. Flat.
func den_drag(seed: int) -> void:
	rnd.seed = seed
	for lane in [[-0.17, 0.05, 0.75, 0.42], [0.02, 0.085, 1.0, 0.3], [0.2, 0.04, 0.6, 0.45]]:
		var line := []
		for i in 33:
			var x := -2.0 + 4.0 * i / 32
			var wide: float = lane[1] * clampf((1.0 - absf(x + 0.3 * lane[0]) / (2.0 * lane[2])) * 5.0, 0.0, 1.0) * rnd.randf_range(0.8, 1.15)
			var z: float = lane[0] + 0.14 * sin(x * 1.3) + 0.03 * sin(x * 5.0 + lane[0] * 9.0)
			line.append([Vector3(x, 0.01, z - wide), Vector3(x, 0.01, z + wide)])
		for i in 32:
			facet(line[i][0], line[i][1], line[i + 1][1], "stone", Vector3.DOWN * 9, lane[3])
			facet(line[i][0], line[i + 1][1], line[i + 1][0], "stone", Vector3.DOWN * 9, lane[3])


## Dry grass and hair, turned round and pressed down into a ring by the body that sleeps in it. 1.7 m long.
func den_bed(seed: int) -> void:
	rnd.seed = seed
	for s in 18:
		facet(Vector3.UP * 0.02, ring(TAU * s / 18) * Vector3(0.8, 1, 0.55) + Vector3.UP * 0.02, ring(TAU * (s + 1) / 18) * Vector3(0.8, 1, 0.55) + Vector3.UP * 0.02, "stone", Vector3.DOWN * 9, 0.6)
	for i in 210:
		var a := rnd.randf() * TAU
		var out := rnd.randf_range(0.55, 1.0)
		var at := ring(a) * Vector3(0.85, 0, 0.6) * out + Vector3.UP * (0.02 + 0.14 * sin(PI * (out - 0.45) / 0.6))
		var turn := a + PI * 0.5 + rnd.randf_range(-0.5, 0.5)
		stalk(at, ring(turn) * rnd.randf_range(0.16, 0.32) + Vector3.UP * rnd.randf_range(-0.03, 0.07), 0.017, "blade", rnd.randf_range(0.0, 0.45))
	for i in 9: fur(ring(i * 2.4) * Vector3(0.6, 0, 0.4) * rnd.randf_range(0.4, 1.0) + Vector3.UP * 0.05, 0.1)


## One flat straw from a point along a way.
func stalk(from: Vector3, way: Vector3, wide: float, region: String, dim: float) -> void:
	var across := way.cross(Vector3.UP).normalized() * wide
	facet(from - across, from + across, from + way, region, from + Vector3.DOWN * 3, dim)


## A tuft of shed hair: strands that lie roughly one way and curl up at one end.
func fur(at: Vector3, size: float) -> void:
	var a := rnd.randf() * TAU
	for k in 12:
		var from := at + Vector3(rnd.randf_range(-0.4, 0.4), rnd.randf_range(-0.1, 0.25), rnd.randf_range(-0.4, 0.4)) * size
		stalk(from, ring(a + rnd.randf_range(-0.6, 0.6)) * size * rnd.randf_range(0.6, 1.0) + Vector3.UP * size * rnd.randf_range(-0.1, 0.45), size * 0.17, "petal_a", 0.14 * (k % 5))


## A dead trunk broken off at 2.5 m, with the wolf's claws in it, higher than a boy reaches: two sets of four long tears down to the pale wood.
func den_snag(seed: int) -> void:
	rnd.seed = seed
	var sides := 11
	var rings := []
	for part in [[-0.1, 0.4], [0.1, 0.33], [0.55, 0.28], [1.3, 0.27], [2.02, 0.25]]:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var tall: float = part[0] + ([0.0, 0.2, 0.12, 0.02, 0.1, 0.22, 0.02, -0.1, 0.1, 0.18, -0.05][s] if part[0] > 2.0 else 0.0)
			line.append(ring(a) * part[1] * (1.0 + 0.09 * sin(a * 3.0)) + Vector3(0.05 * part[0], tall, 0))
		rings.append(line)
	for k in 4:
		for s in sides:
			var t := (s + 1) % sides
			var region := "moss" if s in [7, 8] and k < 3 else "bark"
			var dim := 0.2 + 0.14 * (s % 2)
			facet(rings[k][s], rings[k][t], rings[k + 1][t], region, Vector3(0, 0.5, 0), dim)
			facet(rings[k][s], rings[k + 1][t], rings[k + 1][s], region, Vector3(0, 0.5, 0), dim)
	for s in sides: facet(rings[4][s], rings[4][(s + 1) % sides], Vector3(0.1, 1.85, 0), "petal_b", Vector3(0.1, 0.2, 0), 0.35)
	for a in [0.5, 2.0, 3.4, 5.1]:
		limb([ring(a) * 0.22 + Vector3.UP * 0.14, ring(a) * 0.5 + Vector3.UP * 0.02, ring(a + 0.2) * 0.8 + Vector3.DOWN * 0.07], 0.1, 0.04, 5, 0.35)
	limb([Vector3(-0.2, 1.15, 0), Vector3(-0.5, 1.3, 0.06), Vector3(-0.66, 1.52, 0.02)], 0.055, 0.03, 5, 0.3)
	# The tears, on the side that the road and the camera see. They start thin, open and run out, with bark left between them.
	for set in [[1.0, 2.0, 0.72], [1.9, 1.5, 0.55]]:
		for k in 4:
			var last := []
			for i in 7:
				var t := i / 6.0
				var y: float = set[1] - set[2] * t - 0.07 * absf(k - 1.3)
				var out := lerpf(0.33, 0.28, clampf((y - 0.1) / 0.45, 0.0, 1.0)) + 0.025
				var here: float = set[0] + 0.26 * (k - 1.5) + 0.3 * t
				var wide := 0.075 * sin(PI * clampf(t * 0.92 + 0.06, 0.0, 1.0))
				var pair := [ring(here - wide) * out + Vector3(0.05 * y, y, 0), ring(here + wide) * out + Vector3(0.05 * y, y, 0)]
				if i > 0:
					facet(last[0], last[1], pair[1], "petal_b", Vector3(0, y, 0), 0.05)
					facet(last[0], pair[1], pair[0], "petal_b", Vector3(0, y, 0), 0.05)
				last = pair
	for i in 11:
		var at := ring(rnd.randf_range(0.7, 2.4)) * rnd.randf_range(0.5, 1.0) + Vector3.UP * 0.02
		at_place(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU) * Basis(Vector3.RIGHT, rnd.randf_range(-0.3, 0.3)), at), func(): block(Vector3.ZERO, Vector3(rnd.randf_range(0.12, 0.26), 0.025, 0.06), Basis.IDENTITY, "bark" if i % 3 else "petal_b", 0.15, 0.01))


func den_bramble(seed: int) -> void:
	bramble(11, 0.9, seed)
	for i in 6:
		var a := 0.5 + i * 0.42
		fur(ring(a) * rnd.randf_range(0.42, 0.68) + Vector3.UP * rnd.randf_range(0.3, 0.5), 0.11)


## One thick root that comes over the den's arch and down its west side, with a few thinner ones that part from it. The east
## half of the mouth stays clear. Same origin as den_mouth.
func den_roots(seed: int) -> void:
	rnd.seed = seed
	limb([Vector3(-0.15, 2.3, -0.7), Vector3(-0.55, 2.5, -0.15), Vector3(-0.98, 2.46, 0.36), Vector3(-1.32, 2.1, 0.74), Vector3(-1.5, 1.6, 0.92), Vector3(-1.42, 1.05, 1.04), Vector3(-1.66, 0.5, 1.12), Vector3(-1.95, 0.08, 1.3)], 0.12, 0.045, 7, 0.08)
	limb([Vector3(-0.55, 2.5, -0.1), Vector3(-0.42, 2.5, 0.35), Vector3(-0.62, 2.2, 0.72), Vector3(-0.86, 1.82, 0.84), Vector3(-0.74, 1.42, 0.86), Vector3(-0.9, 1.02, 0.84), Vector3(-0.84, 0.74, 0.86)], 0.06, 0.016, 6, 0.12)
	limb([Vector3(-0.86, 1.82, 0.84), Vector3(-1.04, 1.5, 0.88), Vector3(-0.98, 1.22, 0.86)], 0.026, 0.01, 5, 0.2)
	limb([Vector3(-0.74, 1.42, 0.86), Vector3(-0.52, 1.18, 0.9), Vector3(-0.56, 0.98, 0.9)], 0.024, 0.008, 5, 0.2)
	# One that lies along the arch and only drops at its end, and a stub.
	limb([Vector3(-0.42, 2.5, 0.2), Vector3(0.1, 2.53, 0.28), Vector3(0.62, 2.48, 0.3), Vector3(1.05, 2.36, 0.42), Vector3(1.3, 2.12, 0.6)], 0.05, 0.02, 6, 0.15)
	limb([Vector3(0.05, 2.52, 0.28), Vector3(-0.05, 2.3, 0.62), Vector3(-0.16, 2.02, 0.74), Vector3(-0.1, 1.84, 0.76)], 0.028, 0.009, 5, 0.18)


# ---------------------------------------------------------------- the old road, second pass

## Broken roof tiles in a heap 1.3 m wide: few, thick, each with its flat faces to be seen.
func tile_heap(seed: int) -> void:
	rnd.seed = seed
	bare = true
	for i in 15:
		var r := 0.62 * sqrt(i / 14.0)
		var a := i * 2.39996
		var at := ring(a) * r * Vector3(1.0, 0, 0.7) + Vector3.UP * (0.05 + 0.2 * (1.0 - r / 0.62))
		var turn := Basis(ring(a + PI * 0.5), -0.2 - 0.3 * rnd.randf()) * Basis(Vector3.UP, rnd.randf() * TAU)
		block(at, Vector3(rnd.randf_range(0.22, 0.36), 0.065, rnd.randf_range(0.18, 0.26)), turn, "stone", rnd.randf_range(0.0, 0.4), 0.012)
	bare = false


## White water that lies flat round a stone 0.37 m in radius: a few uneven scraps where the stream meets it (north) and two
## thin streaks down the stream.
func foam_ring(seed: int) -> void:
	rnd.seed = seed
	# Scraps along the stone, each a bent sliver that swells in its middle: where it starts, how far it reaches, how thick, how far off.
	for part in [[-2.5, 1.05, 0.042, 0.42], [-1.1, 0.38, 0.026, 0.43], [-1.75, 0.5, 0.018, 0.53]]:
		for k in 7:
			var row := []
			for e in 2:
				var t := (k + e) / 7.0
				var a: float = part[0] + part[1] * t
				var half: float = part[2] * sin(PI * clampf(t, 0.03, 0.97))
				var mid: float = part[3] + 0.012 * sin(t * 9.0 + part[0])
				row.append([ring(a) * (mid - half), ring(a) * (mid + half)])
			_flat([row[0][0], row[0][1], row[1][1], row[1][0]], 0.0, 0.4 if part[3] < 0.5 else 0.6)
	# The streaks: where each starts, how long, how thick.
	for part in [[0.34, 0.2, 0.62, 0.016], [-0.2, 0.42, 0.34, 0.012]]:
		var a := Vector3(part[0], 0, part[1])
		var b := a + Vector3(-part[0] * 0.35, 0, part[2])
		var mid := (a + b) * 0.5 + Vector3(part[0] * 0.08, 0, 0)
		_flat([a, mid + Vector3(part[3], 0, 0), b, mid - Vector3(part[3], 0, 0)], 0.0, 0.55)


func _flat(p: Array, lift: float, dim: float) -> void:
	for k in [[0, 1, 2], [0, 2, 3]]:
		tri([p[k[0]] + Vector3.UP * lift, p[k[1]] + Vector3.UP * lift, p[k[2]] + Vector3.UP * lift], [Vector3.UP, Vector3.UP, Vector3.UP], "petal_a", [Vector2(4, 1), Vector2(5, 4), Vector2(4, 7)], [dim, dim, dim])


## A farm cart left where it broke: grey boards, the near wheel (z +) still on, the far side down on the ground, the other wheel
## in the grass and the shafts on the ground in front (x -).
func cart(seed: int) -> void:
	rnd.seed = seed
	var lean := Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.26)
	var up := Vector3(0, 0.52, 0)
	for i in 6:
		if i == 4: continue
		var long := 1.75 - (0.5 if i == 2 else 0.0)
		board(up + lean * Vector3((long - 1.75) * 0.5, 0, (i - 2.5) * 0.17), Vector3(long, 0.045, 0.15), lean, rnd.randf_range(0.0, 0.3))
	for x in [-0.6, 0.0, 0.62]: board(up + lean * Vector3(x, -0.06, 0), Vector3(0.09, 0.07, 1.02), lean, 0.5)
	for side in [-1.0, 1.0]:
		for x in [-0.84, 0.0, 0.84]: board(up + lean * Vector3(x, 0.19, side * 0.52), Vector3(0.07, 0.42, 0.06), lean, 0.3)
		board(up + lean * Vector3(0, 0.12, side * 0.55), Vector3(1.78, 0.14, 0.035), lean, 0.08)
		if side < 0: board(up + lean * Vector3(0.1, 0.32, side * 0.55), Vector3(1.5, 0.14, 0.035), lean, 0.0)
		board(up + lean * Vector3(-1.45, -0.1, side * 0.34), Vector3(1.35, 0.075, 0.075), lean, 0.15)
	board(up + lean * Vector3(0.87, 0.16, -0.1), Vector3(0.035, 0.26, 0.75), lean, 0.15)
	cart_wheel(up + lean * Vector3(0.12, -0.02, 0.74), lean * Basis(Vector3.RIGHT, 0.1), 0.56)
	limb([up + lean * Vector3(0.12, -0.08, -0.6), up + lean * Vector3(0.12, -0.04, 0.84)], 0.04, 0.04, 6, 0.4)
	cart_wheel(Vector3(1.55, 0.08, 0.5), Basis(Vector3.RIGHT, -PI / 2 + 0.12), 0.54)


## A piece of wood whose grain runs along its longest side.
func board(at: Vector3, size: Vector3, turn: Basis, shade: float) -> void:
	var axis := size.max_axis_index()
	var long := Vector3.ZERO
	long[axis] = size[axis] * 0.5
	var rest := [0, 1, 2].filter(func(i): return i != axis)
	var thin: int = rest[0] if size[rest[0]] < size[rest[1]] else rest[1]
	var wide: int = rest[1] if thin == rest[0] else rest[0]
	var n := Vector3.ZERO
	n[thin] = 1.0
	var a := at + turn * -long
	var b := at + turn * long
	timber(a, b, turn * n, size[wide], size[thin], shade)


## plank(), with its flat side turned to a chosen way.
func timber(a: Vector3, b: Vector3, up: Vector3, wide: float, thick: float, shade: float) -> void:
	var side := (b - a).normalized().cross(up).normalized()
	var u0 := rnd.randf_range(0.0, 40.0)
	var ends := []
	for at: Vector3 in [a, b]:
		var s := side * (wide * 0.5 - rnd.randf_range(0.0, 0.008))
		var u := up * thick * 0.5
		ends.append([at - s - u, at + s - u, at + s + u, at - s + u])
	var long := minf(a.distance_to(b) * PPM, REGIONS["bark"].size.y - 1.0)
	for f in 4:
		var g := (f + 1) % 4
		var w := (wide if f % 2 == 0 else thick) * PPM
		var n: Vector3 = [-up, side, up, -side][f]
		var q := [ends[0][f], ends[0][g], ends[1][g], ends[1][f]]
		var t := [Vector2(u0, 0), Vector2(u0 + w, 0), Vector2(u0 + w, long), Vector2(u0, long)]
		for k in [[0, 1, 2], [0, 2, 3]]:
			tri(k.map(func(j): return q[j]), [n, n, n], "bark", k.map(func(j): return t[j]), [shade, shade, shade])
	for e in 2:
		var c: Array = ends[e]
		facet(c[0], c[1], c[2], "bark", (a + b) * 0.5, 0.35)
		facet(c[0], c[2], c[3], "bark", (a + b) * 0.5, 0.35)


## A spoked wheel in the plane of x and y.
func cart_wheel(at: Vector3, turn: Basis, radius: float) -> void:
	for i in 14:
		var spin := turn * Basis(Vector3.BACK, TAU * i / 14)
		board(at + spin * Vector3(radius, 0, 0), Vector3(0.085, radius * 0.47, 0.075), spin, 0.05 + 0.12 * (i % 2))
	for i in 8:
		if i == 5: continue
		var spin := turn * Basis(Vector3.BACK, TAU * (i + 0.5) / 8)
		board(at + spin * Vector3(radius * 0.5, 0, 0), Vector3(radius * 0.92, 0.05, 0.045), spin, 0.12)
	at_place(Transform3D(turn * Basis(Vector3.RIGHT, PI / 2), at), func(): prism([[-0.1, 0.09], [0.0, 0.11], [0.12, 0.075]], 8, 0.0, Vector2.ONE, "bark"))


# ---------------------------------------------------------------- the graveyard

## A very old yew: a thick trunk that has split down its south side and twisted, three low boughs, and dark, ragged leaves
## that leave the trunk open to the camera (+z).
func yew(seed: int) -> void:
	rnd.seed = seed
	# The strands of the trunk, each turned a little round the others. None stands in the split at +z.
	limb([Vector3(0, -0.1, -0.05), Vector3(0, 0.9, -0.05), Vector3(0, 1.7, 0)], 0.34, 0.26, 7, 1.0)
	for i in 8:
		var a := PI * 0.5 + 0.74 + (TAU - 1.48) * i / 7.0
		var thick := 0.17 if i in [0, 7] else 0.24 if i % 3 else 0.29
		limb([ring(a) * 0.78 + Vector3.DOWN * 0.12, ring(a + 0.05) * 0.5 + Vector3.UP * 0.2, ring(a + 0.2) * 0.38 + Vector3.UP * 0.75, ring(a + 0.4) * 0.36 + Vector3.UP * 1.3, ring(a + 0.55) * 0.42 + Vector3.UP * 1.85], thick, thick * 0.65, 6, 0.02 + 0.13 * (i % 3))
	# Dead, pale wood on both lips of the split.
	for side: float in [-1.0, 1.0]:
		var a := PI * 0.5 + side * 0.5
		limb([ring(a) * 0.72 + Vector3.DOWN * 0.05, ring(a + 0.05) * 0.56 + Vector3.UP * 0.3, ring(a + 0.2) * 0.46 + Vector3.UP * 0.8, ring(a + 0.38) * 0.42 + Vector3.UP * 1.25], 0.06, 0.02, 5, 0.25, "stone")
	# Boughs: out low to the west and the east, one to the back, then steeper ones for the crown.
	var shelves := []
	for part in [
			[[Vector3(-0.35, 1.3, 0.1), Vector3(-1.0, 1.42, 0.3), Vector3(-1.6, 1.2, 0.42), Vector3(-2.25, 1.3, 0.4)], 0.2],
			[[Vector3(0.35, 1.45, 0.05), Vector3(0.95, 1.75, 0.2), Vector3(1.5, 1.6, 0.35), Vector3(2.0, 1.75, 0.3)], 0.17],
			[[Vector3(-0.2, 1.7, -0.1), Vector3(-0.6, 2.3, -0.1), Vector3(-1.2, 2.55, 0.0)], 0.16],
			[[Vector3(0.1, 1.8, -0.1), Vector3(0.35, 2.4, -0.1), Vector3(0.8, 2.9, -0.2)], 0.16],
			[[Vector3(0.0, 1.8, -0.2), Vector3(-0.1, 2.6, -0.4), Vector3(-0.2, 3.2, -0.5)], 0.14]]:
		limb(part[0], part[1], part[1] * 0.35, 6, 0.08)
	for spot in [
			# The low west bough, the east bough, the back, and the crown in uneven steps.
			[Vector3(-2.3, 1.3, 0.35), 0.5, 0.55], [Vector3(-1.75, 1.55, -0.2), 0.46, 0.4], [Vector3(-2.65, 1.02, 0.6), 0.3, 0.5],
			[Vector3(2.0, 1.75, 0.25), 0.5, 0.5], [Vector3(1.55, 1.5, -0.4), 0.42, 0.3], [Vector3(2.45, 1.42, 0.4), 0.28, 0.5],
			[Vector3(-0.9, 1.7, -1.3), 0.55, 0.3], [Vector3(0.7, 1.6, -1.35), 0.55, 0.3], [Vector3(1.4, 2.35, -0.6), 0.5, 0.3],
			[Vector3(-1.35, 2.55, 0.0), 0.56, 0.4], [Vector3(-0.55, 2.8, 0.3), 0.42, 0.3], [Vector3(0.85, 2.95, -0.05), 0.55, 0.35],
			[Vector3(0.35, 2.75, 0.45), 0.34, 0.3], [Vector3(-0.2, 3.3, -0.4), 0.55, 0.3], [Vector3(-1.0, 3.15, -0.6), 0.4, 0.4], [Vector3(0.55, 3.55, -0.75), 0.34, 0.4]]:
		var at: Vector3 = spot[0]
		shelves.append([at + Vector3.DOWN * 0.12, spot[1] * 1.06, Vector3(at.x, 0, at.z).normalized() * spot[2]])
	oak_crown(shelves, 0.42)


## A square gate pier. whole: with its cap. Without, the top courses have fallen and lie at its foot.
func gate_pier(whole: bool, seed: int) -> void:
	rnd.seed = seed
	block(Vector3(0, 0.1, 0), Vector3(0.74, 0.32, 0.74), Basis.IDENTITY, "moss", 0.15, 0.04)
	for k in (4 if whole else 3):
		block(Vector3(0, 0.44 + 0.36 * k, 0), Vector3(0.54, 0.35, 0.54), Basis(Vector3.UP, rnd.randf_range(-0.05, 0.05)), "moss" if k == 1 else "stone", -1.0, 0.035)
	if whole:
		block(Vector3(0, 1.78, 0), Vector3(0.72, 0.13, 0.72), Basis.IDENTITY, "stone", 0.0, 0.03)
		at_place(Transform3D(Basis.IDENTITY, Vector3(0, 1.84, 0)), func(): prism([[0.0, 0.32], [0.26, 0.04]], 4, 0.05, Vector2.ONE, "moss"))
	else:
		block(Vector3(0.62, 0.1, 0.35), Vector3(0.52, 0.34, 0.5), Basis(Vector3(0.4, 0.2, 1).normalized(), 0.35), "moss", 0.1, 0.05)
		block(Vector3(0.2, 0.07, 0.78), Vector3(0.62, 0.13, 0.6), Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, 0.5), "stone", 0.2, 0.05)
	for y in [0.55, 1.2]: block(Vector3(0.29 if whole else -0.29, y, 0), Vector3(0.09, 0.07, 0.07), Basis.IDENTITY, "petal_b", 0.0, 0.0)


## One iron leaf of the gate, flat in the grass and a little bent. 1.5 m wide along x, its spikes to -z.
func gate_leaf(seed: int) -> void:
	rnd.seed = seed
	for z in [0.62, -0.5]: limb([Vector3(-0.75, 0.07, z), Vector3(0.1, 0.09, z + 0.02), Vector3(0.75, 0.05, z)], 0.032, 0.032, 5, 0.0, "petal_b")
	for i in 8:
		if i == 5: continue
		var x := -0.74 + 0.211 * i
		var bent := 0.14 if i == 4 else 0.0
		limb([Vector3(x, 0.08, 0.72), Vector3(x + bent, 0.09, 0.05), Vector3(x, 0.08, -0.62), Vector3(x, 0.08, -0.8)], 0.024, 0.02 if i % 7 else 0.026, 5, 0.1, "petal_b")
		facet(Vector3(x - 0.045, 0.085, -0.78), Vector3(x + 0.045, 0.085, -0.78), Vector3(x, 0.09, -0.95), "petal_b", Vector3.DOWN, 0.0)


## A stone bench, 1.5 m long. One foot has sunk.
func bench(seed: int) -> void:
	rnd.seed = seed
	var lean := Basis(Vector3.BACK, 0.07)
	for x in [-0.52, 0.52]: block(Vector3(x, 0.16 + x * 0.05, 0), Vector3(0.2, 0.44, 0.4), lean, "moss", 0.2, 0.03)
	block(Vector3(0, 0.44, 0), Vector3(1.5, 0.12, 0.5), lean, "moss", 0.0, 0.03)


## Dead leaves the wind has pushed into a corner: deep along z -, thin towards z +. 1.6 m wide.
func leaf_drift(seed: int) -> void:
	rnd.seed = seed
	for i in 110:
		var t := rnd.randf() * rnd.randf()
		var x := rnd.randfn(0.0, 0.42)
		var at := Vector3(x, 0.02 + 0.1 * (1.0 - t) * maxf(0.0, 1.0 - absf(x)) * rnd.randf(), t * 0.9)
		var a := rnd.randf() * TAU
		var size := rnd.randf_range(0.045, 0.085)
		var tip := Vector3.UP * rnd.randf_range(0.0, 0.035)
		var dim := rnd.randf_range(0.0, 0.6)
		facet(at + ring(a) * size, at + ring(a + 1.4) * size * 0.6 + tip, at - ring(a) * size, "petal_a", Vector3.DOWN * 9, dim)
		facet(at + ring(a) * size, at - ring(a + 1.4) * size * 0.6 + tip, at - ring(a) * size, "petal_a", Vector3.DOWN * 9, dim)


## A length of old pasture fence, 1.7 m along x, grey. whole: both posts stand and hold two rails, and the third hangs at one
## end. Else one post is snapped and both rails are down.
func fence_old(whole: bool, seed: int) -> void:
	rnd.seed = seed
	if whole:
		fence_post(Vector3(-0.86, 0, 0), Vector3(0.05, 1.12, -0.03))
		fence_post(Vector3(0.86, 0, 0), Vector3(0.1, 1.04, 0.05))
		fence_rail(Vector3(-1.06, 0.93, 0.05), Vector3(1.14, 0.86, 0.1), 0.0)
		fence_rail(Vector3(-1.0, 0.61, 0.06), Vector3(1.08, 0.57, 0.09), 0.08)
		# The lowest one has come off the right-hand post.
		fence_rail(Vector3(-1.02, 0.33, 0.07), Vector3(0.74, 0.03, 0.42), 0.04)
	else:
		fence_post(Vector3(-0.86, 0, 0), Vector3(-0.2, 0.98, 0.04))
		fence_post(Vector3(0.86, 0, 0), Vector3(0.05, 0.42, 0.02))
		fence_rail(Vector3(-1.2, 0.8, 0.06), Vector3(0.55, 0.04, 0.34), 0.0)
		fence_rail(Vector3(-0.35, 0.035, 0.52), Vector3(1.25, 0.05, 0.3), 0.08)


## A square post, its top split and worn to a slope. No moss.
func fence_post(foot: Vector3, lean: Vector3) -> void:
	var top := foot + lean
	var low := foot - lean.normalized() * 0.12
	timber(low, top, Vector3(0, 0, 1), 0.13, 0.12, 0.12)
	timber(top - lean.normalized() * 0.02 + Vector3(-0.03, 0, 0), top + lean.normalized() * 0.07 + Vector3(-0.03, 0, 0), Vector3(0, 0, 1), 0.055, 0.1, 0.05)


## A sawn rail on the front of the posts, its broad side to the camera.
func fence_rail(a: Vector3, b: Vector3, shade: float) -> void:
	var up := Vector3(0, 0.3, 1) if maxf(a.y, b.y) > 0.1 else Vector3(0, 1, 0.1)
	var along := (b - a).normalized()
	timber(a, b, (up - along * up.dot(along)).normalized(), 0.14, 0.05, shade)
