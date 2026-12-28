extends SceneTree

const ScreenText = preload("res://tools/world/screen_text.gd")
const ScreenParse = preload("res://tools/world/screen_parse.gd")

const PALETTE_PATH := "res://assets/world/screen_palette.tres"
const SCENE_SCRIPT := "res://scripts/world/ScreenScene.cs"
const EXIT_SCRIPT := "res://scripts/world/ScreenExit.cs"
const SPOT_SCRIPT := "res://scripts/world/StorySpot.cs"
const TORCH_SCRIPT := "res://scripts/world/TorchMark.cs"
const PROP_SCRIPT := "res://scripts/world/PropMark.cs"
const ROAMER_SCRIPT := "res://scripts/world/RoamerMark.cs"
const PACK_SCRIPT := "res://scripts/world/PackMark.cs"
const STAGE_SCENE :="res://scenes/world/screen_stage.tscn"
const OUT_DIR := "res://scenes/world/screens"
const CELL_SIZE := Vector3(1.0, 0.25, 1.0)
const FLOOR_ITEM := 0


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: paint_screen.gd -- <in.txt> [<out.tscn>]")
		return 1
	var file := FileAccess.open(args[0], FileAccess.READ)
	if file == null:
		printerr("paint_screen: cannot read %s" % args[0])
		return 1
	var data := ScreenParse.parse(file.get_as_text())
	file.close()
	if data.error != "":
		printerr("paint_screen: %s: %s" % [args[0], data.error])
		return 1

	var out_path := "%s/%s.tscn" % [OUT_DIR, data.screen]
	if args.size() > 1:
		out_path = ProjectSettings.localize_path(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))

	var root := _build(data)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		printerr("paint_screen: pack failed, error %d" % err)
		return 1
	err = ResourceSaver.save(packed, out_path)
	root.free()
	if err != OK:
		printerr("paint_screen: save failed for %s, error %d" % [out_path, err])
		return 1
	print("wrote ", out_path)
	return 0


func _load_or_warn(path: String) -> Resource:
	if not ResourceLoader.exists(path):
		push_warning("paint_screen: missing %s" % path)
		return null
	return load(path)


func _set_export(node: Node, prop: String, value: Variant) -> void:
	node.set(prop, value)
	var current: Variant = node.get(prop)
	var same: bool = is_equal_approx(current, value) if (value is float and current is float) else current == value
	if not same:
		node.set_meta(prop, value)


func _add(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node


func _build(data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = data.screen
	var scene_script := _load_or_warn(SCENE_SCRIPT)
	if scene_script != null:
		root.set_script(scene_script)
	_set_export(root, "ScreenId", data.screen)
	_set_export(root, "BiomeId", data.biome)
	_set_export(root, "Seed", data.seed)
	_set_export(root, "StartExit", data.start)
	_set_export(root, "StartYaw", float(data.yaw))
	_set_export(root, "Floor", data.floor)

	var cells := GridMap.new()
	cells.name = "Cells"
	cells.mesh_library = load(PALETTE_PATH)
	cells.cell_size = CELL_SIZE
	cells.cell_center_y = false
	_add(root, cells, root)
	cells.unique_name_in_owner = true
	_paint_cells(cells, data)

	var stage_scene := _load_or_warn(STAGE_SCENE)
	var stage: Node = (stage_scene as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) if stage_scene != null else Node3D.new()
	stage.name = "Stage"
	_add(root, stage, root)
	stage.unique_name_in_owner = true

	var exits := Node3D.new()
	exits.name = "Exits"
	_add(root, exits, root)
	exits.unique_name_in_owner = true
	var spots := Node3D.new()
	spots.name = "Spots"
	_add(root, spots, root)
	spots.unique_name_in_owner = true

	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	var exit_script := _load_or_warn(EXIT_SCRIPT)
	var spot_script := _load_or_warn(SPOT_SCRIPT)
	var tiles := _tile_positions(data)
	for e in data.exits:
		var area := _make_area(e.id, exit_script, tiles[e.id], shape, root, exits)
		_set_export(area, "Id", e.id)
		_set_export(area, "TargetScreen", e.target_screen)
		_set_export(area, "TargetExit", e.target_exit)
		_set_export(area, "Stairs", e.stairs)
		_set_export(area, "Gate", e.get("gate", ""))
		_set_export(area, "Keyed", e.get("keyed", false))
		_set_export(area, "Door", e.get("door", ""))
		_set_export(area, "DoorSide", e.get("door_side", -1))
		_set_export(area, "StandsOpen", e.get("stands_open", false))
	var spot_shapes := {}
	for s in data.spots:
		var size: Vector2i = s.size
		if not spot_shapes.has(size):
			var spot_shape := BoxShape3D.new()
			spot_shape.size = Vector3(size.x, 1.0, size.y)
			spot_shapes[size] = spot_shape
		var centre: Vector3 = tiles[s.id] + Vector3((size.x - 1) * 0.5, 0.0, (size.y - 1) * 0.5)
		var area := _make_area(s.id, spot_script, centre, spot_shapes[size], root, spots)
		_set_export(area, "Id", s.id)
		_set_export(area, "Kind", ScreenText.KINDS.find(s.kind))
		_set_export(area, "BeatId", s.beat)
		_set_export(area, "Size", size)
	if not data.torches.is_empty():
		_add_torches(root, data)
	if not data.props.is_empty():
		_add_props(root, data)
	if not data.get("roamers", []).is_empty():
		_add_roamers(root, data)
	if not data.get("packs", []).is_empty():
		_add_packs(root, data)
	var origin: Vector2i = data.origin
	for holder in root.get_children():
		if holder == cells or holder == stage:
			continue
		for mark: Node3D in holder.get_children():
			mark.position += Vector3(origin.x, 0.0, origin.y)
	return root


func _add_packs(root: Node3D, data: Dictionary) -> void:
	var packs := Node3D.new()
	packs.name = "Packs"
	_add(root, packs, root)
	packs.unique_name_in_owner = true
	var pack_script := _load_or_warn(PACK_SCRIPT)
	var number := 1
	for p in data.packs:
		var mark := Marker3D.new()
		mark.name = "K%d" % number
		if pack_script != null:
			mark.set_script(pack_script)
		mark.position = Vector3(p.x + 0.5, _level_at(data, p.x, p.y) * CELL_SIZE.y, p.y + 0.5)
		_add(packs, mark, root)
		_set_export(mark, "Creature", p.creature)
		_set_export(mark, "Spot", p.spot)
		_set_export(mark, "Facing", p.facing)
		_set_export(mark, "Mode", p.get("mode", 0))
		var more: Array[Vector2i] = []
		for from: Vector2i in p.get("from", []):
			more.append(from - Vector2i(p.x, p.y))
		if not more.is_empty():
			_set_export(mark, "GrateOffset", more.pop_front())
			_set_export(mark, "MoreGrates", more)
		number += 1


func _add_roamers(root: Node3D, data: Dictionary) -> void:
	var roamers := Node3D.new()
	roamers.name = "Roamers"
	_add(root, roamers, root)
	roamers.unique_name_in_owner = true
	var roamer_script := _load_or_warn(ROAMER_SCRIPT)
	var number := 1
	for r in data.roamers:
		var mark := Marker3D.new()
		mark.name = "R%d" % number
		if roamer_script != null:
			mark.set_script(roamer_script)
		mark.position = Vector3(r.x + 0.5, _level_at(data, r.x, r.y) * CELL_SIZE.y, r.y + 0.5)
		_add(roamers, mark, root)
		_set_export(mark, "Table", r.table)
		_set_export(mark, "Range", r.range)
		number += 1


func _add_props(root: Node3D, data: Dictionary) -> void:
	var props := Node3D.new()
	props.name = "Props"
	_add(root, props, root)
	props.unique_name_in_owner = true
	var prop_script := _load_or_warn(PROP_SCRIPT)
	var number := 1
	for p in data.props:
		var mark := Marker3D.new()
		mark.name = "P%d" % number
		if prop_script != null:
			mark.set_script(prop_script)
		mark.position = Vector3(p.x + 0.5, _level_at(data, p.x, p.y) * CELL_SIZE.y, p.y + 0.5)
		_add(props, mark, root)
		_set_export(mark, "Kind", p.kind)
		_set_export(mark, "Side", p.side)
		if p.detail != "":
			_set_export(mark, "Detail", p.detail)
		number += 1


func _add_torches(root: Node3D, data: Dictionary) -> void:
	var torches := Node3D.new()
	torches.name = "Torches"
	_add(root, torches, root)
	torches.unique_name_in_owner = true
	var torch_script := _load_or_warn(TORCH_SCRIPT)
	var number := 1
	for t in data.torches:
		var mark := Marker3D.new()
		mark.name = "T%d" % number
		if torch_script != null:
			mark.set_script(torch_script)
		mark.position = Vector3(t.x + 0.5, _level_at(data, t.x, t.y) * CELL_SIZE.y, t.y + 0.5)
		_add(torches, mark, root)
		_set_export(mark, "Face", t.face)
		_set_export(mark, "Height", t.height)
		number += 1


func _level_at(data: Dictionary, x: int, z: int) -> int:
	if data.heights.is_empty():
		return 0
	return ScreenText.level_of(data.heights[z][x])


func _paint_cells(cells: GridMap, data: Dictionary) -> void:
	for z in data.rows.size():
		var row: String = data.rows[z]
		for x in row.length():
			var c := row[x]
			if c == " ":
				continue
			var item: int = FLOOR_ITEM
			var orient := 0
			if ScreenText.ITEM_OF.has(c):
				item = ScreenText.ITEM_OF[c]
				if ScreenText.RAMP_ORIENT.has(c):
					orient = ScreenText.RAMP_ORIENT[c]
			else:
				item = _paving_under_door(data, x, z, c)
			cells.set_cell_item(Vector3i(x + data.origin.x, _level_at(data, x, z), z + data.origin.y), item, orient)


## A door in a town stands on the paving round it. Any other letter stands on plain floor.
func _paving_under_door(data: Dictionary, x: int, z: int, letter: String) -> int:
	var is_door: bool = data.exits.any(func(e: Dictionary) -> bool: return e.id == letter and e.get("door", "") != "")
	if not is_door:
		return FLOOR_ITEM
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var at := Vector2i(x, z) + way
		if at.y < 0 or at.y >= data.rows.size() or at.x < 0 or at.x >= data.rows[at.y].length():
			continue
		var c: String = data.rows[at.y][at.x]
		if c in [",", ":", "o"]:
			return ScreenText.ITEM_OF[c]
	return FLOOR_ITEM


func _tile_positions(data: Dictionary) -> Dictionary:
	var tiles := {}
	for z in data.rows.size():
		var row: String = data.rows[z]
		for x in row.length():
			var c := row[x]
			if (ScreenText.is_exit_letter(c) and c != "P") or ScreenText.is_spot_digit(c):
				tiles[c] = Vector3(x + 0.5, _level_at(data, x, z) * CELL_SIZE.y, z + 0.5)
	return tiles


func _make_area(id: String, area_script: Resource, pos: Vector3, shape: BoxShape3D, root: Node, parent: Node) -> Area3D:
	var area := Area3D.new()
	area.name = id
	if area_script != null:
		area.set_script(area_script)
	area.position = pos
	_add(parent, area, root)
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	collider.position = Vector3(0.0, 0.5, 0.0)
	_add(area, collider, root)
	return area
