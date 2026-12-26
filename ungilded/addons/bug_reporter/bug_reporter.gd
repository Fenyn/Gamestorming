extends Node
## Dev-only bug reporter. bug_reporter.tscn is autoloaded as "BugReporter" (the plugin does this).
##
## Press the hotkey (F1 by default) while playing. The current frame is grabbed
## before any UI opens, the game pauses, and a panel takes a note. Each report is
## written to the inbox folder and posted to the bug channel server
## (tools/bug-channel), which pushes it into the running Claude Code session.
##
## The node frees itself in release builds, so nothing here runs for players.
##
## Project settings (all optional):
##   bug_reporter/enabled       bool    default true
##   bug_reporter/hotkey        int     default KEY_F1
##   bug_reporter/port          int     default 8790
##   bug_reporter/inbox_dir     String  default "res://.bug-inbox"
##   bug_reporter/log_lines     int     default 200
##
## Game state for repro: register providers from game code, for example
##   if has_node("/root/BugReporter"):
##       get_node("/root/BugReporter").add_state_provider("run", func() -> Dictionary:
##           return {"seed": run_seed, "save_file": "user://save_1.json"})
## A provider that returns a "save_file" key gets that file copied into the report.

signal report_written(report_dir: String)
signal reply_received(report_id: String, text: String)

const REPLY_POLL_SECONDS: float = 2.0
const REPLY_POLL_OFFLINE_SECONDS: float = 10.0

@onready var _panel: BugReportPanel = %Panel
@onready var _send_request: HTTPRequest = %SendRequest
@onready var _poll_request: HTTPRequest = %PollRequest
@onready var _poll_timer: Timer = %PollTimer
@onready var _screen_colors: SubViewport = %ScreenColors
@onready var _linear_frame: TextureRect = %LinearFrame

var _providers: Dictionary = {}
var _held: Array[String] = []
var _shot: Image = null
var _was_paused: bool = false
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _port: int = 8790
var _hotkey: int = KEY_F1
var _last_reply_id: int = 0
var _pending_send: Array[String] = []


func _ready() -> void:
	if not OS.is_debug_build() or not bool(ProjectSettings.get_setting("bug_reporter/enabled", true)):
		set_process_input(false)
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_port = int(ProjectSettings.get_setting("bug_reporter/port", 8790))
	_hotkey = int(ProjectSettings.get_setting("bug_reporter/hotkey", KEY_F1))

	_panel.send_pressed.connect(_on_send_pressed)
	_panel.hold_pressed.connect(_on_hold_pressed)
	_panel.send_batch_pressed.connect(_on_send_batch_pressed)
	_panel.close_pressed.connect(close)
	_send_request.request_completed.connect(_on_send_completed)
	_poll_request.request_completed.connect(_on_poll_completed)
	_poll_timer.wait_time = REPLY_POLL_SECONDS
	_poll_timer.start()
	_poll_timer.timeout.connect(_poll_replies)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == _hotkey:
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			open()


## Adds a callable that returns a Dictionary of game state for repro.
func add_state_provider(key: String, provider: Callable) -> void:
	_providers[key] = provider


func remove_state_provider(key: String) -> void:
	_providers.erase(key)


func is_open() -> bool:
	return _panel != null and _panel.is_open()


func open() -> void:
	# A frame is already on its way to the panel.
	if _shot != null:
		return
	# Grab the frame first so the panel is not in the shot.
	_shot = get_viewport().get_texture().get_image()
	_was_paused = get_tree().paused
	get_tree().paused = true
	# With hdr_2d the frame is linear. Store the sRGB picture the screen showed.
	if get_viewport().use_hdr_2d:
		_shot = await _to_screen_colors(_shot)
	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.open_with(_shot, _held.size())


## Turns a linear frame into sRGB on the GPU at full precision. An 8-bit picture has too few dark
## steps to be brightened afterwards, and Image.linear_to_srgb() only takes 8-bit pictures.
func _to_screen_colors(linear: Image) -> Image:
	_screen_colors.size = linear.get_size()
	_linear_frame.texture = ImageTexture.create_from_image(linear)
	_screen_colors.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var screen: Image = _screen_colors.get_texture().get_image()
	_linear_frame.texture = null
	return screen


func close() -> void:
	if not is_open():
		return
	_panel.close_panel()
	get_tree().paused = _was_paused
	Input.mouse_mode = _prev_mouse_mode
	_shot = null


func _on_send_pressed(note: String, marked: Image) -> void:
	var dir: String = _write_report(note, marked, false)
	if dir.is_empty():
		return
	_post_reports([dir], false)
	close()


func _on_hold_pressed(note: String, marked: Image) -> void:
	var dir: String = _write_report(note, marked, true)
	if dir.is_empty():
		return
	_held.append(dir)
	_panel.show_toast("Held: %d" % _held.size())
	close()


func _on_send_batch_pressed(note: String, marked: Image) -> void:
	if not note.strip_edges().is_empty() or marked != null:
		var dir: String = _write_report(note, marked, true)
		if not dir.is_empty():
			_held.append(dir)
	if _held.is_empty():
		return
	_post_reports(_held.duplicate(), true)
	_held.clear()
	close()


# --- Report files ---------------------------------------------------------

func _inbox_root() -> String:
	var configured: String = String(ProjectSettings.get_setting("bug_reporter/inbox_dir", "res://.bug-inbox"))
	var root: String = ProjectSettings.globalize_path(configured)
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		# Exported debug builds cannot write to res://.
		root = ProjectSettings.globalize_path("user://bug-inbox")
		DirAccess.make_dir_recursive_absolute(root)
	# Keep Godot from importing the screenshots.
	var gdignore: String = root.path_join(".gdignore")
	if not FileAccess.file_exists(gdignore):
		var f: FileAccess = FileAccess.open(gdignore, FileAccess.WRITE)
		if f != null:
			f.close()
	return root


func _write_report(note: String, marked: Image, held: bool) -> String:
	if _shot == null:
		return ""
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d%02d%02d-%02d%02d%02d-%03d" % [
		now.year, now.month, now.day, now.hour, now.minute, now.second,
		Time.get_ticks_msec() % 1000]
	var report_id: String = "%s-%s" % [_project_slug(), stamp]
	var dir: String = _inbox_root().path_join(report_id)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		_panel.show_toast("Could not write %s" % dir)
		return ""

	var files: Array[String] = ["shot.png"]
	_shot.save_png(dir.path_join("shot.png"))
	if marked != null:
		marked.save_png(dir.path_join("marked.png"))
		files.append("marked.png")
	if _copy_log_tail(dir.path_join("log.txt")):
		files.append("log.txt")

	var state: Dictionary = {}
	for key: String in _providers:
		var provider: Callable = _providers[key]
		if not provider.is_valid():
			continue
		var value: Variant = provider.call()
		state[key] = value
		if value is Dictionary and (value as Dictionary).has("save_file"):
			var src: String = String((value as Dictionary)["save_file"])
			var dst_name: String = "save_%s.%s" % [key, src.get_extension()]
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(src), dir.path_join(dst_name)) == OK:
				files.append(dst_name)

	var report: Dictionary = {
		"id": report_id,
		"note": note.strip_edges(),
		"held_for_batch": held,
		"created_local": Time.get_datetime_string_from_system(false, true),
		"project_name": String(ProjectSettings.get_setting("application/config/name", "")),
		"project_dir": ProjectSettings.globalize_path("res://"),
		"scene": _current_scene_path(),
		"engine": Engine.get_version_info().string,
		"platform": OS.get_name(),
		"viewport_size": _vec_to_array(get_viewport().get_visible_rect().size),
		"window_size": _vec_to_array(Vector2(DisplayServer.window_get_size())),
		"mouse_position": _vec_to_array(get_viewport().get_mouse_position()),
		"fps": Engine.get_frames_per_second(),
		"frames_drawn": Engine.get_frames_drawn(),
		"msec_since_start": Time.get_ticks_msec(),
		"camera": _camera_info(),
		"game_state": state,
		"files": files,
	}
	var f: FileAccess = FileAccess.open(dir.path_join("report.json"), FileAccess.WRITE)
	if f == null:
		_panel.show_toast("Could not write report.json")
		return ""
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	report_written.emit(dir)
	return dir


func _copy_log_tail(dst: String) -> bool:
	var log_path: String = String(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var src: FileAccess = FileAccess.open(log_path, FileAccess.READ)
	if src == null:
		return false
	var lines: PackedStringArray = src.get_as_text().split("\n")
	src.close()
	var keep: int = int(ProjectSettings.get_setting("bug_reporter/log_lines", 200))
	var start: int = maxi(0, lines.size() - keep)
	var out: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string("\n".join(lines.slice(start)))
	out.close()
	return true


func _project_slug() -> String:
	var name: String = ProjectSettings.globalize_path("res://").trim_suffix("/").get_file()
	return name.to_lower().replace(" ", "-")


func _current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path


func _camera_info() -> Dictionary:
	var info: Dictionary = {}
	var cam2d: Camera2D = get_viewport().get_camera_2d()
	if cam2d != null:
		info["camera_2d"] = {
			"path": String(cam2d.get_path()),
			"position": _vec_to_array(cam2d.global_position),
			"zoom": _vec_to_array(cam2d.zoom),
		}
	var cam3d: Camera3D = get_viewport().get_camera_3d()
	if cam3d != null:
		var origin: Vector3 = cam3d.global_position
		var rot: Vector3 = cam3d.global_rotation_degrees
		info["camera_3d"] = {
			"path": String(cam3d.get_path()),
			"position": [origin.x, origin.y, origin.z],
			"rotation_degrees": [rot.x, rot.y, rot.z],
			"fov": cam3d.fov,
		}
	return info


func _vec_to_array(v: Vector2) -> Array[float]:
	return [v.x, v.y]


# --- Channel server -------------------------------------------------------

func _post_reports(dirs: Array[String], batch: bool) -> void:
	if _send_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		# A send is in flight. The files are on disk, so /bug-inbox still finds them.
		_pending_send.append_array(dirs)
		return
	var body: String = JSON.stringify({"reports": dirs, "batch": batch})
	var headers: PackedStringArray = ["Content-Type: application/json"]
	var err: Error = _send_request.request(
		"http://127.0.0.1:%d/report" % _port, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_panel.show_toast("Saved to inbox. Channel offline.")


func _on_send_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_panel.show_toast("Sent")
	else:
		_panel.show_toast("Saved to inbox. Channel offline.")
	if not _pending_send.is_empty():
		var next: Array[String] = _pending_send.duplicate()
		_pending_send.clear()
		_post_reports.call_deferred(next, next.size() > 1)


func _poll_replies() -> void:
	if _poll_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_poll_request.request("http://127.0.0.1:%d/replies?after=%d" % [_port, _last_reply_id])


func _on_poll_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_poll_timer.wait_time = REPLY_POLL_OFFLINE_SECONDS
		return
	_poll_timer.wait_time = REPLY_POLL_SECONDS
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Array:
		return
	for item: Variant in parsed:
		if not item is Dictionary:
			continue
		var reply: Dictionary = item
		_last_reply_id = maxi(_last_reply_id, int(reply.get("id", 0)))
		var report_id: String = String(reply.get("report_id", ""))
		var text: String = String(reply.get("text", ""))
		_panel.add_reply(text)
		reply_received.emit(report_id, text)
