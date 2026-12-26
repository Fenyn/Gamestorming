extends RefCounted

const LEVEL_CHARS := "0123456789abcdefghijklmnopqrstuvwxyz"
const KINDS := ["enter", "cross", "examine", "chest", "save"]
const PROP_KINDS := ["skeleton", "sigil", "sluice", "grate"]
# Any other prop word is a detail: a scene of that name here, on a floor tile, with the side its wall is on if it has one.
const DETAIL_KIND := 7
const DETAIL_DIR := "res://scenes/props/sewer/"
const SIDED_PROPS := ["sigil", "sluice"]
# Roamer encounter tables, as RoamerTables.cs names them.
const ROAM_TABLES := ["rats", "deep", "first", "sprigjacks", "vipers", "wolf", "grindylow", "boar", "bat", "dire_wolf"]
const DEFAULT_ROAM_RANGE := 3
# Story pack creatures, as PrologueBestiary.cs names them.
const PACK_CREATURES := ["sewer_rat", "vicious_sewer_rat", "dire_sewer_rat", "sewer_tyrant", "rat-swarm"]
# The modes a pack stands in, as PackMark.Mode: both when the line names none.
const PACK_MODES := ["both", "story", "tutorial"]
const RAMP_CHARS := "^v<>"
const ITEM_OF := {".": 0, "#": 1, "P": 2, "~": 3, "%": 4, "=": 5, "^": 6, "v": 6, "<": 6, ">": 6, ",": 7, ":": 8, "o": 9, "|": 10, "*": 11}
const RAMP_ORIENT := {"^": 0, ">": 22, "v": 10, "<": 16}
const FACES := ["n", "e", "s", "w"]
const FACE_STEP := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DEFAULT_YAW := 45
const CHAR_OF_ITEM := {0: ".", 1: "#", 2: "P", 3: "~", 4: "%", 5: "=", 7: ",", 8: ":", 9: "o", 10: "|", 11: "*"}
const CHAR_OF_RAMP_ORIENT := {0: "^", 22: ">", 10: "v", 16: "<"}


static func is_exit_letter(c: String) -> bool:
	return c.length() == 1 and c >= "A" and c <= "Z"


static func is_spot_digit(c: String) -> bool:
	return c.length() == 1 and c >= "1" and c <= "9"


static func level_of(c: String) -> int:
	if c == ".":
		return 0
	return LEVEL_CHARS.find(c)


static func level_char(level: int) -> String:
	if level <= 0:
		return "."
	return LEVEL_CHARS[level]


static func is_id(text: String) -> bool:
	if text.is_empty():
		return false
	for i in text.length():
		var c := text[i]
		if not ((c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_"):
			return false
	return true


static func is_size(word: String) -> bool:
	var dims := word.split("x")
	return dims.size() == 2 and dims[0].is_valid_int() and dims[1].is_valid_int() and int(dims[0]) > 0 and int(dims[1]) > 0


static func prop_word(p: Dictionary) -> String:
	return p.detail if p.kind == DETAIL_KIND else PROP_KINDS[p.kind]


static func is_walkable(c: String) -> bool:
	return not c in ["#", "P", " ", "o", "|"]


static func wall_face_problem(rows: Array, width: int, x: int, y: int, face: int, pillars := false) -> String:
	if y < 0 or y >= rows.size() or x < 0 or x >= width:
		return "tile %d,%d is outside the grid" % [x, y]
	if rows[y][x] != "#" and not (pillars and rows[y][x] == "P"):
		return "tile %d,%d is '%s', expected a wall '#'" % [x, y, rows[y][x]]
	var look: Vector2i = Vector2i(x, y) + FACE_STEP[face]
	if look.y < 0 or look.y >= rows.size() or look.x < 0 or look.x >= width or not is_walkable(rows[look.y][look.x]):
		return "at %d,%d faces %s, which does not look onto a floor tile" % [x, y, FACES[face]]
	return ""


static func format_number(value: float) -> String:
	var text := "%.3f" % value
	return text.rstrip("0").rstrip(".")


static func fail(line_no: int, message: String) -> Dictionary:
	return {"error": "line %d: %s" % [line_no, message]}
