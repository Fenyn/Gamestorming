extends Control
## A flat bar: ink border, panel track, four 1 px rows of the kind's tones. Kind 0 is HP, 1 to 4 are
## the mana gem ids (`Gem.RED` to `Gem.YELLOW`).
## Three short effects, timed by this bar's own process at `fx_speed`:
## - `pulse()`: the fill, up to the value a count is heading for, shows the bright colour for
##   `PULSE_TIME`; the count steps on underneath.
## - `count_to(value)`: the fill steps to `value` a whole point at a time over `COUNT_TIME`.
## - `drop_to(value)`: the fill falls to `value` at once; the part lost stays as a pale band for `GHOST_HOLD`,
##   then shrinks away in `GHOST_STEPS` steps.
## `set_fill` stops them all, unless it only repeats the value an effect is heading for.

const Pal = preload("res://scripts/ui/pal.gd")

const PULSE_TIME: float = 0.05
const COUNT_TIME: float = 0.18
const GHOST_HOLD: float = 0.3
const GHOST_DRAIN: float = 0.15
const GHOST_STEPS: int = 3

@export_enum("hp", "red", "blue", "green", "yellow") var kind: int = 0:
	set(v):
		kind = v
		queue_redraw()
@export var value: int = 0:
	set(v):
		value = v
		queue_redraw()
@export var max_value: int = 1:
	set(v):
		max_value = v
		queue_redraw()
## Scales the effects' time: 2 runs them twice as fast.
var fx_speed: float = 1.0

var _pulse_left: float = 0.0
var _count_from: int = 0
var _count_to: int = 0
var _count_age: float = -1.0
var _ghost_from: int = 0
var _ghost_age: float = -1.0


func _ready() -> void:
	set_process(false)


func set_fill(have: int, cap: int) -> void:
	max_value = cap
	if not fx_idle() and have == target():
		return
	_stop()
	value = have


## The value the bar shows once its effects end.
func target() -> int:
	return _count_to if _count_age >= 0.0 else value


func pulse() -> void:
	_pulse_left = PULSE_TIME
	_run()


func count_to(goal: int) -> void:
	_ghost_age = -1.0
	_count_from = value
	_count_to = goal
	_count_age = 0.0
	if goal == value:
		_count_age = -1.0
	_run()


func drop_to(goal: int) -> void:
	_count_age = -1.0
	if goal < value:
		_ghost_from = value
		_ghost_age = 0.0
	value = goal
	_run()


## Ends every effect at once, showing the value they were heading for.
func finish_fx() -> void:
	var goal: int = target()
	_stop()
	value = goal


## True when no effect runs.
func fx_idle() -> bool:
	return _pulse_left <= 0.0 and _count_age < 0.0 and _ghost_age < 0.0


func _run() -> void:
	set_process(true)
	queue_redraw()


func _stop() -> void:
	_pulse_left = 0.0
	_count_age = -1.0
	_ghost_age = -1.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	var step: float = delta * fx_speed
	if _pulse_left > 0.0:
		_pulse_left -= step
	if _count_age >= 0.0:
		_count_age += step
		var share: float = clampf(_count_age / COUNT_TIME, 0.0, 1.0)
		value = _count_from + int(floorf(float(_count_to - _count_from) * share))
		if share >= 1.0:
			value = _count_to
			_count_age = -1.0
	if _ghost_age >= 0.0:
		_ghost_age += step
		if _ghost_age >= GHOST_HOLD + GHOST_DRAIN:
			_ghost_age = -1.0
	queue_redraw()
	if fx_idle():
		set_process(false)


## The pixel where a value's fill ends, from the bar's left edge.
func fill_end(v: int) -> int:
	return 1 + _fill_of(v, int(size.x))


func _fill_of(v: int, length: int) -> int:
	if max_value <= 0:
		return 0
	return int((length - 2) * clampf(float(v) / float(max_value), 0.0, 1.0))


func _draw() -> void:
	var length: int = int(size.x)
	draw_rect(Rect2(0, 0, length, 6), Pal.INK)
	draw_rect(Rect2(1, 1, length - 2, 4), Pal.PANEL)
	if max_value <= 0:
		return
	var filled: int = _fill_of(value, length)
	var tones: Array[Color] = Pal.bar_tones(kind)
	if _ghost_age >= 0.0:
		var top: int = _fill_of(_ghost_from, length)
		if _ghost_age > GHOST_HOLD:
			var drained: float = clampf((_ghost_age - GHOST_HOLD) / GHOST_DRAIN, 0.0, 1.0)
			var steps: int = mini(int(drained * GHOST_STEPS) + 1, GHOST_STEPS)
			top = filled + int(float(top - filled) * float(GHOST_STEPS - steps) / float(GHOST_STEPS))
		if top > filled:
			draw_rect(Rect2(1 + filled, 1, top - filled, 4), tones[0])
	if _pulse_left > 0.0:
		var lit: int = maxi(filled, _fill_of(target(), length))
		if lit > 0:
			draw_rect(Rect2(1, 1, lit, 4), Pal.BRIGHT)
		return
	if filled <= 0:
		return
	for row: int in range(4):
		draw_rect(Rect2(1, 1 + row, filled, 1), tones[row])
