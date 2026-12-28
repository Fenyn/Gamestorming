extends SceneTree
## Builds the ward's timber houses into assets/models/scenery/ward/.
##   python tools/art/lower_ward/timber/draw_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/timber/build_timber.gd
## The windows are a step after this one: windows/put_windows.gd. Without it the old crooked panes come back.
## Each house is a scene with a mesh for every floor: foot, floor_0 and up, then roof. A floor's top is open.

const HERE := "res://tools/art/lower_ward/timber/"
const OUT := "res://assets/models/scenery/ward/"
const Kit := preload("ward_kit.gd")
const Tavern := preload("tavern.gd")
const House := preload("house.gd")

var table := {}
var lit: Material
var shining: Material
var lamps := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	table = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	materials()
	tavern()
	for id in House.HOUSES: house(id)
	count = 0
	var h := House.new()
	scene("ward_oven", [["oven", model("ward_oven", h, h.oven)]])
	print("ward_oven              %5d tris" % count)
	var file := FileAccess.open(OUT + "lamps_timber.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(lamps, "\t"))
	quit()


func materials() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_timber.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_timber.res", "", ResourceLoader.CACHE_MODE_REPLACE)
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
		var path := OUT + ("timber_glow.tres" if shines else "timber_solid.tres")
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


func tavern() -> void:
	count = 0
	var t := Tavern.new()
	var east := Basis(Vector3.UP, PI / 2)
	scene("tavern", [
		["foot", model("tavern_foot", t, t.ground, -1.0, 0.45)],
		["floor_0", model("tavern_floor_0", t, t.ground, 0.45, 2.5)],
		["floor_1", model("tavern_floor_1", t, t.floor_1, -INF, 5.0)],
		["floor_2", model("tavern_floor_2", t, t.floor_2, -INF, 7.5)],
		["floor_3", model("tavern_floor_3", t, t.floor_3, -INF, 10.0)],
		["roof", model("tavern_roof", t, t.roof)],
		["window", model("tavern_window_street", t, t.window), "floor_0", Transform3D(east, Vector3(10, t.WIN_SILL, 5.7))],
		["door", model("tavern_door_street", t, t.door), "floor_0", Transform3D(east, Vector3(10, 0, t.DOOR_Z))],
		["sign", model("tavern_sign", t, t.sign_mugs), "floor_0", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.8), Vector3(10.1, 2.42, 1.9))],
		["board", model("tavern_board", t, t.board), "floor_1", Transform3D(east * Basis(Vector3.RIGHT, 0.12), Vector3(11.06, 3.8, 5.7))],
		["board_text", model("tavern_board_text", t, t.board_text), "board"],
	])
	print("tavern in all          %5d tris" % count)


func house(id: String) -> void:
	count = 0
	var h := House.new()
	h.take(id)
	var name := "house_" + id.to_lower()
	var top: float = h.eaves if h.storeys == 1 else 2.5
	var parts := [["foot", model(name + "_foot", h, h.ground, -1.0, 0.45)], ["floor_0", model(name + "_floor_0", h, h.ground, 0.45, top)]]
	for i in range(1, h.storeys): parts.append(["floor_%d" % i, model("%s_floor_%d" % [name, i], h, h.upper.bind(i), -INF, (i + 1) * 2.5)])
	parts.append(["roof", model(name + "_roof", h, h.roof)])
	# The washhouse door by itself, so that the interact key can light it.
	if h.row.ground == "wash": parts.append(["door", model(name + "_door", h, h.wash_leaf), "floor_0", Transform3D(Basis(Vector3.UP, PI / 2 - deg_to_rad(h.WASH_LEAF_OPEN)), Vector3(h.size.x + h.WASH_LEAF_OUT, 0, h.size.y - h.WASH_DOOR[0] + h.WASH_DOOR[1] / 2 - 0.01))])
	# The household worker's things in the one-room home.
	for q in h.row.get("inside", []): parts.append([q[0], load(OUT + q[0] + ".res"), "floor_0", Transform3D(Basis(Vector3.UP, q[2]), q[1])])
	scene(name, parts)
	print("%s in all          %5d tris" % [name, count])
