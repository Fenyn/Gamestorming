extends Control
## One seat's panel: portrait in its frame, name, HP, four mana rows, Guard and status chips.
## 204x108. `mirrored` puts the portrait on the right, as for the right-hand seat.
## Effects for a presenter's arrivals, timed by this panel's process at `fx_speed`:
## - `gain_mana`: the row's bar flashes and counts up, its number counts up, and `+N` rises off the bar
##   where the new fill ends (where the motes land), in the gem's light tone.
## - `take_hit`: Guard's share flashes the Guard mark and counts it down; HP's share flashes the
##   portrait frame, jolts the panel 2 px and drops the HP bar, leaving a pale band for a moment.
## - `pop_status`: a Guard, Ward, Riposte, Daze or Hex arriving: its mark shows with its count, rises
##   2 px in white, then settles with a ring; Daze and Hex, which land on the portrait, flash its frame.
## - `anchor_point` says where on screen a mote or a flying skull should land.
## The plain setters (`set_hp`, `set_mana_value`, `set_mana`) end an effect at once unless they repeat
## its end value.

const Pal = preload("res://scripts/ui/pal.gd")
const ManaBar = preload("res://scripts/ui/mana_bar.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")

const INFO_X: float = 84.0
const INFO_X_MIRRORED: float = 8.0
const SIDE_X: float = 6.0
const SIDE_X_MIRRORED: float = 126.0

## `anchor_point` targets.
const AT_MANA: StringName = &"mana"
const AT_HP: StringName = &"hp"
const AT_GUARD: StringName = &"guard"
const AT_PORTRAIT: StringName = &"portrait"

const COUNT_TIME: float = 0.18
const FLASH_TIME: float = 0.067
## The jolt's offsets, one per 1/30 s.
const JOLT: Array[int] = [2, -1, 1, 0]
const JOLT_SMALL: Array[int] = [1, 0, -1, 0]
const JOLT_STEP: float = 1.0 / 30.0
const FLOAT_LIFE: float = 0.6
const FLOAT_RISE: float = 3.0
const FLOAT_SIZE: int = 9
## A mark's pop: per 1/30 s step, how far it is lifted and its look (0 white, 1 ring bright, 2 ring lit,
## 3 plain).
const POP_LIFT: Array[int] = [2, 2, 1, 0]
const POP_STEP: float = 1.0 / 30.0
## Marks that land on the portrait.
const LANDS_ON_PORTRAIT: Array[StringName] = [&"daze", &"hex"]

## The mouse entered or left a status mark. `key` is &"guard", &"ward", &"riposte", &"daze" or &"hex".
signal chip_hovered(key: StringName, over: bool)

@export var mirrored: bool = false:
	set(v):
		mirrored = v
		_apply_layout()

@onready var _info: Control = $Info
@onready var _side: Control = $Side
@onready var _name: Label = $Info/Name
@onready var _portrait: TextureRect = $Side/Portrait
@onready var _hp_bar: ManaBar = $Info/HpRow/Bar
@onready var _hp_value: Label = $Info/HpRow/Value
@onready var _guard_row: Control = $Info/GuardRow
@onready var _guard_count: Label = $Info/GuardRow/Count
@onready var _rows: Array[Control] = [$Info/Mana0, $Info/Mana1, $Info/Mana2, $Info/Mana3]
@onready var _chip_ward: Control = $Side/Chips/Ward
@onready var _chip_riposte: Control = $Side/Chips/Riposte
@onready var _chip_daze: Control = $Side/Chips/Daze
@onready var _chip_hex: Control = $Side/Chips/Hex
@onready var _float_anchor: Control = $Info/HpRow/FloatAnchor
@onready var _guard_float_anchor: Control = $Info/GuardFloatAnchor
@onready var _banner: Label = $Info/Chip
@onready var _portrait_frame: Control = $Side/PortraitFrame
@onready var _fx: Control = $Fx

## Scales the effects' time, on this panel and its bars.
var fx_speed: float = 1.0:
	set(v):
		fx_speed = v
		for bar: ManaBar in _bars():
			bar.fx_speed = v

## Label -> [from, to, cap, age]: numbers counting.
var _counts: Dictionary = {}
## [text, colour, Vector2 start, age, gem]: one per row at most.
var _texts: Array[Array] = []
var _portrait_flash: float = 0.0
var _guard_flash: float = 0.0
var _jolt_age: float = -1.0
## 2 px for an HP hit, 1 px for a hit Guard took whole.
var _jolt_size: int = 2
## The Guard after a hit that counts it to 0 hides the mark only when the count ends.
var _guard_end: int = -1
## Mark key -> age of its pop.
var _pops: Dictionary = {}


func _ready() -> void:
	_apply_layout()
	_fx.draw.connect(_draw_fx)
	set_process(false)
	var chips: Dictionary = {&"guard": _guard_row, &"ward": _chip_ward, &"riposte": _chip_riposte, &"daze": _chip_daze, &"hex": _chip_hex}
	for key: Variant in chips.keys():
		var chip: Control = chips[key]
		var k: StringName = key
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_entered.connect(func() -> void: chip_hovered.emit(k, true))
		chip.mouse_exited.connect(func() -> void: chip_hovered.emit(k, false))


## Shows a seat from its `SeatData`. `caps` is the mana cap by mana index (red, blue, green,
## yellow), `order` the gem ids in the order the rows are listed.
func show_seat(data: SeatData, caps: PackedInt32Array, order: PackedInt32Array, title: String, portrait: Texture2D) -> void:
	set_identity(title, portrait)
	set_hp(data.hp, data.max_hp)
	set_guard(data.guard)
	var rows: Array[Vector3i] = []
	for gem: int in order:
		var i: int = Gem.mana_index(gem)
		rows.append(Vector3i(gem, data.mana[i], caps[i]))
	set_mana(rows)
	set_status(data.ward, data.riposte_turns, data.daze_turns, data.hex_turns)


func set_identity(title: String, portrait: Texture2D) -> void:
	_name.text = title
	_portrait.texture = portrait


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.set_fill(hp, max_hp)
	_hp_value.text = "%d/%d" % [hp, max_hp]


## The Guard mark shows only above 0.
func set_guard(guard: int) -> void:
	if _counts.has(_guard_count) and int(_counts[_guard_count][1]) == guard:
		return
	_counts.erase(_guard_count)
	_guard_end = -1
	_guard_row.visible = guard > 0
	_guard_count.text = str(guard)


## One entry per row, top to bottom: x is the gem id, y the mana held, z the cap.
func set_mana(rows: Array[Vector3i]) -> void:
	for i: int in range(_rows.size()):
		_rows[i].visible = i < rows.size()
		if i >= rows.size():
			continue
		var row: Vector3i = rows[i]
		var icon: TextureRect = _rows[i].get_node("Icon")
		icon.texture = Pal.gem_texture(row.x)
		var bar: ManaBar = _rows[i].get_node("Bar")
		bar.kind = row.x
		bar.set_fill(row.y, row.z)
		var value: Label = _rows[i].get_node("Value")
		if _heading(value, row.y, row.z):
			continue
		_counts.erase(value)
		value.text = "%d/%d" % [row.y, row.z]


## A chip shows while its count is above 0 (Ward while it is up).
func set_status(ward: bool, riposte_turns: int, daze_turns: int, hex_turns: int) -> void:
	_chip_ward.visible = ward
	_set_chip(_chip_riposte, riposte_turns)
	_set_chip(_chip_daze, daze_turns)
	_set_chip(_chip_hex, hex_turns)


## Sets one mana row by its gem id: the value and the bar. Another gem id changes nothing.
func set_mana_value(gem: int, have: int, cap: int) -> void:
	for row: Control in _rows:
		var bar: ManaBar = row.get_node("Bar")
		if bar.kind != gem:
			continue
		bar.set_fill(have, cap)
		var value: Label = row.get_node("Value")
		if _heading(value, have, cap):
			continue
		_counts.erase(value)
		value.text = "%d/%d" % [have, cap]


## One mana row's bar and number count from what they show to `have`. Another gem id changes nothing.
func count_to(gem: int, have: int, cap: int) -> void:
	var row: Control = _row_of(gem)
	if row == null:
		return
	var bar: ManaBar = row.get_node("Bar")
	bar.max_value = cap
	bar.count_to(have)
	var value: Label = row.get_node("Value")
	_counts[value] = [_shown_number(value), have, cap, 0.0]
	_run()


## Mana arriving: the row's bar flashes and counts up to `have`, and `+gained` rises from the row's end.
func gain_mana(gem: int, have: int, cap: int, gained: int) -> void:
	var row: Control = _row_of(gem)
	if row == null:
		return
	var bar: ManaBar = row.get_node("Bar")
	bar.pulse()
	count_to(gem, have, cap)
	if gained > 0:
		var tones: Array[Color] = Pal.bar_tones(gem)
		var text: String = "+%d" % gained
		var text_w: float = FONT_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE).x
		var x: float = minf(float(bar.fill_end(have)) + 3.0, bar.size.x - text_w)
		var keep: Array[Array] = []
		for t: Array in _texts:
			if int(t[4]) != gem:
				keep.append(t)
		keep.append([text, tones[0], _fx_point(bar) + Vector2(x, 7.0), 0.0, gem])
		_texts = keep
	_run()


## A hit landing: `guard_lost` comes off the Guard mark first, then `hp_lost` off HP.
func take_hit(hp: int, max_hp: int, guard: int, hp_lost: int, guard_lost: int) -> void:
	if guard_lost > 0:
		_guard_flash = FLASH_TIME * 1.5
		_counts[_guard_count] = [int(_guard_count.text) if _guard_count.text.is_valid_int() else guard + guard_lost, guard, -1, 0.0]
		_guard_end = guard
		_guard_row.visible = true
		_jolt_size = 1
		_jolt_age = 0.0
	else:
		set_guard(guard)
	if hp_lost > 0:
		_portrait_flash = FLASH_TIME
		_jolt_size = 2
		_jolt_age = 0.0
		_hp_bar.max_value = max_hp
		_hp_bar.drop_to(hp)
	else:
		_hp_bar.set_fill(hp, max_hp)
	_hp_value.text = "%d/%d" % [hp, max_hp]
	_run()


## A mark arriving: &"guard" (`count` the new Guard), &"ward", &"riposte", &"daze" or &"hex" (`count` its
## turns). It shows at once with its count and pops; Daze and Hex also flash the portrait frame.
func pop_status(key: StringName, count: int) -> void:
	var icon: Control = _status_icon(key)
	if icon == null:
		return
	match key:
		&"guard":
			set_guard(count)
			_guard_row.visible = count > 0
		&"ward":
			_chip_ward.visible = true
		&"riposte":
			_set_chip(_chip_riposte, count)
		&"daze":
			_set_chip(_chip_daze, count)
		&"hex":
			_set_chip(_chip_hex, count)
	if LANDS_ON_PORTRAIT.has(key):
		_portrait_flash = FLASH_TIME
	_pops[key] = 0.0
	icon.self_modulate.a = 0.0
	_run()


## The text `label` (a number on this panel) shows once its count ends.
func end_text(label: Label) -> String:
	if not _counts.has(label):
		return label.text
	var c: Array = _counts[label]
	return str(int(c[1])) if int(c[2]) < 0 else "%d/%d" % [int(c[1]), int(c[2])]


## Where a mote or a flyer should land, in screen pixels: a mana row's bar at the end of its fill
## (`colour` its gem id), the HP bar's middle, the Guard mark's middle, or the portrait's middle.
func anchor_point(what: StringName, colour: int = 0) -> Vector2:
	match what:
		AT_MANA:
			var row: Control = _row_of(colour)
			if row != null:
				var bar: ManaBar = row.get_node("Bar")
				var fill: int = int((bar.size.x - 2.0) * clampf(float(bar.target()) / float(maxi(bar.max_value, 1)), 0.0, 1.0))
				return bar.global_position + Vector2(1.0 + fill, 2.0)
		AT_HP:
			return _hp_bar.global_position + Vector2(_hp_bar.size.x * 0.5, 2.0)
		AT_GUARD:
			return _guard_row.global_position + Vector2(8.0, 8.0)
		AT_PORTRAIT:
			return _portrait.global_position + _portrait.size * 0.5
	return global_position + size * 0.5


## Ends every effect at once and shows the values they were heading for.
func clear_fx() -> void:
	for label: Variant in _counts.keys():
		var l: Label = label
		var c: Array = _counts[label]
		_set_count_text(l, int(c[1]), int(c[2]))
	_counts.clear()
	if _guard_end >= 0:
		_guard_row.visible = _guard_end > 0
	_guard_end = -1
	_texts.clear()
	_portrait_flash = 0.0
	_guard_flash = 0.0
	_jolt_age = -1.0
	_end_pops()
	_apply_layout()
	for bar: ManaBar in _bars():
		bar.finish_fx()
	set_process(false)
	_fx.queue_redraw()


## True when no effect runs on the panel or its bars.
func fx_idle() -> bool:
	if not _counts.is_empty() or not _texts.is_empty() or _portrait_flash > 0.0 or _guard_flash > 0.0 or _jolt_age >= 0.0 or not _pops.is_empty():
		return false
	for bar: ManaBar in _bars():
		if not bar.fx_idle():
			return false
	return true


## Swaps the portrait picture and leaves the name alone.
func set_portrait(portrait: Texture2D) -> void:
	_portrait.texture = portrait


## Where floating numbers start: just above the middle of the HP bar, clear of the HP value. They rise from here.
func float_anchor() -> Control:
	return _float_anchor


## Where Guard's numbers start: just left of the Guard mark. Outside the Guard mark's own row, so a
## number still shows after the mark hides at 0.
func guard_float_anchor() -> Control:
	return _guard_float_anchor


## A short word chip beside the name, at `alpha`. `hide_chip` removes it.
func show_chip(text: String, alpha: float, lift: int = 0) -> void:
	_banner.text = text
	_banner.size = Vector2.ZERO
	_banner.position = Vector2(_name.get_minimum_size().x + 6.0, 5.0 - lift)
	_banner.modulate.a = alpha
	_banner.visible = true


func hide_chip() -> void:
	_banner.visible = false


func chip_shown() -> String:
	return _banner.text if _banner.visible else ""


## The seat to move shows its name bright; the other seat shows it in the text colour.
func set_active(active: bool) -> void:
	_name.add_theme_color_override("font_color", Pal.BRIGHT if active else Pal.TEXT)


func _set_chip(chip: Control, turns: int) -> void:
	chip.visible = turns > 0
	var count: Label = chip.get_node("Count")
	count.text = str(turns)


func _apply_layout() -> void:
	if _info == null:
		return
	var jolt: float = 0.0
	if _jolt_age >= 0.0:
		var steps: Array[int] = JOLT if _jolt_size >= 2 else JOLT_SMALL
		jolt = float(steps[mini(int(_jolt_age / JOLT_STEP), steps.size() - 1)])
	_info.position.x = (INFO_X_MIRRORED if mirrored else INFO_X) + jolt
	_side.position.x = (SIDE_X_MIRRORED if mirrored else SIDE_X) + jolt


# --- effects -------------------------------------------------------------------------------------

func _bars() -> Array[ManaBar]:
	var out: Array[ManaBar] = []
	if _hp_bar == null:
		return out
	out.append(_hp_bar)
	for row: Control in _rows:
		var bar: ManaBar = row.get_node("Bar")
		out.append(bar)
	return out


func _row_of(gem: int) -> Control:
	for row: Control in _rows:
		var bar: ManaBar = row.get_node("Bar")
		if bar.kind == gem and row.visible:
			return row
	return null


## True when `label` is counting toward exactly `have` of `cap`.
func _heading(label: Label, have: int, cap: int) -> bool:
	if not _counts.has(label):
		return false
	var c: Array = _counts[label]
	return int(c[1]) == have and int(c[2]) == cap


## The icon a status key pops: the Guard mark's shield or a chip's icon.
func _status_icon(key: StringName) -> Control:
	match key:
		&"guard":
			return _guard_row.get_node("Icon")
		&"ward":
			return _chip_ward.get_node("Icon")
		&"riposte":
			return _chip_riposte.get_node("Icon")
		&"daze":
			return _chip_daze.get_node("Icon")
		&"hex":
			return _chip_hex.get_node("Icon")
	return null


func _end_pops() -> void:
	for key: Variant in _pops.keys():
		var icon: Control = _status_icon(StringName(key))
		icon.self_modulate.a = 1.0
	_pops.clear()


## The number a "have/cap" or plain number label shows now.
func _shown_number(label: Label) -> int:
	var head: String = label.text.get_slice("/", 0)
	return int(head) if head.is_valid_int() else 0


func _set_count_text(label: Label, n: int, cap: int) -> void:
	label.text = str(n) if cap < 0 else "%d/%d" % [n, cap]


## A control's top-left in the Fx node's pixels.
func _fx_point(c: Control) -> Vector2:
	return c.global_position - _fx.global_position


func _run() -> void:
	set_process(true)
	_fx.queue_redraw()


func _process(delta: float) -> void:
	var step: float = delta * fx_speed
	for key: Variant in _counts.keys():
		var label: Label = key
		var c: Array = _counts[key]
		var age: float = float(c[3]) + step
		var from: int = c[0]
		var to: int = c[1]
		var share: float = clampf(age / COUNT_TIME, 0.0, 1.0)
		_set_count_text(label, from + int(floorf(float(to - from) * share)), int(c[2]))
		if share >= 1.0:
			_counts.erase(key)
			if label == _guard_count and _guard_end >= 0:
				_guard_row.visible = _guard_end > 0
				_guard_end = -1
		else:
			c[3] = age
	var keep: Array[Array] = []
	for t: Array in _texts:
		var age: float = float(t[3]) + step
		if age < FLOAT_LIFE:
			keep.append([t[0], t[1], t[2], age, t[4]])
	_texts = keep
	_portrait_flash = maxf(_portrait_flash - step, 0.0)
	_guard_flash = maxf(_guard_flash - step, 0.0)
	if _jolt_age >= 0.0:
		_jolt_age += step
		if _jolt_age >= JOLT_STEP * JOLT.size():
			_jolt_age = -1.0
		_apply_layout()
	for key: Variant in _pops.keys():
		var age: float = float(_pops[key]) + step
		if age >= POP_STEP * POP_LIFT.size():
			_pops.erase(key)
			var icon: Control = _status_icon(StringName(key))
			icon.self_modulate.a = 1.0
		else:
			_pops[key] = age
	_fx.queue_redraw()
	if _counts.is_empty() and _texts.is_empty() and _portrait_flash <= 0.0 and _guard_flash <= 0.0 and _jolt_age < 0.0 and _pops.is_empty():
		set_process(false)


func _draw_fx() -> void:
	if _portrait_flash > 0.0:
		var r: Rect2 = Rect2(_fx_point(_portrait_frame), _portrait_frame.size)
		_outline(r, Pal.BRIGHT, 2)
	if _guard_flash > 0.0 and _guard_row.visible:
		var icon: Control = _guard_row.get_node("Icon")
		_outline(Rect2(_fx_point(icon) - Vector2(1, 1), icon.size + Vector2(2, 2)), Pal.BRIGHT, 1)
	for key: Variant in _pops.keys():
		_draw_pop(_status_icon(StringName(key)), float(_pops[key]))
	for t: Array in _texts:
		var text: String = t[0]
		var colour: Color = t[1]
		var start: Vector2 = t[2]
		var age: float = t[3]
		var at: Vector2 = (start - Vector2(0, floorf(minf(age / (FLOAT_LIFE * 0.5), 1.0) * FLOAT_RISE))).floor()
		var c: Color = colour if age < FLOAT_LIFE * 0.7 else Color(colour, 0.5)
		_fx.draw_string_outline(FONT_BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE, 2, Pal.INK)
		_fx.draw_string(FONT_BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE, c)


## A popping mark, drawn here in place of its icon (hidden meanwhile): lifted and white, then lifted with a
## bright ring, then a pixel lower with a lit ring, then home.
func _draw_pop(icon: Control, age: float) -> void:
	var rect: TextureRect = icon as TextureRect
	if rect == null or rect.texture == null or not rect.is_visible_in_tree():
		return
	var step: int = mini(int(age / POP_STEP), POP_LIFT.size() - 1)
	var at: Vector2 = _fx_point(rect) - Vector2(0, POP_LIFT[step])
	var box: Rect2 = Rect2(at, rect.size)
	_fx.draw_texture_rect(rect.texture, box, false)
	if step == 0:
		_fx.draw_texture_rect(BoardView.silhouette(rect.texture), box, false)
	elif step == 1:
		_outline(box.grow(1), Pal.BRIGHT, 1)
	elif step == 2:
		_outline(box.grow(1), Pal.RULE_LIT, 1)


func _outline(r: Rect2, colour: Color, w: int) -> void:
	_fx.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, w), colour)
	_fx.draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), colour)
	_fx.draw_rect(Rect2(r.position.x, r.position.y, w, r.size.y), colour)
	_fx.draw_rect(Rect2(r.end.x - w, r.position.y, w, r.size.y), colour)
