extends SceneTree
## Bakes one small mesh per belt item and writes scenes/items/<id>.tscn. Run:
##   godot --headless --path . --script res://tools/assets/build_items.gd [-- id id ...]
##
## Each scene is one MeshInstance3D at the origin, about 0.3 m across, base on y = 0.

const Lib = preload("res://tools/assets/bake_lib.gd")

const KS: String = "res://assets/models/kenney/space-kit/"
const KF: String = "res://assets/models/kenney/factory-kit/"
const KK: String = "res://assets/models/kaykit/"
const BAKED: String = "res://assets/models/baked/"
const OUT: String = "res://scenes/items/"

const SIZE: float = 0.3

var _only: PackedStringArray = []


func _init() -> void:
	for d: String in [BAKED, OUT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	_only = OS.get_cmdline_user_args()
	for id: String in _ids():
		if _only.size() > 0 and not _only.has(id):
			continue
		var bake: Lib.Bake = Lib.Bake.new()
		call("_i_" + id, bake)
		_emit(id, bake.build())
		print("built ", id)
	quit()


func _ids() -> PackedStringArray:
	return PackedStringArray([
		"iron_ore", "copper_ore", "carbonate", "basalt", "fluorite", "ice", "iron_plate", "copper_plate", "gear",
		"wire", "circuit", "frame", "dark_dust", "air_sample", "survey_pack", "atmosphere_pack", "ration",
	])


func _m(name: String) -> Material:
	return Lib.Pal.mat(name)


func _emit(id: String, mesh: ArrayMesh) -> void:
	var path: String = BAKED + "item_" + id + ".res"
	mesh.take_over_path(path)
	ResourceSaver.save(mesh, path)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	var ps: PackedScene = PackedScene.new()
	ps.pack(mi)
	var err: int = ResourceSaver.save(ps, OUT + id + ".tscn")
	if err != OK:
		push_error("scene save failed " + id)
	mi.free()


## Fits a model to SIZE across and SIZE high, centred on the origin with its base on y = 0.
func _model(bake: Lib.Bake, path: String, mats: Array[Material], yaw: float = 0.0, size: float = SIZE) -> void:
	var box: AABB = Lib.model_aabb(path, yaw)
	var xf: Transform3D = Lib.fit_xf(box, yaw, Vector2.ZERO, Vector2(size, size), false, size)
	bake.add_model_mats(path, xf, mats)


func _i_iron_ore(bake: Lib.Bake) -> void:
	_model(bake, KK + "rock_A.gltf", [_m("item_iron_ore")], 40.0, 0.4)
	bake.box(Vector3(0.05, 0.15, 0.0), Vector3(0.06, 0.05, 0.05), _m("item_iron_ore_b"))
	bake.box(Vector3(-0.07, 0.09, 0.04), Vector3(0.05, 0.05, 0.05), _m("item_iron_ore_b"))


func _i_copper_ore(bake: Lib.Bake) -> void:
	_model(bake, KS + "rock.glb", [_m("item_copper_ore"), _m("item_copper_ore_b")])


func _i_carbonate(bake: Lib.Bake) -> void:
	_model(bake, KS + "meteor_detailed.glb", [_m("item_carbonate")])


func _i_basalt(bake: Lib.Bake) -> void:
	_model(bake, KK + "rocks_B.gltf", [_m("item_basalt")])


func _i_fluorite(bake: Lib.Bake) -> void:
	_model(bake, KS + "rock_crystals.glb", [_m("item_fluorite_rock"), _m("item_fluorite_rock"), _m("item_fluorite")])


func _i_ice(bake: Lib.Bake) -> void:
	_model(bake, KS + "rock_crystalsLargeA.glb", [_m("item_ice")])


func _i_iron_plate(bake: Lib.Bake) -> void:
	bake.box(Vector3(0.0, 0.02, 0.0), Vector3(0.3, 0.04, 0.2), _m("item_iron_plate"))
	bake.box(Vector3(0.0, 0.045, 0.0), Vector3(0.22, 0.01, 0.12), _m("pal_light"))


func _i_copper_plate(bake: Lib.Bake) -> void:
	bake.box(Vector3(0.0, 0.02, 0.0), Vector3(0.3, 0.04, 0.2), _m("item_copper_plate"))
	bake.box(Vector3(0.0, 0.045, 0.0), Vector3(0.22, 0.01, 0.12), _m("pal_orange"))


func _i_gear(bake: Lib.Bake) -> void:
	_model(bake, KF + "cog-c.glb", [_m("item_gear")])


func _i_wire(bake: Lib.Bake) -> void:
	var m: Material = _m("item_wire")
	for y: float in [0.04, 0.1, 0.16]:
		bake.torus(Vector3(0.0, y, 0.0), 0.07, 0.15, m)
	bake.box(Vector3(0.09, 0.03, 0.12), Vector3(0.12, 0.06, 0.03), m)


func _i_circuit(bake: Lib.Bake) -> void:
	bake.box(Vector3(0.0, 0.015, 0.0), Vector3(0.3, 0.03, 0.22), _m("item_circuit"))
	bake.box(Vector3(-0.03, 0.045, 0.0), Vector3(0.1, 0.03, 0.1), _m("item_chip"))
	for z: float in [-0.07, 0.0, 0.07]:
		bake.box(Vector3(0.1, 0.035, z), Vector3(0.06, 0.01, 0.03), _m("item_pin"))


func _i_frame(bake: Lib.Bake) -> void:
	var s: float = 0.28
	var t: float = 0.03
	var m: Material = _m("item_frame")
	for y: float in [t * 0.5, s - t * 0.5]:
		for z: float in [-(s - t) * 0.5, (s - t) * 0.5]:
			bake.box(Vector3(0.0, y, z), Vector3(s, t, t), m)
		for x: float in [-(s - t) * 0.5, (s - t) * 0.5]:
			bake.box(Vector3(x, y, 0.0), Vector3(t, t, s), m)
	for x2: float in [-(s - t) * 0.5, (s - t) * 0.5]:
		for z2: float in [-(s - t) * 0.5, (s - t) * 0.5]:
			bake.box(Vector3(x2, s * 0.5, z2), Vector3(t, s, t), m)
	for x3: float in [-0.125, 0.125]:
		for z3: float in [-0.125, 0.125]:
			bake.box(Vector3(x3, 0.03, z3), Vector3(0.05, 0.05, 0.05), _m("pal_orange"))


func _i_dark_dust(bake: Lib.Bake) -> void:
	var m: Material = _m("item_dark_dust")
	var b: Material = _m("item_dark_dust_b")
	bake.sphere(Vector3(0.0, 0.1, 0.0), 0.1, m)
	bake.sphere(Vector3(0.09, 0.065, 0.05), 0.065, m)
	bake.sphere(Vector3(-0.09, 0.065, 0.03), 0.065, m)
	bake.sphere(Vector3(0.0, 0.065, -0.09), 0.065, m)
	bake.sphere(Vector3(0.03, 0.2, 0.0), 0.04, b)
	bake.sphere(Vector3(-0.06, 0.14, 0.06), 0.03, b)
	bake.sphere(Vector3(0.07, 0.13, -0.05), 0.03, b)


func _i_air_sample(bake: Lib.Bake) -> void:
	bake.cyl(Vector3(0.0, 0.11, 0.0), 0.085, 0.22, _m("item_air_sample"))
	bake.cyl(Vector3(0.0, 0.245, 0.0), 0.1, 0.05, _m("pal_orange"))
	bake.cyl(Vector3(0.0, 0.09, 0.0), 0.09, 0.04, _m("pal_dark"))


func _pack(bake: Lib.Bake, body: Material) -> void:
	bake.box(Vector3(0.0, 0.08, 0.0), Vector3(0.26, 0.16, 0.2), body)
	bake.box(Vector3(0.0, 0.1, 0.0), Vector3(0.275, 0.04, 0.215), _m("pal_orange"))
	bake.box(Vector3(-0.07, 0.19, 0.0), Vector3(0.03, 0.06, 0.04), _m("pal_dark"))
	bake.box(Vector3(0.07, 0.19, 0.0), Vector3(0.03, 0.06, 0.04), _m("pal_dark"))
	bake.box(Vector3(0.0, 0.225, 0.0), Vector3(0.17, 0.03, 0.04), _m("pal_dark"))


func _i_survey_pack(bake: Lib.Bake) -> void:
	_pack(bake, _m("item_survey"))


func _i_atmosphere_pack(bake: Lib.Bake) -> void:
	_pack(bake, _m("item_atmosphere"))


func _i_ration(bake: Lib.Bake) -> void:
	bake.box(Vector3(0.0, 0.05, 0.0), Vector3(0.26, 0.1, 0.18), _m("item_ration"))
	bake.box(Vector3(0.0, 0.102, 0.0), Vector3(0.14, 0.012, 0.19), _m("pal_orange"))
