extends Control
## The event feed: at most `MAX_ROWS` rows, newest at the bottom, on an ink panel. Each row is a
## seat's name in bold, then icons with their numbers (rows from `scripts/duel/describe.gd`). The
## left seat's rows start at the left edge and the right seat's rows end at the right edge, so the
## side says whose row it is even when both seats play one class. Rows of the latest command are in
## the text colour, older rows are dimmer. A row too wide for the panel wraps onto a second row.
## Names and numbers are bold; words are in the regular weight.

const Pal = preload("res://scripts/ui/pal.gd")

const FONT: Font = preload("res://assets/fonts/PixeloidSans.ttf")
const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")
const SIZE: int = 9
const MAX_ROWS: int = 4
const PAD: int = 6
const TOP: int = 3
const PITCH: int = 14
const ICON: int = 16
const ICON_TEXT_GAP: int = 1
const TOKEN_GAP: int = 4
const NAME_GAP: int = 5

## The rows shown, oldest first. Each is {"seat", "name", "tokens", "fresh", "command"}.
var rows: Array[Dictionary] = []

var _command: int = 0


## Adds one command's rows. They become the fresh rows; every earlier row turns dim. Whole commands
## drop off the top until at most `MAX_ROWS` rows are left, so a row never shows without the rest of
## its command. A single command taller than that keeps its first `MAX_ROWS` rows.
func push(command_rows: Array[Dictionary]) -> void:
	if command_rows.is_empty():
		return
	_command += 1
	for r: Dictionary in rows:
		r["fresh"] = false
	for r: Dictionary in command_rows:
		for piece: Dictionary in _wrap(r):
			piece["fresh"] = true
			piece["command"] = _command
			rows.append(piece)
	while rows.size() > MAX_ROWS and int(rows[0]["command"]) != _command:
		var oldest: int = int(rows[0]["command"])
		while not rows.is_empty() and int(rows[0]["command"]) == oldest:
			rows.remove_at(0)
	if rows.size() > MAX_ROWS:
		rows = rows.slice(0, MAX_ROWS)
	queue_redraw()


func clear() -> void:
	rows = []
	queue_redraw()


## Splits a row whose tokens do not fit the panel into rows that do; the later pieces have no name.
func _wrap(row: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var limit: int = int(size.x) - 2 * PAD
	var name: String = str(row.get("name", ""))
	var x: int = 0 if name == "" else _text_w(name, true) + NAME_GAP
	var current: Array = []
	var tokens: Array = row.get("tokens", [])
	for t: Variant in tokens:
		var token: Dictionary = t
		var w: int = _token_w(token)
		if not current.is_empty() and x + w > limit:
			out.append({"seat": row.get("seat", -1), "name": name if out.is_empty() else "", "tokens": current})
			current = []
			x = 0
		current.append(token)
		x += w + TOKEN_GAP
	out.append({"seat": row.get("seat", -1), "name": name if out.is_empty() else "", "tokens": current})
	return out


func _draw() -> void:
	draw_rect(Rect2(Vector2(2, 2), size), Pal.INK)
	draw_style_box(get_theme_stylebox("panel", "NextStrip"), Rect2(Vector2.ZERO, size))
	var ascent: int = int(FONT.get_ascent(SIZE))
	for i: int in range(rows.size()):
		var row: Dictionary = rows[i]
		var fresh: bool = bool(row.get("fresh", false))
		var ink: Color = Pal.TEXT if fresh else Pal.RULE
		var art: Color = Color.WHITE if fresh else Pal.DIM_ART
		var y: int = TOP + i * PITCH
		var base: int = y + 4 + ascent
		var width: int = _row_w(row)
		var x: int = PAD
		if int(row.get("seat", -1)) == 1:
			x = int(size.x) - PAD - width
		var name: String = str(row.get("name", ""))
		if name != "":
			draw_string(FONT_BOLD, Vector2(x, base), name, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Pal.BRIGHT if fresh else Pal.RULE)
			x += _text_w(name, true) + NAME_GAP
		var tokens: Array = row.get("tokens", [])
		for t: Variant in tokens:
			var token: Dictionary = t
			var icon: Texture2D = token.get("icon", null)
			if icon != null:
				var w: int = icon.get_width()
				var h: int = icon.get_height()
				draw_texture(icon, Vector2(x + ((ICON - w) >> 1), y + ((PITCH - h) >> 1)), art)
				x += ICON + ICON_TEXT_GAP
			var text: String = str(token.get("text", ""))
			if text != "":
				var word: bool = _is_word(token)
				draw_string(FONT if word else FONT_BOLD, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, (Pal.BRIGHT if word and fresh else ink))
				x += _text_w(text, not word)
			x += TOKEN_GAP


func _row_w(row: Dictionary) -> int:
	var w: int = 0
	var name: String = str(row.get("name", ""))
	if name != "":
		w += _text_w(name, true) + NAME_GAP
	var tokens: Array = row.get("tokens", [])
	for t: Variant in tokens:
		var token: Dictionary = t
		w += _token_w(token) + TOKEN_GAP
	return maxi(w - TOKEN_GAP, 0)


func _token_w(token: Dictionary) -> int:
	var w: int = 0
	var icon: Texture2D = token.get("icon", null)
	if icon != null:
		w += ICON + ICON_TEXT_GAP
	var text: String = str(token.get("text", ""))
	if text != "":
		w += _text_w(text, not _is_word(token))
	return w


## Words (Extra turn, Surge, a skill's name, a message) are in the regular weight; numbers are bold.
func _is_word(token: Dictionary) -> bool:
	var text: String = str(token.get("text", ""))
	return text != "" and not (text[0] == "+" or text[0] == "-" or text.is_valid_int())


func _text_w(s: String, bold: bool) -> int:
	return int((FONT_BOLD if bold else FONT).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)
