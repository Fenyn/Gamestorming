extends Button
## One skill: icon, name and cost pips on a 100x40 button. Three looks: ready, hover (the mouse is
## over it, or `armed` holds it) and closed. A closed button still reports hover so the screen can say why.
## A cost the seat cannot meet shows its number on the warning box (`set_shortfall`), in every look.
## `pressed` comes from Button and does not fire while closed.

signal hovered(over: bool)

const Pal = preload("res://scripts/ui/pal.gd")

const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")
const PIP_X: int = 6
const PIP_Y: int = 20
const PIP_GAP: int = 6
const GEM_ADVANCE: int = 17
const COOLDOWN_RIGHT: int = 96
const DIM: Color = Color(1, 1, 1, 0.7)

## True when the skill can't be cast. It draws the closed look and ignores clicks.
var closed: bool = false:
	set(v):
		closed = v
		disabled = v
		_refresh()
## Holds the hover look, for the skill picked and waiting for a target.
var armed: bool = false:
	set(v):
		armed = v
		_refresh()
## Own runs the skill stays shut. The hourglass shows above 0.
var cooldown: int = 0:
	set(v):
		cooldown = v
		_refresh()

var _over: bool = false
## Mana index of the colour each visible pip shows, left to right.
var _pip_colour: Array[int] = []
var _short: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])

@onready var _icon: TextureRect = $Icon
@onready var _name: Label = $Name
@onready var _pips: Array[Control] = [$Pip0, $Pip1, $Pip2, $Pip3]
@onready var _cooldown_mark: Control = $Cooldown
@onready var _cooldown_value: Label = $Cooldown/Value


func _ready() -> void:
	mouse_entered.connect(func() -> void:
		_over = true
		_refresh()
		hovered.emit(true))
	mouse_exited.connect(func() -> void:
		_over = false
		_refresh()
		hovered.emit(false))
	_refresh()


## `cost` is by mana index (red, blue, green, yellow). Pips list the larger cost first, and on a tie
## the higher gem id first.
func set_skill(skill_name: String, icon: Texture2D, cost: PackedInt32Array) -> void:
	_name.text = skill_name
	_icon.texture = icon
	var order: Array[int] = []
	for i: int in range(cost.size()):
		if cost[i] > 0:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if cost[a] != cost[b]:
			return cost[a] > cost[b]
		return a > b)
	_pip_colour = order
	var x: int = PIP_X
	for slot: int in range(_pips.size()):
		var pip: Control = _pips[slot]
		pip.visible = slot < order.size()
		if slot >= order.size():
			continue
		var i: int = order[slot]
		var gem_icon: TextureRect = pip.get_node("Gem")
		gem_icon.texture = Pal.gem_texture(Gem.from_mana_index(i))
		var value: Label = pip.get_node("Value")
		value.text = str(cost[i])
		var warn: ColorRect = pip.get_node("Warn")
		warn.size = Vector2(_digits_width(value.text) + 2, 11)
		pip.position = Vector2(x, PIP_Y)
		x += GEM_ADVANCE + _digits_width(str(cost[i])) + PIP_GAP
	_refresh()


## How much of each colour the seat lacks, by mana index. A pip whose colour lacks any shows its
## cost on the warning box. All zeros clears every warning.
func set_shortfall(missing: PackedInt32Array) -> void:
	_short = missing.duplicate()
	_refresh()


## True when the pip for mana index `i` shows the warning box.
func is_short(i: int) -> bool:
	var slot: int = _pip_colour.find(i)
	if slot < 0:
		return false
	var warn: Control = _pips[slot].get_node("Warn")
	return warn.visible


func _digits_width(s: String) -> int:
	return int(FONT_BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x)


func _refresh() -> void:
	if _icon == null:
		return
	var lit: bool = armed or (_over and not closed)
	var ink: Color = Pal.RULE if closed else (Pal.BRIGHT if lit else Pal.TEXT)
	_name.add_theme_color_override("font_color", ink)
	var dim: Color = DIM if closed else Color.WHITE
	_icon.modulate = dim
	for slot: int in range(_pips.size()):
		var pip: Control = _pips[slot]
		var short: bool = slot < _pip_colour.size() and _pip_colour[slot] < _short.size() and _short[_pip_colour[slot]] > 0
		var value: Label = pip.get_node("Value")
		value.add_theme_color_override("font_color", Pal.WARN_INK if short else ink)
		var warn: Control = pip.get_node("Warn")
		warn.visible = short
		var gem_icon: TextureRect = pip.get_node("Gem")
		gem_icon.modulate = dim
	if armed:
		add_theme_stylebox_override("normal", get_theme_stylebox("hover"))
	else:
		remove_theme_stylebox_override("normal")
	_cooldown_mark.visible = cooldown > 0
	if cooldown > 0:
		_cooldown_value.text = str(cooldown)
		_cooldown_value.add_theme_color_override("font_color", ink)
		var width: int = 13 + _digits_width(str(cooldown))
		_cooldown_mark.position = Vector2(COOLDOWN_RIGHT - width, 6)
