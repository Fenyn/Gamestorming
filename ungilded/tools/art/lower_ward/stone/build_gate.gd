extends SceneTree
## Builds the gate at the head of the street, the road up to it and the low stair into assets/models/scenery/ward/.
##   python tools/art/lower_ward/stone/draw_gate_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/stone/build_gate.gd
## far_gate has its origin on the road under the middle of the arch. kings_road is in the map's metres. low_stair has the origin of wide_stair.

const HERE := "res://tools/art/lower_ward/stone/"
const OUT := "res://assets/models/scenery/ward/"
const HAZE := "res://assets/shaders/ward_far_haze.gdshader"
const Kit := preload("../timber/ward_kit.gd")
const FarGate := preload("far_gate.gd")
const KingsRoad := preload("kings_road.gd")
const LowStair := preload("low_stair.gd")
## What stands on the road: model, place, turn in degrees.
const PROPS := [["handcart", Vector3(20.35, 2.7, -5.9), 70], ["barrel_a", Vector3(25.75, 2.7, -5.2), 0], ["barrel_b", Vector3(26.1, 2.7, -5.95), 40], ["crate_a", Vector3(25.5, 2.7, -6.2), 15],
	["sack_a", Vector3(20.0, 1.5, -0.8), 20], ["sack_b", Vector3(19.7, 3.9, -12.3), 0], ["barrel_a", Vector3(19.2, 3.9, -12.9), 80],
	["street_lamp", Vector3(20.2, 2.7, -4.95), 0], ["street_lamp", Vector3(25.9, 3.9, -11.7), 180],
	["washing_line_5a", Vector3(20.0, 13.4, -6.4), 0], ["washing_line_5b", Vector3(19.3, 9.2, -8.6), 104]]
## The fires in the two bowls beside the gate: their places. They burn on the coals of the bowls that far_gate.gd stands at x -2 and 2.
const FIRE := "res://scenes/props/far_gate_fire.tscn"
const FIRES := [Vector3(20.75, 4.72, -18.5), Vector3(24.75, 4.72, -18.5)]
## The lantern of a street lamp, from its post.
const LAMP := Vector3(0.54, 1.4, 0)

var lamps := {}


func _initialize() -> void:
	var gate: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions_gate.json"))
	var stone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "atlas_gate.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_gate.res", ResourceSaver.FLAG_COMPRESS)
	var solid := hazed("gate_solid", 0.4, 15.0, 0.0)
	var glow := hazed("gate_glow", 0.16, 15.0, 0.9)
	var road := hazed("road_solid", 0.56, 23.0, 0.0, 0.5)
	var g := FarGate.new()
	model("far_gate", g, gate, [solid, glow], func() -> void:
		g.body()
		g.dress())
	lamps["far_gate"] += g.fires.map(point)
	var r := KingsRoad.new()
	var mesh := model("kings_road", r, gate, [road, glow], r.body)
	var s := LowStair.new()
	scene("low_stair", [["stair", model("low_stair", s, stone, [load(OUT + "stone_solid.tres"), load(OUT + "stone_glow.tres")], s.body), Transform3D.IDENTITY]])
	var parts := [["road", mesh, Transform3D.IDENTITY]]
	for p in PROPS:
		var turn := Basis(Vector3.UP, deg_to_rad(p[2]))
		parts.append(["%s_%d" % [p[0], parts.size()], load(OUT + p[0] + ".res"), Transform3D(turn, p[1])])
		if p[0] == "street_lamp": lamps["kings_road"] = lamps.get("kings_road", []) + [point(p[1] + turn * LAMP)]
	# The high town far behind the gate, from high_town.gd.
	for part in ["high_town", "high_sky"]: parts.append([part, load(OUT + part + ".res"), Transform3D.IDENTITY])
	scene("kings_road", parts)
	var file := FileAccess.open(OUT + "lamps_gate.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(lamps, "\t"))
	quit()


## The ward's fog would hide everything this far off, so these stones draw their own thinner haze.
func hazed(name: String, haze: float, reach: float, shine: float, soot := 0.0) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(HAZE)
	m.set_shader_parameter("atlas", load(OUT + "atlas_gate.res"))
	m.set_shader_parameter("haze", haze)
	m.set_shader_parameter("reach", reach)
	m.set_shader_parameter("shine", shine)
	if soot > 0: m.set_shader_parameter("soot", soot)
	ResourceSaver.save(m, OUT + name + ".tres")
	return ResourceLoader.load(OUT + name + ".tres", "", ResourceLoader.CACHE_MODE_REPLACE)


func point(p: Vector3) -> Array: return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func model(name: String, maker: RefCounted, table: Dictionary, looks: Array, body: Callable) -> ArrayMesh:
	var k := Kit.new(table)
	k.rnd.seed = hash(name)
	maker.k = k
	body.call()
	var mesh := k.mesh(looks[0], looks[1])
	mesh.resource_name = name
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	if not k.lamps.is_empty(): lamps[name] = k.lamps.map(point)
	print("%-12s %5d tris" % [name, k.solids + k.glows])
	return ResourceLoader.load(OUT + name + ".res", "", ResourceLoader.CACHE_MODE_REPLACE)


func scene(name: String, parts: Array) -> void:
	var root := Node3D.new()
	root.name = name.to_pascal_case()
	for p in parts:
		var node := MeshInstance3D.new()
		node.name = p[0]
		node.mesh = p[1]
		node.transform = p[2]
		if p[0].begins_with("high_"): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		node.owner = root
		node.unique_name_in_owner = true
	if name == "kings_road":
		for i in FIRES.size():
			var fire: Node3D = load(FIRE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			fire.name = "fire_%d" % i
			fire.position = FIRES[i]
			root.add_child(fire)
			fire.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, OUT + name + ".tscn")
	root.free()
