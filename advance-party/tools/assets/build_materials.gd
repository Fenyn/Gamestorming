extends SceneTree
## Writes the shared materials under assets/materials/.
## Run: godot --headless --path . --script res://tools/assets/build_materials.gd

const DIR: String = "res://assets/materials/"
const FACTORY_TEX: String = "res://assets/models/kenney/factory-kit/Textures/"

const ORANGE: Color = Color("ff8a26")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_textured("factory_white_orange", FACTORY_TEX + "colormap_white_orange.png")
	_textured("factory_original", FACTORY_TEX + "colormap.png")
	_textured("kaykit_atlas", "res://assets/models/kaykit/spacebits_texture_orange.png")
	_textured("kaykit_original", "res://assets/models/kaykit/spacebits_texture.png")
	_flat("pal_white", Color("edf0f5"), 0.7, 0.0)
	_flat("pal_light", Color("d6dbe4"), 0.7, 0.0)
	_flat("pal_grey", Color("8f949e"), 0.65, 0.1)
	_flat("pal_dark", Color("292d34"), 0.6, 0.15)
	_flat("pal_black", Color("0f1114"), 0.7, 0.0)
	_flat("pal_orange", ORANGE, 0.6, 0.0)
	var glow: StandardMaterial3D = _flat("pal_orange_glow", ORANGE, 0.5, 0.0)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.05)
	glow.emission_energy_multiplier = 1.2
	_save(glow, "pal_orange_glow")
	var glass: StandardMaterial3D = _flat("pal_glass", Color("2a3340"), 0.2, 0.4)
	_save(glass, "pal_glass")
	var belt: StandardMaterial3D = StandardMaterial3D.new()
	belt.albedo_texture = load(DIR + "belt_chevron.png") as Texture2D
	belt.roughness = 0.9
	belt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_save(belt, "belt_surface")
	# Item and ore colours, flat.
	var items: Dictionary = {
		"item_iron_ore": Color("6b3d33"),
		"item_iron_ore_b": Color("a0a0ac"),
		"item_copper_ore": Color("c0622e"),
		"item_copper_ore_b": Color("f2a86a"),
		"item_carbonate": Color("ece4d0"),
		"item_basalt": Color("2a2c33"),
		"item_basalt_b": Color("4a4d57"),
		"item_fluorite_rock": Color("4c4860"),
		"item_fluorite": Color("b060ff"),
		"item_iron_plate": Color("aeb6c4"),
		"item_copper_plate": Color("e0883e"),
		"item_gear": Color("5f6672"),
		"item_wire": Color("e0b020"),
		"item_circuit": Color("2f8f5a"),
		"item_chip": Color("20242a"),
		"item_pin": Color("e8d080"),
		"item_frame": Color("c9ced8"),
		"item_dark_dust": Color("3a3040"),
		"item_dark_dust_b": Color("5c4f6e"),
		"item_air_sample": Color("b8e8f0"),
		"item_survey": Color("3a7bd5"),
		"item_atmosphere": Color("3fbf8a"),
		"item_ration": Color("d9b36a"),
	}
	for k: String in items.keys():
		_flat(k, items[k] as Color, 0.7, 0.0)
	var ice: StandardMaterial3D = _flat("item_ice", Color("8fdcff"), 0.15, 0.0)
	ice.emission_enabled = true
	ice.emission = Color("4aa8d8")
	ice.emission_energy_multiplier = 0.4
	_save(ice, "item_ice")
	quit()


func _flat(name: String, c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_save(m, name)
	return m


func _textured(name: String, tex_path: String) -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = load(tex_path) as Texture2D
	m.roughness = 0.85
	m.metallic = 0.0
	_save(m, name)


func _save(m: Material, name: String) -> void:
	var err: int = ResourceSaver.save(m, DIR + name + ".tres")
	if err != OK:
		push_error("save failed " + name + " " + str(err))
