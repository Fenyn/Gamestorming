extends RefCounted
## Board DSL for tests (contracts section 3). Load it by path:
##   const Dsl = preload("res://tests/support/board_dsl.gd")
## Cells are separated by spaces, rows by newlines; blank lines and indentation are ignored.
## `R B G Y S` are gems and `..` is empty. A suffix adds a mark and its count: `Rs3` is a Stone
## over red with 3 left, `Rl2` a Lock, `Rf3` a Fuse, `Ro2` Fog. `@n` after the count records the
## run the mark was placed in: `Rf1@4`. Rows and columns in errors are 0-based, as in Vector2i.

const EMPTY: String = ".."


## "" when `text` is a valid board, otherwise the first problem. Never push_errors, so a test
## can check the message.
static func error(text: String) -> String:
	var res: Dictionary = _parse(text, 0)
	return str(res["error"])


## The board `text` describes, owned by `owner`, with empty streams (no next gems). Null with a
## push_error when the text is invalid.
static func parse(text: String, owner: int = 0) -> BoardData:
	var res: Dictionary = _parse(text, owner)
	var problem: String = str(res["error"])
	if problem != "":
		push_error("board DSL: " + problem)
		return null
	var b: BoardData = res["board"]
	return b


## The text form of a board's cells, one row per line, cells separated by one space. The streams
## are not written. `parse(dump(b))` gives back the same cells.
static func dump(data: BoardData) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for r: int in range(data.rows):
		var toks: PackedStringArray = PackedStringArray()
		for c: int in range(data.cols):
			toks.append(token(data.at(Vector2i(c, r))))
		lines.append(" ".join(toks))
	return "\n".join(lines)


static func token(cell: Cell) -> String:
	if cell.gem == Gem.NONE:
		return EMPTY
	var t: String = Gem.letter(cell.gem)
	if cell.mark != Mark.NONE:
		t += Mark.suffix(cell.mark) + str(cell.turns)
		if cell.applied_run >= 0:
			t += "@" + str(cell.applied_run)
	return t


## "RGB" or "R G B" -> [RED, GREEN, BLUE]. Spaces are ignored; any other letter is a push_error.
static func gems(spec: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in range(spec.length()):
		var ch: String = spec[i]
		if ch == " " or ch == "\t":
			continue
		var g: int = Gem.from_letter(ch)
		if g == Gem.NONE:
			push_error("board DSL: '%s' is not a gem letter in '%s'" % [ch, spec])
			continue
		out.append(g)
	return out


## Scripts a column's upcoming gems: the first is shown next and drawn first.
static func script_column(data: BoardData, col: int, spec: String) -> void:
	if col < 0 or col >= data.streams.size():
		push_error("board DSL: column %d is off the board" % col)
		return
	data.streams[col].set_upcoming(gems(spec))


## One spec per column, left to right. An empty spec leaves that column alone.
static func script_columns(data: BoardData, specs: Array[String]) -> void:
	if specs.size() > data.cols:
		push_error("board DSL: %d column specs for %d columns" % [specs.size(), data.cols])
		return
	for c: int in range(specs.size()):
		if specs[c] != "":
			script_column(data, c, specs[c])


## The next-gem row as letters separated by spaces, "." for a column with no next gem.
static func next_row(data: BoardData) -> String:
	var toks: PackedStringArray = PackedStringArray()
	for c: int in range(data.cols):
		toks.append(Gem.letter(data.next_gem(c)))
	return " ".join(toks)


static func _parse(text: String, owner: int) -> Dictionary:
	var rows: Array[PackedStringArray] = []
	for raw: String in text.split("\n"):
		var line: String = raw.replace("\t", " ").strip_edges()
		if line == "":
			continue
		rows.append(line.split(" ", false))
	if rows.is_empty():
		return {"board": null, "error": "no rows"}
	var cols: int = rows[0].size()
	for r: int in range(rows.size()):
		if rows[r].size() != cols:
			return {"board": null, "error": "row %d has %d cells but row 0 has %d" % [r, rows[r].size(), cols]}
	var b: BoardData = BoardData.make(cols, rows.size(), owner)
	for r: int in range(rows.size()):
		for c: int in range(cols):
			var tok: String = rows[r][c]
			var cell: Cell = _cell(tok)
			if cell == null:
				return {"board": null, "error": "row %d col %d: bad token '%s'" % [r, c, tok]}
			b.put(Vector2i(c, r), cell)
	return {"board": b, "error": ""}


## Null when `tok` is not a cell token.
static func _cell(tok: String) -> Cell:
	if tok == EMPTY:
		return Cell.new()
	if tok.length() < 1:
		return null
	var g: int = Gem.from_letter(tok[0])
	if g == Gem.NONE:
		return null
	if tok.length() == 1:
		return Cell.make(g)
	var m: int = Mark.from_suffix(tok[1])
	if m == Mark.NONE:
		return null
	var rest: String = tok.substr(2)
	var run: int = -1
	var at: int = rest.find("@")
	if at >= 0:
		var run_text: String = rest.substr(at + 1)
		rest = rest.substr(0, at)
		if not _digits(run_text):
			return null
		run = int(run_text)
	if not _digits(rest):
		return null
	return Cell.make(g, m, int(rest), run)


static func _digits(s: String) -> bool:
	if s == "":
		return false
	for i: int in range(s.length()):
		if not "0123456789".contains(s[i]):
			return false
	return true
