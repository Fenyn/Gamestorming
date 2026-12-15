extends RefCounted
## Dev tool: frames in reading order, each numbered under it, on PNG sheets at most `MAX_SIDE` px a
## side. More sheets get `_2`, `_3` before the extension.

const Pal = preload("res://scripts/ui/pal.gd")

const MAX_SIDE: int = 1900
const GAP: int = 2
const LABEL_H: int = 14
## 3x5 digits, row-major.
const DIGITS: Array[String] = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
	"101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]


## Saves the sheets and prints each one. "" when done, else why not.
@warning_ignore("integer_division")
static func save(frames: Array[Image], path: String) -> String:
	if frames.is_empty():
		return "no frames"
	var fw: int = frames[0].get_width()
	var fh: int = frames[0].get_height() + LABEL_H
	var cols: int = maxi(1, (MAX_SIDE + GAP) / (fw + GAP))
	var rows: int = maxi(1, (MAX_SIDE + GAP) / (fh + GAP))
	var per: int = cols * rows
	var sheet_count: int = ceili(float(frames.size()) / float(per))
	for s: int in range(sheet_count):
		var count: int = mini(per, frames.size() - s * per)
		var used_rows: int = ceili(float(count) / float(cols))
		var w: int = mini(count, cols) * (fw + GAP) - GAP
		var h: int = used_rows * (fh + GAP) - GAP
		var sheet: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		sheet.fill(Pal.INK)
		for k: int in range(count):
			var i: int = s * per + k
			var at: Vector2i = Vector2i((k % cols) * (fw + GAP), (k / cols) * (fh + GAP))
			sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frames[i].get_size()), at)
			_print_number(sheet, i, at + Vector2i(2, fh - LABEL_H + 2))
		var out: String = path if s == 0 else path.get_basename() + "_%d.%s" % [s + 1, path.get_extension()]
		var err: int = sheet.save_png(out)
		if err != OK:
			return "saving %s failed: %d" % [out, err]
		print("SHEET %s (%dx%d, frames %d to %d)" % [out, w, h, s * per, s * per + count - 1])
	return ""


static func _print_number(img: Image, n: int, at: Vector2i) -> void:
	var text: String = str(n)
	for k: int in range(text.length()):
		var glyph: String = DIGITS[int(text[k])]
		for gy: int in range(5):
			for gx: int in range(3):
				if glyph[gy * 3 + gx] != "1":
					continue
				for dy: int in range(2):
					for dx: int in range(2):
						img.set_pixel(at.x + k * 8 + gx * 2 + dx, at.y + gy * 2 + dy, Pal.TEXT)
