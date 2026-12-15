extends Control

const BG: Color = Color("#181425")
const SQ_A: Color = Color("#262b44")
const SQ_B: Color = Color("#323353")


func _ready() -> void:
	var path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dev-shot="):
			path = arg.substr(11)
	if path == "":
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await get_tree().create_timer(0.5).timeout
	var code: int = _shoot(path)
	get_tree().quit(code)


func _shoot(path: String) -> int:
	var win: Window = get_window()
	var vp_rect: Vector2 = get_viewport().get_visible_rect().size
	var img: Image = get_viewport().get_texture().get_image()
	print("window size: ", win.size, "  display window size: ", DisplayServer.window_get_size())
	print("viewport visible rect: ", vp_rect)
	print("content_scale_mode: ", win.content_scale_mode, " (2 = viewport)  stretch: ", win.content_scale_stretch, " (1 = integer)  content_scale_size: ", win.content_scale_size)
	print("image size: ", img.get_size())

	var reason: String = ""
	if vp_rect != Vector2(640, 360):
		reason += "visible rect is %s not 640x360; " % vp_rect
	if img.get_size() != Vector2i(640, 360):
		reason += "image is %s not 640x360; " % img.get_size()
	if reason == "":
		for lname: String in ["LabelRegular", "LabelBold"]:
			var lab: Label = get_node(lname)
			var r: Rect2i = Rect2i(lab.get_global_rect())
			var seen: Dictionary = {}
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					seen[img.get_pixel(x, y).to_html(false)] = true
			print("%s rect %s distinct colours: %d %s" % [lname, r, seen.size(), seen.keys()])
			if seen.size() != 2:
				reason += "%s has %d colours; " % [lname, seen.size()]
		var probes: Array = [[Vector2i(40, 40), SQ_A], [Vector2i(63, 63), SQ_A], [Vector2i(64, 40), SQ_B], [Vector2i(64, 63), SQ_B], [Vector2i(39, 40), BG], [Vector2i(40, 39), BG], [Vector2i(135, 135), SQ_A], [Vector2i(136, 135), BG]]
		for p: Array in probes:
			var pos: Vector2i = p[0]
			if img.get_pixelv(pos).to_html(false) != (p[1] as Color).to_html(false):
				reason += "pixel %s is %s; " % [pos, img.get_pixelv(pos).to_html(false)]

	var out: Image = img.duplicate()
	out.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var err: int = out.save_png(path)
	if err != OK:
		reason += "save failed %d; " % err
	if reason == "":
		print("SPIKE RESULT: PASS")
		return 0
	print("SPIKE RESULT: FAIL ", reason)
	return 1
