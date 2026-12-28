extends SceneTree
## Builds the ward's stone and brick houses into assets/models/scenery/ward/.
##   python tools/art/lower_ward/stone/draw_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/stone/build_stone.gd
## The windows are a step after this one: windows/put_windows.gd. Without it the old crooked panes come back.
## Each house is a scene with a mesh for every floor: foot, floor_0 and up, then roof. A floor's top is open.

const HERE := "res://tools/art/lower_ward/stone/"
const OUT := "res://assets/models/scenery/ward/"
const Kit := preload("../timber/ward_kit.gd")
## Each house's letter on the map, its script and its storeys.
const HOUSES := [["d", preload("warehouse.gd"), 5], ["e", preload("tall_tenement.gd"), 6], ["f", preload("cleric_house.gd"), 3], ["p", preload("brick_tenement.gd"), 4],
	["r", preload("stone_tenement.gd"), 5], ["w", preload("brick_row.gd"), 5], ["x", preload("gallery_row.gd"), 4]]
const OuterWall := preload("outer_wall.gd")
const WideStair := preload("wide_stair.gd")
const BrokenWall := preload("broken_wall.gd")
const DropFace := preload("drop_face.gd")

var table := {}
var lit: Material
var shining: Material
var lamps := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	table = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	materials()
	for h in HOUSES: house(h[0], h[1].new(), h[2])
	outer_wall()
	wide_stair()
	broken_walls()
	var d := DropFace.new()
	model("drop_face", d, d.body)
	var file := FileAccess.open(OUT + "lamps_stone.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(lamps, "\t"))
	quit()


func materials() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_stone.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_stone.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	for shines in [false, true]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.roughness = 1.0
		m.metallic_specular = 0.1
		if shines:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.86, 0.8, 0.74)
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		var path := OUT + ("stone_glow.tres" if shines else "stone_solid.tres")
		ResourceSaver.save(m, path)
		var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if shines: shining = loaded
		else: lit = loaded


## One mesh. low and high cut it to a floor.
func model(name: String, maker: RefCounted, body: Callable, low := -INF, high := INF) -> ArrayMesh:
	var k := Kit.new(table)
	k.rnd.seed = hash(name)
	k.low = low
	k.high = high
	maker.k = k
	body.call()
	var mesh := k.mesh(lit, shining)
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var kept := k.lamps.filter(func(p: Vector3) -> bool: return p.y > low and p.y < high)
	if not kept.is_empty(): lamps[name] = kept.map(func(p: Vector3) -> Array: return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
	print("%-22s %5d tris" % [name, k.solids + k.glows])
	count += k.solids + k.glows
	return ResourceLoader.load(OUT + name + ".res", "", ResourceLoader.CACHE_MODE_REPLACE)


var count := 0


## A scene from [node, mesh, parent, place]. Every node has a unique name.
func scene(name: String, parts: Array) -> void:
	var root := Node3D.new()
	root.name = name.to_pascal_case()
	for p in parts:
		var node := MeshInstance3D.new()
		node.name = p[0]
		node.mesh = p[1]
		if p.size() > 3: node.transform = p[3]
		(root if p.size() < 3 or p[2] == "" else root.find_child(p[2], true, false)).add_child(node)
		node.owner = root
		node.unique_name_in_owner = true
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, OUT + name + ".tscn")
	root.free()


## One house: its ground floor cut in two, a mesh for each floor above, and the roof.
func house(letter: String, maker: RefCounted, storeys: int) -> void:
	count = 0
	var n := "house_" + letter
	var parts := [["foot", model(n + "_foot", maker, maker.ground, -1.0, 0.45)], ["floor_0", model(n + "_floor_0", maker, maker.ground, 0.45, 2.52)]]
	for i in range(1, storeys): parts.append(["floor_%d" % i, model("%s_floor_%d" % [n, i], maker, Callable(maker, "floor_%d" % i))])
	parts.append(["roof", model(n + "_roof", maker, maker.roof)])
	scene(n, parts)
	print("%s in all        %5d tris" % [n, count])


## Sections of 4 m. Laid a, b, a, c they put a buttress every 8 m.
func outer_wall() -> void:
	for v in "abc":
		var w := OuterWall.new()
		w.kind = v
		var n := "outer_wall_" + v
		scene(n, [
			["foot", model(n + "_foot", w, w.body, -1.0, 0.45)],
			["low", model(n + "_low", w, w.body, 0.45, w.BAND)],
			["high", model(n + "_high", w, w.body, w.BAND, INF)],
		])


func wide_stair() -> void:
	var s := WideStair.new()
	scene("wide_stair", [["stair", model("wide_stair", s, s.body)]])


## Low enough never to be cut, so each is one mesh.
func broken_walls() -> void:
	var b := BrokenWall.new()
	model("wall_stub", b, b.stub)
	model("garden_wall", b, b.garden)
