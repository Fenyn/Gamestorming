## The tech tree from Sim.research_view(): one column per depth (a tech sits one column right of
## its deepest prerequisite), lines from each tech to those that need it. A line to a tech more
## than one column away runs through a gap between the nodes of the columns it crosses. Clicking a
## ready tech starts it; clicking the tech being researched stops it.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const TechNode = preload("res://scripts/ui/tech_node.gd")
const TechLines = preload("res://scripts/ui/tech_lines.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const NODE: PackedScene = preload("res://scenes/ui/parts/tech_node.tscn")

@export var column_gap: float = 64.0
@export var row_gap: float = 16.0
## Space kept between the panel and each edge of fit_area; the tree scrolls inside what is left.
@export var screen_margin: float = 16.0
## Space between the tree's bottom row and the scroll bar under it.
@export var scroll_gap: float = 12.0
## Space a line keeps from a node it passes.
@export var line_clearance: float = 4.0

## The global rect the panel must fit in, set by the HUD; the whole visible screen while empty.
var fit_area: Rect2 = Rect2()
## The HUD's tracker, which holds the goal tags; null leaves them off.
var tracker: Tracker = null
var _drawn: Array = []
var _layout_for: GameData = null
## Tech id to node, and tech id to [column, row].
var _nodes: Dictionary = {}
var _cells: Dictionary = {}
## Tech id to the x of the upright its lines share in the gap to its right, so lines from
## different techs never share one.
var _lane_x: Dictionary = {}
## Tech id to the x of the upright, in the gap to its left, where lines from techs more than one
## column back turn towards it.
var _entry_x: Dictionary = {}
## [from, to] tech ids to the line's corners, first on the right edge of `from`, last on the left
## edge of `to`.
var _routes: Dictionary = {}

@onready var _title: Label = $Box/Title
@onready var _scroll: ScrollContainer = $Box/Scroll
@onready var _tree: Control = $Box/Scroll/Tree
@onready var _lines: TechLines = $Box/Scroll/Tree/Lines
@onready var _node_layer: Control = $Box/Scroll/Tree/Nodes


func _ready() -> void:
	_title.text = UiText.RESEARCH


func open_screen(sim: Sim) -> void:
	_drawn = []
	show()
	refresh(sim)


func close_screen() -> void:
	hide()


func refresh(sim: Sim) -> bool:
	if sim == null:
		return false
	if _layout_for != sim.data:
		_build(sim)
	_fit()
	var view: Dictionary = sim.research_view()
	var status: String = lab_status(sim, view)
	var tags: Dictionary = tracker.goal_tags(Tracker.TECH) if tracker != null else {}
	var state: Array = [view, status, tags.duplicate()]
	if state == _drawn:
		return true
	_drawn = state
	var done: Dictionary = {}
	for row: Dictionary in view["techs"]:
		if row["state"] == &"done":
			done[StringName(str(row["id"]))] = true
	for row: Dictionary in view["techs"]:
		var id: StringName = StringName(str(row["id"]))
		var node: TechNode = _nodes.get(id)
		if node != null:
			node.show_tech(sim.data, row, status if row["state"] == &"current" else "", done, tags.has(id))
	var links: Array = []
	for row: Dictionary in view["techs"]:
		var to: StringName = StringName(str(row["id"]))
		for n: Variant in row["needs"]:
			var points: PackedVector2Array = route(StringName(n), to)
			if not points.is_empty():
				links.append([points, done.has(StringName(n))])
	_lines.set_links(links)
	return true


func node_for(tech: StringName) -> TechNode:
	return _nodes.get(tech)


## [column, row] of each tech, for checks.
func cell_of(tech: StringName) -> Vector2i:
	var c: Variant = _cells.get(tech)
	return c if c is Vector2i else Vector2i(-1, -1)


func line_count() -> int:
	return _lines.link_count()


## The x of the upright that `tech`'s outgoing lines share, or 0 when nothing needs it.
func upright_of(tech: StringName) -> float:
	return float(_lane_x.get(tech, 0.0))


## The corners of the line from `from` to `to` in the tree's coordinates, empty when `to` does not
## need `from`.
func route(from: StringName, to: StringName) -> PackedVector2Array:
	var into: Dictionary = _routes.get(to, {})
	var points: Variant = into.get(from)
	return points if points is PackedVector2Array else PackedVector2Array()


func scroll_box() -> ScrollContainer:
	return _scroll


## Sizes the scroll area to the whole tree, or to what fit_area leaves when the tree is larger,
## with room for a scroll bar on the side that scrolls.
func _fit() -> void:
	var tree: Vector2 = _tree.custom_minimum_size
	var chrome: Vector2 = get_combined_minimum_size() - _scroll.get_combined_minimum_size()
	var area: Rect2 = fit_area if fit_area.has_area() else get_viewport_rect()
	var room: Vector2 = area.size - Vector2(screen_margin, screen_margin) * 2.0 - chrome
	var want: Vector2 = tree
	if tree.x > room.x:
		want.x = room.x
		want.y += scroll_gap + _scroll.get_h_scroll_bar().get_combined_minimum_size().y
	if want.y > room.y:
		want.y = room.y
		want.x = minf(want.x + _scroll.get_v_scroll_bar().get_combined_minimum_size().x, room.x)
	want = want.floor()
	if not _scroll.custom_minimum_size.is_equal_approx(want):
		_scroll.custom_minimum_size = want


## The label beside the current tech when its labs cannot run: no lab built, or a pack it still
## needs is in no lab. "" when a lab can run or nothing is being researched.
static func lab_status(sim: Sim, view: Dictionary) -> String:
	var current: StringName = StringName(str(view.get("current", "")))
	if current == &"":
		return ""
	var needed: Array[StringName] = []
	for row: Dictionary in view["techs"]:
		if StringName(str(row["id"])) != current:
			continue
		var cost: Dictionary = row["cost"]
		var paid: Dictionary = row["paid"]
		for pack: Variant in cost:
			if int(paid.get(pack, 0)) < int(cost[pack]):
				needed.append(StringName(pack))
	var labs: Array[int] = []
	for e: Dictionary in sim.entities():
		if not bool(e["built"]):
			continue
		var def: GameData.MachineDef = sim.data.machine(e["def"])
		if def != null and def.kind == &"lab":
			labs.append(int(e["id"]))
	if labs.is_empty():
		return UiText.NO_LAB
	var anywhere: Dictionary = {}
	for lab: int in labs:
		var held: Dictionary = {}
		for slot: Variant in sim.machine_view(lab).get("inputs", []):
			var sd: Dictionary = slot
			if int(sd["count"]) > 0:
				held[StringName(str(sd["item"]))] = true
				anywhere[StringName(str(sd["item"]))] = true
		var all: bool = true
		for pack: StringName in needed:
			if not held.has(pack):
				all = false
		if all:
			return ""
	for pack: StringName in needed:
		if not anywhere.has(pack):
			return UiText.NO_PACK_IN_LABS % UiText.name_of(sim.data, pack)
	return ""


func _build(sim: Sim) -> void:
	_layout_for = sim.data
	for c: Node in _node_layer.get_children():
		_node_layer.remove_child(c)
		c.queue_free()
	_nodes.clear()
	_cells.clear()
	var depth: Dictionary = {}
	var order: Array[StringName] = []
	for key: Variant in sim.data.techs:
		order.append(StringName(key))
	for id: StringName in order:
		_depth_of(sim.data, id, depth)
	var columns: Array = []
	for id: StringName in order:
		var d: int = int(depth[id])
		while columns.size() <= d:
			columns.append([] as Array[StringName])
		(columns[d] as Array[StringName]).append(id)
	var row_of: Dictionary = {}
	for d: int in columns.size():
		var col: Array[StringName] = columns[d]
		if d > 0:
			col = _sorted_by_needs(sim.data, col, row_of, order)
		columns[d] = col
		for r: int in col.size():
			row_of[col[r]] = r
	var probe: Control = NODE.instantiate() as Control
	var size_of: Vector2 = probe.custom_minimum_size
	probe.free()
	var tallest: int = 0
	for col: Variant in columns:
		tallest = maxi(tallest, (col as Array).size())
	var height: float = tallest * size_of.y + maxf(tallest - 1, 0) * row_gap
	for d: int in columns.size():
		var col: Array[StringName] = columns[d]
		var top: float = (height - (col.size() * size_of.y + maxf(col.size() - 1, 0) * row_gap)) * 0.5
		for r: int in col.size():
			var node: TechNode = NODE.instantiate() as TechNode
			_node_layer.add_child(node)
			node.position = Vector2(d * (size_of.x + column_gap), roundf(top + r * (size_of.y + row_gap)))
			node.size = size_of
			node.picked.connect(_on_picked)
			_nodes[col[r]] = node
			_cells[col[r]] = Vector2i(d, r)
	_tree.custom_minimum_size = Vector2(columns.size() * size_of.x + maxf(columns.size() - 1, 0) * column_gap, height)
	_route_all(sim.data, columns, order, size_of, height)


## Gives each tech that is needed an upright in the gap to its right, and each tech a line reaches
## from more than one column back an upright in the gap to its left, right of the others. Then
## routes every line through them.
func _route_all(data: GameData, columns: Array, order: Array[StringName], size_of: Vector2, height: float) -> void:
	_lane_x.clear()
	_entry_x.clear()
	_routes.clear()
	var links: Array = []
	for id: StringName in order:
		for n: StringName in data.tech(id).needs:
			if _cells.has(n):
				links.append([n, id])
	for d: int in columns.size() - 1:
		var sources: Array[StringName] = []
		var entries: Array[StringName] = []
		for id: StringName in columns[d]:
			for l: Array in links:
				if StringName(l[0]) == id and not sources.has(id):
					sources.append(id)
		for id: StringName in columns[d + 1]:
			for l: Array in links:
				if StringName(l[1]) == id and _span(StringName(l[0]), id) > 1 and not entries.has(id):
					entries.append(id)
		var count: int = sources.size() + entries.size()
		var left: float = d * (size_of.x + column_gap) + size_of.x
		for i: int in count:
			var x: float = roundf(left + column_gap * float(i + 1) / float(count + 1))
			if i < sources.size():
				_lane_x[sources[i]] = x
			else:
				_entry_x[entries[i - sources.size()]] = x
	for l: Array in links:
		var from: StringName = l[0]
		var to: StringName = l[1]
		if not _routes.has(to):
			_routes[to] = {}
		(_routes[to] as Dictionary)[from] = _route(from, to, columns, height)


func _span(from: StringName, to: StringName) -> int:
	var a: Vector2i = _cells[from]
	var b: Vector2i = _cells[to]
	return b.x - a.x


func _route(from: StringName, to: StringName, columns: Array, height: float) -> PackedVector2Array:
	var a: Rect2 = _rect_of(from)
	var b: Rect2 = _rect_of(to)
	var p0: Vector2 = Vector2(a.end.x, a.get_center().y)
	var p3: Vector2 = Vector2(b.position.x, b.get_center().y)
	var lane: float = float(_lane_x[from])
	var points: Array[Vector2] = [p0, Vector2(lane, p0.y)]
	if _span(from, to) == 1:
		points.append_array([Vector2(lane, p3.y), p3] as Array[Vector2])
	else:
		var passed: Array[Rect2] = []
		var a_cell: Vector2i = _cells[from]
		var b_cell: Vector2i = _cells[to]
		for d: int in range(a_cell.x + 1, b_cell.x):
			for id: StringName in columns[d]:
				passed.append(_rect_of(id))
		var y: float = _channel_y(p0.y, p3.y, passed, height)
		var entry: float = float(_entry_x[to])
		points.append_array([Vector2(lane, y), Vector2(entry, y), Vector2(entry, p3.y), p3] as Array[Vector2])
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in points:
		if out.is_empty() or not out[out.size() - 1].is_equal_approx(p):
			out.append(p)
	return out


## The height at which a line crosses the columns between its ends: clear of every node in
## `passed` by line_clearance, with the least climb, and nearest the start when two tie. The start
## height when nothing is clear.
func _channel_y(start: float, end: float, passed: Array[Rect2], height: float) -> float:
	var tried: Array[float] = [start, end]
	var tops: Array[float] = [0.0]
	var bottoms: Array[float] = []
	for r: Rect2 in passed:
		tops.append(r.end.y)
		bottoms.append(r.position.y)
	bottoms.append(height)
	for top: float in tops:
		var below: float = height
		for bottom: float in bottoms:
			if bottom >= top and bottom < below:
				below = bottom
		tried.append(roundf((top + below) * 0.5))
	var best: float = start
	var best_cost: float = INF
	for y: float in tried:
		if y < 0.0 or y > height:
			continue
		var clear: bool = true
		for r: Rect2 in passed:
			if y > r.position.y - line_clearance and y < r.end.y + line_clearance:
				clear = false
		var cost: float = absf(y - start) + absf(y - end) + absf(y - start) * 0.001
		if clear and cost < best_cost:
			best = y
			best_cost = cost
	return best


func _rect_of(tech: StringName) -> Rect2:
	var node: TechNode = _nodes[tech]
	return Rect2(node.position, node.size)


static func _depth_of(data: GameData, id: StringName, depth: Dictionary) -> int:
	if depth.has(id):
		return int(depth[id])
	depth[id] = 0
	var d: int = 0
	var def: GameData.TechDef = data.tech(id)
	for n: StringName in def.needs:
		if data.tech(n) != null:
			d = maxi(d, _depth_of(data, n, depth) + 1)
	depth[id] = d
	return d


## `col` ordered by the mean row of each tech's needs, then by data order, so lines cross less.
static func _sorted_by_needs(data: GameData, col: Array[StringName], row_of: Dictionary, order: Array[StringName]) -> Array[StringName]:
	var keyed: Array = []
	for id: StringName in col:
		var sum: float = 0.0
		var n: int = 0
		for need: StringName in data.tech(id).needs:
			if row_of.has(need):
				sum += float(row_of[need])
				n += 1
		keyed.append([sum / n if n > 0 else 0.0, order.find(id), id])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[StringName] = []
	for k: Variant in keyed:
		out.append(StringName((k as Array)[2]))
	return out


func _on_picked(tech: StringName, state: StringName) -> void:
	if state == &"open":
		UiKit.send(Cmd.research(tech))
	elif state == &"current":
		UiKit.send(Cmd.research(&""))
	_drawn = []
