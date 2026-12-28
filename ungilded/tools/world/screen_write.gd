extends RefCounted

const ScreenText = preload("res://tools/world/screen_text.gd")


static func write(data: Dictionary) -> String:
	var out: Array = []
	out.append("screen: %s" % data.screen)
	out.append("biome: %s" % data.biome)
	out.append("seed: %d" % data.seed)
	out.append("start: %s" % data.start)
	if data.get("yaw", ScreenText.DEFAULT_YAW) != ScreenText.DEFAULT_YAW:
		out.append("yaw: %d" % data.yaw)
	if data.get("floor", 0) != 0:
		out.append("floor: %d" % data.floor)
	var origin: Vector2i = data.get("origin", Vector2i.ZERO)
	if origin != Vector2i.ZERO:
		out.append("origin: %d %d" % [origin.x, origin.y])
	for e in data.exits:
		var target: String = e.target_screen
		if e.target_exit != "":
			target += ":" + e.target_exit
		if e.get("stairs", false):
			target += " stairs"
		if e.get("gate", "") != "":
			target += (" key " if e.get("keyed", false) else " gate ") + e.gate
		if e.get("door", "") != "":
			target += " " + e.door
			if e.get("door_side", -1) >= 0:
				target += " " + ScreenText.FACES[e.door_side]
			if e.get("stands_open", false):
				target += " open"
		out.append("exit: %s -> %s" % [e.id, target])
	for s in data.spots:
		var size: Vector2i = s.get("size", Vector2i.ONE)
		var size_text := "" if size == Vector2i.ONE else " %dx%d" % [size.x, size.y]
		out.append("spot: %s %s %s%s" % [s.id, s.kind, s.beat, size_text])
	for t in data.get("torches", []):
		out.append("torch: %d %d %s %s" % [t.x, t.y, ScreenText.FACES[t.face], ScreenText.format_number(t.height)])
	for p in data.get("props", []):
		var side_text: String = "" if p.side < 0 else " " + ScreenText.FACES[p.side]
		out.append("prop: %d %d %s%s" % [p.x, p.y, ScreenText.prop_word(p), side_text])
	for r in data.get("roamers", []):
		out.append("roam: %d %d %s %d" % [r.x, r.y, ScreenText.ROAM_TABLES[r.table], r.range])
	for p in data.get("packs", []):
		var facing_text: String = "" if p.facing < 0 else " " + ScreenText.FACES[p.facing]
		var mode: int = p.get("mode", 0)
		var mode_text: String = "" if mode == 0 else " " + ScreenText.PACK_MODES[mode]
		var from_text := ""
		for from: Vector2i in p.get("from", []):
			from_text += (" from %d %d" if from_text.is_empty() else " %d %d") % [from.x, from.y]
		out.append("pack: %d %d %s %s%s%s%s" % [p.x, p.y, p.creature, p.spot, facing_text, mode_text, from_text])
	out.append("")
	out.append_array(data.rows)
	var heights: Array = data.get("heights", [])
	var any_height := false
	for row in heights:
		for x in row.length():
			if ScreenText.level_of(row[x]) > 0:
				any_height = true
	if any_height:
		out.append("")
		out.append_array(heights)
	return "\n".join(out) + "\n"
