extends RefCounted
## The numbers that float up from one place on a seat panel (`-3`, `+2`). A number starts only once
## the one before has risen its own height (or is gone), so they never overlap. `advance` is called every frame with the seconds that passed at the play's own speed.
## HP damage shows in Alagard at its native 16 px with a 1 px ink outline; every other number in
## Pixeloid Bold 9.

const Pal = preload("res://scripts/ui/pal.gd")

const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")
const FONT_SIZE: int = 9
const FONT_BIG: Font = preload("res://assets/fonts/alagard.ttf")
const BIG_SIZE: int = 16
const LIFE: float = 0.7
## Full strength until this age, then half strength until LIFE.
const FADE_AT: float = 0.45
## Pixels a second.
const RISE: float = 22.0

var anchor: Control = null
## Pixels a second a number rises.
var rise: float = RISE

var _live: Array[Label] = []
var _ages: Array[float] = []
var _pending: Array[Array] = []


func _init(at: Control, rise_px: float = RISE) -> void:
	anchor = at
	rise = rise_px


## Queues a number. `kind` is the presenter's float kind: damage, guard, guard_up or heal.
func push(text: String, kind: StringName) -> void:
	_pending.append([text, kind])
	_start_next()


func advance(seconds: float) -> void:
	var keep_labels: Array[Label] = []
	var keep_ages: Array[float] = []
	for i: int in range(_live.size()):
		var age: float = _ages[i] + seconds
		var label: Label = _live[i]
		if age >= LIFE:
			_drop(label)
			continue
		_place(label, age)
		keep_labels.append(label)
		keep_ages.append(age)
	_live = keep_labels
	_ages = keep_ages
	_start_next()


## Removes every number, shown or waiting.
func clear() -> void:
	for label: Label in _live:
		_drop(label)
	_live = []
	_ages = []
	_pending = []


## How many numbers are on screen or waiting.
func count() -> int:
	return _live.size() + _pending.size()


func _start_next() -> void:
	if _pending.is_empty():
		return
	if not _live.is_empty():
		var last: int = _live.size() - 1
		if floorf(_ages[last] * rise) < _live[last].get_minimum_size().y:
			return
	var next: Array = _pending.pop_front()
	var kind: StringName = StringName(next[1])
	var big: bool = kind == &"damage"
	var label: Label = Label.new()
	label.text = str(next[0])
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT_BIG if big else FONT_BOLD)
	label.add_theme_font_size_override("font_size", BIG_SIZE if big else FONT_SIZE)
	label.add_theme_color_override("font_color", _colour(kind))
	label.add_theme_color_override("font_outline_color", Pal.INK)
	label.add_theme_constant_override("outline_size", 2 if big else 3)
	anchor.add_child(label)
	_place(label, 0.0)
	_live.append(label)
	_ages.append(0.0)


func _place(label: Label, age: float) -> void:
	label.position = Vector2(0.0, -floorf(age * rise))
	label.modulate.a = 1.0 if age < FADE_AT else 0.5


func _drop(label: Label) -> void:
	if label.get_parent() != null:
		label.get_parent().remove_child(label)
	label.queue_free()


func _colour(kind: StringName) -> Color:
	match kind:
		&"damage":
			return Pal.BRIGHT
		&"guard":
			return Pal.RULE_LIT
	return Pal.TEXT
