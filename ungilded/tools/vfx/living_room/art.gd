extends SceneTree
## Draws the moth and the cobwebs of an old room, pixel by pixel on locked colours, and saves them to assets/fx/living.
##   Godot --headless --path . -s tools/vfx/living_room/art.gd
const TO := "res://assets/fx/living/"
## 1 pale wing, 2 wing, 3 wing's dark edge, 4 body. 0 is clear.
const MOTH_COLOURS := ["00000000", "d9c7a0", "b09a72", "7a6548", "4a3b2c"]
const WEB_COLOURS := ["00000000", "c9cdd0", "9aa0a6", "6e747b"]
## Four frames of 9 x 7, each with a clear edge so none shows a line of the next: wings up, half, down, half.
const MOTH := [
	["020000020", "012000210", "011303110", "001343100", "000242000", "000040000", "000000000"],
	["000000000", "120000021", "211303112", "021343120", "000242000", "000040000", "000000000"],
	["000000000", "000000000", "001303100", "021343120", "211242112", "120040021", "300000003"],
	["000000000", "120000021", "211303112", "021343120", "000242000", "000040000", "000000000"]]


func _initialize() -> void:
	var moth := Image.create_empty(44, 9, false, Image.FORMAT_RGBA8)
	for f in 4:
		for y in 7:
			for x in 9:
				moth.set_pixel(f * 11 + x + 1, y + 1, Color(MOTH_COLOURS[int(MOTH[f][y][x])]))
	save(moth, "moth", MOTH_COLOURS)
	save(corner(44, 5, 7), "cobweb_corner", WEB_COLOURS)
	save(corner(30, 4, 21), "cobweb_small", WEB_COLOURS)
	save(strand(), "cobweb_strand", WEB_COLOURS)
	quit()


func save(picture: Image, name: String, colours: Array) -> void:
	for y in picture.get_height():
		for x in picture.get_width():
			assert(picture.get_pixel(x, y).to_html(true) in colours.map(func(c): return Color(c).to_html(true)))
	var t := ImageTexture.create_from_image(picture)
	ResourceSaver.save(t, TO + name + ".res", ResourceSaver.FLAG_COMPRESS)


func dot(picture: Image, p: Vector2, c: int) -> void:
	var at := Vector2i(p.round())
	if Rect2i(Vector2i.ZERO, picture.get_size()).has_point(at): picture.set_pixelv(at, Color(WEB_COLOURS[c]))


func line(picture: Image, a: Vector2, b: Vector2, c: int) -> void:
	var n := int(maxf(absf(a.x - b.x), absf(a.y - b.y)))
	for i in n + 1: dot(picture, a.lerp(b, float(i) / maxf(n, 1)), c)


## An old web in an upper left corner: threads that run out from it, sagging rungs between them, and torn places.
func corner(wide: int, threads: int, start: int) -> Image:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = start
	var p := Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8)
	var ends := []
	for i in threads:
		var turn := PI / 2.0 * i / (threads - 1)
		var far := wide - 1.0 if i in [0, threads - 1] else (wide - 1.0) * rnd.randf_range(0.72, 1.0)
		ends.append(Vector2(cos(turn), sin(turn)) * far)
	for r in range(1, 7):
		var k := pow(r / 6.5, 1.15)
		for i in threads - 1:
			if r > 2 and rnd.randf() < 0.24: continue
			var a: Vector2 = ends[i] * k
			var b: Vector2 = ends[i + 1] * k
			var sag := (a + b) / 2.0 * (0.86 if r < 5 else 0.8)
			line(p, a, sag, 3 if r % 2 else 2)
			line(p, sag, b, 3 if r % 2 else 2)
	for i in threads: line(p, Vector2.ZERO, ends[i], 1 if i % 2 else 2)
	# Two loose ends hang down.
	for i in 2:
		var top: Vector2 = ends[1 + i] * rnd.randf_range(0.6, 0.9)
		line(p, top, top + Vector2(1, rnd.randi_range(5, 10)), 3)
	return p


## One dusty thread with clots on it.
func strand() -> Image:
	var p := Image.create_empty(7, 40, false, Image.FORMAT_RGBA8)
	for y in 40:
		var x := 3.0 + 1.3 * sin(y * 0.21)
		dot(p, Vector2(x, y), 2 if y % 7 else 3)
		if y in [11, 12, 23, 24, 25, 36, 37, 38]: dot(p, Vector2(x + 1, y), 1)
		if y in [24, 37]: dot(p, Vector2(x - 1, y), 3)
	return p
