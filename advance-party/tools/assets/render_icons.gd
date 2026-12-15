extends SceneTree
## Renders the HUD icons from the machine and item scenes, draws the fluid icons, then checks every file.
## Run windowed and off-screen (the headless renderer draws nothing):
##   godot --path advance-party --position -4000,-4000 -s tools/assets/render_icons.gd
## Add `-- --check` to skip rendering and only run the acceptance check.

const SIZE: int = 128
const SUPERSAMPLE: int = 4
const FILL: float = 0.85
## The wind turbine and air sampler are tall and thin; at 85% frame height they cover 6.5% and 9.4% of the pixels.
const MIN_OPAQUE: float = 0.05
const OUTLINE_ENABLED: bool = true
const OUTLINE_RADIUS: float = 2.0
const OUTLINE_COLOR: Color = Color(0.784, 0.816, 0.855, 0.7)
const YAW_DEG: float = 35.0
const PITCH_DEG: float = -30.0
const OUT_DIR: String = "res://assets/ui/icons/"
const MACHINE_DIR: String = "res://scenes/machines/"
const ITEM_DIR: String = "res://scenes/items/"

const FLUIDS: Dictionary = {
	"water": Color(0.2, 0.5, 0.95),
	"pfc_gas": Color(0.62, 0.35, 0.9),
	"oxygen": Color(0.7, 0.95, 0.98),
}

var _vp: SubViewport
var _camera: Camera3D
var _stage: Node3D
var _written: int = 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run()


func _run() -> void:
	var check_only: bool = "--check" in OS.get_cmdline_user_args()
	var machine_ids: Array = _json_keys("res://data/machines.json")
	var item_ids: Array = _solid_item_ids(machine_ids)
	if not check_only:
		await process_frame
		_build_viewport()
		await process_frame
		for id: Variant in machine_ids:
			await _render_icon(MACHINE_DIR + (id as String) + ".tscn", OUT_DIR + "machines/" + (id as String) + ".png")
		for id2: Variant in item_ids:
			await _render_icon(ITEM_DIR + (id2 as String) + ".tscn", OUT_DIR + "items/" + (id2 as String) + ".png")
		for fid: Variant in FLUIDS.keys():
			_write_fluid(fid as String)
		print("icons written: ", _written)
	var failures: int = _check(machine_ids, item_ids)
	if failures == 0:
		print("SPIKE RESULT: PASS")
	else:
		print("SPIKE RESULT: FAIL (", failures, ")")
	quit(0 if failures == 0 else 1)


func _json_keys(path: String) -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	return d.keys()


func _solid_item_ids(machine_ids: Array) -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var out: Array = []
	for id: Variant in d.keys():
		var entry: Dictionary = d[id] as Dictionary
		if entry.get("fluid", false) as bool:
			continue
		if machine_ids.has(id):
			continue
		out.append(id)
	return out


func _build_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE * SUPERSAMPLE, SIZE * SUPERSAMPLE)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 1.0, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, YAW_DEG + 40.0, 0.0)
	key.light_energy = 0.9
	key.shadow_enabled = false
	_vp.add_child(key)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, YAW_DEG - 110.0, 0.0)
	fill.light_energy = 0.4
	fill.shadow_enabled = false
	_vp.add_child(fill)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.05
	_camera.far = 400.0
	_camera.rotation_degrees = Vector3(PITCH_DEG, YAW_DEG, 0.0)
	_vp.add_child(_camera)
	_camera.current = true

	_stage = Node3D.new()
	_vp.add_child(_stage)


func _render_icon(scene_path: String, out_path: String) -> void:
	var node: Node3D = (load(scene_path) as PackedScene).instantiate() as Node3D
	_stage.add_child(node)
	var inv: Basis = _camera.global_transform.basis.inverse()
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for n: Node in [node] + node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null:
			continue
		var box: AABB = mi.mesh.get_aabb()
		for c: int in range(8):
			var p: Vector3 = inv * (mi.global_transform * box.get_endpoint(c))
			lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
			hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	var extent: float = maxf(hi.x - lo.x, hi.y - lo.y)
	_camera.size = extent / FILL
	var centre: Vector3 = Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, hi.z + 50.0)
	_camera.position = _camera.global_transform.basis * centre
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	_save(img, out_path)
	_stage.remove_child(node)
	node.free()


func _outline(img: Image) -> void:
	var src: Image = img.duplicate() as Image
	var reach: int = ceili(OUTLINE_RADIUS) + 1
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			var own: Color = src.get_pixel(x, y)
			if own.a >= 1.0:
				continue
			var cover: float = 0.0
			for dy: int in range(-reach, reach + 1):
				for dx: int in range(-reach, reach + 1):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or ny < 0 or nx >= SIZE or ny >= SIZE:
						continue
					var na: float = src.get_pixel(nx, ny).a
					if na <= 0.0:
						continue
					var reach_cover: float = clampf(OUTLINE_RADIUS + 0.5 - sqrt(float(dx * dx + dy * dy)), 0.0, 1.0)
					cover = maxf(cover, na * reach_cover)
			var ring_a: float = cover * OUTLINE_COLOR.a
			var out_a: float = own.a + ring_a * (1.0 - own.a)
			if out_a <= 0.0:
				continue
			var rgb: Color = (Color(own.r, own.g, own.b) * own.a + Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b) * ring_a * (1.0 - own.a)) / out_a
			img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))


func _save(img: Image, out_path: String) -> void:
	if OUTLINE_ENABLED:
		_outline(img)
	var abs_path: String = ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	img.save_png(abs_path)
	_written += 1
	print("wrote ", out_path)


func _write_fluid(id: String) -> void:
	var col: Color = FLUIDS[id] as Color
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var n: int = 4
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			var hits: int = 0
			for sy: int in range(n):
				for sx: int in range(n):
					var p: Vector2 = Vector2(float(x) + (float(sx) + 0.5) / float(n), float(y) + (float(sy) + 0.5) / float(n))
					if _inside(id, p):
						hits += 1
			var a: float = float(hits) / float(n * n)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	_save(img, OUT_DIR + "fluids/" + id + ".png")


func _inside(id: String, p: Vector2) -> bool:
	if id == "water":
		var centre: Vector2 = Vector2(64.0, 74.0)
		var r: float = 36.0
		var tip: Vector2 = Vector2(64.0, 12.0)
		if p.distance_to(centre) <= r:
			return true
		var d: float = centre.y - tip.y
		var sin_a: float = r / d
		var half: float = (p.y - tip.y) * tan(asin(sin_a))
		var tangent_y: float = tip.y + sqrt(d * d - r * r) * cos(asin(sin_a))
		return p.y >= tip.y and p.y <= tangent_y and absf(p.x - tip.x) <= half
	if id == "pfc_gas":
		if _rrect(p, Rect2(38.0, 34.0, 52.0, 82.0), 12.0):
			return true
		if Rect2(52.0, 18.0, 24.0, 18.0).has_point(p):
			return true
		return Rect2(44.0, 10.0, 40.0, 10.0).has_point(p)
	var flask: Vector2 = Vector2(64.0, 80.0)
	if p.distance_to(flask) <= 34.0:
		return true
	if Rect2(52.0, 22.0, 24.0, 32.0).has_point(p):
		return true
	return Rect2(45.0, 12.0, 38.0, 12.0).has_point(p)


func _rrect(p: Vector2, r: Rect2, radius: float) -> bool:
	var c: Vector2 = r.get_center()
	var q: Vector2 = Vector2(absf(p.x - c.x), absf(p.y - c.y)) - (r.size * 0.5 - Vector2(radius, radius))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) <= radius


func _check(machine_ids: Array, item_ids: Array) -> int:
	var failures: int = 0
	var paths: Array = []
	for id: Variant in machine_ids:
		paths.append(OUT_DIR + "machines/" + (id as String) + ".png")
	for id2: Variant in item_ids:
		paths.append(OUT_DIR + "items/" + (id2 as String) + ".png")
	for fid: Variant in FLUIDS.keys():
		paths.append(OUT_DIR + "fluids/" + (fid as String) + ".png")
	var datas: Array = []
	for path: Variant in paths:
		var p: String = ProjectSettings.globalize_path(path as String)
		if not FileAccess.file_exists(p):
			print("FAIL missing ", path)
			failures += 1
			datas.append(PackedByteArray())
			continue
		var img: Image = Image.load_from_file(p)
		if img.get_width() != SIZE or img.get_height() != SIZE or img.detect_alpha() == Image.ALPHA_NONE:
			print("FAIL size or alpha ", path)
			failures += 1
			datas.append(PackedByteArray())
			continue
		img.convert(Image.FORMAT_RGBA8)
		var opaque: int = 0
		for y: int in range(SIZE):
			for x: int in range(SIZE):
				if img.get_pixel(x, y).a > 0.5:
					opaque += 1
		var frac: float = float(opaque) / float(SIZE * SIZE)
		if frac <= MIN_OPAQUE or frac >= 0.9:
			print("FAIL opaque fraction ", frac, " ", path)
			failures += 1
		datas.append(img.get_data())
	for i: int in range(datas.size()):
		var a: PackedByteArray = datas[i] as PackedByteArray
		if a.is_empty():
			continue
		for j: int in range(i + 1, datas.size()):
			if a == (datas[j] as PackedByteArray):
				print("FAIL identical ", paths[i], " ", paths[j])
				failures += 1
	return failures
