extends SceneTree
## Writes house_<letter>_far.tscn for the houses that stand along the king's road: the same meshes in the road's thin haze.
## The ward's fog would make them paler than the gate behind them.
##   Godot --headless --path . -s tools/art/lower_ward/stone/far_houses.gd

const OUT := "res://assets/models/scenery/ward/"
const HAZE := preload("res://assets/shaders/ward_far_haze.gdshader")
const LETTERS := "bdefs"

var made := {}


func _initialize() -> void:
	for c in LETTERS:
		var root: Node = load(OUT + "house_%s.tscn" % c).instantiate()
		root.scene_file_path = ""
		root.name += "Far"
		for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count(): part.set_surface_override_material(i, hazed(part.mesh.surface_get_material(i)))
		var packed := PackedScene.new()
		packed.pack(root)
		ResourceSaver.save(packed, OUT + "house_%s_far.tscn" % c)
		root.free()
	print("far houses: ", made.keys())
	quit()


func hazed(skin: BaseMaterial3D) -> Material:
	var name := skin.resource_path.get_file().get_basename() + "_far"
	if name in made: return made[name]
	var lit := skin.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
	var m := ShaderMaterial.new()
	m.shader = HAZE
	m.set_shader_parameter("atlas", skin.albedo_texture)
	m.set_shader_parameter("haze", 0.38 if lit else 0.25)
	m.set_shader_parameter("reach", 23.0)
	m.set_shader_parameter("shine", 0.0 if lit else 0.35)
	if not lit: m.set_shader_parameter("tone", 0.5)
	ResourceSaver.save(m, OUT + name + ".tres")
	made[name] = ResourceLoader.load(OUT + name + ".tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	return made[name]
