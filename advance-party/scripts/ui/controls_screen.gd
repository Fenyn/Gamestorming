## One row per action the player uses, with the keys the InputMap binds to it. Opened from the
## pause menu; Back returns there. The rows stand in controls.tscn in UiText.CONTROL_ROWS order.
extends PanelContainer

signal back_requested()

const UiText = preload("res://scripts/ui/ui_text.gd")
const CAP: PackedScene = preload("res://scenes/ui/parts/key_cap.tscn")

@onready var _title: Label = $Box/Title
@onready var _rows: GridContainer = $Box/Rows
@onready var _back: Button = $Box/Back


func _ready() -> void:
	_title.text = UiText.CONTROLS
	_back.text = UiText.BACK
	_back.pressed.connect(func() -> void: back_requested.emit())
	for i: int in UiText.CONTROL_ROWS.size():
		var row: Array = UiText.CONTROL_ROWS[i]
		(_rows.get_child(i * 2) as Label).text = str(row[0])


func open_screen(_sim: Sim) -> void:
	show()
	_fill_keys()


func close_screen() -> void:
	hide()


func refresh(_sim: Sim) -> bool:
	return true


## [label, [key, ...]] per row, top to bottom.
func rows() -> Array:
	var out: Array = []
	for i: int in UiText.CONTROL_ROWS.size():
		var keys: PackedStringArray = PackedStringArray()
		for cap: Node in _rows.get_child(i * 2 + 1).get_children():
			keys.append((cap.get_node("Key") as Label).text)
		out.append([(_rows.get_child(i * 2) as Label).text, keys])
	return out


## The keys come from the InputMap each time the screen opens.
func _fill_keys() -> void:
	for i: int in UiText.CONTROL_ROWS.size():
		var actions: Array = (UiText.CONTROL_ROWS[i] as Array)[1]
		var keys: PackedStringArray = PackedStringArray()
		for a: Variant in actions:
			keys.append(UiText.key_label(StringName(a)))
		if actions.is_empty():
			keys.append(UiText.MOUSE)
		var box: Node = _rows.get_child(i * 2 + 1)
		while box.get_child_count() < keys.size():
			box.add_child(CAP.instantiate())
		while box.get_child_count() > keys.size():
			var last: Node = box.get_child(box.get_child_count() - 1)
			box.remove_child(last)
			last.queue_free()
		for j: int in keys.size():
			var label: Label = box.get_child(j).get_node("Key") as Label
			if label.text != keys[j]:
				label.text = keys[j]
