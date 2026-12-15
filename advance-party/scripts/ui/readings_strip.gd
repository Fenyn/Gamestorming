## The live planet readings with their units, then the next stage's name and progress.
extends PanelContainer

const UiText = preload("res://scripts/ui/ui_text.gd")
const ROW: PackedScene = preload("res://scenes/ui/parts/reading_row.tscn")

var _values: Array[Label] = []
var _stage_id: StringName = &""

@onready var _rows: VBoxContainer = $Box/Rows
@onready var _stage_box: Control = $Box/Stage
@onready var _caption: Label = $Box/Stage/Caption
@onready var _stage: Label = $Box/Stage/Name
@onready var _bar: ProgressBar = $Box/Stage/Bar


func reset(sim: Sim) -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_values.clear()
	_stage_id = &""
	_caption.text = UiText.NEXT_STAGE
	if sim == null:
		return
	for row: Dictionary in sim.readings():
		if bool(row["locked"]):
			continue
		var r: Control = ROW.instantiate() as Control
		_rows.add_child(r)
		(r.get_node("Name") as Label).text = str(row["name"])
		r.tooltip_text = UiText.reading_hover(row)
		_values.append(r.get_node("Value") as Label)
	refresh(sim)


func refresh(sim: Sim) -> void:
	if sim == null:
		return
	var i: int = 0
	for row: Dictionary in sim.readings():
		if bool(row["locked"]):
			continue
		if i < _values.size():
			var text: String = UiText.reading_value(row["id"], float(row["value"]), str(row["unit"]))
			if _values[i].text != text:
				_values[i].text = text
		i += 1
	var next: Dictionary = sim.next_stage()
	_stage_box.visible = not next.is_empty()
	if next.is_empty():
		return
	var id: StringName = next["id"]
	if id != _stage_id:
		_stage_id = id
		var st: GameData.StageDef = sim.data.stage(id)
		_stage.text = st.name if st != null else str(next["name"])
		_stage_box.tooltip_text = UiText.stage_hover(sim.data, id)
	_bar.value = float(next["progress"])


## The text of each reading row, top to bottom.
func value_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for v: Label in _values:
		out.append(v.text)
	return out


func stage_text() -> String:
	return _stage.text if _stage_box.visible else ""


func stage_progress() -> float:
	return _bar.value
