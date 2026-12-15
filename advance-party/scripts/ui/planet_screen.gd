## The planet: every reading in data order with its value, change per minute and target, and every
## stage with its conditions as now over threshold. Readings the demo does not have read Locked.
## The change per minute is worked out here from samples over the last window_seconds. Under the
## readings, the rule of the reading hovered, or else the one last clicked: what moves it and the
## stages at its thresholds.
extends PanelContainer

const UiText = preload("res://scripts/ui/ui_text.gd")
const READING: PackedScene = preload("res://scenes/ui/parts/planet_reading.tscn")
const STAGE: PackedScene = preload("res://scenes/ui/parts/stage_row.tscn")
const CONDITION: PackedScene = preload("res://scenes/ui/parts/stage_condition.tscn")
const RULE_ROW: PackedScene = preload("res://scenes/ui/parts/rule_row.tscn")

## Presentation choices: how far back the change per minute looks, and how often it samples.
@export var window_seconds: float = 30.0
@export var sample_seconds: float = 1.0

## [tick, {reading id: value}], oldest first.
var _samples: Array = []
var _layout_for: GameData = null
var _drawn: Array = []
var _reading_rows: Dictionary = {}
var _stage_rows: Dictionary = {}
var _locked_row: Control = null
## The reading clicked last, the one under the mouse, and the one whose rule is drawn.
var _selected: StringName = &""
var _hovered: StringName = &""
var _rule_for: StringName = &""
var _data: GameData = null

@onready var _title: Label = $Box/Title
@onready var _readings_title: Label = $Box/Body/Readings/Title
@onready var _readings: VBoxContainer = $Box/Body/Readings/Rows
@onready var _rule_name: Label = $Box/Body/Readings/Rule/Name
@onready var _rule_rows: VBoxContainer = $Box/Body/Readings/Rule/Rows
@onready var _stages_title: Label = $Box/Body/Stages/Title
@onready var _stages: VBoxContainer = $Box/Body/Stages/Rows


func _ready() -> void:
	_title.text = UiText.PLANET
	_readings_title.text = UiText.READINGS
	_stages_title.text = UiText.STAGES
	($Box/Body/Readings/Head/Value as Label).text = UiText.NOW
	($Box/Body/Readings/Head/Change as Label).text = UiText.CHANGE
	($Box/Body/Readings/Head/Target as Label).text = UiText.TARGET


func open_screen(sim: Sim) -> void:
	_drawn = []
	show()
	refresh(sim)


func close_screen() -> void:
	_hovered = &""
	hide()


## Forgets every sample, for a new or loaded game.
func reset() -> void:
	_samples.clear()
	_drawn = []


## Takes a sample when at least sample_seconds of sim time has passed since the last one. The HUD
## calls this every frame, open or not, so the change is ready when the screen opens.
func sample(sim: Sim) -> void:
	if sim == null:
		return
	if not _samples.is_empty():
		var last: int = int((_samples[_samples.size() - 1] as Array)[0])
		if sim.tick < last:
			_samples.clear()
		elif sim.tick - last < int(sample_seconds * GameData.TICKS_PER_SECOND):
			return
	var values: Dictionary = {}
	for row: Dictionary in sim.readings():
		if not bool(row["locked"]):
			values[StringName(str(row["id"]))] = float(row["value"])
	_samples.append([sim.tick, values])
	var oldest: int = sim.tick - int(window_seconds * GameData.TICKS_PER_SECOND)
	while _samples.size() > 2 and int((_samples[1] as Array)[0]) <= oldest:
		_samples.pop_front()


## Change per minute of reading `id` across the samples in the window, or NAN when there are not
## two samples at least sample_seconds apart.
func rate_per_minute(id: StringName) -> float:
	if _samples.size() < 2:
		return NAN
	var a: Array = _samples[0]
	var b: Array = _samples[_samples.size() - 1]
	var ticks: int = int(b[0]) - int(a[0])
	var va: Dictionary = a[1]
	var vb: Dictionary = b[1]
	if ticks < int(sample_seconds * GameData.TICKS_PER_SECOND) or not va.has(id) or not vb.has(id):
		return NAN
	return (float(vb[id]) - float(va[id])) / (float(ticks) / float(GameData.TICKS_PER_MINUTE))


func refresh(sim: Sim) -> bool:
	if sim == null:
		return false
	if _layout_for != sim.data:
		_build(sim.data)
	var shown: StringName = _hovered if _hovered != &"" else _selected
	if shown != _rule_for:
		_show_rule(sim.data, shown)
	var readings: Array[Dictionary] = sim.readings()
	var stages: Array[Dictionary] = sim.stages()
	var rates: Dictionary = {}
	for row: Dictionary in readings:
		var id: StringName = StringName(str(row["id"]))
		var r: float = rate_per_minute(id)
		rates[id] = INF if is_nan(r) else r
	var state: Array = [readings, stages, rates]
	if state == _drawn:
		return true
	_drawn = state
	var values: Dictionary = {}
	for row: Dictionary in readings:
		var id: StringName = StringName(str(row["id"]))
		values[id] = float(row["value"])
		_show_reading(_reading_rows.get(id), row, float(rates[id]))
	for row: Dictionary in stages:
		_show_stage(sim, _stage_rows.get(StringName(str(row["id"]))), row, values)
	return true


## Value and change texts of reading `id` as shown: [value, change, target].
func reading_texts(id: StringName) -> PackedStringArray:
	var row: Control = _reading_rows.get(id)
	if row == null:
		return PackedStringArray()
	return PackedStringArray([(row.get_node("Value") as Label).text, (row.get_node("Change") as Label).text,
		(row.get_node("Target") as Label).text])


## [state text, [bar value, value text] per condition] of stage `id` as shown.
func stage_texts(id: StringName) -> Array:
	var row: Control = _stage_rows.get(id)
	if row == null:
		return []
	var conds: Array = []
	for c: Node in row.get_node("Box/Conditions").get_children():
		conds.append([(c.get_node("Bar") as ProgressBar).value, (c.get_node("Value") as Label).text])
	return [(row.get_node("Box/Head/State") as Label).text, conds]


func stage_row(id: StringName) -> Control:
	return _stage_rows.get(id)


func reading_order() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Node in _readings.get_children():
		out.append(StringName(str(c.get_meta(&"reading", &""))))
	return out


func locked_row() -> Control:
	return _locked_row


func reading_row(id: StringName) -> Control:
	return _reading_rows.get(id)


## The reading whose rule is drawn, and each rule row as [label, value]; a caption row has "" as
## its value.
func rule_texts() -> Array:
	var rows: Array = []
	for c: Node in _rule_rows.get_children():
		rows.append([(c.get_node("Name") as Label).text, (c.get_node("Value") as Label).text])
	return [_rule_for, _rule_name.text, rows]


func _show_rule(data: GameData, id: StringName) -> void:
	_rule_for = id
	for key: Variant in _reading_rows:
		var name_label: Label = (_reading_rows[key] as Control).get_node("Name") as Label
		var locked: bool = bool(UiText.reading_row(data, StringName(key)).get("locked", false))
		name_label.theme_type_variation = &"KeyLabel" if StringName(key) == id else (&"DimLabel" if locked else &"")
	var row: Dictionary = UiText.reading_row(data, id)
	_rule_name.text = str(row.get("name", ""))
	var rule: Array = UiText.reading_rule(data, id)
	if not row.is_empty() and rule.is_empty():
		rule = [[&"head", UiText.LOCKED, ""]]
	while _rule_rows.get_child_count() < rule.size():
		_rule_rows.add_child(RULE_ROW.instantiate())
	while _rule_rows.get_child_count() > rule.size():
		var last: Node = _rule_rows.get_child(_rule_rows.get_child_count() - 1)
		_rule_rows.remove_child(last)
		last.queue_free()
	for i: int in rule.size():
		var r: Array = rule[i]
		var c: Node = _rule_rows.get_child(i)
		var name_label: Label = c.get_node("Name") as Label
		name_label.text = str(r[1])
		name_label.theme_type_variation = &"DimLabel" if r[0] == &"head" else &""
		(c.get_node("Value") as Label).text = str(r[2])


func _on_reading_input(event: InputEvent, id: StringName) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_selected = id


func _on_reading_hover(id: StringName, inside: bool) -> void:
	if inside:
		_hovered = id
	elif _hovered == id:
		_hovered = &""


## The day stage fired at sim tick `tick`, as the clock counts days from 1.
static func fire_day(data: GameData, tick: int) -> int:
	@warning_ignore("integer_division")
	return 1 + (data.planet.start_day_tick + tick) / data.planet.day_ticks


## How far condition `c` has come from the reading's game-start value to its threshold, 0..1, as
## Sim.next_stage measures it.
static func condition_progress(data: GameData, c: Dictionary, value: float) -> float:
	var t: float = float(c["value"])
	var holds: bool = value > t if c["op"] == &"above" else value >= t
	if holds:
		return 1.0
	var start: float = _start_value(data, StringName(c["reading"]))
	if t <= start:
		return 0.0
	return clampf((value - start) / (t - start), 0.0, 1.0)


static func _start_value(data: GameData, id: StringName) -> float:
	var p: GameData.PlanetDef = data.planet
	match id:
		&"pressure":
			return p.start_pressure
		&"heat":
			return p.heat_base_k + p.start_forcing + p.heat_k_per_doubling * (log(p.start_pressure / p.heat_reference_kpa) / log(2.0))
		&"humidity":
			return p.start_humidity
		&"forcing":
			return p.start_forcing
	return 0.0


func _build(data: GameData) -> void:
	_layout_for = data
	for box: Node in [_readings, _stages]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_reading_rows.clear()
	_stage_rows.clear()
	_selected = &""
	_hovered = &""
	_rule_for = &"-"
	for r: Dictionary in data.planet.readings:
		var id: StringName = StringName(str(r["id"]))
		var row: Control = READING.instantiate() as Control
		_readings.add_child(row)
		row.set_meta(&"reading", id)
		row.gui_input.connect(_on_reading_input.bind(id))
		row.mouse_entered.connect(_on_reading_hover.bind(id, true))
		row.mouse_exited.connect(_on_reading_hover.bind(id, false))
		if _selected == &"":
			_selected = id
		var key: StringName = StringName("reading_" + String(id))
		var locked: bool = bool(r["locked"])
		if locked or not has_theme_color(key, &"Hud"):
			key = &"reading_locked"
		(row.get_node("Key") as ColorRect).color = get_theme_color(key, &"Hud")
		var name_label: Label = row.get_node("Name") as Label
		name_label.text = str(r["name"])
		if locked:
			name_label.theme_type_variation = &"DimLabel"
		_reading_rows[id] = row
	var most: int = 1
	for r: Dictionary in data.planet.readings:
		most = maxi(most, UiText.reading_rule(data, StringName(str(r["id"]))).size())
	var probe: Control = RULE_ROW.instantiate() as Control
	_rule_rows.add_child(probe)
	var row_h: float = probe.get_combined_minimum_size().y
	_rule_rows.remove_child(probe)
	probe.free()
	_rule_rows.custom_minimum_size.y = most * row_h + (most - 1) * float(_rule_rows.get_theme_constant(&"separation"))
	var last_index: int = 0
	for st: GameData.StageDef in data.planet.stages:
		var row: Control = STAGE.instantiate() as Control
		_stages.add_child(row)
		row.set_meta(&"hover_beside", true)
		(row.get_node("Box/Head/Index") as Label).text = str(st.index)
		(row.get_node("Box/Head/Name") as Label).text = st.name
		row.tooltip_text = UiText.stage_opens(data, st.id)
		var conds: Node = row.get_node("Box/Conditions")
		for c: Dictionary in st.when:
			var cr: Node = CONDITION.instantiate()
			conds.add_child(cr)
			(cr.get_node("Name") as Label).text = str(UiText.reading_row(data, StringName(c["reading"])).get("name", ""))
		_stage_rows[st.id] = row
		last_index = maxi(last_index, st.index)
	_locked_row = STAGE.instantiate() as Control
	_stages.add_child(_locked_row)
	(_locked_row.get_node("Box/Head/Index") as Label).text = str(last_index + 1)
	var locked_name: Label = _locked_row.get_node("Box/Head/Name") as Label
	locked_name.text = UiText.LOCKED
	locked_name.theme_type_variation = &"DimLabel"


func _show_reading(row: Control, r: Dictionary, per_minute: float) -> void:
	if row == null:
		return
	var id: StringName = StringName(str(r["id"]))
	var unit: String = str(r["unit"])
	var value: Label = row.get_node("Value") as Label
	var change: Label = row.get_node("Change") as Label
	var target: Label = row.get_node("Target") as Label
	if bool(r["locked"]):
		value.text = UiText.LOCKED
		value.theme_type_variation = &"DimLabel"
		change.text = ""
		target.text = ""
		return
	value.text = UiText.reading_value(id, float(r["value"]), unit)
	change.text = "" if is_inf(per_minute) or is_nan(per_minute) else UiText.rate(id, per_minute, unit)
	target.text = UiText.num(float(r["target"])) + ("" if unit == "" else " " + unit)


func _show_stage(sim: Sim, row: Control, s: Dictionary, values: Dictionary) -> void:
	if row == null:
		return
	var fired: bool = bool(s["fired"])
	row.theme_type_variation = &"StageRowFired" if fired else &"StageRow"
	var state: Label = row.get_node("Box/Head/State") as Label
	state.text = UiText.DAY % fire_day(sim.data, int(s["tick"])) if fired else UiText.NOT_YET
	var st: GameData.StageDef = sim.data.stage(StringName(str(s["id"])))
	var conds: Node = row.get_node("Box/Conditions")
	for i: int in mini(st.when.size(), conds.get_child_count()):
		var c: Dictionary = st.when[i]
		var reading: StringName = StringName(c["reading"])
		var v: float = float(values.get(reading, 0.0))
		var cr: Node = conds.get_child(i)
		var bar: ProgressBar = cr.get_node("Bar") as ProgressBar
		bar.value = 1.0 if fired else condition_progress(sim.data, c, v)
		bar.theme_type_variation = &"ProgressDone" if fired else &""
		var unit: String = str(UiText.reading_row(sim.data, reading).get("unit", ""))
		(cr.get_node("Value") as Label).text = UiText.condition_value(reading, v, float(c["value"]), unit)
