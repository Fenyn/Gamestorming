extends RefCounted

const ScreenText = preload("res://tools/world/screen_text.gd")
const ScreenValidate = preload("res://tools/world/screen_validate.gd")


# Returns a dictionary with a non-empty "error" key on failure.
static func parse(text: String) -> Dictionary:
	var lines: Array = Array(text.replace("\r\n", "\n").split("\n"))
	if lines.size() > 0 and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	var n := lines.size()
	var h := {
		"screen": "", "biome": "", "seed": "", "start": "", "yaw": ScreenText.DEFAULT_YAW, "floor": 0, "origin": Vector2i.ZERO,
		"exits": [], "spots": [], "torches": [], "props": [], "roamers": [], "packs": [],
	}
	var i := 0
	while i < n and lines[i] != "":
		var err := _parse_header(h, lines[i], i + 1)
		if not err.is_empty():
			return err
		i += 1

	for key in ["screen", "biome", "seed", "start"]:
		if h[key] == "":
			return ScreenText.fail(1, "missing '%s:' header" % key)
	var has_start := false
	for e in h.exits:
		if e.id == h.start:
			has_start = true
	if not has_start:
		return ScreenText.fail(1, "start exit %s has no 'exit:' header" % h.start)
	for e in h.exits:
		var gate: String = e.get("gate", "")
		if gate == "" or gate.find(":") >= 0:
			continue
		var found := false
		for s in h.spots:
			if s.id == gate:
				found = true
		if not found:
			return ScreenText.fail(1, "exit %s is gated by spot %s, which has no 'spot:' header" % [e.id, gate])

	if i >= n:
		return ScreenText.fail(n + 1, "expected a blank line and the role grid after the headers")
	i += 1
	var rows: Array = []
	var rows_first_line := i + 1
	while i < n and lines[i] != "":
		rows.append(lines[i])
		i += 1
	if rows.is_empty():
		return ScreenText.fail(i + 1, "expected the role grid")
	var layout_err := ScreenValidate.check_layout(rows, rows_first_line, h.exits, h.spots, h.torches, h.props, h.roamers, h.packs)
	if not layout_err.is_empty():
		return layout_err

	var heights: Array = []
	if i < n:
		i += 1
		var heights_first_line := i + 1
		while i < n and lines[i] != "":
			heights.append(lines[i])
			i += 1
		var height_err := ScreenValidate.check_heights(heights, heights_first_line, rows.size(), rows[0].length())
		if not height_err.is_empty():
			return height_err
		if i < n:
			return ScreenText.fail(i + 1, "unexpected text after the height grid")

	return {
		"error": "",
		"screen": h.screen,
		"biome": h.biome,
		"seed": int(h.seed),
		"start": h.start,
		"yaw": h.yaw,
		"floor": h.floor,
		"origin": h.origin,
		"exits": h.exits,
		"spots": h.spots,
		"torches": h.torches,
		"props": h.props,
		"roamers": h.roamers,
		"packs": h.packs,
		"rows": rows,
		"heights": heights,
	}


static func _parse_header(h: Dictionary, line: String, line_no: int) -> Dictionary:
	var colon := line.find(":")
	if colon < 0:
		return ScreenText.fail(line_no, "expected 'key: value', got '%s'" % line)
	var key := line.substr(0, colon).strip_edges()
	var value := line.substr(colon + 1).strip_edges()
	match key:
		"screen", "biome":
			if not ScreenText.is_id(value):
				return ScreenText.fail(line_no, "%s must use a-z, 0-9 and _, got '%s'" % [key, value])
			h[key] = value
		"seed":
			if not value.is_valid_int():
				return ScreenText.fail(line_no, "seed must be an integer, got '%s'" % value)
			h.seed = value
		"start":
			if not ScreenText.is_exit_letter(value):
				return ScreenText.fail(line_no, "start must be an exit letter A to Z, got '%s'" % value)
			h.start = value
		"floor":
			if not value.is_valid_int():
				return ScreenText.fail(line_no, "floor must be an integer, got '%s'" % value)
			h.floor = int(value)
		"origin":
			var parts := value.split(" ", false)
			if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
				return ScreenText.fail(line_no, "origin must be two integers, got '%s'" % value)
			h.origin = Vector2i(int(parts[0]), int(parts[1]))
		"yaw":
			if not value.is_valid_int() or not (int(value) % 90 == 0 or int(value) == ScreenText.DEFAULT_YAW):
				return ScreenText.fail(line_no, "yaw must be a multiple of 90 degrees, got '%s'" % value)
			h.yaw = int(value)
		"exit":
			return _parse_exit(h, value, line, line_no)
		"spot":
			return _parse_spot(h, value, line, line_no)
		"torch":
			return _parse_torch(h, value, line, line_no)
		"prop":
			return _parse_prop(h, value, line, line_no)
		"roam":
			return _parse_roam(h, value, line, line_no)
		"pack":
			return _parse_pack(h, value, line, line_no)
		_:
			return ScreenText.fail(line_no, "unknown header '%s'" % key)
	return {}


static func _parse_exit(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var parts := value.split("->")
	if parts.size() != 2:
		return ScreenText.fail(line_no, "expected 'exit: <letter> -> <screen>[:<letter>] [stairs]', got '%s'" % line)
	var id := parts[0].strip_edges()
	var tail := parts[1].strip_edges().split(" ", false)
	var target: String = tail[0] if tail.size() > 0 else ""
	var stairs := false
	var gate := ""
	var keyed := false
	var door := ""
	var door_side := -1
	var stands_open := false
	var ti := 1
	while ti < tail.size():
		if tail[ti] == "stairs":
			stairs = true
			ti += 1
		elif (tail[ti] == "door" or tail[ti] == "hatch") and door == "":
			door = tail[ti]
			ti += 1
			if ti < tail.size() and ScreenText.FACES.has(tail[ti]):
				door_side = ScreenText.FACES.find(tail[ti])
				ti += 1
			if door == "door" and ti < tail.size() and tail[ti] == "open":
				stands_open = true
				ti += 1
		elif (tail[ti] == "gate" or tail[ti] == "key") and gate == "" and ti + 1 < tail.size():
			keyed = tail[ti] == "key"
			gate = tail[ti + 1]
			ti += 2
		else:
			return ScreenText.fail(line_no, "expected 'exit: <letter> -> <screen>[:<letter>] [stairs] [door|hatch [n|e|s|w] [open]] [gate|key <spot>]', got '%s'" % line)
	if gate != "":
		var gc := gate.find(":")
		var gate_spot := gate if gc < 0 else gate.substr(gc + 1)
		var gate_screen := "" if gc < 0 else gate.substr(0, gc)
		if not ScreenText.is_spot_digit(gate_spot) or (gc >= 0 and not ScreenText.is_id(gate_screen)):
			return ScreenText.fail(line_no, "gate must be a spot digit, or <screen>:<digit>, got '%s'" % gate)
	if not ScreenText.is_exit_letter(id):
		return ScreenText.fail(line_no, "exit id must be a letter A to Z, got '%s'" % id)
	if id == "P":
		return ScreenText.fail(line_no, "exit id P is the pillar character")
	for e in h.exits:
		if e.id == id:
			return ScreenText.fail(line_no, "exit %s is declared twice" % id)
	var target_screen := target
	var target_exit := ""
	var tc := target.find(":")
	if tc >= 0:
		target_screen = target.substr(0, tc).strip_edges()
		target_exit = target.substr(tc + 1).strip_edges()
		if not ScreenText.is_exit_letter(target_exit):
			return ScreenText.fail(line_no, "target exit must be a letter A to Z, got '%s'" % target_exit)
	if not ScreenText.is_id(target_screen):
		return ScreenText.fail(line_no, "target screen must use a-z, 0-9 and _, got '%s'" % target_screen)
	h.exits.append({"id": id, "target_screen": target_screen, "target_exit": target_exit, "stairs": stairs, "gate": gate, "keyed": keyed, "door": door, "door_side": door_side, "stands_open": stands_open})
	return {}


static func _parse_spot(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var words := value.split(" ", false)
	var size := Vector2i.ONE
	if words.size() > 3 and ScreenText.is_size(words[words.size() - 1]):
		var dims := words[words.size() - 1].split("x")
		size = Vector2i(int(dims[0]), int(dims[1]))
		words = words.slice(0, words.size() - 1)
	if words.size() < 3:
		return ScreenText.fail(line_no, "expected 'spot: <digit> <kind> <beat> [<w>x<h>]', got '%s'" % line)
	var sid := words[0]
	var kind := words[1]
	if not ScreenText.is_spot_digit(sid):
		return ScreenText.fail(line_no, "spot id must be a digit 1 to 9, got '%s'" % sid)
	if not ScreenText.KINDS.has(kind):
		return ScreenText.fail(line_no, "spot kind must be enter, cross, examine, chest or save, got '%s'" % kind)
	for s in h.spots:
		if s.id == sid:
			return ScreenText.fail(line_no, "spot %s is declared twice" % sid)
	h.spots.append({"id": sid, "kind": kind, "beat": " ".join(words.slice(2)), "size": size})
	return {}


static func _parse_torch(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var tw := value.split(" ", false)
	if tw.size() != 4:
		return ScreenText.fail(line_no, "expected 'torch: <x> <y> <n|e|s|w> <height>', got '%s'" % line)
	if not tw[0].is_valid_int() or not tw[1].is_valid_int():
		return ScreenText.fail(line_no, "torch x and y must be integers, got '%s %s'" % [tw[0], tw[1]])
	var face := ScreenText.FACES.find(tw[2])
	if face < 0:
		return ScreenText.fail(line_no, "torch face must be n, e, s or w, got '%s'" % tw[2])
	if not tw[3].is_valid_float() or float(tw[3]) < 0.0:
		return ScreenText.fail(line_no, "torch height must be a number of metres, 0 or more, got '%s'" % tw[3])
	h.torches.append({"x": int(tw[0]), "y": int(tw[1]), "face": face, "height": float(tw[3]), "line": line_no})
	return {}


static func _parse_prop(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var pw := value.split(" ", false)
	if pw.size() < 3 or pw.size() > 4:
		return ScreenText.fail(line_no, "expected 'prop: <x> <y> <kind> [<n|e|s|w>]', got '%s'" % line)
	if not pw[0].is_valid_int() or not pw[1].is_valid_int():
		return ScreenText.fail(line_no, "prop x and y must be integers, got '%s %s'" % [pw[0], pw[1]])
	var kind := ScreenText.PROP_KINDS.find(pw[2])
	var detail := ""
	if kind < 0:
		if not ScreenText.is_id(pw[2]) or not ResourceLoader.exists(ScreenText.DETAIL_DIR + pw[2] + ".tscn"):
			return ScreenText.fail(line_no, "prop kind must be skeleton, sigil, sluice, grate or a scene in %s, got '%s'" % [ScreenText.DETAIL_DIR, pw[2]])
		kind = ScreenText.DETAIL_KIND
		detail = pw[2]
	var side := -1
	if kind == ScreenText.DETAIL_KIND and pw.size() == 4:
		side = ScreenText.FACES.find(pw[3])
		if side < 0:
			return ScreenText.fail(line_no, "prop side must be n, e, s or w, got '%s'" % pw[3])
	elif ScreenText.SIDED_PROPS.has(pw[2]):
		if pw.size() != 4:
			return ScreenText.fail(line_no, "prop %s needs a side n, e, s or w" % pw[2])
		side = ScreenText.FACES.find(pw[3])
		if side < 0:
			return ScreenText.fail(line_no, "prop side must be n, e, s or w, got '%s'" % pw[3])
	elif pw.size() != 3:
		return ScreenText.fail(line_no, "prop %s takes no side" % pw[2])
	h.props.append({"x": int(pw[0]), "y": int(pw[1]), "kind": kind, "detail": detail, "side": side, "line": line_no})
	return {}


static func _parse_roam(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var rw := value.split(" ", false)
	if rw.size() < 3 or rw.size() > 4:
		return ScreenText.fail(line_no, "expected 'roam: <x> <y> <table> [<range>]', got '%s'" % line)
	if not rw[0].is_valid_int() or not rw[1].is_valid_int():
		return ScreenText.fail(line_no, "roam x and y must be integers, got '%s %s'" % [rw[0], rw[1]])
	var table := ScreenText.ROAM_TABLES.find(rw[2])
	if table < 0:
		return ScreenText.fail(line_no, "roam table must be %s, got '%s'" % [" or ".join(ScreenText.ROAM_TABLES), rw[2]])
	var range_tiles := ScreenText.DEFAULT_ROAM_RANGE
	if rw.size() == 4:
		if not rw[3].is_valid_int() or int(rw[3]) < 1:
			return ScreenText.fail(line_no, "roam range must be a whole number of tiles, 1 or more, got '%s'" % rw[3])
		range_tiles = int(rw[3])
	h.roamers.append({"x": int(rw[0]), "y": int(rw[1]), "table": table, "range": range_tiles, "line": line_no})
	return {}


static func _parse_pack(h: Dictionary, value: String, line: String, line_no: int) -> Dictionary:
	var pw := value.split(" ", false)
	var from: Array[Vector2i] = []
	var at := pw.find("from")
	if at >= 0:
		var numbers := pw.slice(at + 1)
		if numbers.is_empty() or numbers.size() % 2 != 0 or Array(numbers).any(func(n): return not n.is_valid_int()):
			return ScreenText.fail(line_no, "pack from needs two integers for each grate, got '%s'" % line)
		for i in range(0, numbers.size(), 2):
			from.append(Vector2i(int(numbers[i]), int(numbers[i + 1])))
		pw.resize(at)
	var mode := 0
	if pw.size() > 4 and ScreenText.PACK_MODES.find(pw[pw.size() - 1]) > 0:
		mode = ScreenText.PACK_MODES.find(pw[pw.size() - 1])
		pw.resize(pw.size() - 1)
	if pw.size() < 4 or pw.size() > 5:
		return ScreenText.fail(line_no, "expected 'pack: <x> <y> <creature> <spot> [<n|e|s|w>] [story|tutorial] [from <x> <y> ...]', got '%s'" % line)
	if not pw[0].is_valid_int() or not pw[1].is_valid_int():
		return ScreenText.fail(line_no, "pack x and y must be integers, got '%s %s'" % [pw[0], pw[1]])
	if not ScreenText.PACK_CREATURES.has(pw[2]):
		return ScreenText.fail(line_no, "pack creature must be %s, got '%s'" % [" or ".join(ScreenText.PACK_CREATURES), pw[2]])
	if not ScreenText.is_spot_digit(pw[3]):
		return ScreenText.fail(line_no, "pack spot must be a spot digit 1 to 9, got '%s'" % pw[3])
	var facing := -1
	if pw.size() == 5:
		facing = ScreenText.FACES.find(pw[4])
		if facing < 0:
			return ScreenText.fail(line_no, "pack facing must be n, e, s or w, got '%s'" % pw[4])
	h.packs.append({"x": int(pw[0]), "y": int(pw[1]), "creature": pw[2], "spot": pw[3], "facing": facing, "mode": mode, "from": from, "line": line_no})
	return {}
