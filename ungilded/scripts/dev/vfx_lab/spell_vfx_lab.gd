extends Control

@export_file("*.json") var catalog_path: String
@export_dir var capture_path: String
@export var lane_paths: Array[NodePath]
@export var effect_choice: OptionButton
@export var pixel_choice: OptionButton
@export var replay_button: Button
@export var pause_button: Button
@export var slow_button: CheckButton
@export var loop_button: CheckButton
@export var bright_button: CheckButton
@export var close_button: CheckButton
@export var capture_button: Button
@export var spell_range_button: Button
@export_file("*.tscn") var spell_range_path: String
@export var scale_slider: HSlider
@export var height_slider: HSlider
@export var palette_choice: OptionButton
@export var comparison_button: CheckButton
@export var status: Label
@export var replay_seconds: float = 3.2
@export var initial_effect: int = 0

var entries: Array[Dictionary] = []
var lanes: Array[VfxLabLane] = []
var elapsed: float = 0.0
var selected: int = 0
var paused: bool = false
var failures: int = 0
var finished: bool = false

func _ready() -> void:
	get_viewport().use_hdr_2d = false
	for path: NodePath in lane_paths:
		lanes.append(get_node(path) as VfxLabLane)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
	if not parsed is Array:
		push_error("VFX lab catalog is missing. Run import_effectblocks.py.")
		return
	for entry: Dictionary in parsed:
		entries.append(entry)
		effect_choice.add_item(String(entry.name))
	selected = clampi(initial_effect, 0, entries.size() - 1)
	effect_choice.select(selected)
	effect_choice.item_selected.connect(_select)
	replay_button.pressed.connect(replay)
	pause_button.pressed.connect(_pause)
	slow_button.toggled.connect(_set_speed)
	bright_button.toggled.connect(_set_bright)
	close_button.toggled.connect(_set_close)
	pixel_choice.item_selected.connect(_set_pixels)
	scale_slider.value_changed.connect(func(_value: float) -> void: replay())
	height_slider.value_changed.connect(func(_value: float) -> void: replay())
	palette_choice.item_selected.connect(func(_index: int) -> void: replay())
	comparison_button.toggled.connect(_set_comparison)
	capture_button.pressed.connect(capture)
	spell_range_button.pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file(spell_range_path))
	_set_comparison(comparison_button.button_pressed)
	_set_pixels(pixel_choice.selected)
	replay()
	if OS.get_cmdline_user_args().has("--vfx-lab-test"):
		if DisplayServer.get_name() != "headless":
			get_window().set_flag(Window.FLAG_NO_FOCUS, true)
		_run_tests.call_deferred()
	elif OS.get_cmdline_user_args().has("--vfx-lab-preview"):
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
		_capture_preview.call_deferred()

func _process(delta: float) -> void:
	if entries.is_empty():
		return
	elapsed += delta
	status.text = "%d effects   /   %.2f s   /   Scale %.2f   /   Height %.2f m" % [entries.size(), elapsed, scale_slider.value, height_slider.value]
	if not finished and elapsed >= replay_seconds:
		finished = true
		for lane: VfxLabLane in lanes:
			lane.clear_effect()
		if loop_button.button_pressed:
			replay()

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _select(index: int) -> void:
	selected = index
	replay()

func replay() -> void:
	if entries.is_empty():
		return
	elapsed = 0.0
	finished = false
	for lane: VfxLabLane in lanes:
		if not lane.visible:
			continue
		var palette: String = ["", "fire", "ice", "green", "gold", "arcane"][palette_choice.selected]
		lane.play(entries[selected], scale_slider.value, height_slider.value, palette)

func _pause() -> void:
	paused = not paused
	pause_button.text = "Resume" if paused else "Pause"
	_set_speed(slow_button.button_pressed)

func _set_speed(slow: bool) -> void:
	Engine.time_scale = 0.0 if paused else 0.25 if slow else 1.0

func _set_bright(bright: bool) -> void:
	for lane: VfxLabLane in lanes:
		lane.set_bright(bright)

func _set_close(close_view: bool) -> void:
	for lane: VfxLabLane in lanes:
		lane.set_close(close_view)

func _set_pixels(index: int) -> void:
	var resolution: int = [64, 128, 256][index]
	for lane: VfxLabLane in lanes:
		lane.set_resolution(resolution)

func _set_comparison(compare: bool) -> void:
	for index: int in range(lanes.size()):
		lanes[index].set_active(index == 0 or compare)
	pixel_choice.disabled = not compare
	palette_choice.disabled = not compare
	replay()

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_path))
	await RenderingServer.frame_post_draw
	var path: String = capture_path.path_join("vfx_lab_%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	get_viewport().get_texture().get_image().save_png(path)
	print("VFX LAB CAPTURE: ", ProjectSettings.globalize_path(path))

func _capture_preview() -> void:
	await get_tree().create_timer(0.45).timeout
	await capture()
	get_tree().quit()

func _check(label: String, passed: bool) -> void:
	print("  [PASS] " if passed else "  [FAIL] ", label)
	if not passed:
		failures += 1

func _run_tests() -> void:
	loop_button.button_pressed = false
	_check("Stock 3D is the default view", lanes[0].visible and not lanes[1].visible and not lanes[2].visible
		and lanes[1].effect_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	comparison_button.button_pressed = true
	_check("Catalog contains reusable pack and Ungilded effects", entries.size() >= 95)
	for entry: Dictionary in entries:
		_check("Loads " + String(entry.name), ResourceLoader.load(String(entry.scene)) is PackedScene)
	if DisplayServer.get_name() == "headless":
		print("VFX LAB: render checks require a windowed renderer")
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.3).timeout
	# The same seed, camera, times and scale are used in all three treatment columns.
	var samples: Array[int] = [0, 1, 2, 3, 4, 5, entries.size() - 5, entries.size() - 4]
	var records: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_path))
	for sample: int in samples:
		selected = sample
		effect_choice.select(sample)
		for close_view: bool in [false, true]:
			close_button.button_pressed = close_view
			_set_close(close_view)
			for bright: bool in [false, true]:
				if bright and close_view:
					continue
				bright_button.button_pressed = bright
				_set_bright(bright)
				replay()
				var previous: float = 0.0
				for instant: float in [0.12, 0.4, 0.9, 1.8, 3.35]:
					await get_tree().create_timer(instant - previous).timeout
					await RenderingServer.frame_post_draw
					previous = instant
					for column: int in range(lanes.size()):
						var lane: VfxLabLane = lanes[column]
						var viewport: SubViewport = lane.stage_camera.get_viewport() as SubViewport
						var file: String = "%02d_%s_%s_%03d_%d.png" % [sample, "close" if close_view else "game",
							"bright" if bright else "dark", int(instant * 100), column]
						var image: Image = viewport.get_texture().get_image()
						_check("Rendered " + file, not image.is_empty() and image.save_png(capture_path.path_join(file)) == OK)
						records.append({"sample": sample, "name": entries[sample].name, "close": close_view,
							"bright": bright, "time": instant, "column": column, "file": file})
						_check("Single live effect in " + str(column), lane.stage_effects.get_child_count()
							+ lane.isolated_effects.get_child_count() <= 1)
				_check("Playback reaches an empty end frame", lanes.all(func(lane: VfxLabLane) -> bool:
					return lane.stage_effects.get_child_count() + lane.isolated_effects.get_child_count() + lane.support_root.get_child_count() == 0))
				await capture()
	# Restart while alive, cancel while alive, pause/resume and release are separate lifecycle checks.
	for attempt: int in range(3):
		replay()
		await get_tree().create_timer(0.2).timeout
	_pause()
	var frozen: float = elapsed
	await get_tree().create_timer(0.15, true, false, true).timeout
	_check("Pause stops the shared timeline", is_equal_approx(frozen, elapsed))
	_pause()
	pixel_choice.select(0)
	pixel_choice.item_selected.emit(0)
	_check("Pixel control changes the effect viewport", lanes[1].effect_viewport.size == Vector2i(64, 64))
	pixel_choice.select(2)
	pixel_choice.item_selected.emit(2)
	for lane: VfxLabLane in lanes:
		lane.clear_effect()
	await get_tree().process_frame
	_check("Cleanup removes all effect roots", lanes.all(func(lane: VfxLabLane) -> bool:
		return lane.stage_effects.get_child_count() + lane.isolated_effects.get_child_count() + lane.support_root.get_child_count() == 0))
	var manifest: FileAccess = FileAccess.open(capture_path.path_join("captures.json"), FileAccess.WRITE)
	manifest.store_string(JSON.stringify(records, "\t"))
	manifest.close()
	print("VFX LAB RESULT: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	get_tree().quit(0 if failures == 0 else 1)
