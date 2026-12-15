extends RefCounted
## Shared by the menu screens: the dev flags, the off-screen screenshot and the focus look.

const Pal = preload("res://scripts/ui/pal.gd")

const SHOT_WAIT: float = 0.3


## The value of the first user arg that starts with `prefix` (for example "--dev-shot="), or "".
static func dev_arg(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""


## Keyboard and gamepad focus draws the hover look: the hover box under the text and the bright text.
static func focus_look(c: Control) -> void:
	c.add_theme_stylebox_override("focus", c.get_theme_stylebox("hover", "Button"))
	c.add_theme_color_override("font_focus_color", Pal.BRIGHT)


## Goes off-screen, waits, saves the root viewport at 2x nearest, prints SPIKE RESULT and quits.
static func shoot(node: Node, path: String) -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await node.get_tree().create_timer(SHOT_WAIT).timeout
	var img: Image = node.get_viewport().get_texture().get_image()
	var reason: String = ""
	if img.get_size() != Vector2i(640, 360):
		reason += "image is %s, not 640x360; " % img.get_size()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var err: int = img.save_png(path)
	if err != OK:
		reason += "save failed %d; " % err
	if reason == "":
		print("SPIKE RESULT: PASS")
		node.get_tree().quit(0)
	else:
		print("SPIKE RESULT: FAIL ", reason)
		node.get_tree().quit(1)
