extends "res://tools/vfx/spells/hd/stage.gd"
## Impacts only, for every row of looks.txt (or --cases): four moments a row, in strips of 40.
## Args: --shape=orbit,burst or --cases=a,b, --out=<path without extension> [--bright]
## A blow is over sooner than a spell: --blows looks earlier.
var moments: Array = [0.1, 0.32, 0.7, 1.15] if "--blows" not in OS.get_cmdline_user_args() else [0.03, 0.09, 0.18, 0.32]
const CELL: Vector2i = Vector2i(300, 280)

func run() -> void:
	root.size = Vector2i(1600, 900)
	setup()
	var cases: PackedStringArray = option("cases", "").split(",", false)
	var shapes: PackedStringArray = option("shape", "").split(",", false)
	var rows: Array[PackedStringArray] = []
	for line: String in FileAccess.get_file_as_string("res://tools/vfx/spells/hd/" + option("file", "looks") + ".txt").split("\n"):
		var columns: PackedStringArray = line.strip_edges().split(" ", false)
		if columns.size() >= 6 and not line.begins_with("#") and (columns[0] in cases or columns[2] in shapes):
			rows.append(columns)
	for frame: int in 20:
		await process_frame
	var names: PackedStringArray = []
	var sheet: Image = Image.create(CELL.x * moments.size(), CELL.y * rows.size(), false, Image.FORMAT_RGB8)
	for row: int in rows.size():
		names.append(" ".join(rows[row]))
		await show_look(rows[row], row, sheet)
	sheet.save_png(option("out", "") + ".png")
	var list: FileAccess = FileAccess.open(option("out", "") + ".txt", FileAccess.WRITE)
	list.store_string("\n".join(names))
	list.close()
	print("GALLERY DONE ", rows.size())
	quit()

func show_look(columns: PackedStringArray, row: int, sheet: Image) -> void:
	var area: String = columns[5]
	var own: bool = area.begins_with("emanation") or area.begins_with("cone") or area.begins_with("line")
	var at: Vector3 = Vector3(3.5, 0, 5.5) if own else Vector3(8.5, 0, 4.5)
	var node: Node3D = spawn(("feat-" if option("file", "") == "abilities" else "") + columns[0].replace("+", "-2").replace(":", "-"), at)
	if not own or area.begins_with("emanation"):
		node.rotation.y = PI * 0.5 if columns[4] in ["hit", "hit2", "aim"] else 0.0
	else:
		var aim: Vector3 = Vector3(sin(PI * 0.42), 0, cos(PI * 0.42))
		node.set("CastYaw", PI * 0.42)
		if area.begins_with("cone"):
			at += aim * area.trim_prefix("cone").to_float() * 0.5
			node.position = at
	stage.add_child(node)
	var clock: float = 0.0
	var next: int = 0
	var zoom: float = 1.0 if area == "-" else (2.0 if area.right(1).to_int() < 4 and not area.begins_with("line") else 3.0)
	if columns[2] == "wall":
		zoom = 1.8
	while next < moments.size():
		if clock >= moments[next] - 0.001:
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			if bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false)):
				image.linear_to_srgb()
			image.convert(Image.FORMAT_RGB8)
			var view: Vector2i = Vector2i(Vector2(CELL) * zoom)
			var centre: Vector2 = camera.unproject_position(at + Vector3.UP * 0.7) * (image.get_width() / root.get_visible_rect().size.x)
			var origin: Vector2i = Vector2i(clampi(int(centre.x) - view.x / 2, 0, image.get_width() - view.x), clampi(int(centre.y) - view.y / 2, 0, image.get_height() - view.y))
			var part: Image = image.get_region(Rect2i(origin, view))
			part.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i(next * CELL.x, row * CELL.y))
			next += 1
		await process_frame
		clock += 1.0 / 60.0
	await wait(0.4)
	if is_instance_valid(node):
		node.queue_free()
