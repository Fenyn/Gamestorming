extends SceneTree

const ScreenText = preload("res://tools/world/screen_text.gd")
const ScreenWrite = preload("res://tools/world/screen_write.gd")


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: dump_screen.gd -- <in.tscn> [<out.txt>]")
		return 1
	var path := ProjectSettings.localize_path(args[0])
	var packed := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		printerr("dump_screen: cannot load %s" % path)
		return 1
	var root := packed.instantiate()
	var data := _read(root)
	root.free()
	if data.error != "":
		printerr("dump_screen: %s: %s" % [path, data.error])
		return 1
	var text := ScreenWrite.write(data)
	if args.size() > 1:
		var file := FileAccess.open(args[1], FileAccess.WRITE)
		if file == null:
			printerr("dump_screen: cannot write %s" % args[1])
			return 1
		file.store_string(text)
		file.close()
	else:
		print(text.trim_suffix("\n"))
	return 0


func _prop(node: Node, prop: String, fallback: Variant) -> Variant:
	var value: Variant = node.get(prop)
	if (value == null or (value is String and value == "")) and node.has_meta(prop):
		value = node.get_meta(prop)
	if value == null:
		return fallback
	return value


func _fail(message: String) -> Dictionary:
	return {"error": message}


func _read(root: Node) -> Dictionary:
	var cells := root.get_node_or_null("Cells") as GridMap
	if cells == null:
		return _fail("no Cells GridMap")
	var used := cells.get_used_cells()
	if used.is_empty():
		return _fail("Cells has no cells")
	var lo := Vector2i(used[0].x, used[0].z)
	var hi := lo
	for cell in used:
		lo = Vector2i(mini(lo.x, cell.x), mini(lo.y, cell.z))
		hi = Vector2i(maxi(hi.x, cell.x), maxi(hi.y, cell.z))
	var width := hi.x - lo.x + 1
	var depth := hi.y - lo.y + 1
	var grid: Array = []
	var levels: Array = []
	for z in depth:
		grid.append([])
		levels.append([])
		for x in width:
			grid[z].append(" ")
			levels[z].append(0)
	for cell in used:
		var item := cells.get_cell_item(cell)
		var c := ""
		if item == 6:
			c = ScreenText.CHAR_OF_RAMP_ORIENT.get(cells.get_cell_item_orientation(cell), "")
		else:
			c = ScreenText.CHAR_OF_ITEM.get(item, "")
		if c == "":
			return _fail("cell %s has unknown item %d or orientation" % [cell, item])
		if cell.y < 0 or cell.y >= ScreenText.LEVEL_CHARS.length():
			return _fail("cell %s is at level %d, the picture holds levels 0 to %d" % [cell, cell.y, ScreenText.LEVEL_CHARS.length() - 1])
		var at := Vector2i(cell.x - lo.x, cell.z - lo.y)
		if grid[at.y][at.x] != " " and cell.y <= levels[at.y][at.x]:
			continue
		grid[at.y][at.x] = c
		levels[at.y][at.x] = cell.y

	var exits: Array = []
	var exits_node := root.get_node_or_null("Exits")
	if exits_node != null:
		for child in exits_node.get_children():
			var id := str(_prop(child, "Id", str(child.name)))
			var err := _place(grid, child, id, lo)
			if err != "":
				return _fail(err)
			exits.append({
				"id": id,
				"target_screen": str(_prop(child, "TargetScreen", "")),
				"target_exit": str(_prop(child, "TargetExit", "")),
				"stairs": bool(_prop(child, "Stairs", false)),
				"gate": str(_prop(child, "Gate", "")),
				"keyed": bool(_prop(child, "Keyed", false)),
				"door": str(_prop(child, "Door", "")),
				"door_side": int(_prop(child, "DoorSide", -1)),
				"stands_open": bool(_prop(child, "StandsOpen", false)),
			})
	var spots: Array = []
	var spots_node := root.get_node_or_null("Spots")
	if spots_node != null:
		for child in spots_node.get_children():
			var id := str(_prop(child, "Id", str(child.name)))
			var size: Vector2i = _prop(child, "Size", Vector2i.ONE)
			var err := _place(grid, child, id, lo, size)
			if err != "":
				return _fail(err)
			var kind := int(_prop(child, "Kind", 0))
			if kind < 0 or kind >= ScreenText.KINDS.size():
				return _fail("spot %s has unknown Kind %d" % [id, kind])
			spots.append({"id": id, "kind": ScreenText.KINDS[kind], "beat": str(_prop(child, "BeatId", "")), "size": size})
	var torches: Array = []
	var torches_node := root.get_node_or_null("Torches")
	if torches_node != null:
		for child in torches_node.get_children():
			var tile := Vector2i(floori(child.position.x), floori(child.position.z)) - lo
			var face := int(_prop(child, "Face", 0))
			if face < 0 or face >= ScreenText.FACES.size():
				return _fail("torch %s has unknown Face %d" % [child.name, face])
			if tile.y < 0 or tile.y >= depth or tile.x < 0 or tile.x >= width:
				return _fail("torch %s is outside the painted cells" % child.name)
			torches.append({"x": tile.x, "y": tile.y, "face": face, "height": float(_prop(child, "Height", 0.0))})
	var props: Array = []
	var props_node := root.get_node_or_null("Props")
	if props_node != null:
		for child in props_node.get_children():
			var tile := Vector2i(floori(child.position.x), floori(child.position.z)) - lo
			var kind := int(_prop(child, "Kind", 0))
			var side := int(_prop(child, "Side", -1))
			if kind != ScreenText.DETAIL_KIND and (kind < 0 or kind >= ScreenText.PROP_KINDS.size()):
				return _fail("prop %s has unknown Kind %d" % [child.name, kind])
			if side < -1 or side >= ScreenText.FACES.size():
				return _fail("prop %s has unknown Side %d" % [child.name, side])
			if tile.y < 0 or tile.y >= depth or tile.x < 0 or tile.x >= width:
				return _fail("prop %s is outside the painted cells" % child.name)
			props.append({"x": tile.x, "y": tile.y, "kind": kind, "detail": str(_prop(child, "Detail", "")), "side": side})
	var roamers: Array = []
	var roamers_node := root.get_node_or_null("Roamers")
	if roamers_node != null:
		for child in roamers_node.get_children():
			var tile := Vector2i(floori(child.position.x), floori(child.position.z)) - lo
			var table := int(_prop(child, "Table", 0))
			var range_tiles := int(_prop(child, "Range", ScreenText.DEFAULT_ROAM_RANGE))
			if table < 0 or table >= ScreenText.ROAM_TABLES.size():
				return _fail("roamer %s has unknown Table %d" % [child.name, table])
			if tile.y < 0 or tile.y >= depth or tile.x < 0 or tile.x >= width:
				return _fail("roamer %s is outside the painted cells" % child.name)
			roamers.append({"x": tile.x, "y": tile.y, "table": table, "range": range_tiles})
	var packs: Array = []
	var packs_node := root.get_node_or_null("Packs")
	if packs_node != null:
		for child in packs_node.get_children():
			var tile := Vector2i(floori(child.position.x), floori(child.position.z)) - lo
			var creature := str(_prop(child, "Creature", ""))
			var spot := str(_prop(child, "Spot", ""))
			var facing := int(_prop(child, "Facing", -1))
			if not ScreenText.PACK_CREATURES.has(creature):
				return _fail("pack %s has unknown Creature '%s'" % [child.name, creature])
			if not ScreenText.is_spot_digit(spot):
				return _fail("pack %s has no spot digit ('%s')" % [child.name, spot])
			if facing < -1 or facing >= ScreenText.FACES.size():
				return _fail("pack %s has unknown Facing %d" % [child.name, facing])
			if tile.y < 0 or tile.y >= depth or tile.x < 0 or tile.x >= width:
				return _fail("pack %s is outside the painted cells" % child.name)
			var offset: Vector2i = _prop(child, "GrateOffset", Vector2i.ZERO)
			var from: Array[Vector2i] = []
			if offset != Vector2i.ZERO:
				from.append(tile + offset)
				for more: Vector2i in _prop(child, "MoreGrates", []):
					from.append(tile + more)
			var mode := int(_prop(child, "Mode", 0))
			packs.append({"x": tile.x, "y": tile.y, "creature": creature, "spot": spot, "facing": facing, "mode": mode, "from": from})

	var rows: Array = []
	var heights: Array = []
	for z in depth:
		rows.append("".join(grid[z]))
		var hrow := ""
		for x in width:
			hrow += ScreenText.level_char(levels[z][x])
		heights.append(hrow)
	return {
		"error": "",
		"screen": str(_prop(root, "ScreenId", str(root.name))),
		"biome": str(_prop(root, "BiomeId", "")),
		"seed": int(_prop(root, "Seed", 0)),
		"start": str(_prop(root, "StartExit", "")),
		"yaw": roundi(float(_prop(root, "StartYaw", ScreenText.DEFAULT_YAW))),
		"floor": int(_prop(root, "Floor", 0)),
		"origin": lo,
		"exits": exits,
		"spots": spots,
		"torches": torches,
		"props": props,
		"roamers": roamers,
		"packs": packs,
		"rows": rows,
		"heights": heights,
	}


func _place(grid: Array, node: Node3D, id: String, lo: Vector2i, size := Vector2i.ONE) -> String:
	var tile := Vector2i(floori(node.position.x - (size.x - 1) * 0.5), floori(node.position.z - (size.y - 1) * 0.5)) - lo
	if tile.y < 0 or tile.y >= grid.size() or tile.x < 0 or tile.x >= grid[0].size():
		return "%s is outside the painted cells" % id
	if grid[tile.y][tile.x] == " ":
		return "%s stands on an empty tile" % id
	grid[tile.y][tile.x] = id
	return ""
