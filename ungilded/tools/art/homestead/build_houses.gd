extends SceneTree
## Builds the homestead's buildings into assets/models/scenery/homestead/.
##   python tools/art/homestead/draw_house_atlas.py
##   Godot --headless --path . -s tools/art/homestead/build_houses.gd [-- <model> ...]   (only those models)

const HERE := "res://tools/art/homestead/"
const OUT := "res://assets/models/scenery/homestead/"
const Kit := preload("res://tools/art/lower_ward/timber/ward_kit.gd")
const Houses := preload("houses.gd")

var only := OS.get_cmdline_user_args()
var table := {}
var lit: Material
var shining: Material


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	table = JSON.parse_string(FileAccess.get_file_as_string(HERE + "house_regions.json"))
	if only.is_empty(): materials()
	else:
		lit = load(OUT + "houses_solid.tres")
		shining = load(OUT + "houses_glow.tres")
	var h := Houses.new()
	model("farmhouse_1", h, h.farmhouse.bind(false), true)
	model("farmhouse_2", h, h.farmhouse.bind(true), true)
	model("kitchen", h, h.kitchen, true)
	model("bread_oven", h, h.oven)
	model("barn", h, h.barn, true)
	model("coop", h, h.coop, true)
	model("smithy", h, h.smithy, true)
	model("trading_post", h, h.trading_post, true)
	model("frame_smithy", h, h.frame.bind(6.0, 3.4, 2.7, 2.5))
	model("frame_trading_post", h, h.frame.bind(7.6, 4.4, 2.7, 3.0))
	model("frame_farmhouse", h, h.frame.bind(8.4, 5.4, 2.75, 3.2))
	model("frame_kitchen", h, h.frame.bind(6.2, 5.4, 2.5, 2.6))
	model("frame_barn", h, h.frame.bind(5.2, 4.6, 2.9, 2.6))
	model("scaffold", h, h.small_poles.bind(2.6))
	model("lumber", h, h.lumber)
	model("cut_stones", h, h.cut_stones)
	model("market_cart", h, h.market_cart)
	model("market_wheel", h, h.cart_wheel)
	model("hen_fence", h, h.hen_fence)
	model("hen_post", h, h.hen_post)
	model("hen_gate", h, h.hen_gate)
	model("egg", h, h.ball.bind(0.055, 0.15, "plaster_b"))
	model("apple", h, h.ball.bind(0.075, 0.13, "apple", true))
	quit()


func materials() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "house_atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_houses.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_houses.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	for shines in [false, true]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.roughness = 1.0
		m.metallic_specular = 0.1
		if shines: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		var path := OUT + ("houses_glow.tres" if shines else "houses_solid.tres")
		ResourceSaver.save(m, path)
		var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if shines: shining = loaded
		else: lit = loaded


func model(name: String, maker: RefCounted, body: Callable, night := false) -> void:
	if not only.is_empty() and name not in only: return
	maker.panes = []
	keep(name, maker, body)
	if night: keep(name + "_lit", maker, maker.glow)


func keep(name: String, maker: RefCounted, body: Callable) -> void:
	var k := Kit.new(table)
	k.rnd.seed = hash(name)
	maker.k = k
	body.call()
	var mesh := k.mesh(lit, shining)
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-20s %5d tris  %s" % [name, k.solids + k.glows, mesh.get_aabb()])
