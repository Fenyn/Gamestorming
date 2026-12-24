extends "res://tools/vfx/spells/hd/stage.gd"
## Any effect scenes by name, five moments a row on the standing hero.
## Args: --cases=extra-a,extra-b --out=<path without extension>, --film for twenty moments a row instead, --view=<pixels wide>
const CELL: Vector2i = Vector2i(280, 270)
var moments: Array = [0.08, 0.22, 0.42, 0.62, 0.85]

func run() -> void:
	root.size = Vector2i(1600, 900)
	setup()
	if OS.get_cmdline_user_args().has("--film"):
		moments = range(20).map(func(index: int) -> float: return 0.05 + index * 0.0667)
	var cases: PackedStringArray = option("cases", "").split(",", false)
	for frame: int in 20:
		await process_frame
	var sheet: Image = Image.create(CELL.x * moments.size(), CELL.y * cases.size(), false, Image.FORMAT_RGB8)
	for row: int in cases.size():
		await show_scene(cases[row], row, sheet)
	sheet.save_png(option("out", "") + ".png")
	print("SHELF DONE ", cases.size())
	quit()

func show_scene(name: String, row: int, sheet: Image) -> void:
	var at: Vector3 = Vector3(3.5, 0, 5.5)
	var node: Node3D = spawn(name, at)
	stage.add_child(node)
	var clock: float = 0.0
	var next: int = 0
	while next < moments.size():
		if clock >= moments[next] - 0.001:
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			if bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false)):
				image.linear_to_srgb()
			image.convert(Image.FORMAT_RGB8)
			var centre: Vector2 = camera.unproject_position(at + Vector3.UP * 0.85) * (image.get_width() / root.get_visible_rect().size.x)
			var wide: int = int(option("view", "210"))
			var view: Vector2i = Vector2i(wide, wide * CELL.y / CELL.x)
			var part: Image = image.get_region(Rect2i(Vector2i(centre) - view / 2, view))
			part.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i(next * CELL.x, row * CELL.y))
			next += 1
		await process_frame
		clock += 1.0 / 60.0
	await wait(0.35)
	if is_instance_valid(node):
		node.queue_free()
