extends RefCounted

const ScreenText = preload("res://tools/world/screen_text.gd")


# Each check returns an empty dictionary when the picture is sound, else a ScreenText.fail result.
static func check_layout(rows: Array, rows_first_line: int, exits: Array, spots: Array, torches: Array, props: Array, roamers: Array = [], packs: Array = []) -> Dictionary:
	var width: int = rows[0].length()
	var seen := {}
	for r in rows.size():
		var row: String = rows[r]
		var line_no := rows_first_line + r
		if row.length() != width:
			return ScreenText.fail(line_no, "row has %d columns, expected %d" % [row.length(), width])
		for x in row.length():
			var c := row[x]
			if ScreenText.is_exit_letter(c) and c != "P":
				var err := _mark(seen, exits, c, "exit", "exit:", line_no, x)
				if not err.is_empty():
					return err
			elif ScreenText.is_spot_digit(c):
				var err := _mark(seen, spots, c, "spot", "spot:", line_no, x)
				if not err.is_empty():
					return err
			elif not (ScreenText.ITEM_OF.has(c) or c == " "):
				return ScreenText.fail(line_no, "column %d: unknown character '%s'" % [x, c])
	for e in exits:
		if not seen.has(e.id):
			return ScreenText.fail(1, "exit %s does not appear in the grid" % e.id)
	for s in spots:
		if not seen.has(s.id):
			return ScreenText.fail(1, "spot %s does not appear in the grid" % s.id)
	var err := _check_torches(rows, width, torches)
	if not err.is_empty():
		return err
	err = _check_props(rows, width, props)
	if not err.is_empty():
		return err
	err = _check_roamers(rows, width, roamers)
	if not err.is_empty():
		return err
	err = _check_packs(rows, width, packs, spots, props)
	if not err.is_empty():
		return err
	for s in spots:
		for z in rows.size():
			var at: int = rows[z].find(s.id)
			if at >= 0 and (at + s.size.x > width or z + s.size.y > rows.size()):
				return ScreenText.fail(1, "spot %s size %dx%d runs off the grid" % [s.id, s.size.x, s.size.y])
	return {}


static func check_heights(heights: Array, first_line: int, row_count: int, width: int) -> Dictionary:
	if heights.size() != row_count:
		return ScreenText.fail(first_line, "height grid has %d rows, expected %d" % [heights.size(), row_count])
	for r in heights.size():
		var row: String = heights[r]
		var line_no := first_line + r
		if row.length() != width:
			return ScreenText.fail(line_no, "height row has %d columns, expected %d" % [row.length(), width])
		for x in row.length():
			if ScreenText.level_of(row[x]) < 0:
				return ScreenText.fail(line_no, "column %d: height must be 0-9, a-z or '.', got '%s'" % [x, row[x]])
	return {}


static func _mark(seen: Dictionary, declared: Array, c: String, noun: String, header: String, line_no: int, x: int) -> Dictionary:
	var known := false
	for d in declared:
		if d.id == c:
			known = true
	if not known:
		return ScreenText.fail(line_no, "column %d: %s %s has no '%s' header" % [x, noun, c, header])
	if seen.has(c):
		return ScreenText.fail(line_no, "column %d: %s %s appears more than once" % [x, noun, c])
	seen[c] = true
	return {}


static func _check_torches(rows: Array, width: int, torches: Array) -> Dictionary:
	var keys := {}
	for t in torches:
		var key := "%d,%d,%d" % [t.x, t.y, t.face]
		if keys.has(key):
			return ScreenText.fail(t.line, "torch at %d,%d facing %s is declared twice" % [t.x, t.y, ScreenText.FACES[t.face]])
		keys[key] = true
		var problem := ScreenText.wall_face_problem(rows, width, t.x, t.y, t.face)
		if problem != "":
			return ScreenText.fail(t.line, "torch " + problem)
	return {}


static func _check_props(rows: Array, width: int, props: Array) -> Dictionary:
	var keys := {}
	for p in props:
		var kind_name := ScreenText.prop_word(p)
		var key := "%d,%d,%s" % [p.x, p.y, kind_name]
		if keys.has(key):
			return ScreenText.fail(p.line, "prop %s at %d,%d is declared twice" % [kind_name, p.x, p.y])
		keys[key] = true
		if p.kind == ScreenText.DETAIL_KIND and p.side >= 0:
			var wall: Vector2i = Vector2i(p.x, p.y) + ScreenText.FACE_STEP[p.side]
			var wall_problem := ScreenText.wall_face_problem(rows, width, wall.x, wall.y, (p.side + 2) % 4, true)
			if wall_problem != "":
				return ScreenText.fail(p.line, "prop %s wall %s" % [kind_name, wall_problem])
		elif p.side >= 0:
			var problem := ScreenText.wall_face_problem(rows, width, p.x, p.y, p.side)
			if problem != "":
				return ScreenText.fail(p.line, "prop " + problem)
			continue
		if p.y < 0 or p.y >= rows.size() or p.x < 0 or p.x >= width:
			return ScreenText.fail(p.line, "prop tile %d,%d is outside the grid" % [p.x, p.y])
		if not ScreenText.is_walkable(rows[p.y][p.x]):
			return ScreenText.fail(p.line, "prop %s tile %d,%d is '%s', expected a floor tile" % [kind_name, p.x, p.y, rows[p.y][p.x]])
	return {}


static func _check_roamers(rows: Array, width: int, roamers: Array) -> Dictionary:
	var keys := {}
	for r in roamers:
		var key := "%d,%d" % [r.x, r.y]
		if keys.has(key):
			return ScreenText.fail(r.line, "roam at %d,%d is declared twice" % [r.x, r.y])
		keys[key] = true
		if r.y < 0 or r.y >= rows.size() or r.x < 0 or r.x >= width:
			return ScreenText.fail(r.line, "roam tile %d,%d is outside the grid" % [r.x, r.y])
		var c: String = rows[r.y][r.x]
		if not ScreenText.is_walkable(c) or c == "~":
			return ScreenText.fail(r.line, "roam tile %d,%d is '%s', expected a floor tile" % [r.x, r.y, c])
	return {}


static func _check_packs(rows: Array, width: int, packs: Array, spots: Array, props: Array) -> Dictionary:
	var keys := {}
	for p in packs:
		var key := "%d,%d" % [p.x, p.y]
		if keys.has(key):
			return ScreenText.fail(p.line, "pack at %d,%d is declared twice" % [p.x, p.y])
		keys[key] = true
		if p.y < 0 or p.y >= rows.size() or p.x < 0 or p.x >= width:
			return ScreenText.fail(p.line, "pack tile %d,%d is outside the grid" % [p.x, p.y])
		var c: String = rows[p.y][p.x]
		if not ScreenText.is_walkable(c) or c == "~":
			return ScreenText.fail(p.line, "pack tile %d,%d is '%s', expected a floor tile" % [p.x, p.y, c])
		var known := false
		for s in spots:
			if s.id == p.spot:
				known = true
		if not known:
			return ScreenText.fail(p.line, "pack belongs to spot %s, which has no 'spot:' header" % p.spot)
		var grate := ScreenText.PROP_KINDS.find("grate")
		for from: Vector2i in p.get("from", []):
			if props.any(func(prop): return prop.x == from.x and prop.y == from.y and prop.kind == grate):
				continue
			return ScreenText.fail(p.line, "pack comes from %d,%d, which has no 'prop: %d %d grate' line" % [from.x, from.y, from.x, from.y])
	return {}
