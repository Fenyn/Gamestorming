## Cleanliness audit of the crater and the machines: props on and in the ground, deposit dressing
## against the build grid, the lander, the walk times, the player's body and camera, and every
## machine scene at four rotations, beside its neighbours and while it moves. Draws contact sheets
## into sheets/ and numbers each world finding on the map.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 480x270 res://scenes/dev/audit/audit.tscn
## Options after "--": --sheets=0 measures only. --only=world or --only=machines runs one half.
## Prints one FINDING line per fault with its measured value, CLEAN lines for what passed, a count
## per class, then AUDIT RESULT: CLEAN or AUDIT RESULT: n findings.
extends Node

const WorldAudit = preload("res://scenes/dev/audit/audit_world.gd")
const MachineAudit = preload("res://scenes/dev/audit/audit_machines.gd")
const Geo = preload("res://tools/audit/audit_geo.gd")

const SHEET_DIR: String = "res://scenes/dev/audit/sheets/"
const SAVE_PATH: String = "user://audit_save.bin"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
## Longest side of any sheet.
const SHEET_MAX: int = 1900
const FIGURE_HEIGHT: float = 1.7
const FIGURE_RADIUS: float = 0.22

class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()


class Finding:
	extends RefCounted
	var number: int = 0
	var cls: String = ""
	var where: String = ""
	var text: String = ""
	var value: String = ""
	var pos: Vector3 = Vector3.INF
	var sheet: String = ""
	var file: String = ""
	var weight: float = 0.0
	var instances: int = 1


var findings: Array[Finding] = []
var clean: Array[String] = []
var opts: Dictionary = {}
var sheets_on: bool = true
var sheet_paths: Array[String] = []

var _catcher: ErrorCatcher = ErrorCatcher.new()
var _unlit: StandardMaterial3D

@onready var world: Node3D = $World
@onready var basin: Node3D = $World/Basin
@onready var views: Node3D = $World/Views
@onready var player: CharacterBody3D = $World/Player
@onready var marks: Node3D = $Marks
@onready var stage: Node3D = $Stage
@onready var shot: SubViewport = $Shot
@onready var cam: Camera3D = $Shot/Camera
@onready var caption: Label = $Shot/Caption


func _init() -> void:
	OS.add_logger(_catcher)


func _enter_tree() -> void:
	var w: Node = get_node("World")
	w.set(&"manage_mouse", false)
	w.get_node("Player").set(&"capture_mouse_when_enabled", false)
	w.get_node("UI/Hud").set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = SAVE_PATH


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	sheets_on = str(opts.get("sheets", "1")) != "0"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHEET_DIR))
	_run.call_deferred()


func _run() -> void:
	await frames(10)
	(world.get_node("UI") as CanvasLayer).visible = false
	await noon()
	Game.paused = true
	Game.new_game(FREE)
	await frames(5)
	var t0: int = Time.get_ticks_msec()
	var only: String = str(opts.get("only", ""))
	if only != "machines":
		var wa: WorldAudit = WorldAudit.new(self)
		await wa.run()
		print("world part took %d ms" % (Time.get_ticks_msec() - t0))
	if only != "world":
		var t1: int = Time.get_ticks_msec()
		var ma: MachineAudit = MachineAudit.new(self)
		await ma.run()
		print("machine part took %d ms" % (Time.get_ticks_msec() - t1))
	_finish()


func _finish() -> void:
	print("")
	for line: String in clean:
		print("CLEAN " + line)
	var per_class: Dictionary = {}
	var per_inst: Dictionary = {}
	for f: Finding in findings:
		per_class[f.cls] = int(per_class.get(f.cls, 0)) + 1
		per_inst[f.cls] = int(per_inst.get(f.cls, 0)) + f.instances
	var keys: Array = per_class.keys()
	keys.sort()
	for k: Variant in keys:
		print("CLASS %s: %d findings, %d instances" % [str(k), int(per_class[k]), int(per_inst[k])])
	for p: String in sheet_paths:
		print("SHEET " + p)
	if not _catcher.errors.is_empty():
		print("ERRORS %d, first: %s" % [_catcher.errors.size(), _catcher.errors[0]])
	print("AUDIT RESULT: %s" % ("CLEAN" if findings.is_empty() else "%d findings" % findings.size()))
	get_tree().quit(0)


# --- findings -----------------------------------------------------------------------------------

## Records and prints one finding. `weight` ranks it for the report (bigger is worse).
func add(cls: String, where: String, text: String, value: String, pos: Vector3, file: String, weight: float, instances: int = 1) -> Finding:
	var f: Finding = Finding.new()
	f.number = findings.size() + 1
	f.cls = cls
	f.where = where
	f.text = text
	f.value = value
	f.pos = pos
	f.file = file
	f.weight = weight
	f.instances = instances
	findings.append(f)
	print("FINDING #%d [%s] %s | %s | %s | fix in %s" % [f.number, cls, where, text, value, file])
	return f


func note_clean(line: String) -> void:
	clean.append(line)


func info(line: String) -> void:
	print("MEASURE " + line)


# --- frames and light ---------------------------------------------------------------------------

func frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().process_frame


func physics_frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().physics_frame


## Waits until the deposit dressing (scripts/world/deposit_dressing.gd) has finished every shrink
## and regrowth, at most `limit` seconds. Returns the seconds waited.
func settle_dressing(limit: float = 2.0) -> float:
	var d: Node = basin.get_node_or_null(^"Dressing")
	var t0: int = Time.get_ticks_usec()
	await frames(2)
	while d != null and int(d.call(&"moving_count")) > 0 and float(Time.get_ticks_usec() - t0) < limit * 1000000.0:
		await frames(1)
	await physics_frames(2)
	return float(Time.get_ticks_usec() - t0) / 1000000.0


## Holds the sky at noon for the pictures. The planet view stops writing the clock; the sim is
## not stepped.
func noon() -> void:
	var pv: Node = world.get_node_or_null(^"PlanetView")
	if pv != null:
		pv.set_process(false)
	var light: float = 2.0 / 3.0
	if Game.data != null and Game.data.planet != null and Game.data.planet.day_ticks > 0:
		light = float(Game.data.planet.light_ticks) / float(Game.data.planet.day_ticks)
	const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
	AtmoGlobals.set_value(&"day_time", light * 0.42)
	AtmoGlobals.set_value(&"sun_factor", 1.0)
	await frames(3)


# --- pictures -----------------------------------------------------------------------------------

func aim(eye: Vector3, target: Vector3, fov: float = 50.0) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.global_position = eye
	var up: Vector3 = Vector3.UP
	if absf((target - eye).normalized().dot(Vector3.UP)) > 0.98:
		up = Vector3.FORWARD
	cam.look_at(target, up)


## Orthographic, straight down over `centre`, `size` metres from top to bottom of the picture.
func top(centre: Vector3, size: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), centre + Vector3(0.0, 200.0, 0.0))


## Renders the sub viewport at `w` x `h` with `text` in its top-left corner.
func capture(text: String, w: int, h: int) -> Image:
	shot.size = Vector2i(w, h)
	caption.text = text
	caption.size = Vector2(float(w) - 28.0, 60.0)
	await frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = shot.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Lays `tiles` out `cols` across and saves the sheet as sheets/`file_name`.
func save_sheet(file_name: String, tiles: Array[Image], cols: int) -> String:
	if tiles.is_empty():
		return ""
	var tw: int = tiles[0].get_width()
	var th: int = tiles[0].get_height()
	var rows: int = ceili(float(tiles.size()) / float(cols))
	var sheet: Image = Image.create(tw * cols, th * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.08, 0.08, 0.09))
	for i: int in range(tiles.size()):
		var t: Image = tiles[i]
		if t.get_width() != tw or t.get_height() != th:
			t.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(t, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	var longest: int = maxi(sheet.get_width(), sheet.get_height())
	if longest > SHEET_MAX:
		var k: float = float(SHEET_MAX) / float(longest)
		sheet.resize(int(sheet.get_width() * k), int(sheet.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var path: String = ProjectSettings.globalize_path(SHEET_DIR) + file_name
	var err: int = sheet.save_png(path)
	print("sheet %s %dx%d err=%d" % [path, sheet.get_width(), sheet.get_height(), err])
	sheet_paths.append(path)
	return path


func unlit(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.no_depth_test = true
	m.render_priority = 10
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A numbered tag over `pos` for the top-down map, drawn over everything.
func tag(pos: Vector3, text: String, color: Color, size_px: int = 64) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = size_px
	l.outline_size = 18
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 1)
	l.no_depth_test = true
	l.render_priority = 20
	l.outline_render_priority = 19
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.03
	l.position = pos + Vector3(0.0, 3.0, 0.0)
	marks.add_child(l)


## The outline of a ground rectangle (x, z) at height `y`, `width` metres thick.
func outline(rect: Rect2, y: float, color: Color, width: float = 0.06) -> void:
	var mat: StandardMaterial3D = unlit(color)
	var edges: Array[Array] = [
		[Vector3(rect.position.x, y, rect.position.y), Vector3(rect.end.x, y, rect.position.y)],
		[Vector3(rect.end.x, y, rect.position.y), Vector3(rect.end.x, y, rect.end.y)],
		[Vector3(rect.end.x, y, rect.end.y), Vector3(rect.position.x, y, rect.end.y)],
		[Vector3(rect.position.x, y, rect.end.y), Vector3(rect.position.x, y, rect.position.y)],
	]
	for e: Array in edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		var d: Vector3 = b - a
		box.size = Vector3(absf(d.x) + width, width * 0.5, absf(d.z) + width)
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = (a + b) * 0.5
		marks.add_child(mi)


## A ring of radius `r` round `centre` at height `y`.
func ring(centre: Vector3, r: float, color: Color, width: float = 0.3) -> void:
	var mat: StandardMaterial3D = unlit(color)
	var n: int = 48
	for i: int in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var p0: Vector3 = centre + Vector3(cos(a0), 0.0, sin(a0)) * r
		var p1: Vector3 = centre + Vector3(cos(a1), 0.0, sin(a1)) * r
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(width, width * 0.5, p0.distance_to(p1) + width)
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marks.add_child(mi)
		mi.global_position = (p0 + p1) * 0.5
		mi.look_at(p1, Vector3.UP)


## A 1.7 m stand-in for the pioneer, feet at `foot`.
func figure(foot: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = FIGURE_RADIUS
	cap.height = FIGURE_HEIGHT
	mi.mesh = cap
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.75, 1.0)
	mi.material_override = m
	mi.position = foot + Vector3(0.0, FIGURE_HEIGHT * 0.5, 0.0)
	stage.add_child(mi)
	return mi


func clear_marks() -> void:
	for c: Node in marks.get_children():
		c.queue_free()


func clear_stage() -> void:
	for c: Node in stage.get_children():
		c.queue_free()


# --- sim helpers --------------------------------------------------------------------------------

func send(cmd: Dictionary) -> Dictionary:
	var r: Dictionary = Game.send(cmd)
	if not bool(r.get("ok", false)):
		print("  note: %s refused with %s" % [str(cmd.get("type", "")), str(r.get("error", ""))])
	return r


func place(def_id: StringName, origin: Vector2i, rotation: int) -> int:
	var r: Dictionary = send(Cmd.place(def_id, origin, rotation))
	return int(r.get("id", 0))


func view(id: int) -> Node3D:
	return views.call(&"view", id) as Node3D


func view_at(cell: Vector2i) -> Node3D:
	return view(Game.sim.entity_at(cell))


## The visible meshes of the view of entity `id` in world space.
func view_soup(id: int, skip: Array[String] = []) -> Geo.Soup:
	var v: Node3D = view(id)
	if v == null:
		return Geo.Soup.new()
	var model: Node3D = v.get(&"model") as Node3D
	return Geo.soup_of(model, model.global_transform, skip)


func space() -> PhysicsDirectSpaceState3D:
	return world.get_world_3d().direct_space_state


func ray_down(x: float, z: float, mask: int, exclude: Array[RID] = []) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -60.0, z), mask)
	q.exclude = exclude
	return space().intersect_ray(q)


func fmt_cell(c: Vector2i) -> String:
	return "cell (%d, %d)" % [c.x, c.y]
