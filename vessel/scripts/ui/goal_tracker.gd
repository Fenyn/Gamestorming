class_name GoalTracker
extends PanelContainer
## The open goals, top left under the coin: each goal's title, then one row per step with a box
## that fills when the step is done. G folds it down to its header. Each step row carries its hint
## as a hover.

const TITLE_COLOR: Color = Color(1.0, 0.86, 0.5)
const STEP_COLOR: Color = Color(0.93, 0.9, 0.84)
const DONE_COLOR: Color = Color(0.55, 0.52, 0.47)
const COUNT_COLOR: Color = Color(0.68, 0.64, 0.57)
const KEY_COLOR: Color = Color(0.62, 0.8, 0.95)
const BOX_SIZE: float = 12.0

var _sim: VesselSim
var _box: VBoxContainer
var _header: Label
var _body: VBoxContainer
var _shown: Array[StringName] = []
var _rows: Array = []  # [GoalDef, step index, Panel box, RichTextLabel]
var _open_style: StyleBoxFlat
var _done_style: StyleBoxFlat


func _ready() -> void:
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_header = Label.new()
	_header.add_theme_font_size_override("font_size", 16)
	_header.add_theme_color_override("font_color", COUNT_COLOR)
	_box.add_child(_header)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_body)
	_open_style = StyleBoxFlat.new()
	_open_style.bg_color = Color(0, 0, 0, 0)
	_open_style.set_border_width_all(1)
	_open_style.border_color = STEP_COLOR
	_done_style = StyleBoxFlat.new()
	_done_style.bg_color = TITLE_COLOR
	_done_style.set_border_width_all(1)
	_done_style.border_color = TITLE_COLOR


func bind(sim: VesselSim) -> void:
	_sim = sim


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("goals"):
		_body.visible = not _body.visible


func _process(_delta: float) -> void:
	if _sim == null or _sim.goals == null:
		visible = false
		return
	var ids: Array[StringName] = []
	for g: GoalDef in _sim.goals.open:
		ids.append(g.id)
	visible = not ids.is_empty()
	_header.text = "Goals  G" if _body.visible else "Goals (%d)  G" % ids.size()
	if ids != _shown:
		_rebuild()
		_shown = ids
	for row: Array in _rows:
		_show_row(row)


func _rebuild() -> void:
	for c: Node in _body.get_children():
		c.queue_free()
	_rows.clear()
	for g: GoalDef in _sim.goals.open:
		var title: Label = Label.new()
		title.text = g.title
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", TITLE_COLOR)
		_body.add_child(title)
		for i: int in g.steps.size():
			var s: GoalStepDef = g.steps[i]
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.mouse_filter = Control.MOUSE_FILTER_STOP if s.hint != "" else Control.MOUSE_FILTER_IGNORE
			row.tooltip_text = s.hint
			var box: Panel = Panel.new()
			box.custom_minimum_size = Vector2(BOX_SIZE, BOX_SIZE)
			box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(box)
			var text: RichTextLabel = RichTextLabel.new()
			text.bbcode_enabled = true
			text.fit_content = true
			text.scroll_active = false
			text.autowrap_mode = TextServer.AUTOWRAP_OFF
			text.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text.add_theme_font_size_override("normal_font_size", 16)
			text.custom_minimum_size = Vector2(300, 0)
			row.add_child(text)
			_body.add_child(row)
			_rows.append([g, i, box, text])
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(0, 4)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(gap)


func _show_row(row: Array) -> void:
	var g: GoalDef = row[0]
	var i: int = row[1]
	var s: GoalStepDef = g.steps[i]
	var done: bool = _sim.goals.step_done(g, i)
	(row[2] as Panel).add_theme_stylebox_override("panel", _done_style if done else _open_style)
	var color: Color = DONE_COLOR if done else STEP_COLOR
	var line: String = "[color=#%s]%s[/color]" % [color.to_html(false), s.label]
	if not done:
		var count: String = _count_text(s)
		if count != "":
			line += "  [color=#%s]%s[/color]" % [COUNT_COLOR.to_html(false), count]
		if s.keys != "":
			line += "  [color=#%s]%s[/color]" % [KEY_COLOR.to_html(false), s.keys]
	(row[3] as RichTextLabel).text = line


## Progress for steps with more than one to do: "1/2", "250/400 °C", "12/60 s".
func _count_text(s: GoalStepDef) -> String:
	var v: float = _sim.goals.value(_sim, s)
	match s.kind:
		GoalStepDef.Kind.REACH:
			return "%d/%d °C" % [roundi(v), roundi(s.count)]
		GoalStepDef.Kind.BAND:
			return "%d/%d s" % [floori(v), roundi(s.count)]
		GoalStepDef.Kind.STORE:
			return "%d/%d" % [floori(v), roundi(s.count)]
	if s.count > 1.0:
		return "%d/%d" % [mini(floori(v), roundi(s.count)), roundi(s.count)]
	return ""
