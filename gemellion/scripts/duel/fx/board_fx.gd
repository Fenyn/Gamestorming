extends RefCounted
## One board's drawn effects, in board-view pixels, painted by the board view (`BoardView.painter`)
## over its cells. Two kinds:
## - particles (shards, dust, debris): 1 or 2 px squares at whole-pixel positions that move on the
##   presenter's clock from their birth: position = start + speed * age + gravity * age^2 / 2. Each
##   shows once the clock has moved past its birth (so nothing shows during a hit-stop), in its first
##   colour, then its fade colour for the last part of its life, then is gone. A spark (one given a
##   `lead` colour) is white for its first frame, then shows its leading pixel (the one it moves
##   toward) in `lead` and a 2 px tail behind it in its fade colour.
## - shapes the current beat sets for one frame (`begin_frame` drops them): filled rectangles,
##   rectangle outlines, text, and the frame ring.
## At most `MAX_PARTICLES` live at once; an emission past that is dropped.

const Pal = preload("res://scripts/ui/pal.gd")
const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")

const MAX_PARTICLES: int = 192
## A particle shows its fade colour from this share of its life on.
const FADE_FROM: float = 0.6
## A spark is white for this long after its birth.
const SPARK_WHITE: float = 1.0 / 60.0
const NO_LEAD: Color = Color(0, 0, 0, 0)

## The presenter's clock, in seconds of play.
var clock: float = 0.0
## The most particles alive at once since the last `clear`.
var peak: int = 0

var _born: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _x: PackedFloat32Array = PackedFloat32Array()
var _y: PackedFloat32Array = PackedFloat32Array()
var _vx: PackedFloat32Array = PackedFloat32Array()
var _vy: PackedFloat32Array = PackedFloat32Array()
var _g: PackedFloat32Array = PackedFloat32Array()
var _size: PackedInt32Array = PackedInt32Array()
var _c0: PackedColorArray = PackedColorArray()
var _c1: PackedColorArray = PackedColorArray()
var _lead: PackedColorArray = PackedColorArray()

## [Rect2i, Color]
var _rects: Array[Array] = []
## [Rect2i, Color, width]
var _rings: Array[Array] = []
## [String, Vector2i baseline, font size, Color]
var _texts: Array[Array] = []


## Drops the one-frame shapes and moves the clock.
func begin_frame(now: float) -> void:
	clock = now
	_rects.clear()
	_rings.clear()
	_texts.clear()


func clear() -> void:
	_born.clear()
	_life.clear()
	_x.clear()
	_y.clear()
	_vx.clear()
	_vy.clear()
	_g.clear()
	_size.clear()
	_c0.clear()
	_c1.clear()
	_lead.clear()
	_rects.clear()
	_rings.clear()
	_texts.clear()
	peak = 0


## Adds a particle born at `born` (clock seconds); with a `lead` colour it is a spark. False when
## `MAX_PARTICLES` are alive then.
func emit(born: float, at: Vector2, speed: Vector2, gravity: float, life: float, size: int, colour: Color, fade: Color, lead: Color = NO_LEAD) -> bool:
	_purge(born)
	if _born.size() >= MAX_PARTICLES:
		return false
	_born.append(born)
	_life.append(life)
	_x.append(at.x)
	_y.append(at.y)
	_vx.append(speed.x)
	_vy.append(speed.y)
	_g.append(gravity)
	_size.append(size)
	_c0.append(colour)
	_c1.append(fade)
	_lead.append(lead)
	peak = maxi(peak, _alive_at(born))
	return true


func add_rect(r: Rect2i, colour: Color) -> void:
	_rects.append([r, colour])


func add_ring(r: Rect2i, colour: Color, width: int = 1) -> void:
	_rings.append([r, colour, width])


## Text with its left end at `at.x` and its baseline at `at.y`, with a 1 px ink outline.
func add_text(text: String, at: Vector2i, font_size: int, colour: Color) -> void:
	_texts.append([text, at, font_size, colour])


## Particles alive at the clock.
func live() -> int:
	return _alive_at(clock)


## True when nothing is alive and no shape is set.
func is_idle() -> bool:
	return live() == 0 and _rects.is_empty() and _rings.is_empty() and _texts.is_empty()


## Width of `text` at `font_size`, for placing it.
static func text_width(text: String, font_size: int) -> int:
	return int(FONT_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


func draw(canvas: CanvasItem) -> void:
	for i: int in range(_born.size()):
		var age: float = clock - _born[i]
		if age <= 0.0 or age >= _life[i]:
			continue
		var px: float = _x[i] + _vx[i] * age
		var py: float = _y[i] + _vy[i] * age + 0.5 * _g[i] * age * age
		var c: Color = _c0[i] if age < _life[i] * FADE_FROM else _c1[i]
		var at: Vector2 = Vector2(floorf(px), floorf(py))
		var side: int = _size[i]
		if _lead[i].a <= 0.0:
			canvas.draw_rect(Rect2(at, Vector2(side, side)), c)
			continue
		var dir: Vector2 = Vector2(_vx[i], _vy[i] + _g[i] * age)
		var step: Vector2 = Vector2(signf(dir.x) if absf(dir.x) * 2.0 >= absf(dir.y) else 0.0, signf(dir.y) if absf(dir.y) * 2.0 >= absf(dir.x) else 0.0)
		if age < SPARK_WHITE:
			canvas.draw_rect(Rect2(at, Vector2(side, side)), Pal.BRIGHT)
			continue
		var back: Vector2 = at + Vector2(float(side - 1) if step.x < 0.0 else 0.0, float(side - 1) if step.y < 0.0 else 0.0)
		for k: int in [2, 1]:
			canvas.draw_rect(Rect2(back - step * float(k), Vector2(1, 1)), _c1[i])
		canvas.draw_rect(Rect2(at, Vector2(side, side)), c)
		if age < _life[i] * FADE_FROM:
			var front: Vector2 = at + Vector2(maxf(step.x, 0.0) * float(side - 1), maxf(step.y, 0.0) * float(side - 1))
			canvas.draw_rect(Rect2(front, Vector2(1, 1)), _lead[i])
	for r: Array in _rects:
		var rect: Rect2i = r[0]
		var colour: Color = r[1]
		canvas.draw_rect(Rect2(rect), colour)
	for r: Array in _rings:
		var rect: Rect2i = r[0]
		var colour: Color = r[1]
		var w: int = r[2]
		_ring(canvas, rect, colour, w)
	for t: Array in _texts:
		var text: String = t[0]
		var at: Vector2i = t[1]
		var font_size: int = t[2]
		var colour: Color = t[3]
		canvas.draw_string_outline(FONT_BOLD, Vector2(at), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, Pal.INK)
		canvas.draw_string(FONT_BOLD, Vector2(at), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


static func _ring(canvas: CanvasItem, r: Rect2i, colour: Color, w: int) -> void:
	canvas.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, w), colour)
	canvas.draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), colour)
	canvas.draw_rect(Rect2(r.position.x, r.position.y + w, w, r.size.y - 2 * w), colour)
	canvas.draw_rect(Rect2(r.end.x - w, r.position.y + w, w, r.size.y - 2 * w), colour)


func _alive_at(t: float) -> int:
	var n: int = 0
	for i: int in range(_born.size()):
		if _born[i] <= t and t < _born[i] + _life[i]:
			n += 1
	return n


## Forgets particles whose life ended by `t`.
func _purge(t: float) -> void:
	var i: int = _born.size() - 1
	while i >= 0:
		if _born[i] + _life[i] <= t:
			_born.remove_at(i)
			_life.remove_at(i)
			_x.remove_at(i)
			_y.remove_at(i)
			_vx.remove_at(i)
			_vy.remove_at(i)
			_g.remove_at(i)
			_size.remove_at(i)
			_c0.remove_at(i)
			_c1.remove_at(i)
		i -= 1
