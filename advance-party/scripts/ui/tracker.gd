## The plate under the clock: the current goal and its steps, the tech being researched, the parts
## waiting blueprints still need, and the pinned machines and hand recipes with their parts. Each
## part shows only when it has something to show. The sim is read when its tick moves or an event,
## a pin or a setting changes, and a part is redrawn only when what it shows differs.
extends PanelContainer

## Pins were added, removed or loaded.
signal pins_changed()

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const TickBox = preload("res://scripts/ui/tick_box.gd")
const ROW: PackedScene = preload("res://scenes/ui/parts/tracker_row.tscn")
const STEP: PackedScene = preload("res://scenes/ui/parts/goal_step.tscn")
const PIN: PackedScene = preload("res://scenes/ui/parts/tracker_pin.tscn")
const MACHINE: StringName = &"machine"
const RECIPE: StringName = &"recipe"
const TECH: StringName = &"tech"
const PARTS: Array[StringName] = [&"Goal", &"Research", &"Blueprints", &"Pinned"]

@export var max_pins: int = 3
## Blueprint rows shown, and shown when the plate is taller than the room under it.
@export var blueprint_rows: int = 5
@export var blueprint_rows_tight: int = 3
## Space kept between the plate and the bottom of the screen.
@export var bottom_margin: float = 24.0
## A finished goal's name holds in the accent colour this long before the next goal comes in.
@export var hold_seconds: float = 1.2
## A step that has just been done flashes in the accent colour for this long.
@export var flash_seconds: float = 0.6
## Alpha of a done step's row.
@export var done_alpha: float = 0.5

## Set by the HUD while an open screen overlaps the plate; it stays hidden until cleared.
var covered: bool = false:
	set(value):
		covered = value
		if is_node_ready():
			_show_plate()
## Set by the HUD from the goal marker: the built machine of power_def()'s kind that the marker
## picked, or 0. The current working step shows No power while it has none.
var idle_machine: int = 0:
	set(value):
		if value != idle_machine:
			idle_machine = value
			_dirty = true

var _sim: Sim = null
## [{kind, id}], oldest first.
var _pins: Array[Dictionary] = []
## Built lab ids, and machine def id to its built ids as keys, kept from built and removed events.
var _labs: Dictionary = {}
var _built: Dictionary = {}
var _read_tick: int = -1
var _dirty: bool = true
## The backpack, item id to total, as last read.
var _counts: Dictionary = {}
## Sim.goals_view() as last read.
var _goals: Dictionary = {}
## The finished goal, every step ticked, while its name holds.
var _held: Dictionary = {}
var _hold_left: float = 0.0
var _since_done: float = INF
## [goal id, step index] for steps done since the goal part was last drawn.
var _flashes: Array = []
var _tags: Dictionary = {MACHINE: {}, RECIPE: {}, TECH: {}}
## Part name to the state it was last drawn from, and to the state it should show.
var _drawn: Dictionary = {}
var _want: Dictionary = {}
var _compact_pins: bool = false
var _tight_blueprints: bool = false
var _fit_dirty: bool = true
var _room: float = -1.0
var _applies: int = 0

@onready var _box: VBoxContainer = $Box
@onready var _goal: Control = $Box/Goal
@onready var _goal_caption: Label = $Box/Goal/Caption
@onready var _goal_name: Label = $Box/Goal/Name
@onready var _steps: VBoxContainer = $Box/Goal/Steps
@onready var _research: Control = $Box/Research
@onready var _research_name: Label = $Box/Research/Row/Name
@onready var _research_value: Label = $Box/Research/Row/Value
@onready var _research_cap: Control = $Box/Research/Row/Cap
@onready var _research_bar: ProgressBar = $Box/Research/Bar
@onready var _blueprints: Control = $Box/Blueprints
@onready var _blueprint_caption: Label = $Box/Blueprints/Caption
@onready var _blueprint_rows: VBoxContainer = $Box/Blueprints/Rows
@onready var _pinned: Control = $Box/Pinned
@onready var _pin_list: VBoxContainer = $Box/Pinned/Pins


func _ready() -> void:
	($Box/Research/Caption as Label).text = UiText.RESEARCH
	($Box/Pinned/Caption as Label).text = UiText.PINNED
	EventBus.sim_event.connect(_on_sim_event)
	Settings.changed.connect(func() -> void: _dirty = true)


## Forgets what the last game showed: for a new game, a load, or a sim a dev tool swapped in. Pins
## stay; Game.hud_reset sets them.
func reset(sim: Sim) -> void:
	_sim = sim
	_labs.clear()
	_built.clear()
	_goals = {}
	_held = {}
	_hold_left = 0.0
	_since_done = INF
	_flashes.clear()
	_read_tick = -1
	idle_machine = 0
	_dirty = true
	if sim == null:
		return
	for e: Dictionary in sim.entities():
		_count_built(sim, int(e["id"]), StringName(str(e["def"])), bool(e["built"]))


func refresh(sim: Sim, delta: float) -> void:
	if sim != _sim:
		reset(sim)
	_since_done += delta
	if _hold_left > 0.0:
		_hold_left -= delta
		if _hold_left <= 0.0:
			_held = {}
			_dirty = true
	if sim == null:
		visible = false
		return
	var applied: bool = false
	# Taking and putting raise no event, so while the sim stands still the parts that count the
	# backpack compare it themselves.
	if not _dirty and sim.tick == _read_tick and (_blueprints.visible or _pinned.visible):
		_dirty = UiKit.backpack_counts(sim) != _counts
	if _dirty or sim.tick != _read_tick:
		_read(sim)
		for part: StringName in PARTS:
			if _want[part] != _drawn.get(part):
				_apply(part)
				applied = true
		if applied:
			_show_seps()
			_show_plate()
			_fit_dirty = true
	if not visible:
		return
	var room: float = _room_left()
	if absf(room - _room) > 0.5:
		_room = room
		_fit_dirty = true
	elif _fit_dirty and not applied:
		_fit_dirty = false
		_fit()


# --- pins -------------------------------------------------------------------------------------

## Pins machine or hand recipe `id` (kind MACHINE or RECIPE), or unpins it when it is pinned. A pin
## past max_pins replaces the oldest.
func toggle_pin(kind: StringName, id: StringName) -> void:
	var at: int = _pin_index(kind, id)
	if at >= 0:
		_pins.remove_at(at)
	else:
		_pins.append({"kind": kind, "id": id})
		while _pins.size() > max_pins:
			_pins.remove_at(0)
	_dirty = true
	pins_changed.emit()


func is_pinned(kind: StringName, id: StringName) -> bool:
	return _pin_index(kind, id) >= 0


## [{kind, id}], oldest first.
func pins() -> Array[Dictionary]:
	return _pins.duplicate(true)


## What Game saves for the HUD: the pins as [kind, id] text pairs.
func save_state() -> Dictionary:
	var out: Array = []
	for p: Dictionary in _pins:
		out.append([String(p["kind"]), String(p["id"])])
	return {"pins": out}


## Restores save_state() output; {} clears every pin. A pin whose machine or hand recipe the data
## no longer holds is dropped.
func load_state(state: Dictionary) -> void:
	_pins.clear()
	var listed: Variant = state.get("pins", [])
	if listed is Array:
		for entry: Variant in listed:
			if not entry is Array or (entry as Array).size() < 2:
				continue
			var kind: StringName = StringName(str((entry as Array)[0]))
			var id: StringName = StringName(str((entry as Array)[1]))
			if _pin_known(kind, id) and _pin_index(kind, id) < 0:
				_pins.append({"kind": kind, "id": id})
	while _pins.size() > max_pins:
		_pins.remove_at(0)
	_dirty = true
	pins_changed.emit()


# --- goal tags and the marker -----------------------------------------------------------------

## Ids of kind MACHINE, RECIPE or TECH that a step of the current goal not yet done names, as
## keys. Empty with Goals off.
func goal_tags(kind: StringName) -> Dictionary:
	var tags: Dictionary = _tags.get(kind, {})
	return tags


## The marker row of the current goal's first step not done, or {} for none, with Goals off, and
## while a finished goal holds.
func current_marker() -> Dictionary:
	var row: Dictionary = _current_row()
	var m: Dictionary = row.get("marker", {})
	return m


## The machine of the current step when it is a working step with one of its machine built, else
## &"". The goal marker picks the machine of this kind that idle_machine names.
func power_def() -> StringName:
	var row: Dictionary = _current_row()
	if row.is_empty() or StringName(str(row["type"])) != &"working":
		return &""
	var def_id: StringName = StringName(str(row.get("def", "")))
	return def_id if _any_built(def_id) else &""


# --- for checks -------------------------------------------------------------------------------

## The parts showing, top to bottom.
func parts_shown() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for part: StringName in PARTS:
		if (_box.get_node(String(part)) as Control).visible:
			out.append(String(part))
	return out


## [caption, name].
func goal_texts() -> PackedStringArray:
	return PackedStringArray([_goal_caption.text, _goal_name.text])


## One [label, value or "", done, current] per step row.
func step_texts() -> Array:
	var out: Array = []
	for row: Node in _steps.get_children():
		var value: Label = row.get_node("Head/Value") as Label
		out.append([(row.get_node("Head/Name") as Label).text, value.text if value.visible else "",
			(row.get_node("Head/Tick") as TickBox).done, (row.get_node("Detail/Box/Key") as Control).visible
			or (row.get_node("Detail/Box/Fact") as Control).visible])
	return out


func step_rows() -> Array[Control]:
	var out: Array[Control] = []
	for row: Node in _steps.get_children():
		out.append(row as Control)
	return out


## True when step `index` shows its value in the warning colour.
func step_value_warned(index: int) -> bool:
	if index < 0 or index >= _steps.get_child_count():
		return false
	var value: Label = _steps.get_child(index).get_node("Head/Value") as Label
	return value.visible and UiKit.is_warned(value)


## [key, screen, fact, bar shown, bar value] under step `index`; "" where nothing shows.
func step_detail(index: int) -> Array:
	if index < 0 or index >= _steps.get_child_count():
		return []
	var row: Node = _steps.get_child(index)
	var key_box: Control = row.get_node("Detail/Box/Key") as Control
	var fact: Label = row.get_node("Detail/Box/Fact") as Label
	var bar: ProgressBar = row.get_node("Detail/Box/Bar") as ProgressBar
	var shown: bool = (row.get_node("Detail") as Control).visible
	return [(row.get_node("Detail/Box/Key/Cap/Key") as Label).text if shown and key_box.visible else "",
		(row.get_node("Detail/Box/Key/Action") as Label).text if shown and key_box.visible else "",
		fact.text if shown and fact.visible else "", shown and bar.visible, bar.value]


## [name, value or "", key or ""].
func research_texts() -> PackedStringArray:
	return PackedStringArray([_research_name.text, _research_value.text if _research_value.visible else "",
		($Box/Research/Row/Cap/Key as Label).text if _research_cap.visible else ""])


## [caption, [[name, count, warned]] for the rows showing].
func blueprint_texts() -> Array:
	return [_blueprint_caption.text, _rows_text(_blueprint_rows)]


## [[name, [[part, count, warned]] or [] when only names show]] per pin.
func pin_texts() -> Array:
	var out: Array = []
	for block: Node in _pin_list.get_children():
		var rows: VBoxContainer = block.get_node("Rows") as VBoxContainer
		out.append([(block.get_node("Name") as Label).text, _rows_text(rows) if rows.visible else []])
	return out


## How many times a part has been redrawn.
func apply_count() -> int:
	return _applies


func holding() -> bool:
	return _hold_left > 0.0


# --- reading ----------------------------------------------------------------------------------

func _read(sim: Sim) -> void:
	_read_tick = sim.tick
	_dirty = false
	_goals = sim.goals_view()
	_counts = UiKit.backpack_counts(sim)
	_tags = _goal_tags(sim.data)
	_want[&"Goal"] = _goal_state(sim)
	_want[&"Research"] = _research_state(sim)
	_want[&"Blueprints"] = _blueprint_state(sim, _counts)
	_want[&"Pinned"] = _pin_state(sim.data, _counts)


func _goal_state(sim: Sim) -> Array:
	if not Settings.goals_enabled:
		return []
	var view: Dictionary = _held if _hold_left > 0.0 else _goals
	if view.is_empty() or bool(view.get("done", true)):
		return []
	var next: Dictionary = sim.next_stage()
	var next_id: StringName = StringName(str(next.get("id", "")))
	var progress: float = float(next.get("progress", 0.0)) if not next.is_empty() else 0.0
	var to_build: Array[bool] = []
	var current: int = -1
	var steps: Array = view["steps"]
	for i: int in steps.size():
		var st: Dictionary = steps[i]
		to_build.append(_needs_building(st))
		if current < 0 and not bool(st["done"]):
			current = i
	var no_power: int = current if current >= 0 and _hold_left <= 0.0 and _idle_unpowered(sim, steps[current]) else -1
	return [view, next_id, progress, _hold_left > 0.0, to_build, no_power]


func _research_state(sim: Sim) -> Array:
	if _labs.is_empty():
		return []
	var view: Dictionary = sim.research_view()
	var current: StringName = StringName(str(view.get("current", "")))
	var open: bool = false
	for row: Dictionary in view["techs"]:
		var id: StringName = StringName(str(row["id"]))
		if current != &"" and id == current:
			var cost: Dictionary = row["cost"]
			var paid: Dictionary = row["paid"]
			var paid_sum: int = 0
			var cost_sum: int = 0
			for pack: Variant in cost:
				cost_sum += int(cost[pack])
				paid_sum += mini(int(paid.get(pack, 0)), int(cost[pack]))
			return [str(row["name"]), paid_sum, cost_sum]
		if row["state"] == &"open":
			open = true
	return [UiText.NONE, -1, -1] if open else []


func _blueprint_state(sim: Sim, counts: Dictionary) -> Array:
	var bm: Dictionary = sim.blueprints_missing()
	var n: int = int(bm.get("count", 0))
	if n <= 0:
		return []
	var missing: Dictionary = bm.get("missing", {})
	var rows: Array = []
	for key: Variant in missing:
		if rows.size() >= blueprint_rows:
			break
		var item: StringName = StringName(key)
		rows.append([item, int(counts.get(item, 0)), int(missing[key])])
	return [n, rows]


func _pin_state(data: GameData, counts: Dictionary) -> Array:
	var out: Array = []
	for p: Dictionary in _pins:
		var kind: StringName = p["kind"]
		var id: StringName = p["id"]
		var title: String = String(id)
		var parts: Dictionary = {}
		if kind == MACHINE:
			var def: GameData.MachineDef = data.machine(id)
			if def != null:
				title = def.name
				parts = def.cost
		else:
			var r: GameData.RecipeDef = data.recipe(id)
			if r != null:
				title = r.name
				parts = r.inputs
		var rows: Array = []
		for key: Variant in parts:
			var item: StringName = StringName(key)
			rows.append([item, int(counts.get(item, 0)), int(parts[key])])
		out.append([kind, id, title, rows])
	return out


## Built steps tag their machine, and so do working steps while none of it is built; have steps tag
## the hand recipes that make the item, researched steps their tech.
func _goal_tags(data: GameData) -> Dictionary:
	var out: Dictionary = {MACHINE: {}, RECIPE: {}, TECH: {}}
	if not Settings.goals_enabled or _goals.is_empty() or bool(_goals.get("done", true)):
		return out
	for st: Variant in _goals.get("steps", []):
		var row: Dictionary = st
		if bool(row["done"]):
			continue
		match StringName(str(row["type"])):
			&"built":
				(out[MACHINE] as Dictionary)[StringName(str(row["def"]))] = true
			&"working":
				if _needs_building(row):
					(out[MACHINE] as Dictionary)[StringName(str(row["def"]))] = true
			&"researched":
				(out[TECH] as Dictionary)[StringName(str(row["tech"]))] = true
			&"have":
				var item: StringName = StringName(str(row["item"]))
				for r: GameData.RecipeDef in data.hand_recipes():
					if r.outputs.has(item):
						(out[RECIPE] as Dictionary)[r.id] = true
	return out


# --- drawing ----------------------------------------------------------------------------------

func _apply(part: StringName) -> void:
	var state: Array = _want[part]
	_drawn[part] = state
	_applies += 1
	var box: Control = _box.get_node(String(part)) as Control
	box.visible = not state.is_empty()
	if state.is_empty():
		if part == &"Goal":
			_flashes.clear()
		return
	match part:
		&"Goal":
			_draw_goal(state)
		&"Research":
			_draw_research(state)
		&"Blueprints":
			_draw_blueprints(state)
		&"Pinned":
			_draw_pins(state)


func _draw_goal(state: Array) -> void:
	var view: Dictionary = state[0]
	var next_id: StringName = state[1]
	var progress: float = state[2]
	var holding_now: bool = state[3]
	var to_build: Array[bool] = state[4]
	var no_power: int = state[5]
	var data: GameData = _sim.data
	_set_text(_goal_caption, UiText.GOAL_COUNT % [int(view["index"]) + 1, int(view["total"])])
	_set_text(_goal_name, str(view["name"]))
	if holding_now:
		_goal_name.add_theme_color_override(&"font_color", get_theme_color(&"accent", &"Hud"))
	else:
		_goal_name.remove_theme_color_override(&"font_color")
	var steps: Array = view["steps"]
	_fit_children(_steps, STEP, steps.size())
	var current: int = -1
	for i: int in steps.size():
		if not bool((steps[i] as Dictionary)["done"]):
			current = i
			break
	for i: int in steps.size():
		var st: Dictionary = steps[i]
		var bar: float = progress if st["type"] == &"stage" and StringName(str(st.get("stage", ""))) == next_id and not bool(st["done"]) else -1.0
		_draw_step(_steps.get_child(i) as Control, data, st, i == current, bar, to_build[i], i == no_power)
	var goal_id: StringName = StringName(str(view["id"]))
	for f: Variant in _flashes:
		var fa: Array = f
		var at: int = int(fa[1])
		if StringName(fa[0]) == goal_id and at >= 0 and at < _steps.get_child_count():
			_flash(_steps.get_child(at) as Control)
	_flashes.clear()


## `bar` is the next stage's progress for a stage step waiting on it, or -1. `to_build` gives the
## step a built step's key chip. `no_power` puts No power where the count goes.
func _draw_step(row: Control, data: GameData, st: Dictionary, current: bool, bar: float, to_build: bool, no_power: bool) -> void:
	var done: bool = bool(st["done"])
	(row.get_node("Head/Tick") as TickBox).done = done
	_set_text(row.get_node("Head/Name") as Label, UiText.step_label(data, st))
	var target: int = int(st["target"])
	var value: Label = row.get_node("Head/Value") as Label
	var counted: bool = target > 1 or st["type"] == &"kit_taken"
	value.visible = counted or no_power
	if no_power:
		_set_text(value, UiText.NO_POWER)
	elif counted:
		_set_text(value, UiText.DELIVERED % [mini(int(st["value"]), target), target])
	UiKit.warn(value, no_power)
	var alpha: float = done_alpha if done else 1.0
	if row.modulate.a != alpha:
		row.modulate = Color(1.0, 1.0, 1.0, alpha)
	var screen: Array = UiText.STEP_SCREEN.get(&"built" if to_build else StringName(str(st["type"])), [])
	var key_box: Control = row.get_node("Detail/Box/Key") as Control
	key_box.visible = current and not screen.is_empty()
	if key_box.visible:
		_set_text(row.get_node("Detail/Box/Key/Cap/Key") as Label, UiText.key_label(StringName(screen[0])))
		_set_text(row.get_node("Detail/Box/Key/Action") as Label, str(screen[1]))
	var fact: Label = row.get_node("Detail/Box/Fact") as Label
	var fact_text: String = UiText.step_fact(data, st) if current else ""
	fact.visible = fact_text != ""
	_set_text(fact, fact_text)
	var bar_node: ProgressBar = row.get_node("Detail/Box/Bar") as ProgressBar
	bar_node.visible = bar >= 0.0
	if bar >= 0.0:
		bar_node.value = bar
	(row.get_node("Detail") as Control).visible = key_box.visible or fact.visible or bar_node.visible


func _flash(row: Control) -> void:
	var head: Control = row.get_node("Head") as Control
	var accent: Color = get_theme_color(&"accent", &"Hud")
	var tw: Tween = head.create_tween()
	head.modulate = accent
	tw.tween_property(head, ^"modulate", Color.WHITE, flash_seconds)


func _draw_research(state: Array) -> void:
	var paid: int = state[1]
	var cost: int = state[2]
	var none: bool = cost < 0
	_set_text(_research_name, str(state[0]))
	_research_value.visible = not none
	_research_bar.visible = not none
	_research_cap.visible = none
	if none:
		_set_text($Box/Research/Row/Cap/Key as Label, UiText.key_label(&"research"))
	else:
		_set_text(_research_value, UiText.DELIVERED % [paid, cost])
		_research_bar.value = float(paid) / float(cost) if cost > 0 else 0.0


func _draw_blueprints(state: Array) -> void:
	_set_text(_blueprint_caption, UiText.BLUEPRINTS % int(state[0]))
	var rows: Array = state[1]
	_fit_children(_blueprint_rows, ROW, rows.size())
	for i: int in rows.size():
		var r: Array = rows[i]
		_draw_part(_blueprint_rows.get_child(i) as Control, r[0], int(r[1]), int(r[2]))
	_show_blueprint_rows()


func _draw_pins(state: Array) -> void:
	_fit_children(_pin_list, PIN, state.size())
	for i: int in state.size():
		var p: Array = state[i]
		var block: Node = _pin_list.get_child(i)
		_set_text(block.get_node("Name") as Label, str(p[2]))
		var rows: VBoxContainer = block.get_node("Rows") as VBoxContainer
		var parts: Array = p[3]
		_fit_children(rows, ROW, parts.size())
		for j: int in parts.size():
			var r: Array = parts[j]
			_draw_part(rows.get_child(j) as Control, r[0], int(r[1]), int(r[2]))
	_show_pin_rows()


## Icon, name, then held over `need`, in the warning colour while fewer are held.
func _draw_part(row: Control, item: StringName, held: int, need: int) -> void:
	var data: GameData = _sim.data
	var icon: TextureRect = row.get_node("Icon") as TextureRect
	var tex: Texture2D = UiKit.icon(data, item)
	if icon.texture != tex:
		icon.texture = tex
	_set_text(row.get_node("Name") as Label, UiText.name_of(data, item))
	var count: Label = row.get_node("Count") as Label
	_set_text(count, UiText.DELIVERED % [held, need])
	UiKit.warn(count, held < need)


func _show_pin_rows() -> void:
	for block: Node in _pin_list.get_children():
		var rows: Control = block.get_node("Rows") as Control
		var want: bool = not _compact_pins and rows.get_child_count() > 0
		if rows.visible != want:
			rows.visible = want


func _show_blueprint_rows() -> void:
	var limit: int = blueprint_rows_tight if _tight_blueprints else blueprint_rows
	for i: int in _blueprint_rows.get_child_count():
		var row: Control = _blueprint_rows.get_child(i) as Control
		if row.visible != (i < limit):
			row.visible = i < limit


## Each part's rule shows only under a part above it.
func _show_seps() -> void:
	var above: bool = _goal.visible
	for part: Control in [_research, _blueprints, _pinned]:
		var sep: Control = part.get_node("Sep") as Control
		if sep.visible != above:
			sep.visible = above
		above = above or part.visible


func _show_plate() -> void:
	var any: bool = _goal.visible or _research.visible or _blueprints.visible or _pinned.visible
	var want: bool = any and not covered
	if visible != want:
		visible = want
		_fit_dirty = true


## Room from the plate's top to bottom_margin above the screen's bottom.
func _room_left() -> float:
	return get_viewport_rect().end.y - bottom_margin - global_position.y


## Pins drop their part rows when the plate is taller than the room under it, and Blueprints then
## drops to blueprint_rows_tight. Heights come from the laid-out plate and the rows' own sizes,
## which do not wrap, so the choice does not wait on a second layout.
func _fit() -> void:
	var room: float = _room_left()
	var now: float = get_combined_minimum_size().y
	var pin_now: float = _pin_rows_height(false)
	var pin_full: float = _pin_rows_height(true)
	var bp_shown: int = mini(_blueprint_rows.get_child_count(), blueprint_rows_tight if _tight_blueprints else blueprint_rows)
	var bp_now: float = _stack_height(_blueprint_rows, bp_shown)
	var bp_full: float = _stack_height(_blueprint_rows, mini(_blueprint_rows.get_child_count(), blueprint_rows))
	var base: float = now - pin_now - bp_now
	var compact: bool = base + pin_full + bp_full > room
	var tight: bool = compact and base + bp_full > room
	if compact == _compact_pins and tight == _tight_blueprints:
		return
	_compact_pins = compact
	_tight_blueprints = tight
	_show_pin_rows()
	_show_blueprint_rows()
	_fit_dirty = true


## The pins' part rows with the space each takes in its block: those showing, or all of them.
func _pin_rows_height(all: bool) -> float:
	var h: float = 0.0
	for block: Node in _pin_list.get_children():
		var rows: Control = block.get_node("Rows") as Control
		if rows.get_child_count() == 0 or not (all or rows.visible):
			continue
		h += rows.get_combined_minimum_size().y + float((block as VBoxContainer).get_theme_constant(&"separation"))
	return h


## The height of the first `n` children of `box` stacked with its separation.
func _stack_height(box: VBoxContainer, n: int) -> float:
	var h: float = 0.0
	for i: int in n:
		h += (box.get_child(i) as Control).get_combined_minimum_size().y
	return h + float(maxi(n - 1, 0)) * float(box.get_theme_constant(&"separation"))


# --- helpers ----------------------------------------------------------------------------------

func _on_sim_event(e: Dictionary) -> void:
	_dirty = true
	match StringName(str(e.get("type", ""))):
		Events.BUILT:
			if _sim != null:
				_count_built(_sim, int(e.get("id", 0)), StringName(str(e.get("def", ""))), true)
		Events.REMOVED:
			var id: int = int(e.get("id", 0))
			_labs.erase(id)
			var ids: Dictionary = _built.get(StringName(str(e.get("def", ""))), {})
			ids.erase(id)
		Events.GOAL_STEP_DONE:
			_flashes.append([StringName(str(e.get("goal", ""))), int(e.get("step_index", -1))])
		Events.GOAL_DONE:
			_on_goal_done(StringName(str(e.get("goal", ""))))


## Holds the finished goal's name, unless another goal finished within hold_seconds: a loaded game
## can finish one a tick, and then the tracker shows the latest at once.
func _on_goal_done(goal: StringName) -> void:
	var burst: bool = _since_done < hold_seconds
	_since_done = 0.0
	if burst or _goals.is_empty() or StringName(str(_goals.get("id", ""))) != goal:
		_held = {}
		_hold_left = 0.0
		return
	var held: Dictionary = _goals.duplicate(true)
	for st: Variant in held["steps"]:
		var row: Dictionary = st
		row["done"] = true
		row["value"] = row["target"]
	_held = held
	_hold_left = hold_seconds


func _count_built(sim: Sim, id: int, def_id: StringName, built: bool) -> void:
	if not built:
		return
	if not _built.has(def_id):
		_built[def_id] = {}
	(_built[def_id] as Dictionary)[id] = true
	var def: GameData.MachineDef = sim.data.machine(def_id)
	if def != null and def.kind == &"lab":
		_labs[id] = true


func _any_built(def_id: StringName) -> bool:
	return _built.has(def_id) and not (_built[def_id] as Dictionary).is_empty()


## A working step whose machine has none built sends the player to the build menu, as a built step
## does.
func _needs_building(row: Dictionary) -> bool:
	return StringName(str(row["type"])) == &"working" and not bool(row["done"]) and not _any_built(StringName(str(row.get("def", ""))))


func _idle_unpowered(sim: Sim, row: Dictionary) -> bool:
	if StringName(str(row["type"])) != &"working" or idle_machine <= 0:
		return false
	var def: GameData.MachineDef = sim.def_of(idle_machine)
	return def != null and def.id == StringName(str(row.get("def", ""))) and UiKit.unpowered(sim, idle_machine)


## The current goal's first step not done, or {} for none, with Goals off, and while a finished
## goal holds.
func _current_row() -> Dictionary:
	if not Settings.goals_enabled or _hold_left > 0.0 or _goals.is_empty() or bool(_goals.get("done", true)):
		return {}
	for st: Variant in _goals.get("steps", []):
		var row: Dictionary = st
		if not bool(row["done"]):
			return row
	return {}


func _pin_index(kind: StringName, id: StringName) -> int:
	for i: int in _pins.size():
		if _pins[i]["kind"] == kind and _pins[i]["id"] == id:
			return i
	return -1


func _pin_known(kind: StringName, id: StringName) -> bool:
	var data: GameData = _sim.data if _sim != null else Game.data
	if data == null:
		return false
	if kind == MACHINE:
		var def: GameData.MachineDef = data.machine(id)
		return def != null and not def.fixed
	if kind == RECIPE:
		var r: GameData.RecipeDef = data.recipe(id)
		return r != null and r.hand
	return false


func _rows_text(rows: VBoxContainer) -> Array:
	var out: Array = []
	for row: Node in rows.get_children():
		if not (row as Control).visible:
			continue
		var count: Label = row.get_node("Count") as Label
		out.append([(row.get_node("Name") as Label).text, count.text, UiKit.is_warned(count)])
	return out


## Grows or shrinks `box` to `n` instances of `scene`, keeping the ones it has.
static func _fit_children(box: Container, scene: PackedScene, n: int) -> void:
	while box.get_child_count() < n:
		box.add_child(scene.instantiate())
	while box.get_child_count() > n:
		var last: Node = box.get_child(box.get_child_count() - 1)
		box.remove_child(last)
		last.queue_free()


static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
