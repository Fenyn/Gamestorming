extends SceneTree
## Builds contact sheets of the HUD icons: each icon at 96 px and 48 px with its id, on mid-grey and on #12161c.
## Run off-screen:
##   godot --path advance-party --position -4000,-4000 -s scenes/dev/icons/contact_sheet.gd

const ICON_DIR: String = "res://assets/ui/icons/"
const OUT_DIR: String = "res://scenes/dev/icons/sheets/"
const CELL: Vector2i = Vector2i(160, 128)
const COLUMNS: int = 11
const BACKGROUNDS: Array = [Color(0.5, 0.5, 0.5), Color("#12161c")]


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run()


func _ids(sub: String) -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(ICON_DIR + sub):
		if f.ends_with(".png"):
			out.append(f.get_basename())
	return out


func _run() -> void:
	await process_frame
	var items: Array = []
	for id: Variant in _ids("items"):
		items.append(["items", id])
	for id2: Variant in _ids("fluids"):
		items.append(["fluids", id2])
	var machines: Array = []
	for id3: Variant in _ids("machines"):
		machines.append(["machines", id3])
	await _sheet("machines", machines)
	await _sheet("items", items)
	quit()


func _sheet(sheet_name: String, entries: Array) -> void:
	var rows: int = ceili(float(entries.size()) / float(COLUMNS))
	var band_h: int = rows * CELL.y
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(CELL.x * COLUMNS, band_h * BACKGROUNDS.size())
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for b: int in range(BACKGROUNDS.size()):
		var bg: ColorRect = ColorRect.new()
		bg.color = BACKGROUNDS[b] as Color
		bg.position = Vector2(0, b * band_h)
		bg.size = Vector2(vp.size.x, band_h)
		vp.add_child(bg)
		for i: int in range(entries.size()):
			var e: Array = entries[i] as Array
			var origin: Vector2 = Vector2((i % COLUMNS) * CELL.x, b * band_h + (i / COLUMNS) * CELL.y)
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(ICON_DIR + (e[0] as String) + "/" + (e[1] as String) + ".png"))
			for s: int in [96, 48]:
				var copy: Image = img.duplicate() as Image
				copy.resize(s, s, Image.INTERPOLATE_LANCZOS)
				var tr: TextureRect = TextureRect.new()
				tr.texture = ImageTexture.create_from_image(copy)
				tr.position = origin + Vector2(4.0 if s == 96 else 106.0, 4.0 if s == 96 else 28.0)
				vp.add_child(tr)
			var label: Label = Label.new()
			label.text = e[1] as String
			label.add_theme_font_size_override("font_size", 12)
			label.add_theme_color_override("font_color", Color.WHITE)
			label.position = origin + Vector2(4.0, 104.0)
			vp.add_child(label)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var out: Image = vp.get_texture().get_image()
	out.save_png(ProjectSettings.globalize_path(OUT_DIR + sheet_name + ".png"))
	print("saved ", OUT_DIR, sheet_name, ".png ", out.get_size())
	vp.queue_free()
