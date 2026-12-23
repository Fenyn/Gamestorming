extends SceneTree
## Contact sheet of whole casts at the combat camera: gather, travel, impact, clear.
## Args: --cases=a,b --out=<png path> [--bright] [--close]
const DIR: String = "res://scenes/fx/spells/hd/"
## Name: [cast element, bolt, bolt count, impact, on self]
const CASES: Dictionary = {
	"fireball": ["fire", "bolt-fire", 1, "fireball", false], "frostbite": ["frost", "", 0, "frostbite", false],
	"heal": ["vitality", "", 0, "heal", true], "lay-on-hands": ["", "", 0, "lay-on-hands", true],
	"force-barrage": ["force", "bolt-force", 3, "force-shard", false], "elemental-toss": ["earth", "bolt-stone", 1, "stone-hit", false],
	"rage": ["", "", 0, "rage", true], "haste": ["time", "", 0, "haste", true],
	"arcane-boon": ["arcane", "", 0, "arcane-boon", true], "primal-circle": ["primal", "", 0, "primal-circle", false],
	"occult-hex": ["occult", "", 0, "occult-hex", false], "divine-strike": ["divine", "bolt-divine", 1, "divine-strike", false],
	"divine-circle": ["divine", "", 0, "divine-circle", false], "arcane-hex": ["arcane", "", 0, "arcane-hex", false], "occult-circle": ["occult", "", 0, "occult-circle", false],
	"divine-hex": ["divine", "", 0, "divine-hex", false], "primal-hex": ["primal", "", 0, "primal-hex", false],
	"paralyze": ["arcane", "", 0, "paralyze", false], "grasping-vine": ["primal", "", 0, "grasping-vine", false], "cave-fangs": ["earth", "", 0, "cave-fangs", false],
	"resist-energy": ["arcane", "", 0, "resist-energy", true], "invisibility": ["arcane", "", 0, "invisibility", true], "vampiric-feast": ["void", "", 0, "vampiric-feast", false],
	"summon-undead": ["void", "", 0, "summon-undead", false], "unexpected-windfall": ["arcane", "", 0, "unexpected-windfall", false],
	"arcane-circle": ["arcane", "", 0, "arcane-circle", false],
}
const TIMES: Array[float] = [0.05, 0.12, 0.2, 0.3, 0.45, 0.65, 0.9, 1.25, 1.6]
const LEAD: Array[float] = [-0.42, -0.12]
var stage: Node3D
var camera: Camera3D

func option(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="):
			return arg.get_slice("=", 1)
	return fallback

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1600, 900)
	setup()
	var names: PackedStringArray = option("cases", ",".join(CASES.keys())).split(",")
	var close: bool = OS.get_cmdline_user_args().has("--close")
	var tile: Vector2i = Vector2i(430, 400) if not close else Vector2i(300, 320)
	var sheet: Image = Image.create((tile.x + 4) * (TIMES.size() + LEAD.size()), (tile.y + 4) * names.size(), false, Image.FORMAT_RGB8)
	for frame: int in 20:
		await process_frame
	for row: int in names.size():
		await play(names[row], row, sheet, tile)
	sheet.save_png(option("out", ProjectSettings.globalize_path("res://.godot/hd_sheet.png")))
	print("STAGE DONE")
	quit()

func setup() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var bright: bool = OS.get_cmdline_user_args().has("--bright")
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.012, 0.016, 0.016)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.55, 0.6)
	environment.ambient_light_energy = 1.2 if bright else 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.4
	environment.glow_enabled = true
	environment.set_glow_level(1, 0.0)
	environment.set_glow_level(2, 1.0)
	environment.set_glow_level(3, 1.0)
	environment.set_glow_level(4, 1.0)
	environment.glow_intensity = 0.7
	environment.glow_hdr_threshold = 1.2
	world.environment = environment
	stage.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.3 if bright else 0.45
	sun.light_color = Color(1.0, 0.95, 0.85) if bright else Color(0.75, 0.85, 1.0)
	stage.add_child(sun)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_texture = load("res://assets/textures/terrain/sewer/floor_a.png")
	stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	stone.uv1_scale = Vector3(20, 20, 1)
	stone.roughness = 0.85
	floor_mesh.material_override = stone
	stage.add_child(floor_mesh)
	camera = Camera3D.new()
	stage.add_child(camera)
	camera.fov = 40
	camera.position = Vector3(14, 11, 13)
	camera.look_at(Vector3(6, 0.7, 4.5))
	camera.make_current()
	sprite("res://assets/sprites/heroes/fenwick/rest_1.png", Vector3(3.5, 0, 5.5), 0.05)
	for spot: Vector3 in [Vector3(8.5, 0, 4.5), Vector3(7.5, 0, 2.5), Vector3(10.5, 0, 5.5)]:
		sprite("res://assets/sprites/enemies/boggard_warrior/base.png", spot, 0.02)

func sprite(path: String, at: Vector3, fallback_size: float) -> void:
	var node: Sprite3D = Sprite3D.new()
	node.texture = load(path)
	var image: Image = node.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used: Rect2i = image.get_used_rect()
	node.pixel_size = 1.55 / used.size.y
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	node.shaded = true
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.offset = Vector2(0, used.end.y - image.get_height() * 0.5)
	node.position = at
	stage.add_child(node)

func spawn(name: String, at: Vector3) -> Node3D:
	var node: Node3D = (load(DIR + name + ".tscn") as PackedScene).instantiate() as Node3D
	node.position = at
	var seed_value: int = 77
	for emitter: Node in node.find_children("*", "GPUParticles3D", true, false):
		(emitter as GPUParticles3D).use_fixed_seed = true
		(emitter as GPUParticles3D).seed = seed_value
		seed_value += 1
	return node

func wait(seconds: float) -> void:
	for frame: int in int(round(seconds * 60.0)):
		await process_frame

func play(name: String, row: int, sheet: Image, tile: Vector2i) -> void:
	var config: Array = CASES[name]
	var caster: Vector3 = Vector3(3.5, 0, 5.5)
	var target: Vector3 = caster if config[4] else Vector3(8.5, 0, 4.5)
	var hand: Vector3 = caster + Vector3(0.35, 0.95, 0)
	var flight: float = 0.0
	var clock: float = -0.36
	var bolt: Node3D = null
	if String(config[1]) != "":
		bolt = spawn(config[1], hand)
		bolt.set("EndOffset", target + Vector3.UP * (0.8 if name != "fireball" else 0.5) - hand)
		bolt.set("Count", config[2])
		flight = clampf((target - hand).length() / 17.0, 0.16, 0.5)
		clock -= flight
	var start: float = clock
	if String(config[0]) != "":
		stage.add_child(spawn("cast-" + String(config[0]), caster))
		stage.add_child(spawn("hand-" + String(config[0]), hand))
	else:
		clock = 0.0
		start = 0.0
	var shots: Array[float] = []
	for time: float in LEAD:
		shots.append(maxf(time - flight * (0.5 if time < -0.2 else 0.0), start + 0.02))
	shots.append_array(TIMES)
	var fired: bool = bolt == null
	var landed: int = 0
	var hits: int = maxi(1, int(config[2]))
	var next: int = 0
	while next < shots.size():
		if not fired and clock >= -flight - 0.001:
			stage.add_child(bolt)
			fired = true
		if landed < hits and clock >= landed * 0.05 - 0.001:
			stage.add_child(spawn(config[3], target + Vector3(0, 0.0, 0)))
			landed += 1
		if clock >= shots[next] - 0.001:
			await RenderingServer.frame_post_draw
			grab(sheet, Vector2i(next * (tile.x + 4), row * (tile.y + 4)), tile, target, caster, next, name)
			next += 1
		await process_frame
		clock += 1.0 / 60.0
	await wait(0.6)

func grab(sheet: Image, at: Vector2i, tile: Vector2i, target: Vector3, caster: Vector3, index: int, name: String) -> void:
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false)):
		image.linear_to_srgb()
	image.convert(Image.FORMAT_RGB8)
	if index in [3, 4, 5, 6]:
		image.save_png(ProjectSettings.globalize_path("res://.godot/hd_%s_%d.png" % [name, index]))
	var focus: Vector3 = (caster + target) * 0.5 if index < 2 else target
	var centre: Vector2 = camera.unproject_position(focus + Vector3.UP * 0.7) * (image.get_width() / root.get_visible_rect().size.x)
	var view: Vector2i = tile * 2 if name in ["fireball", "cave-fangs"] or name.ends_with("-circle") or (index < 2 and caster != target) else tile
	view = Vector2i(mini(view.x, 1600), mini(view.y, 900))
	var origin: Vector2i = Vector2i(clampi(int(centre.x) - view.x / 2, 0, 1600 - view.x), clampi(int(centre.y) - view.y / 2, 0, 900 - view.y))
	var part: Image = image.get_region(Rect2i(origin, view))
	part.resize(tile.x, tile.y, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(part, Rect2i(Vector2i.ZERO, tile), at)
