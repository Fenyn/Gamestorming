extends SceneTree
## Builds the basin from tools/world/layout.json: terrain chunks with collision, the far
## terrain, materials, rock scatter, landmarks, deposit scenes and scenes/world/basin.tscn.
##
## Run it in a window, not --headless: the headless renderer keeps no MultiMesh buffers, so
## every rock would save empty. The window opens off-screen and never takes focus.
## G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 64x64 -s res://tools/world/build_world.gd
## Options after "--": --only=materials (rewrite materials and deposit scenes, keep terrain files)

const Field := preload("res://tools/world/world_field.gd")
const Meshes := preload("res://tools/world/world_meshes.gd")

const LAYOUT_PATH := "res://tools/world/layout.json"
const TERRAIN_DIR := "res://scenes/world/terrain"
const SCATTER_DIR := "res://scenes/world/terrain/scatter"
const DEPOSIT_DIR := "res://scenes/world/deposits"
const DEPOSIT_RES_DIR := "res://scenes/world/deposits/parts"
const BASIN_PATH := "res://scenes/world/basin.tscn"
const SHADER_DIR := "res://shaders"
const ROCK_MESHES: Array[String] = ["res://assets/models/kaykit/rock_A.gltf", "res://assets/models/kaykit/rocks_B.gltf"]

const LAYER_TERRAIN := 1
const LAYER_DEPOSITS := 8
const SAVE_FLAGS := ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS

# Deposit looks. ground = patch base, patch variation, flecks.
const DEPOSIT_LOOK := {
	"iron_ore": {
		"node": "IronOre", "ground": ["34363f", "4f2f2a", "a3a9b4"], "fleck_metal": 0.9, "fleck_gloss": 0.75,
		"gravel_tint": "565660", "gravel_metal": 0.5, "kind": "blade",
		"base": "3c0b08", "tip": "d23a1e", "glow_color": "ff3416", "glow": 0.5, "crystal_metal": 0.3, "gloss": 0.82,
	},
	"copper_ore": {
		"node": "CopperOre", "ground": ["3f4c45", "23655a", "d38a43"], "fleck_metal": 0.95, "fleck_gloss": 0.7,
		"gravel_tint": "5d6e64", "gravel_metal": 0.15, "kind": "prism",
		"base": "0b4f4a", "tip": "4ee8cc", "glow_color": "2cffd2", "glow": 0.6, "crystal_metal": 0.0, "gloss": 0.88,
	},
	"carbonate": {
		"node": "Carbonate", "ground": ["d8ccb0", "b7a37b", "fff8e8"], "fleck_metal": 0.0, "fleck_gloss": 0.35,
		"gravel_tint": "e6dcc2", "gravel_metal": 0.0, "kind": "rhomb",
		"base": "8a4c0e", "tip": "ffd27a", "glow_color": "ffae3a", "glow": 0.25, "crystal_metal": 0.0, "gloss": 0.8,
	},
	"basalt": {
		"node": "Basalt", "ground": ["19181b", "2b292f", "6d7891"], "fleck_metal": 0.2, "fleck_gloss": 0.85,
		"gravel_tint": "2a292e", "gravel_metal": 0.1, "kind": "column",
		"base": "1d1c21", "tip": "3a3a44", "glow_color": "000000", "glow": 0.0, "crystal_metal": 0.1, "gloss": 0.55,
	},
	"fluorite": {
		"node": "Fluorite", "ground": ["857c90", "4a3a62", "c9a2ff"], "fleck_metal": 0.0, "fleck_gloss": 0.85,
		"gravel_tint": "77708a", "gravel_metal": 0.0, "kind": "cube",
		"base": "34106a", "tip": "b688ff", "glow_color": "9446ff", "glow": 0.9, "crystal_metal": 0.0, "gloss": 0.9,
	},
	"ice": {
		"node": "Ice", "ground": ["cfe3ee", "93bdd6", "ffffff"], "fleck_metal": 0.0, "fleck_gloss": 0.9,
		"gravel_tint": "d6eaf4", "gravel_metal": 0.0, "kind": "block",
		"base": "5aa6d2", "tip": "e8f8ff", "glow_color": "7ccfff", "glow": 0.12, "crystal_metal": 0.0, "gloss": 0.93,
	},
}

# Deposit dressing tunables.
const GRAVEL_PER_M2 := 1.2
const GRAVEL_SCALE := Vector2(0.14, 0.42)
const SHARD_PER_M2 := 0.45
const SHARD_HEIGHT := Vector2(0.18, 0.5)
const CLUSTER_CRYSTALS := 10
const CLUSTER_HEIGHT := Vector2(0.8, 2.3)
const CLUSTER_OUTSET := 1.5
const COLUMN_SPACING := 0.95
# Host rocks sit beside their cluster: tried at these multiples of the cluster size, nearest first.
const HOST_RING: Array[float] = [0.8, 1.05, 1.3, 1.6, 1.9, 2.3, 2.8]
# Least clear gap in metres between the bounding capsules of a rock and a crystal.
const DRESSING_GAP := 0.03
const DRESSING_SCRIPT := "res://scripts/world/deposit_dressing.gd"

var layout: Dictionary
var field: Field
var nx: int
var nz: int
var step: float
var x0: float
var z0: float
var heights := PackedFloat32Array()
var normals := PackedVector3Array()
var masks := PackedColorArray()

var noise_fbm: NoiseTexture2D
var noise_cell: NoiseTexture2D
var noise_crack: NoiseTexture2D
var noise_nrm: NoiseTexture2D
var terrain_mat: ShaderMaterial
var rock_mat: ShaderMaterial
var landmark_mat: ShaderMaterial
var rock_meshes: Array[Mesh] = []
var rock_fix: Array[Transform3D] = []


func _initialize() -> void:
	var t0: int = Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless":
		push_error("build_world: run in a window; headless saves empty MultiMesh buffers")
		quit(1)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	var opts: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	var only: String = String(opts.get("only", ""))
	layout = _load_json(LAYOUT_PATH)
	field = Field.new(layout)
	step = field.step
	x0 = field.x_min
	z0 = field.z_min
	nx = int(round((field.x_max - field.x_min) / step)) + 1
	nz = int(round((field.z_max - field.z_min) / step)) + 1
	for dir in [TERRAIN_DIR, SCATTER_DIR, DEPOSIT_DIR, DEPOSIT_RES_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_build_materials()
	_load_rock_meshes()
	_sample_grid()
	print("grid ", nx, "x", nz, " in ", Time.get_ticks_msec() - t0, " ms")
	if only != "materials":
		_build_terrain_files()
		print("terrain files at ", Time.get_ticks_msec() - t0, " ms")
	_build_deposit_scenes()
	_build_dry_ice_scene()
	_build_basin(only == "materials")
	print("BUILD DONE in ", Time.get_ticks_msec() - t0, " ms")
	quit(0)


func _load_json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("build_world: cannot parse " + path)
		quit(1)
		return {}
	return parsed as Dictionary


func _save(res: Resource, path: String) -> Resource:
	var err: Error = ResourceSaver.save(res, path, SAVE_FLAGS)
	if err != OK:
		push_error("build_world: cannot save %s (%d)" % [path, err])
	res.take_over_path(path)
	return res


func _col(hex: String) -> Color:
	return Color(hex)


# ---------------------------------------------------------------- materials

func _noise_tex(seed_value: int, kind: FastNoiseLite.NoiseType, freq: float, octaves: int, normal_map: bool, cell_return: FastNoiseLite.CellularReturnType) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = kind
	n.frequency = freq
	n.fractal_octaves = octaves
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.cellular_return_type = cell_return
	n.cellular_jitter = 0.9
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	if normal_map:
		t.as_normal_map = true
		t.bump_strength = 6.0
	return t


func _build_materials() -> void:
	noise_fbm = _save(_noise_tex(101, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0 / 64.0, 5, false, FastNoiseLite.RETURN_DISTANCE), SHADER_DIR + "/terrain_noise_fbm.tres") as NoiseTexture2D
	noise_cell = _save(_noise_tex(102, FastNoiseLite.TYPE_CELLULAR, 1.0 / 32.0, 1, false, FastNoiseLite.RETURN_DISTANCE), SHADER_DIR + "/terrain_noise_cell.tres") as NoiseTexture2D
	noise_crack = _save(_noise_tex(103, FastNoiseLite.TYPE_CELLULAR, 1.0 / 48.0, 1, false, FastNoiseLite.RETURN_DISTANCE2_SUB), SHADER_DIR + "/terrain_noise_crack.tres") as NoiseTexture2D
	noise_nrm = _save(_noise_tex(104, FastNoiseLite.TYPE_SIMPLEX, 1.0 / 40.0, 4, true, FastNoiseLite.RETURN_DISTANCE), SHADER_DIR + "/terrain_noise_normal.tres") as NoiseTexture2D

	terrain_mat = _material(SHADER_DIR + "/terrain.gdshader")
	var b: Dictionary = layout["floor"] as Dictionary
	var fc: Vector2 = Field.v2(b["centre"])
	terrain_mat.set_shader_parameter("build_disc_a", Vector4(fc.x, fc.y, float(b["radius"]), float(b["height"])))
	var pad: Dictionary = layout["fluorite_pad"] as Dictionary
	var pc: Vector2 = Field.v2(pad["centre"])
	terrain_mat.set_shader_parameter("build_disc_b", Vector4(pc.x, pc.y, float(pad["radius"]), float(pad["height"])))
	var shelf: Dictionary = layout["ice_shelf"] as Dictionary
	var sc: Vector2 = Field.v2(shelf["centre"])
	terrain_mat.set_shader_parameter("build_disc_c", Vector4(sc.x, sc.y, float(shelf["radius"]), float(shelf["height"])))
	var pond: Dictionary = layout["pond"] as Dictionary
	var pondc: Vector2 = Field.v2(pond["centre"])
	terrain_mat.set_shader_parameter("pond", Vector4(pondc.x, pondc.y, float(pond["radius"]), float(pond["depth"])))
	terrain_mat.set_shader_parameter("pond_full_height", float(pond["full_height"]))
	terrain_mat.set_shader_parameter("pond_colour_depth", float(pond["colour_depth"]))
	terrain_mat.set_shader_parameter("shore_wobble", float(pond["shore_wobble"]))
	terrain_mat.set_shader_parameter("shore_ripple", float(pond["shore_ripple"]))
	terrain_mat.set_shader_parameter("shore_pinned", float(pond["shore_pinned"]))
	terrain_mat.set_shader_parameter("pond_wet_margin", float(pond["wet_margin"]))
	terrain_mat.set_shader_parameter("pond_dry_margin", float(pond["dry_margin"]))
	terrain_mat.set_shader_parameter("pond_aa", float(pond["edge_soft"]))
	_save(terrain_mat, SHADER_DIR + "/terrain_material.tres")

	rock_mat = _material(SHADER_DIR + "/rock_scatter.gdshader")
	_save(rock_mat, SHADER_DIR + "/rock_scatter_material.tres")
	landmark_mat = _material(SHADER_DIR + "/rock_scatter.gdshader")
	landmark_mat.set_shader_parameter("use_instance_tint", false)
	landmark_mat.set_shader_parameter("scale_detail_by_instance", false)
	landmark_mat.set_shader_parameter("strata_amount", 0.9)
	landmark_mat.set_shader_parameter("detail_scale", 1.0)
	_save(landmark_mat, SHADER_DIR + "/rock_landmark_material.tres")


func _material(shader_path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader_path) as Shader
	m.set_shader_parameter("noise_fbm", noise_fbm)
	m.set_shader_parameter("noise_cell", noise_cell)
	m.set_shader_parameter("noise_crack", noise_crack)
	m.set_shader_parameter("noise_nrm", noise_nrm)
	var thaw: Dictionary = layout["thaw"] as Dictionary
	m.set_shader_parameter("thaw_origin", Field.v2(thaw["origin"]))
	m.set_shader_parameter("thaw_reach", float(thaw["reach"]))
	m.set_shader_parameter("thaw_band", float(thaw["band"]))
	m.set_shader_parameter("thaw_warp", float(thaw["warp"]))
	m.set_shader_parameter("thaw_curve", float(thaw["curve"]))
	m.set_shader_parameter("thaw_fade_start", float(thaw["fade_start"]))
	return m


func _load_rock_meshes() -> void:
	for path in ROCK_MESHES:
		var scene: PackedScene = load(path) as PackedScene
		var inst: Node = scene.instantiate()
		var found: MeshInstance3D = _find_mesh(inst)
		var xf: Transform3D = Transform3D.IDENTITY
		var node: Node = found
		while node != null and node != inst:
			xf = (node as Node3D).transform * xf
			node = node.get_parent()
		var aabb: AABB = xf * found.mesh.get_aabb()
		var size: float = maxf(aabb.size.x, aabb.size.z)
		var k: float = 1.0 / size
		var centre := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
		var fix := Transform3D(Basis.from_scale(Vector3(k, k, k)), -centre * k) * xf
		var mesh: Mesh = found.mesh.duplicate() as Mesh
		for s in range(mesh.get_surface_count()):
			mesh.surface_set_material(s, null)
		rock_meshes.append(_save(mesh, "%s/%s.res" % [TERRAIN_DIR, path.get_file().get_basename().to_lower()]) as Mesh)
		rock_fix.append(fix)
		inst.free()


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for c in node.get_children():
		var f: MeshInstance3D = _find_mesh(c)
		if f != null:
			return f
	return null


# ---------------------------------------------------------------- terrain grid

func _sample_grid() -> void:
	var count: int = nx * nz
	heights.resize(count)
	normals.resize(count)
	masks.resize(count)
	for j in range(nz):
		var z: float = z0 + float(j) * step
		for i in range(nx):
			heights[j * nx + i] = field.height(x0 + float(i) * step, z)
	_flatten_pond_rim()
	for j in range(nz):
		for i in range(nx):
			var hl: float = heights[j * nx + maxi(i - 1, 0)]
			var hr: float = heights[j * nx + mini(i + 1, nx - 1)]
			var hd: float = heights[maxi(j - 1, 0) * nx + i]
			var hu: float = heights[mini(j + 1, nz - 1) * nx + i]
			normals[j * nx + i] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
	var mk: Dictionary = layout["masks"] as Dictionary
	var rs: int = int(mk["hollow_radius_small"])
	var rl: int = int(mk["hollow_radius_large"])
	var ss: float = float(mk["hollow_scale_small"])
	var sl: float = float(mk["hollow_scale_large"])
	var blur_s: PackedFloat32Array = _blur(_blur(heights, rs), rs)
	var blur_l: PackedFloat32Array = _blur(_blur(heights, rl), rl)
	for j in range(nz):
		var z: float = z0 + float(j) * step
		for i in range(nx):
			var k: int = j * nx + i
			var x: float = x0 + float(i) * step
			var h: float = heights[k]
			var hollow_small: float = clampf((blur_s[k] - h) / ss, 0.0, 1.0)
			var hollow_large: float = clampf((blur_l[k] - h) / sl, 0.0, 1.0)
			masks[k] = Color(hollow_small, hollow_large, field.ice_mask(x, z), field.build_mask(x, z))


# The ground under a build cell is drawn from the grid points of the squares it overlaps. Every
# grid point whose squares reach a build cell beside the pond goes to the floor height, so the
# bowl never dips under a cell a machine may stand on.
func _flatten_pond_rim() -> void:
	var floor_h: float = float((layout["floor"] as Dictionary)["height"])
	var reach: float = field.pond_r + step * 2.0
	var i0: int = maxi(floori((field.pond_c.x - reach - x0) / step), 0)
	var i1: int = mini(ceili((field.pond_c.x + reach - x0) / step), nx - 1)
	var j0: int = maxi(floori((field.pond_c.y - reach - z0) / step), 0)
	var j1: int = mini(ceili((field.pond_c.y + reach - z0) / step), nz - 1)
	var flattened: int = 0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k: int = j * nx + i
			if heights[k] == floor_h:
				continue
			var x: float = x0 + float(i) * step
			var z: float = z0 + float(j) * step
			var near_build: bool = false
			for cz in range(floori(z - step), ceili(z + step)):
				for cx in range(floori(x - step), ceili(x + step)):
					if not Grid.cell_in_disc(Vector2i(cx, cz), field.pond_c, field.pond_r):
						near_build = true
			if near_build:
				heights[k] = floor_h
				flattened += 1
	print("build_world: %d grid points round the pond set to the floor height" % flattened)


func _blur(src: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(src.size())
	var out := PackedFloat32Array()
	out.resize(src.size())
	var span: float = float(2 * r + 1)
	for j in range(nz):
		var row: int = j * nx
		var acc: float = 0.0
		for k in range(-r, r + 1):
			acc += src[row + clampi(k, 0, nx - 1)]
		for i in range(nx):
			tmp[row + i] = acc / span
			acc += src[row + mini(i + r + 1, nx - 1)] - src[row + maxi(i - r, 0)]
	for i in range(nx):
		var acc2: float = 0.0
		for k in range(-r, r + 1):
			acc2 += tmp[clampi(k, 0, nz - 1) * nx + i]
		for j in range(nz):
			out[j * nx + i] = acc2 / span
			acc2 += tmp[mini(j + r + 1, nz - 1) * nx + i] - tmp[maxi(j - r, 0) * nx + i]
	return out


func grid_height(x: float, z: float) -> float:
	var fx: float = clampf((x - x0) / step, 0.0, float(nx - 1) - 0.001)
	var fz: float = clampf((z - z0) / step, 0.0, float(nz - 1) - 0.001)
	var i: int = int(fx)
	var j: int = int(fz)
	var tx: float = fx - float(i)
	var tz: float = fz - float(j)
	var h00: float = heights[j * nx + i]
	var h10: float = heights[j * nx + i + 1]
	var h01: float = heights[(j + 1) * nx + i]
	var h11: float = heights[(j + 1) * nx + i + 1]
	# The chunk meshes split each square on the diagonal from (i + 1, j) to (i, j + 1).
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func grid_normal(x: float, z: float) -> Vector3:
	var i: int = clampi(int(round((x - x0) / step)), 0, nx - 1)
	var j: int = clampi(int(round((z - z0) / step)), 0, nz - 1)
	return normals[j * nx + i]


# ---------------------------------------------------------------- terrain files

func _chunk_count() -> Vector2i:
	var cells: int = int(layout["chunk_cells"])
	return Vector2i((nx - 1) / cells, (nz - 1) / cells)


func _chunk_origin(ci: int, cj: int) -> Vector3:
	var cells: int = int(layout["chunk_cells"])
	return Vector3(x0 + (float(ci * cells) + float(cells) * 0.5) * step, 0.0, z0 + (float(cj * cells) + float(cells) * 0.5) * step)


func _build_terrain_files() -> void:
	var cells: int = int(layout["chunk_cells"])
	var cc: Vector2i = _chunk_count()
	for cj in range(cc.y):
		for ci in range(cc.x):
			var origin: Vector3 = _chunk_origin(ci, cj)
			var verts := PackedVector3Array()
			var nrms := PackedVector3Array()
			var cols := PackedColorArray()
			var shape_data := PackedFloat32Array()
			for j in range(cells + 1):
				for i in range(cells + 1):
					var gi: int = ci * cells + i
					var gj: int = cj * cells + j
					var k: int = gj * nx + gi
					verts.append(Vector3(x0 + float(gi) * step - origin.x, heights[k], z0 + float(gj) * step - origin.z))
					nrms.append(normals[k])
					cols.append(masks[k])
					shape_data.append(heights[k] / step)
			var idx := PackedInt32Array()
			for j in range(cells):
				for i in range(cells):
					var a: int = j * (cells + 1) + i
					var b: int = a + 1
					var c: int = a + cells + 1
					var d: int = c + 1
					idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = nrms
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			_save(mesh, "%s/chunk_%d_%d.res" % [TERRAIN_DIR, ci, cj])
			var shape := HeightMapShape3D.new()
			shape.map_width = cells + 1
			shape.map_depth = cells + 1
			shape.map_data = shape_data
			_save(shape, "%s/shape_%d_%d.res" % [TERRAIN_DIR, ci, cj])
	_build_far_mesh()
	_build_landmark_meshes()
	_build_scatter()


func _build_far_mesh() -> void:
	var far: Dictionary = layout["far"] as Dictionary
	var extent: float = float(far["extent"])
	var fstep: float = float(far["step"])
	var overlap: float = float(far["overlap"])
	var sink: float = float(far["sink"])
	var cx: float = (field.x_min + field.x_max) * 0.5
	var cz: float = (field.z_min + field.z_max) * 0.5
	var n: int = int(extent * 2.0 / fstep) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in range(n):
		for i in range(n):
			var x: float = cx - extent + float(i) * fstep
			var z: float = cz - extent + float(j) * fstep
			var h: float = field.height(x, z)
			if x > field.x_min and x < field.x_max and z > field.z_min and z < field.z_max:
				h -= sink
			hs[j * n + i] = h
	var verts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var cols := PackedColorArray()
	for j in range(n):
		for i in range(n):
			var x: float = cx - extent + float(i) * fstep
			var z: float = cz - extent + float(j) * fstep
			verts.append(Vector3(x, hs[j * n + i], z))
			var hl: float = hs[j * n + maxi(i - 1, 0)]
			var hr: float = hs[j * n + mini(i + 1, n - 1)]
			var hd: float = hs[maxi(j - 1, 0) * n + i]
			var hu: float = hs[mini(j + 1, n - 1) * n + i]
			nrms.append(Vector3(hl - hr, 2.0 * fstep, hd - hu).normalized())
			cols.append(Color(0.0, 0.25, field.ice_mask(x, z), 0.0))
	var idx := PackedInt32Array()
	var in_x0: float = field.x_min + overlap
	var in_x1: float = field.x_max - overlap
	var in_z0: float = field.z_min + overlap
	var in_z1: float = field.z_max - overlap
	for j in range(n - 1):
		for i in range(n - 1):
			var xa: float = cx - extent + float(i) * fstep
			var za: float = cz - extent + float(j) * fstep
			if xa >= in_x0 and xa + fstep <= in_x1 and za >= in_z0 and za + fstep <= in_z1:
				continue
			var a: int = j * n + i
			var b: int = a + 1
			var c: int = a + n
			var d: int = c + 1
			idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = nrms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_save(mesh, TERRAIN_DIR + "/far.res")


## Each landmark's collider is its own mesh as triangles, so the player stops at the rock face. A
## spire on a slope sinks its base below the lowest ground round it.
func _build_landmark_meshes() -> void:
	for s_v in layout["spires"] as Array:
		var s: Dictionary = s_v as Dictionary
		var base: Vector2 = Field.v2(s["base"])
		var radius: float = float(s["radius"])
		var gy: float = field.height(base.x, base.y)
		var drop: float = 0.0
		for ring in [0.6, 1.0, 1.4]:
			for k in range(48):
				var a: float = TAU * float(k) / 48.0
				var p: Vector2 = base + Vector2(cos(a), sin(a)) * radius * float(ring)
				drop = maxf(drop, gy - field.height(p.x, p.y))
		var sink: float = maxf(Meshes.SPIRE_ROOT, drop + 2.0)
		var mesh: ArrayMesh = Meshes.spire(float(s["height"]), radius, Field.v2(s["lean"]), float(s["cap"]), int(s["seed"]), sink)
		var spire_name: String = String(s["name"])
		_save(mesh, "%s/spire_%s.res" % [TERRAIN_DIR, spire_name])
		_save(_rock_trimesh(mesh.get_faces(), Vector3.ZERO), "%s/spire_%s_shape.res" % [TERRAIN_DIR, spire_name])
		if sink > Meshes.SPIRE_ROOT:
			print("build_world: spire %s base sunk %.1f m for a %.1f m drop round it" % [spire_name, sink, drop])
	var ar: Dictionary = layout["arch"] as Dictionary
	var a2: Vector2 = Field.v2(ar["leg_a"])
	var b2: Vector2 = Field.v2(ar["leg_b"])
	var mid: Vector2 = (a2 + b2) * 0.5
	var a := Vector3(a2.x - mid.x, field.height(a2.x, a2.y), a2.y - mid.y)
	var b := Vector3(b2.x - mid.x, field.height(b2.x, b2.y), b2.y - mid.y)
	var arch_mesh: ArrayMesh = Meshes.arch(a, b, float(ar["height"]), float(ar["leg_radius"]), float(ar["top_radius"]), int(ar["seed"]))
	_save(arch_mesh, TERRAIN_DIR + "/arch.res")
	# One half of the arch per leg, each held relative to its leg's foot.
	var faces: PackedVector3Array = arch_mesh.get_faces()
	var halves: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var span: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	for t in range(0, faces.size(), 3):
		var c: Vector3 = (faces[t] + faces[t + 1] + faces[t + 2]) / 3.0
		var along: float = Vector3(c.x - a.x, 0.0, c.z - a.z).dot(span) / span.length_squared()
		var half: int = 0 if along < 0.5 else 1
		halves[half].append_array(PackedVector3Array([faces[t], faces[t + 1], faces[t + 2]]))
	_save(_rock_trimesh(halves[0], a), TERRAIN_DIR + "/arch_shape_1.res")
	_save(_rock_trimesh(halves[1], b), TERRAIN_DIR + "/arch_shape_2.res")


func _rock_trimesh(faces: PackedVector3Array, origin: Vector3) -> ConcavePolygonShape3D:
	var local := PackedVector3Array()
	for p in faces:
		local.append(p - origin)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(local)
	shape.backface_collision = true
	return shape


# ---------------------------------------------------------------- scatter

func _blocked(x: float, z: float, margin: float, allow_floor: bool) -> bool:
	var r0: float = sqrt(x * x + z * z)
	var lander: Dictionary = layout["lander"] as Dictionary
	if r0 < float(lander["clear_radius"]) + margin:
		return true
	if not allow_floor and r0 < field.floor_r + field.flat_margin + margin:
		return true
	var rd: Vector4 = field.route_distance(x, z)
	var sc: Dictionary = layout["scatter"] as Dictionary
	if rd.x < rd.z + float(sc["route_clear"]) + margin:
		return true
	for p in field.pads:
		if Vector2(x, z).distance_to(Vector2(p.x, p.y)) < p.z + field.flat_margin + 2.0 + margin:
			return true
	if Vector2(x, z).distance_to(field.pond_c) < field.pond_r + 1.0 + margin:
		return true
	for d_v in layout["deposits"] as Array:
		var d: Dictionary = d_v as Dictionary
		var c: Vector2 = Field.v2(d["centre"])
		var cells: Vector2 = Field.v2(d["cells"])
		if absf(x - c.x) < cells.x * 0.5 + 3.5 + margin and absf(z - c.y) < cells.y * 0.5 + 3.5 + margin:
			return true
	for di_v in layout["dry_ice"] as Array:
		var di: Dictionary = di_v as Dictionary
		if Vector2(x, z).distance_to(Field.v2(di["centre"])) < float(di["diameter"]) * 0.5 + 2.0 + margin:
			return true
	for s_v in layout["spires"] as Array:
		var s: Dictionary = s_v as Dictionary
		if Vector2(x, z).distance_to(Field.v2(s["base"])) < float(s["radius"]) * 1.1 + margin:
			return true
	var ar: Dictionary = layout["arch"] as Dictionary
	for key in ["leg_a", "leg_b"]:
		if Vector2(x, z).distance_to(Field.v2(ar[key])) < float(ar["leg_radius"]) * 1.2 + margin:
			return true
	return false


func _rock_xf(rng: RandomNumberGenerator, mesh_i: int, x: float, z: float, s: float, follow: float, sink: float) -> Transform3D:
	var n: Vector3 = grid_normal(x, z)
	var up: Vector3 = Vector3.UP.lerp(n, follow).normalized()
	var yaw: float = rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	var axis: Vector3 = Vector3.UP.cross(up)
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(up)) * b
	var tilt_axis := Vector3(rng.randf() - 0.5, 0.0, rng.randf() - 0.5)
	if tilt_axis.length() > 0.01:
		b = b * Basis(tilt_axis.normalized(), rng.randf_range(-0.25, 0.25))
	var scl := Vector3(s * rng.randf_range(0.8, 1.25), s * rng.randf_range(0.55, 1.05), s * rng.randf_range(0.8, 1.25))
	b = b * Basis.from_scale(scl)
	var pos := Vector3(x, grid_height(x, z) - sink * scl.y, z)
	return Transform3D(b, pos) * rock_fix[mesh_i]


## The mesh's corners with repeats removed, in mesh space.
func _corners(mesh: Mesh) -> PackedVector3Array:
	var seen: Dictionary = {}
	var out := PackedVector3Array()
	for s in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var key: Vector3i = Vector3i((v * 10000.0).round())
			if not seen.has(key):
				seen[key] = true
				out.append(v)
	return out


## One convex hull per separate lump of the mesh (rocks_B is five stones in one mesh), in mesh
## space, so a collider made from them has no air between the lumps.
func _lump_hulls(mesh: Mesh) -> Array[PackedVector3Array]:
	var arr: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		for i in range(verts.size()):
			idx.append(i)
	var key_of: Dictionary = {}
	var parent: PackedInt32Array = PackedInt32Array()
	var vkey: PackedInt32Array = PackedInt32Array()
	for v in verts:
		var key: Vector3i = Vector3i((v * 10000.0).round())
		if not key_of.has(key):
			key_of[key] = parent.size()
			parent.append(parent.size())
		vkey.append(int(key_of[key]))
	for t in range(0, idx.size(), 3):
		for j in [1, 2]:
			var ra: int = _root_of(parent, vkey[idx[t]])
			var rb: int = _root_of(parent, vkey[idx[t + j]])
			if ra != rb:
				parent[ra] = rb
	var lumps: Dictionary = {}
	for v_i in range(verts.size()):
		var r: int = _root_of(parent, vkey[v_i])
		if not lumps.has(r):
			lumps[r] = PackedVector3Array()
		var list: PackedVector3Array = lumps[r]
		list.append(verts[v_i])
		lumps[r] = list
	var out: Array[PackedVector3Array] = []
	for r in lumps:
		var pts: PackedVector3Array = lumps[r]
		var m := ArrayMesh.new()
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pts
		m.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, a)
		var clean: ConvexPolygonShape3D = m.create_convex_shape(true, false)
		out.append(clean.points if clean != null and clean.points.size() >= 4 else pts)
	return out


static func _root_of(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i


## Beds a stone in the drawn ground: one that would float sinks until its deepest corner is
## bed_depth under, and one buried past max_buried of its height (ground under the middle of its
## corners against its lowest and highest corner) rises until it is not. Returns [transform,
## height of its top over the ground beneath that corner, footprint centre, footprint radius,
## height of its top over the ground under its middle, true when both rules hold]. On a slope the
## two heights differ; a stone with either at or under 0 reads as buried.
func _bed(xf: Transform3D, corners: PackedVector3Array, bed_depth: float, max_buried: float) -> Array:
	var low: float = INF
	var top: float = -INF
	for v in corners:
		var w: Vector3 = xf * v
		var d: float = w.y - grid_height(w.x, w.z)
		low = minf(low, d)
		top = maxf(top, d)
	if low > -bed_depth:
		xf.origin.y -= low + bed_depth
		top -= low + bed_depth
		low = -bed_depth
	var lo: float = INF
	var hi: float = -INF
	var centre := Vector3.ZERO
	for v in corners:
		var w: Vector3 = xf * v
		lo = minf(lo, w.y)
		hi = maxf(hi, w.y)
		centre += w
	centre /= float(corners.size())
	var buried: float = (grid_height(centre.x, centre.z) - lo) / maxf(hi - lo, 0.0001)
	var bedded: bool = true
	if buried > max_buried:
		var lift: float = (buried - max_buried) * (hi - lo)
		bedded = low + lift <= -bed_depth
		xf.origin.y += lift
		top += lift
	var sum := Vector2.ZERO
	var n: int = 0
	var seen: Array[Vector2] = []
	var mid := Vector3.ZERO
	var peak: float = -INF
	for v in corners:
		var w: Vector3 = xf * v
		mid += w
		peak = maxf(peak, w.y)
		if w.y > grid_height(w.x, w.z):
			sum += Vector2(w.x, w.z)
			n += 1
			seen.append(Vector2(w.x, w.z))
	mid /= float(corners.size())
	var over_mid: float = peak - grid_height(mid.x, mid.z)
	var c: Vector2 = sum / float(maxi(n, 1))
	var reach: float = 0.0
	for p in seen:
		reach = maxf(reach, p.distance_to(c))
	return [xf, top, c, reach, over_mid, bedded]


func _build_scatter() -> void:
	var sc: Dictionary = layout["scatter"] as Dictionary
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layout["seed"]) + 500
	var region: float = float(sc["region_size"])
	var groups: Dictionary = {}
	var b_range: Vector2 = Field.v2(sc["boulder_scale"])
	var r_range: Vector2 = Field.v2(sc["rock_scale"])
	var p_range: Vector2 = Field.v2(sc["pebble_scale"])
	var solid_above: float = float(layout["solid_above"])
	var bed_depth: float = float(sc["bed_depth"])
	var follow: Dictionary = sc["follow"] as Dictionary
	var sink: Dictionary = sc["sink"] as Dictionary
	var corners: Array[PackedVector3Array] = [_corners(rock_meshes[0]), _corners(rock_meshes[1])]
	var faces: Array = [rock_meshes[0].get_faces(), rock_meshes[1].get_faces()]
	# Footprints of the stones kept so far, for spacing: cell -> Array of Vector3(x, z, radius).
	var spaced: Dictionary = {}
	var solids: Array = []
	var counts: Dictionary = {"wholly under": 0, "too deep to show enough": 0, "crowding a bigger stone": 0, "lowered onto the ground": 0, "raised to show enough": 0}
	var ctx: Dictionary = {"groups": groups, "spaced": spaced, "solids": solids, "counts": counts, "corners": corners, "faces": faces, "bed": bed_depth, "solid_above": solid_above, "max_buried": sc["max_buried"]}
	var margin_edge: float = 40.0
	var placed: int = 0
	var want: int = int(sc["boulder_count"])
	var tries: int = 0
	while placed < want and tries < want * 40:
		tries += 1
		var x: float = rng.randf_range(field.x_min + margin_edge, field.x_max - margin_edge)
		var z: float = rng.randf_range(field.z_min + margin_edge, field.z_max - margin_edge)
		if _blocked(x, z, 3.0, false):
			continue
		var slope: float = rad_to_deg(acos(clampf(grid_normal(x, z).y, -1.0, 1.0)))
		var p: float = 0.15
		if slope > 10.0 and slope < 36.0:
			p = 1.0
		elif slope >= 36.0:
			p = 0.25
		if rng.randf() > p:
			continue
		var s: float = lerpf(b_range.x, b_range.y, pow(rng.randf(), 2.0))
		var mi: int = rng.randi_range(0, 1)
		_scatter_one(ctx, "boulder", mi, x, z, region * 2.0, _rock_xf(rng, mi, x, z, s, float(follow["boulder"]), float(sink["boulder"])), rng, true)
		placed += 1
	want = int(sc["rock_count"])
	placed = 0
	tries = 0
	while placed < want and tries < want * 40:
		tries += 1
		var x: float = rng.randf_range(field.x_min + margin_edge, field.x_max - margin_edge)
		var z: float = rng.randf_range(field.z_min + margin_edge, field.z_max - margin_edge)
		if _blocked(x, z, 0.5, false):
			continue
		var slope: float = rad_to_deg(acos(clampf(grid_normal(x, z).y, -1.0, 1.0)))
		var p: float = 0.4
		if slope > 8.0 and slope < 36.0:
			p = 1.0
		elif slope >= 36.0:
			p = 0.3
		if rng.randf() > p:
			continue
		var s: float = lerpf(r_range.x, r_range.y, pow(rng.randf(), 1.6))
		var mi: int = rng.randi_range(0, 1)
		_scatter_one(ctx, "rock", mi, x, z, region, _rock_xf(rng, mi, x, z, s, float(follow["rock"]), float(sink["rock"])), rng, true)
		placed += 1
	want = int(sc["pebble_count"])
	var pr: float = float(sc["pebble_radius"])
	placed = 0
	tries = 0
	while placed < want and tries < want * 40:
		tries += 1
		var a: float = rng.randf() * TAU
		var rr: float = sqrt(rng.randf()) * pr
		var x: float = cos(a) * rr
		var z: float = sin(a) * rr
		if _blocked(x, z, 0.0, true):
			continue
		var s: float = lerpf(p_range.x, p_range.y, pow(rng.randf(), 1.5))
		_scatter_one(ctx, "pebble", 0, x, z, region * 0.25, _rock_xf(rng, 0, x, z, s, float(follow["pebble"]), float(sink["pebble"])), rng, false)
		placed += 1
	_write_scatter(groups)
	_write_scatter_bodies(solids)
	print("build_world: scatter left out %d stones wholly under the ground, %d too deep to show enough and %d crowding a bigger stone; lowered %d onto the ground, raised %d; %d stones solid" % [int(counts["wholly under"]), int(counts["too deep to show enough"]), int(counts["crowding a bigger stone"]), int(counts["lowered onto the ground"]), int(counts["raised to show enough"]), solids.size()])


## Beds one stone, leaves it out when it is wholly under the ground, when it cannot show enough of
## itself and stay bedded, or when its footprint overlaps a rock or boulder already kept, and gives
## a stone that stands taller than solid_above its own triangles to collide with. Pebbles do not
## space each other. A stone left out still draws its colour, so every later stone keeps its place
## in the sequence.
func _scatter_one(ctx: Dictionary, kind: String, mi: int, x: float, z: float, region: float, xf0: Transform3D, rng: RandomNumberGenerator, spaced_kind: bool) -> void:
	var counts: Dictionary = ctx["counts"]
	var spaced: Dictionary = ctx["spaced"]
	var bed: Array = _bed(xf0, (ctx["corners"] as Array)[mi] as PackedVector3Array, float(ctx["bed"]), float((ctx["max_buried"] as Dictionary)[kind]))
	var xf: Transform3D = bed[0] as Transform3D
	var top: float = float(bed[1])
	var c: Vector2 = bed[2] as Vector2
	var reach: float = float(bed[3])
	var keep: bool = minf(top, float(bed[4])) > 0.0
	top = maxf(top, float(bed[4]))
	if not keep:
		counts["wholly under"] = int(counts["wholly under"]) + 1
	elif not bool(bed[5]):
		keep = false
		counts["too deep to show enough"] = int(counts["too deep to show enough"]) + 1
	elif _crowded(spaced, c, reach):
		keep = false
		counts["crowding a bigger stone"] = int(counts["crowding a bigger stone"]) + 1
	var slot: int = _add_instance(ctx["groups"] as Dictionary, kind, mi, x, z, region, xf, rng, keep)
	if not keep:
		return
	if xf.origin.y < xf0.origin.y - 0.0001:
		counts["lowered onto the ground"] = int(counts["lowered onto the ground"]) + 1
	elif xf.origin.y > xf0.origin.y + 0.0001:
		counts["raised to show enough"] = int(counts["raised to show enough"]) + 1
	if spaced_kind:
		var cell := Vector2i(floori(c.x / 8.0), floori(c.y / 8.0))
		var list: Array = spaced.get(cell, [])
		list.append(Vector3(c.x, c.y, reach))
		spaced[cell] = list
	if top <= float(ctx["solid_above"]):
		return
	# The stone's own triangles, less those wholly under the ground: a hull would stand clear of
	# the dents in a lump by up to a metre on the big boulders.
	var faces := PackedVector3Array()
	var tris: PackedVector3Array = (ctx["faces"] as Array)[mi] as PackedVector3Array
	for t in range(0, tris.size(), 3):
		var tri: Array[Vector3] = [xf * tris[t], xf * tris[t + 1], xf * tris[t + 2]]
		var probes: Array[Vector3] = tri.duplicate()
		probes.append_array([(tri[0] + tri[1] + tri[2]) / 3.0, (tri[0] + tri[1]) * 0.5, (tri[1] + tri[2]) * 0.5, (tri[2] + tri[0]) * 0.5])
		var shows: bool = false
		for w in probes:
			shows = shows or w.y > grid_height(w.x, w.z) - 0.3
		if shows:
			faces.append_array(PackedVector3Array(tri))
	(ctx["solids"] as Array).append(["%s__%d__0" % [_group_key(kind, mi, x, z, region), slot], faces])


static func _crowded(spaced: Dictionary, c: Vector2, reach: float) -> bool:
	var cell := Vector2i(floori(c.x / 8.0), floori(c.y / 8.0))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for o_v in spaced.get(cell + Vector2i(dx, dz), []) as Array:
				var o: Vector3 = o_v as Vector3
				if Vector2(o.x, o.y).distance_to(c) < o.z + reach:
					return true
	return false


func _group_key(kind: String, mesh_i: int, x: float, z: float, region: float) -> String:
	var rx: int = int(floor((x - field.x_min) / region))
	var rz: int = int(floor((z - field.z_min) / region))
	return "%s_%d_%d_%d" % [kind, mesh_i, rx, rz]


## Groups instances by kind, mesh and region. Each region's MultiMesh is stored relative to the
## region centre so visibility ranges measure from the right place. Returns the instance's slot
## in its MultiMesh, or -1 when `keep` is false (the colour is drawn either way).
func _add_instance(groups: Dictionary, kind: String, mesh_i: int, x: float, z: float, region: float, xf: Transform3D, rng: RandomNumberGenerator, keep: bool = true) -> int:
	var rx: int = int(floor((x - field.x_min) / region))
	var rz: int = int(floor((z - field.z_min) / region))
	var key: String = _group_key(kind, mesh_i, x, z, region)
	var warm: float = rng.randf_range(-0.08, 0.08)
	var v: float = rng.randf_range(0.82, 1.15)
	var tone: float = rng.randf()
	if not keep:
		return -1
	if not groups.has(key):
		groups[key] = {"centre": Vector3(field.x_min + (float(rx) + 0.5) * region, 0.0, field.z_min + (float(rz) + 0.5) * region), "items": []}
	var group: Dictionary = groups[key] as Dictionary
	var list: Array = group["items"] as Array
	list.append([xf, Color(v * (1.0 + warm), v, v * (1.0 - warm), tone)])
	return list.size() - 1


## One static body holding the triangles of every scatter stone tall enough to walk into. Each
## shape is named <MultiMesh node>__<slot>__0, so the dressing can switch off the shape of a stone
## that gives way to a machine.
func _write_scatter_bodies(solids: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "BoulderBodies"
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	var tris: int = 0
	for s_v in solids:
		var s: Array = s_v as Array
		var faces: PackedVector3Array = s[1] as PackedVector3Array
		var c := Vector3.ZERO
		for p in faces:
			c += p
		c /= float(maxi(faces.size(), 1))
		var local := PackedVector3Array()
		for p in faces:
			local.append(p - c)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(local)
		shape.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.name = String(s[0])
		cs.shape = shape
		cs.position = c
		_add(body, body, cs)
		tris += faces.size() / 3
	print("build_world: scatter bodies hold %d triangles" % tris)
	var packed := PackedScene.new()
	packed.pack(body)
	_save(packed, SCATTER_DIR + "/bodies.scn")
	body.free()
	# The sphere list the bodies replaced.
	if FileAccess.file_exists(SCATTER_DIR + "/colliders.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCATTER_DIR + "/colliders.json"))


func _hull_shape(shape_name: String, pts: PackedVector3Array) -> CollisionShape3D:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= float(maxi(pts.size(), 1))
	var local := PackedVector3Array()
	for p in pts:
		local.append(p - c)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	cs.shape = shape
	cs.position = c
	return cs


func _write_scatter(groups: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(SCATTER_DIR)
	for file in dir.get_files():
		if file.ends_with(".res"):
			dir.remove(file)
	var keys: Array = groups.keys()
	keys.sort()
	var index: Dictionary = {}
	for key_v in keys:
		var key: String = String(key_v)
		var group: Dictionary = groups[key] as Dictionary
		var centre: Vector3 = group["centre"] as Vector3
		var list: Array = group["items"] as Array
		var mi: int = int(key.split("_")[1])
		var items: Array = []
		for item_v in list:
			var item: Array = item_v as Array
			var xf: Transform3D = item[0] as Transform3D
			xf.origin -= centre
			items.append([xf, item[1]])
		_save(_mm(rock_meshes[mi], items), "%s/%s.res" % [SCATTER_DIR, key])
		index[key] = [centre.x, centre.z]
	var f: FileAccess = FileAccess.open(SCATTER_DIR + "/index.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(index))
	f.close()


# ---------------------------------------------------------------- deposits

func _crystal_mesh(kind: String) -> Mesh:
	var path: String = "%s/crystal_%s.res" % [DEPOSIT_RES_DIR, kind]
	var mesh: Mesh
	match kind:
		"prism":
			mesh = Meshes.crystal(6, 0.16, 0.78, 0.22, 0.25, 1.0)
		"blade":
			mesh = Meshes.crystal(4, 0.22, 0.8, 0.2, 0.25, 0.35)
		"rhomb":
			mesh = Meshes.crystal(4, 0.3, 0.45, 0.4, 0.2, 0.7)
		"cube":
			mesh = Meshes.cube_crystal()
		"column":
			mesh = Meshes.hex_column()
		_:
			return rock_meshes[0]
	return _save(mesh, path) as Mesh


func _deposit_materials(id: String, look: Dictionary, half: Vector2) -> Array[ShaderMaterial]:
	var ground: Array = look["ground"] as Array
	var patch := _material(SHADER_DIR + "/terrain_patch.gdshader")
	patch.set_shader_parameter("half_size", half)
	patch.set_shader_parameter("ore_a", _col(String(ground[0])))
	patch.set_shader_parameter("ore_b", _col(String(ground[1])))
	patch.set_shader_parameter("ore_fleck", _col(String(ground[2])))
	patch.set_shader_parameter("fleck_metal", float(look["fleck_metal"]))
	patch.set_shader_parameter("fleck_gloss", float(look["fleck_gloss"]))
	var gravel := _material(SHADER_DIR + "/rock_scatter.gdshader")
	gravel.set_shader_parameter("tint", _col(String(look["gravel_tint"])))
	gravel.set_shader_parameter("metal", float(look["gravel_metal"]))
	gravel.set_shader_parameter("strata_amount", 0.0)
	gravel.set_shader_parameter("dust_amount", 0.35)
	var crystal := _material(SHADER_DIR + "/rock_crystal.gdshader")
	crystal.set_shader_parameter("base_color", _col(String(look["base"])))
	crystal.set_shader_parameter("tip_color", _col(String(look["tip"])))
	crystal.set_shader_parameter("glow_color", _col(String(look["glow_color"])))
	crystal.set_shader_parameter("glow", float(look["glow"]))
	crystal.set_shader_parameter("metal", float(look["crystal_metal"]))
	crystal.set_shader_parameter("gloss", float(look["gloss"]))
	if String(look["kind"]) == "column":
		# Columns are drawn in the look's own colours. As a tint over the rust rock colours they came
		# out near black (albedo about 0.002), so a sunlit face matched a shaded one.
		crystal = _material(SHADER_DIR + "/rock_scatter.gdshader")
		crystal.set_shader_parameter("tint", Color.WHITE)
		crystal.set_shader_parameter("col_rust_dark", _col(String(look["base"])))
		crystal.set_shader_parameter("col_strata_a", _col(String(look["tip"])))
		crystal.set_shader_parameter("strata_amount", 0.0)
		crystal.set_shader_parameter("dust_amount", 0.5)
		crystal.set_shader_parameter("rough_base", 0.6)
		crystal.set_shader_parameter("metal", float(look["crystal_metal"]))
	elif String(look["kind"]) == "cube":
		crystal.set_shader_parameter("tip_height", 1.0)
	_save(patch, "%s/%s_patch.tres" % [DEPOSIT_RES_DIR, id])
	_save(gravel, "%s/%s_gravel.tres" % [DEPOSIT_RES_DIR, id])
	_save(crystal, "%s/%s_crystal.tres" % [DEPOSIT_RES_DIR, id])
	return [patch, gravel, crystal]


func _mm(mesh: Mesh, items: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in range(items.size()):
		var item: Array = items[i] as Array
		mm.set_instance_transform(i, item[0] as Transform3D)
		mm.set_instance_custom_data(i, item[1] as Color)
	if items.size() > 0 and mm.buffer.is_empty():
		push_error("build_world: MultiMesh buffer is empty; the renderer kept no instance data")
	return mm


func _flat_axis(rng: RandomNumberGenerator) -> Vector3:
	var a: float = rng.randf() * TAU
	return Vector3(cos(a), 0.0, sin(a))


func _any_axis(rng: RandomNumberGenerator) -> Vector3:
	var a: float = rng.randf() * TAU
	var y: float = rng.randf_range(-1.0, 1.0)
	var r: float = sqrt(1.0 - y * y)
	return Vector3(cos(a) * r, y, sin(a) * r)


func _tint(rng: RandomNumberGenerator, spread: float) -> Color:
	var v: float = rng.randf_range(1.0 - spread, 1.0 + spread)
	return Color(v * rng.randf_range(0.94, 1.06), v, v * rng.randf_range(0.94, 1.06), rng.randf())


func _crystal_xf(rng: RandomNumberGenerator, pos: Vector3, h: float, tilt_dir: Vector3, tilt: float, width: float) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	var axis: Vector3 = Vector3.UP.cross(tilt_dir)
	if axis.length() > 0.001 and tilt > 0.0:
		b = Basis(axis.normalized(), tilt) * b
	b = b * Basis.from_scale(Vector3(width, h, width))
	return Transform3D(b, pos)


## Lowest and highest y, and the furthest reach from the y axis, of `mesh` placed by `fix`.
func _shape_of(mesh: Mesh, fix: Transform3D) -> Vector3:
	var y0: float = INF
	var y1: float = -INF
	var rho: float = 0.0
	for s in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for v in verts:
			var w: Vector3 = fix * v
			y0 = minf(y0, w.y)
			y1 = maxf(y1, w.y)
			rho = maxf(rho, Vector2(w.x, w.z).length())
	return Vector3(y0, y1, rho)


## A capsule round a piece: [end, end, radius]. `xf` is rotation times scale, before any rock fix,
## and `shape` comes from _shape_of, so the capsule holds the whole mesh.
func _capsule(xf: Transform3D, shape: Vector3) -> Array:
	var r: float = shape.z * maxf(xf.basis.x.length(), xf.basis.z.length())
	return [xf * Vector3(0.0, shape.x, 0.0), xf * Vector3(0.0, shape.y, 0.0), r]


func _hits_any(cap: Array, others: Array) -> bool:
	for o_v in others:
		var o: Array = o_v as Array
		var pts: PackedVector3Array = Geometry3D.get_closest_points_between_segments(cap[0] as Vector3, cap[1] as Vector3, o[0] as Vector3, o[1] as Vector3)
		if pts[0].distance_to(pts[1]) < float(cap[2]) + float(o[2]) + DRESSING_GAP:
			return true
	return false


## The first spot round `centre` where a host rock with basis `hb` clears every capsule in `caps`:
## beside the cluster first, then inward, then outward. Vector3.INF when none does.
func _host_spot(centre: Vector3, outward: Vector3, big: float, hb: Basis, hs: float, shape: Vector3, caps: Array, half: Vector2, walk: float) -> Vector3:
	var side := Vector3(-outward.z, 0.0, outward.x)
	var dirs: Array[Vector3] = [side, -side, -outward, (side - outward).normalized(), (-side - outward).normalized(), outward, (side + outward).normalized(), (-side + outward).normalized()]
	for k in HOST_RING:
		for d in dirs:
			var pos: Vector3 = centre + d * k * big + Vector3(0.0, -hs * 0.15, 0.0)
			var cap: Array = _capsule(Transform3D(hb, pos), shape)
			if _off_walkway(cap, half, walk) == Vector3.ZERO and not _hits_any(cap, caps):
				return pos
	return Vector3.INF


## How far to move a piece so its capsule stays out of the deposit rectangle (half size `half`,
## centred on the origin) grown square by `walk` metres; zero when it already does.
static func _off_walkway(cap: Array, half: Vector2, walk: float) -> Vector3:
	var a: Vector3 = cap[0] as Vector3
	var b: Vector3 = cap[1] as Vector3
	var wide: Vector2 = half + Vector2(walk, walk)
	var gap: float = INF
	var dir := Vector2.ZERO
	for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var p: Vector3 = a.lerp(b, float(t))
		var q := Vector2(p.x - clampf(p.x, -wide.x, wide.x), p.z - clampf(p.z, -wide.y, wide.y))
		var in_x: float = wide.x - absf(p.x)
		var in_z: float = wide.y - absf(p.z)
		var d: float = q.length() if q.length() > 0.0 else -minf(in_x, in_z)
		if d < gap:
			gap = d
			if q.length() > 0.0:
				dir = q.normalized()
			elif in_x < in_z:
				dir = Vector2(signf(p.x), 0.0)
			else:
				dir = Vector2(0.0, signf(p.z))
	var short: float = float(cap[2]) - gap
	if short <= 0.0:
		return Vector3.ZERO
	return Vector3(dir.x, 0.0, dir.y) * (short + 0.001)


func _build_deposit_scenes() -> void:
	var box_h: float = float(layout["deposit_box_height"])
	var edge_walk: float = float(layout["deposit_edge_walk"])
	var solid_above: float = float(layout["solid_above"])
	var patch_top: float = float(layout["deposit_patch_top"])
	for d_v in layout["deposits"] as Array:
		var d: Dictionary = d_v as Dictionary
		var id: String = String(d["id"])
		var look: Dictionary = DEPOSIT_LOOK[id] as Dictionary
		var cells: Vector2 = Field.v2(d["cells"])
		var half: Vector2 = cells * 0.5
		var kind: String = String(look["kind"])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var mats: Array[ShaderMaterial] = _deposit_materials(id, look, half)

		var root := StaticBody3D.new()
		root.name = String(look["node"])
		root.collision_layer = LAYER_DEPOSITS
		root.collision_mask = 0
		root.set_meta(&"item_id", StringName(id))
		var col := CollisionShape3D.new()
		col.name = "Collider"
		var box := BoxShape3D.new()
		box.size = Vector3(cells.x, box_h, cells.y)
		col.shape = box
		col.position = Vector3(0.0, box_h * 0.5, 0.0)
		_add(root, root, col)

		var patch := MeshInstance3D.new()
		patch.name = "Patch"
		var plane := PlaneMesh.new()
		plane.size = cells + Vector2(4.0, 4.0)
		plane.subdivide_width = 0
		plane.subdivide_depth = 0
		patch.mesh = plane
		patch.position = Vector3(0.0, 0.025, 0.0)
		patch.material_override = mats[0]
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(root, root, patch)

		var gravel_items: Array = []
		var gravel_at: Array[Transform3D] = []
		var area: float = (cells.x + 1.0) * (cells.y + 1.0)
		var gravel_mesh_i: int = 0
		for i in range(int(area * GRAVEL_PER_M2)):
			var x: float = rng.randf_range(-half.x - 0.5, half.x + 0.5)
			var z: float = rng.randf_range(-half.y - 0.5, half.y + 0.5)
			var s: float = lerpf(GRAVEL_SCALE.x, GRAVEL_SCALE.y, pow(rng.randf(), 1.8))
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(_flat_axis(rng), rng.randf_range(-0.3, 0.3))
			b = b * Basis.from_scale(Vector3(s, s * rng.randf_range(0.45, 0.8), s))
			gravel_at.append(Transform3D(b, Vector3(x, -s * 0.12, z)))
			gravel_items.append([gravel_at[i] * rock_fix[gravel_mesh_i], _tint(rng, 0.15)])

		var shard_mesh: Mesh = _crystal_mesh(kind)
		var rock_shapes: Array[Vector3] = [_shape_of(rock_meshes[0], rock_fix[0]), _shape_of(rock_meshes[1], rock_fix[1])]
		var hosts: Array = []
		var shard_items: Array = []
		var cluster_items: Array = []
		var host_items: Array = []
		if kind == "column":
			# a hex pack of flush columns over the whole rectangle, tall ones at the corners
			var row: int = 0
			var zz: float = -half.y + COLUMN_SPACING * 0.5
			while zz < half.y:
				var xx: float = -half.x + COLUMN_SPACING * (0.5 if row % 2 == 0 else 1.0)
				while xx < half.x:
					var top: float = rng.randf_range(0.02, 0.22)
					var w: float = COLUMN_SPACING * rng.randf_range(0.86, 0.98)
					var b := Basis(Vector3.UP, PI / 6.0 + rng.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(w, top + 0.5, w))
					shard_items.append([Transform3D(b, Vector3(xx, top, zz)), _tint(rng, 0.18)])
					xx += COLUMN_SPACING
				zz += COLUMN_SPACING * 0.866
				row += 1
		else:
			for i in range(int(cells.x * cells.y * SHARD_PER_M2)):
				var pos := Vector3(rng.randf_range(-half.x + 0.3, half.x - 0.3), -0.05, rng.randf_range(-half.y + 0.3, half.y - 0.3))
				var h: float = rng.randf_range(SHARD_HEIGHT.x, SHARD_HEIGHT.y)
				var tilt_dir: Vector3 = _flat_axis(rng)
				if kind == "cube":
					var cb := Basis(_any_axis(rng), rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * h * 0.8)
					shard_items.append([Transform3D(cb, pos + Vector3(0.0, -h * 0.25, 0.0)), _tint(rng, 0.15)])
				elif kind == "block":
					var bb := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(h * 1.6, h * 0.9, h * 1.6))
					shard_items.append([Transform3D(bb, pos) * rock_fix[0], _tint(rng, 0.1)])
				else:
					shard_items.append([_crystal_xf(rng, pos, h, tilt_dir, rng.randf_range(0.3, 1.2), h * 0.9), _tint(rng, 0.15)])
		# Stones on the patch stay under patch_top, so the player walks the patch to mine and build:
		# a taller one shrinks about the ground under its origin.
		var shard_corners: PackedVector3Array = _corners(shard_mesh)
		for item_v in shard_items:
			var item: Array = item_v as Array
			var sxf: Transform3D = item[0] as Transform3D
			var stop: float = -INF
			for v in shard_corners:
				stop = maxf(stop, (sxf * v).y)
			if stop > patch_top:
				var k: float = patch_top / stop
				var foot := Vector3(sxf.origin.x, 0.0, sxf.origin.z)
				item[0] = Transform3D(Basis.from_scale(Vector3.ONE * k), foot * (1.0 - k)) * sxf
		var size_k: float = clampf(maxf(cells.x, cells.y) / 12.0, 0.85, 1.5)
		var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var spots: Array[Vector3] = []
		for c in corners:
			spots.append(Vector3(c.x * (half.x + CLUSTER_OUTSET), size_k, c.y * (half.y + CLUSTER_OUTSET)))
		spots.append(Vector3(0.0, 0.6 * size_k, -(half.y + CLUSTER_OUTSET)))
		spots.append(Vector3(0.0, 0.6 * size_k, half.y + CLUSTER_OUTSET))
		spots.append(Vector3(-(half.x + CLUSTER_OUTSET), 0.6 * size_k, 0.0))
		spots.append(Vector3(half.x + CLUSTER_OUTSET, 0.6 * size_k, 0.0))
		for spot in spots:
			var big: float = spot.y
			var centre := Vector3(spot.x, 0.0, spot.z)
			var hs: float = rng.randf_range(0.9, 1.4) * big
			var hb := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(hs, hs * 0.7, hs))
			hosts.append([hb, hs, centre, Vector3(spot.x, 0.0, spot.z).normalized(), big, _tint(rng, 0.12)])
			var count: int = int(round(CLUSTER_CRYSTALS * big))
			for i in range(count):
				var off := Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.7, 0.7)) * big
				var pos: Vector3 = centre + off + Vector3(0.0, -0.1, 0.0)
				var out_dir: Vector3 = off + Vector3(spot.x, 0.0, spot.z).normalized() * 0.4
				out_dir = out_dir.normalized() if out_dir.length() > 0.01 else Vector3.RIGHT
				var h: float = rng.randf_range(CLUSTER_HEIGHT.x, CLUSTER_HEIGHT.y) * big
				match kind:
					"column":
						var w: float = COLUMN_SPACING * rng.randf_range(0.8, 1.0)
						var cb := Basis(Vector3.UP, PI / 6.0) * Basis.from_scale(Vector3(w, h + 0.5, w))
						var grid_off := Vector3(round(off.x / 0.95) * 0.95, 0.0, round(off.z / 0.82) * 0.82)
						cluster_items.append([Transform3D(cb, centre + grid_off + Vector3(0.0, h, 0.0)), _tint(rng, 0.15)])
					"cube":
						var s: float = h * 0.55
						var qb := Basis(_any_axis(rng), rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s)
						cluster_items.append([Transform3D(qb, pos + Vector3(0.0, s * 0.1, 0.0)), _tint(rng, 0.15)])
					"block":
						var bs: float = h * 1.1
						var bb := Basis(Vector3.UP, rng.randf() * TAU) * Basis(out_dir.cross(Vector3.UP).normalized(), rng.randf_range(0.0, 0.4)) * Basis.from_scale(Vector3(bs, bs * 0.8, bs))
						cluster_items.append([Transform3D(bb, pos) * rock_fix[0], _tint(rng, 0.08)])
					_:
						cluster_items.append([_crystal_xf(rng, pos, h, out_dir, rng.randf_range(0.15, 0.6), h * 0.85), _tint(rng, 0.15)])
		var crystal_fix: Transform3D = rock_fix[0] if kind == "block" else Transform3D.IDENTITY
		var crystal_shape: Vector3 = rock_shapes[0] if kind == "block" else _shape_of(shard_mesh, Transform3D.IDENTITY)
		# Clusters keep a walkway clear round the deposit's edge.
		for i in range(cluster_items.size()):
			var item: Array = cluster_items[i] as Array
			var xf: Transform3D = item[0] as Transform3D
			for pass_i in range(3):
				xf.origin += _off_walkway(_capsule(xf * crystal_fix.affine_inverse(), crystal_shape), half, edge_walk)
			item[0] = xf
		if kind == "column":
			cluster_items.append_array(shard_items)
			shard_items = []

		# Rocks never pass through crystals: each host rock moves beside its cluster, and an ore
		# stone that would touch a crystal or a host rock is left out.
		var caps: Array = []
		for item_v in cluster_items + shard_items:
			var item_xf: Transform3D = (item_v as Array)[0] as Transform3D
			caps.append(_capsule(item_xf * crystal_fix.affine_inverse(), crystal_shape))
		for h_v in hosts:
			var h: Array = h_v as Array
			var hb: Basis = h[0] as Basis
			var at: Vector3 = _host_spot(h[2] as Vector3, h[3] as Vector3, float(h[4]), hb, float(h[1]), rock_shapes[1], caps, half, edge_walk)
			if at == Vector3.INF:
				print("build_world: %s host rock dropped, no room beside its cluster" % id)
				continue
			host_items.append([Transform3D(hb, at) * rock_fix[1], h[5]])
			caps.append(_capsule(Transform3D(hb, at), rock_shapes[1]))
		var kept: Array = []
		for i in range(gravel_items.size()):
			if not _hits_any(_capsule(gravel_at[i], rock_shapes[gravel_mesh_i]), caps):
				kept.append(gravel_items[i])
		print("build_world: %s keeps %d of %d ore stones, %d host rocks" % [id, kept.size(), gravel_items.size(), host_items.size()])
		gravel_items = kept

		var gravel_node := MultiMeshInstance3D.new()
		gravel_node.name = "Gravel"
		gravel_node.multimesh = _mm(rock_meshes[gravel_mesh_i], gravel_items)
		gravel_node.material_override = mats[1]
		gravel_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(root, root, gravel_node)
		var host_node := MultiMeshInstance3D.new()
		host_node.name = "Rocks"
		host_node.multimesh = _mm(rock_meshes[1], host_items)
		host_node.material_override = mats[1]
		_add(root, root, host_node)
		var cluster_node := MultiMeshInstance3D.new()
		cluster_node.name = "Crystals"
		cluster_node.multimesh = _mm(shard_mesh, cluster_items + shard_items)
		cluster_node.material_override = mats[2]
		_add(root, root, cluster_node)

		# Every crystal or host rock taller than solid_above stops the player: one hull per lump,
		# named <part>__<slot>__<lump> so the dressing can switch it off while the piece gives way.
		var solid := StaticBody3D.new()
		solid.name = "Solid"
		solid.collision_layer = LAYER_TERRAIN
		solid.collision_mask = 0
		_add(root, root, solid)
		var n_solid: int = 0
		var parts: Array = [["Crystals", shard_mesh, cluster_items + shard_items], ["Rocks", rock_meshes[1], host_items]]
		for part_v in parts:
			var part: Array = part_v as Array
			var hulls: Array[PackedVector3Array] = _lump_hulls(part[1] as Mesh)
			var items: Array = part[2] as Array
			for slot in range(items.size()):
				var xf: Transform3D = (items[slot] as Array)[0] as Transform3D
				var lumps: Array[PackedVector3Array] = []
				var top: float = -INF
				for hull in hulls:
					var pts := PackedVector3Array()
					for p in hull:
						pts.append(xf * p)
						top = maxf(top, (xf * p).y)
					lumps.append(pts)
				if top <= solid_above:
					continue
				for k in range(lumps.size()):
					var lump_top: float = -INF
					for p in lumps[k]:
						lump_top = maxf(lump_top, p.y)
					if lump_top > 0.1:
						_add(root, solid, _hull_shape("%s__%d__%d" % [String(part[0]), slot, k], lumps[k]))
						n_solid += 1
		print("build_world: %s has %d solid hulls" % [id, n_solid])

		var packed := PackedScene.new()
		packed.pack(root)
		_save(packed, "%s/%s.tscn" % [DEPOSIT_DIR, id])
		root.free()


func _add(owner_node: Node, parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node


func _build_dry_ice_scene() -> void:
	# One scene serves every patch, so all patches share the first patch's size.
	var di_list: Array = layout["dry_ice"] as Array
	var first: Dictionary = di_list[0] as Dictionary
	var radius: float = float(first["diameter"]) * 0.5
	# The slab turns with each patch, so it must fit inside the no-build cells in every direction:
	# it reaches no nearer than DRESSING_GAP to the nearest build cell of any patch.
	var reach: float = INF
	for di_v in di_list:
		var di: Dictionary = di_v as Dictionary
		var c: Vector2 = Field.v2(di["centre"])
		var r: float = float(di["diameter"]) * 0.5
		for z in range(floori(c.y - r) - 2, ceili(c.y + r) + 2):
			for x in range(floori(c.x - r) - 2, ceili(c.x + r) + 2):
				if Grid.cell_in_disc(Vector2i(x, z), c, r):
					continue
				var near := Vector2(clampf(c.x, x, x + 1), clampf(c.y, z, z + 1))
				reach = minf(reach, near.distance_to(c) - DRESSING_GAP)
	var vents: int = int(layout["dry_ice_vents"])
	var mat := _material(SHADER_DIR + "/terrain_dry_ice.gdshader")
	_save(mat, DEPOSIT_RES_DIR + "/dry_ice_slab.tres")
	print("build_world: dry ice slab reaches %.2f m, inside the %.1f m no-build disc's cells" % [reach, radius])
	var slab_mesh: ArrayMesh = Meshes.slab(reach, 0.12, int(layout["seed"]) + 77)
	_save(slab_mesh, DEPOSIT_RES_DIR + "/dry_ice_slab.res")
	var root := Node3D.new()
	root.name = "DryIce"
	root.set_meta(&"no_build_radius", radius)
	var slab := MeshInstance3D.new()
	slab.name = "Slab"
	slab.mesh = slab_mesh
	slab.material_override = mat
	_add(root, root, slab)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layout["seed"]) + 78
	for i in range(vents):
		var a: float = TAU * (float(i) + rng.randf_range(0.1, 0.6)) / float(vents)
		var r: float = radius * rng.randf_range(0.2, 0.6)
		var m := Marker3D.new()
		m.name = "vent_%d" % (i + 1)
		m.position = Vector3(cos(a) * r, 0.12, sin(a) * r)
		_add(root, root, m)
	var packed := PackedScene.new()
	packed.pack(root)
	_save(packed, DEPOSIT_DIR + "/dry_ice.tscn")
	root.free()


# ---------------------------------------------------------------- basin

func _build_basin(_keep_terrain: bool) -> void:
	var root := Node3D.new()
	root.name = "Basin"
	var terrain := StaticBody3D.new()
	terrain.name = "Terrain"
	terrain.collision_layer = LAYER_TERRAIN
	terrain.collision_mask = 0
	_add(root, root, terrain)
	var cc: Vector2i = _chunk_count()
	for cj in range(cc.y):
		for ci in range(cc.x):
			var origin: Vector3 = _chunk_origin(ci, cj)
			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [ci, cj]
			mi.mesh = _load_fresh("%s/chunk_%d_%d.res" % [TERRAIN_DIR, ci, cj]) as Mesh
			mi.material_override = terrain_mat
			mi.position = origin
			_add(root, terrain, mi)
			var cs := CollisionShape3D.new()
			cs.name = "Shape_%d_%d" % [ci, cj]
			cs.shape = _load_fresh("%s/shape_%d_%d.res" % [TERRAIN_DIR, ci, cj]) as Shape3D
			cs.position = origin
			cs.scale = Vector3(step, step, step)
			_add(root, terrain, cs)
	var far := MeshInstance3D.new()
	far.name = "FarTerrain"
	far.mesh = _load_fresh(TERRAIN_DIR + "/far.res") as Mesh
	far.material_override = terrain_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(root, root, far)

	_place_landmarks(root)
	_place_scatter(root)

	var deps := Node3D.new()
	deps.name = "Deposits"
	_add(root, root, deps)
	for d_v in layout["deposits"] as Array:
		var d: Dictionary = d_v as Dictionary
		var id: String = String(d["id"])
		var scene: PackedScene = _load_fresh("%s/%s.tscn" % [DEPOSIT_DIR, id]) as PackedScene
		var inst: Node3D = scene.instantiate() as Node3D
		var c: Vector2 = Field.v2(d["centre"])
		inst.position = Vector3(c.x, float(d["height"]), c.y)
		_add(root, deps, inst)
	var dressing := Node.new()
	dressing.name = "Dressing"
	dressing.set_script(load(DRESSING_SCRIPT))
	_add(root, root, dressing)
	var dry := Node3D.new()
	dry.name = "DryIcePatches"
	_add(root, root, dry)
	var dry_scene: PackedScene = _load_fresh(DEPOSIT_DIR + "/dry_ice.tscn") as PackedScene
	var k: int = 0
	for di_v in layout["dry_ice"] as Array:
		var di: Dictionary = di_v as Dictionary
		var c: Vector2 = Field.v2(di["centre"])
		var inst: Node3D = dry_scene.instantiate() as Node3D
		k += 1
		inst.name = "DryIce%d" % k
		inst.position = Vector3(c.x, 0.0, c.y)
		inst.rotation.y = float(k) * 2.1
		_add(root, dry, inst)

	var spawn: Dictionary = layout["player_spawn"] as Dictionary
	var sp: Array = spawn["position"] as Array
	var m := Marker3D.new()
	m.name = "player_spawn"
	m.position = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	m.rotation.y = deg_to_rad(float(spawn["yaw_deg"]))
	_add(root, root, m)
	for key in ["fluorite_pad", "ice_shelf"]:
		var pd: Dictionary = layout[key] as Dictionary
		var c: Vector2 = Field.v2(pd["centre"])
		var mk := Marker3D.new()
		mk.name = key
		mk.position = Vector3(c.x, float(pd["height"]), c.y)
		_add(root, root, mk)

	var packed := PackedScene.new()
	var err: Error = packed.pack(root)
	if err != OK:
		push_error("build_world: pack failed %d" % err)
	_save(packed, BASIN_PATH)
	root.free()


func _load_fresh(path: String) -> Resource:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)


func _place_landmarks(root: Node3D) -> void:
	var group := Node3D.new()
	group.name = "Landmarks"
	_add(root, root, group)
	for s_v in layout["spires"] as Array:
		var s: Dictionary = s_v as Dictionary
		var spire_name: String = String(s["name"])
		var base: Vector2 = Field.v2(s["base"])
		var gy: float = field.height(base.x, base.y)
		var body := StaticBody3D.new()
		body.name = spire_name
		body.collision_layer = LAYER_TERRAIN
		body.collision_mask = 0
		body.position = Vector3(base.x, gy, base.y)
		_add(root, group, body)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = _load_fresh("%s/spire_%s.res" % [TERRAIN_DIR, spire_name]) as Mesh
		mi.material_override = landmark_mat
		_add(root, body, mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = _load_fresh("%s/spire_%s_shape.res" % [TERRAIN_DIR, spire_name]) as Shape3D
		_add(root, body, cs)
	var ar: Dictionary = layout["arch"] as Dictionary
	var a2: Vector2 = Field.v2(ar["leg_a"])
	var b2: Vector2 = Field.v2(ar["leg_b"])
	var mid: Vector2 = (a2 + b2) * 0.5
	var arch := StaticBody3D.new()
	arch.name = "arch"
	arch.collision_layer = LAYER_TERRAIN
	arch.collision_mask = 0
	arch.position = Vector3(mid.x, 0.0, mid.y)
	_add(root, group, arch)
	var am := MeshInstance3D.new()
	am.name = "Mesh"
	am.mesh = _load_fresh(TERRAIN_DIR + "/arch.res") as Mesh
	am.material_override = landmark_mat
	_add(root, arch, am)
	var i: int = 0
	for leg in [a2, b2]:
		var lv: Vector2 = leg as Vector2
		var gy: float = field.height(lv.x, lv.y)
		var cs := CollisionShape3D.new()
		i += 1
		cs.name = "Leg%d" % i
		cs.shape = _load_fresh("%s/arch_shape_%d.res" % [TERRAIN_DIR, i]) as Shape3D
		cs.position = Vector3(lv.x - mid.x, gy, lv.y - mid.y)
		_add(root, arch, cs)


func _place_scatter(root: Node3D) -> void:
	var sc: Dictionary = layout["scatter"] as Dictionary
	var group := Node3D.new()
	group.name = "Scatter"
	_add(root, root, group)
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCATTER_DIR + "/index.json")) as Dictionary
	var keys: Array = index.keys()
	keys.sort()
	for key_v in keys:
		var key: String = String(key_v)
		var file: String = key + ".res"
		var centre: Array = index[key] as Array
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key
		mmi.multimesh = _load_fresh(SCATTER_DIR + "/" + file) as MultiMesh
		mmi.material_override = rock_mat
		mmi.position = Vector3(float(centre[0]), 0.0, float(centre[1]))
		if file.begins_with("rock_"):
			mmi.visibility_range_end = float(sc["rock_visibility"])
			mmi.visibility_range_end_margin = 20.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif file.begins_with("pebble_"):
			mmi.visibility_range_end = float(sc["pebble_visibility"])
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(root, group, mmi)
	var bodies: PackedScene = _load_fresh(SCATTER_DIR + "/bodies.scn") as PackedScene
	var body: Node = bodies.instantiate()
	body.name = "BoulderBodies"
	_add(root, group, body)
