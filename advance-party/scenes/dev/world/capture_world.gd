extends SceneTree
## Contact sheets of the basin from fixed cameras, in an off-screen window that never takes focus.
##
## Godot --path advance-party --position -4000,-4000 -s res://scenes/dev/world/capture_world.gd -- --set=eye --out=<abs dir> --label=r01
## Sets: eye (spawn compass views, gap views), states (frost, thaw, rain, night), map (top-down
## with the layout drawn over it), perf (frame time of the spawn view at 1920x1080).

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const DEV_SCENE := "res://scenes/dev/world/world_dev.tscn"
const LAYOUT_PATH := "res://tools/world/layout.json"
const EYE := 1.7
const FOV := 65.0
const TILE := Vector2i(620, 349)
const MAP_TILE := Vector2i(620, 620)
const BASE_GLOBALS := {
	"planet_frost": 1.0, "planet_wetness": 0.0, "planet_growth": 0.0, "planet_heat": 210.0,
	"stage_thaw": 0.0, "stage_rain": 0.0, "sun_factor": 1.0, "pond_level": 0.0, "day_time": 0.2,
}

var opts: Dictionary = {}
var layout: Dictionary
var world: Node3D
var cam: Camera3D
var label: Label
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var day_sky: Dictionary = {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.use_hdr_2d = false
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	_run()


func _run() -> void:
	await process_frame
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	world = (load(DEV_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	cam = world.get_node("Camera3D") as Camera3D
	cam.current = true
	sun = world.get_node("Sun") as DirectionalLight3D
	moon = world.get_node("Moon") as DirectionalLight3D
	env = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
	day_sky = {"top": sky_mat.sky_top_color, "horizon": sky_mat.sky_horizon_color, "ground": sky_mat.ground_horizon_color, "bottom": sky_mat.ground_bottom_color, "fog": env.fog_light_color, "ambient": env.ambient_light_energy}
	var layer := CanvasLayer.new()
	root.add_child(layer)
	label = Label.new()
	label.position = Vector2(8.0, 4.0)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)
	for i in range(4):
		await physics_frame
	var which: String = String(opts.get("set", "eye"))
	var out_dir: String = String(opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/world/sheets")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var prefix: String = String(opts.get("label", ""))
	match which:
		"eye":
			DisplayServer.window_set_size(TILE)
			await _warm()
			var tiles: Array[Image] = []
			var spawn: Vector3 = _ground(0.5, 8.0)
			for v in [["N", Vector3(0.0, -6.0, -100.0)], ["E", Vector3(100.0, -6.0, 0.0)], ["S", Vector3(0.0, -6.0, 100.0)], ["W", Vector3(-100.0, -6.0, 0.0)]]:
				var dir_v: Array = v as Array
				tiles.append(await _shot("%s spawn %s" % [prefix, String(dir_v[0])], spawn, spawn + (dir_v[1] as Vector3), {}, false))
			var gap: Vector3 = _ground(112.0, 0.0)
			tiles.append(await _shot("%s gap to pad" % prefix, gap, Vector3(200.0, 6.0 + EYE, 0.0), {}, false))
			tiles.append(await _shot("%s gap to shelf" % prefix, gap, Vector3(420.0, 14.0, -160.0), {}, false))
			_save_sheet(tiles, 3, out_dir.path_join("eye.png"))
		"states":
			DisplayServer.window_set_size(TILE)
			await _warm()
			var tiles: Array[Image] = []
			# from the south edge of the floor, over the pond, toward the lit north wall
			var at: Vector3 = _ground(-22.0, 84.0) + Vector3(0.0, 1.5, 0.0)
			var look := Vector3(8.0, -1.0, 45.0)
			tiles.append(await _shot("%s frost 1" % prefix, at, look, {"planet_frost": 1.0}, false))
			tiles.append(await _shot("%s frost 0.5" % prefix, at, look, {"planet_frost": 0.5}, false))
			tiles.append(await _shot("%s frost 0" % prefix, at, look, {"planet_frost": 0.0}, false))
			tiles.append(await _shot("%s thaw 0.5" % prefix, at, look, {"planet_frost": 1.0, "stage_thaw": 0.5, "planet_heat": 273.0}, false))
			tiles.append(await _shot("%s wet 1 rain 1 pond 1" % prefix, at, look, {"planet_frost": 0.0, "planet_wetness": 1.0, "stage_rain": 1.0, "pond_level": 1.0, "planet_heat": 280.0}, false))
			tiles.append(await _shot("%s night frost 1" % prefix, at, look, {"planet_frost": 1.0, "sun_factor": 0.0}, true))
			_save_sheet(tiles, 3, out_dir.path_join("states.png"))
		"map":
			DisplayServer.window_set_size(MAP_TILE)
			await _warm()
			var tiles: Array[Image] = []
			tiles.append(await _map_shot("%s map" % prefix, Vector2(256.0, 0.0), 1024.0))
			tiles.append(await _map_shot("%s crater" % prefix, Vector2(0.0, 0.0), 270.0))
			tiles.append(await _map_shot("%s pad and shelf" % prefix, Vector2(320.0, -90.0), 330.0))
			_save_sheet(tiles, 3, out_dir.path_join("map.png"))
		"deposits":
			DisplayServer.window_set_size(TILE)
			await _warm()
			var tiles: Array[Image] = []
			var frost: float = float(opts.get("frost", "1.0"))
			for d_v in layout["deposits"] as Array:
				var d: Dictionary = d_v as Dictionary
				var c: Vector2 = _v2(d["centre"])
				var away: Vector2 = c.normalized() if c.length() > 1.0 else Vector2.RIGHT
				var from: Vector2 = c - away * 30.0 + Vector2(-away.y, away.x) * 6.0
				var at: Vector3 = _ground(from.x, from.y)
				tiles.append(await _shot("%s %s at 30 m, frost %.1f" % [prefix, String(d["id"]), frost], at, Vector3(c.x, float(d["height"]), c.y), {"planet_frost": frost}, false))
			_save_sheet(tiles, 3, out_dir.path_join("deposits_frost%.1f.png" % frost))
		"landmarks":
			# Each spire's foot from its downhill side, where a sunk base would show as a column.
			DisplayServer.window_set_size(TILE)
			await _warm()
			var tiles: Array[Image] = []
			var feet: Array = []
			for s_v in layout["spires"] as Array:
				var s: Dictionary = s_v as Dictionary
				feet.append({"name": String(s["name"]), "base": s["base"], "radius": float(s["radius"])})
			var arch: Dictionary = layout["arch"] as Dictionary
			for leg in ["leg_a", "leg_b"]:
				feet.append({"name": "arch " + String(leg), "base": arch[leg], "radius": float(arch["leg_radius"])})
			for l_v in feet:
				var l: Dictionary = l_v as Dictionary
				var base: Vector2 = _v2(l["base"])
				var r: float = float(l["radius"])
				var low_dir: Vector2 = Vector2.RIGHT
				var low_y: float = INF
				for k in range(16):
					var dir: Vector2 = Vector2.RIGHT.rotated(TAU * float(k) / 16.0)
					var y: float = _ground(base.x + dir.x * r * 1.6, base.y + dir.y * r * 1.6).y
					if y < low_y:
						low_y = y
						low_dir = dir
				var from: Vector2 = base + low_dir * (r + 14.0)
				var at: Vector3 = _ground(from.x, from.y)
				var foot: Vector3 = _ground(base.x + low_dir.x * r, base.y + low_dir.y * r) + Vector3.UP * 2.0
				tiles.append(await _shot("%s %s foot, downhill side" % [prefix, String(l["name"])], at, foot, {"planet_frost": 0.0}, false))
			_save_sheet(tiles, 3, out_dir.path_join("landmarks.png"))
		"perf":
			await _perf(out_dir)
		_:
			push_error("capture_world: unknown set " + which)
	quit()


func _warm() -> void:
	for i in range(90):
		await RenderingServer.frame_post_draw


func _ground(x: float, z: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 500.0, z), Vector3(x, -100.0, z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	var y: float = 0.0
	if not hit.is_empty():
		y = (hit["position"] as Vector3).y
	return Vector3(x, y + EYE, z)


func _apply(globals: Dictionary, night: bool) -> void:
	for key in BASE_GLOBALS.keys():
		var value: float = float(globals.get(key, BASE_GLOBALS[key]))
		AtmoGlobals.set_value(StringName(String(key)), value)
	sun.visible = not night
	moon.visible = night
	env.fog_enabled = true
	sun.shadow_enabled = true
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
	if night:
		sky_mat.sky_top_color = Color(0.015, 0.02, 0.04)
		sky_mat.sky_horizon_color = Color(0.05, 0.05, 0.07)
		sky_mat.ground_horizon_color = Color(0.05, 0.05, 0.07)
		sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.015)
		env.fog_light_color = Color(0.05, 0.06, 0.08)
		env.ambient_light_energy = 0.35
	else:
		sky_mat.sky_top_color = day_sky["top"] as Color
		sky_mat.sky_horizon_color = day_sky["horizon"] as Color
		sky_mat.ground_horizon_color = day_sky["ground"] as Color
		sky_mat.ground_bottom_color = day_sky["bottom"] as Color
		env.fog_light_color = day_sky["fog"] as Color
		env.ambient_light_energy = float(day_sky["ambient"])


func _shot(text: String, at: Vector3, look: Vector3, globals: Dictionary, night: bool) -> Image:
	_apply(globals, night)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = FOV
	cam.look_at_from_position(at, look, Vector3.UP)
	label.text = text
	for i in range(12):
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _map_shot(text: String, centre: Vector2, size: float) -> Image:
	_apply({"planet_frost": 0.0}, false)
	env.fog_enabled = false
	sun.shadow_enabled = false
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.far = 2000.0
	cam.look_at_from_position(Vector3(centre.x, 900.0, centre.y), Vector3(centre.x, 0.0, centre.y), Vector3.FORWARD)
	label.text = text
	for i in range(12):
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_draw_layout(img, centre, size)
	return img


func _save_sheet(tiles: Array[Image], cols: int, path: String) -> void:
	var w: int = tiles[0].get_width()
	var h: int = tiles[0].get_height()
	var rows: int = int(ceil(float(tiles.size()) / float(cols)))
	var sheet: Image = Image.create_empty(w * cols, h * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.05))
	for i in range(tiles.size()):
		sheet.blit_rect(tiles[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(path)
	print("SHEET ", path, " ", sheet.get_width(), "x", sheet.get_height())


# ---------------------------------------------------------------- layout overlay

func _v2(value: Variant) -> Vector2:
	var a: Array = value as Array
	return Vector2(float(a[0]), float(a[1]))


func _px(img: Image, centre: Vector2, size: float, p: Vector2) -> Vector2:
	var scale: float = float(img.get_height()) / size
	return Vector2((p.x - centre.x) * scale + img.get_width() * 0.5, (p.y - centre.y) * scale + img.get_height() * 0.5)


func _dot(img: Image, p: Vector2, c: Color, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x: int = int(p.x) + dx
			var y: int = int(p.y) + dy
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, c)


func _line(img: Image, a: Vector2, b: Vector2, c: Color) -> void:
	var n: int = int(maxf(a.distance_to(b), 1.0))
	for i in range(n + 1):
		_dot(img, a.lerp(b, float(i) / float(n)), c, 0)


func _ring(img: Image, centre: Vector2, size: float, c: Vector2, r: float, col: Color) -> void:
	var pts: int = 180
	for i in range(pts):
		var a0: float = TAU * float(i) / float(pts)
		var a1: float = TAU * float(i + 1) / float(pts)
		_line(img, _px(img, centre, size, c + Vector2(cos(a0), sin(a0)) * r), _px(img, centre, size, c + Vector2(cos(a1), sin(a1)) * r), col)


func _draw_layout(img: Image, centre: Vector2, size: float) -> void:
	var fl: Dictionary = layout["floor"] as Dictionary
	_ring(img, centre, size, _v2(fl["centre"]), float(fl["radius"]), Color.WHITE)
	var rim: Dictionary = layout["rim"] as Dictionary
	_ring(img, centre, size, Vector2.ZERO, float(rim["crest_radius"]), Color(1.0, 0.55, 0.1))
	var pond: Dictionary = layout["pond"] as Dictionary
	_ring(img, centre, size, _v2(pond["centre"]), float(pond["radius"]), Color(0.2, 0.5, 1.0))
	for key in ["fluorite_pad", "ice_shelf"]:
		var pd: Dictionary = layout[key] as Dictionary
		_ring(img, centre, size, _v2(pd["centre"]), float(pd["radius"]), Color(0.2, 1.0, 1.0))
	for d_v in layout["deposits"] as Array:
		var d: Dictionary = d_v as Dictionary
		var c: Vector2 = _v2(d["centre"])
		var h: Vector2 = _v2(d["cells"]) * 0.5
		var a: Vector2 = _px(img, centre, size, c - h)
		var b: Vector2 = _px(img, centre, size, c + h)
		var y := Color(1.0, 0.95, 0.1)
		_line(img, a, Vector2(b.x, a.y), y)
		_line(img, Vector2(b.x, a.y), b, y)
		_line(img, b, Vector2(a.x, b.y), y)
		_line(img, Vector2(a.x, b.y), a, y)
	for di_v in layout["dry_ice"] as Array:
		var di: Dictionary = di_v as Dictionary
		_ring(img, centre, size, _v2(di["centre"]), float(di["diameter"]) * 0.5, Color(0.9, 0.9, 1.0))
	var route: Array = layout["route"] as Array
	for i in range(route.size() - 1):
		var n0: Dictionary = route[i] as Dictionary
		var n1: Dictionary = route[i + 1] as Dictionary
		_line(img, _px(img, centre, size, Vector2(float(n0["x"]), float(n0["z"]))), _px(img, centre, size, Vector2(float(n1["x"]), float(n1["z"]))), Color(1.0, 0.2, 0.9))
	for s_v in layout["spires"] as Array:
		var s: Dictionary = s_v as Dictionary
		_dot(img, _px(img, centre, size, _v2(s["base"])), Color(0.2, 1.0, 0.3), 2)
	var sp: Array = (layout["player_spawn"] as Dictionary)["position"] as Array
	_dot(img, _px(img, centre, size, Vector2(float(sp[0]), float(sp[2]))), Color(1.0, 0.1, 0.1), 2)


# ---------------------------------------------------------------- frame time

func _perf(out_dir: String) -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _warm()
	var report: Array[String] = []
	var spawn: Vector3 = _ground(0.5, 8.0)
	var views: Array = [["spawn E", spawn, spawn + Vector3(100.0, -6.0, 0.0)], ["spawn W", spawn, spawn + Vector3(-100.0, -6.0, 0.0)], ["gap to shelf", _ground(112.0, 0.0), Vector3(420.0, 14.0, -160.0)]]
	for v_v in views:
		var v: Array = v_v as Array
		_apply({}, false)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = FOV
		cam.look_at_from_position(v[1] as Vector3, v[2] as Vector3, Vector3.UP)
		label.text = ""
		for i in range(60):
			await RenderingServer.frame_post_draw
		var frames: int = 240
		var gpu: float = 0.0
		var cpu: float = 0.0
		var t0: int = Time.get_ticks_usec()
		for i in range(frames):
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var wall: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)
		var line: String = "PERF %s 1920x1080: frame %.2f ms, gpu %.2f ms, render cpu %.2f ms, draw calls %d, primitives %d" % [String(v[0]), wall, gpu / float(frames), cpu / float(frames), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
		print(line)
		report.append(line)
		var img: Image = root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(1600, 900, Image.INTERPOLATE_BILINEAR)
		img.save_png(out_dir.path_join("perf_%s.png" % String(v[0]).replace(" ", "_")))
	var f: FileAccess = FileAccess.open(out_dir.path_join("perf.txt"), FileAccess.WRITE)
	f.store_string("\n".join(report) + "\n")
	f.close()
