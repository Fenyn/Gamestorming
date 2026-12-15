extends Control
## Effects that cross from a board to a seat panel, drawn above both, in this control's pixels (place
## it at the screen's origin, over the boards and the seat panels). The presenter fills it and moves
## its clock:
## - motes: a 3 px head in a gem's middle tone whose leading pixel is its light tone (white on the first
##   frame), with a solid tail back to where the head was `TAIL_TIME` ago (at most `TAIL_MAX` px): 2 px
##   in the middle tone near the head, 1 px in the dark tone further back. They fly on an eased arc from
##   a cell to a seat's mana row. A fizzling mote (mana lost to the cap) goes four fifths of the way in
##   the dark tone and dies.
## - flyers: a gem sprite at its native size flying the same kind of arc (skulls to a portrait).
## - slashes: one frame's Strike line across a portrait, set by the beat each frame.
## Everything snaps to whole pixels.

const Pal = preload("res://scripts/ui/pal.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")

## How high the arc rises over the higher end, in pixels.
const ARC_RISE: float = 28.0
const TAIL_TIME: float = 2.0 / 60.0
const TAIL_MAX: int = 8
## A mote's leading pixel is white this long after it sets off.
const FIRST_FRAME: float = 1.0 / 60.0
const FIZZLE_AT: float = 0.8


class Mote:
	var from: Vector2 = Vector2.ZERO
	var to: Vector2 = Vector2.ZERO
	var born: float = 0.0
	var flight: float = 0.3
	var tones: Array[Color] = []
	var fizzle: bool = false


class Flyer:
	var tex: Texture2D = null
	var from: Vector2 = Vector2.ZERO
	var to: Vector2 = Vector2.ZERO
	var born: float = 0.0
	var flight: float = 0.3
	## A 1 px white outline round the sprite, for a dark icon over the sky.
	var outlined: bool = false


var clock: float = 0.0

var _motes: Array[Mote] = []
var _flyers: Array[Flyer] = []
## [Vector2i centre, int step]
var _slashes: Array[Array] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A point in screen (canvas) pixels in this control's pixels.
func local_of(screen_point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * screen_point


func begin_frame(now: float) -> void:
	clock = now
	_slashes.clear()
	queue_redraw()


func clear() -> void:
	_motes.clear()
	_flyers.clear()
	_slashes.clear()
	queue_redraw()


## `from` and `to` in this control's pixels.
func add_mote(from: Vector2, to: Vector2, born: float, flight: float, tones: Array[Color], fizzle: bool) -> void:
	var m: Mote = Mote.new()
	m.from = from
	m.to = to
	m.born = born
	m.flight = flight
	m.tones = tones
	m.fizzle = fizzle
	_motes.append(m)


func add_flyer(tex: Texture2D, from: Vector2, to: Vector2, born: float, flight: float, outlined: bool = false) -> void:
	var f: Flyer = Flyer.new()
	f.tex = tex
	f.from = from
	f.to = to
	f.born = born
	f.flight = flight
	f.outlined = outlined
	_flyers.append(f)


## A Strike's slash across the portrait centred on `centre`, at step 0 (starting) to 3 (fading).
func add_slash(centre: Vector2, step: int) -> void:
	_slashes.append([Vector2i(centre.round()), step])


## Motes and flyers still in the air at the clock.
func live() -> int:
	var n: int = 0
	for m: Mote in _motes:
		if clock < m.born + m.flight:
			n += 1
	for f: Flyer in _flyers:
		if clock < f.born + f.flight:
			n += 1
	return n


func is_idle() -> bool:
	return live() == 0 and _slashes.is_empty()


## Where every mote is headed, in this control's pixels, for checks.
func mote_targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Mote in _motes:
		out.append(m.to)
	return out


func mote_count() -> int:
	return _motes.size()


## Every flyer's [from, to], in this control's pixels, for checks.
func flyer_routes() -> Array[Array]:
	var out: Array[Array] = []
	for f: Flyer in _flyers:
		out.append([f.from, f.to])
	return out


## The point `u` (0 to 1) along the arc from `a` to `b`: a quadratic curve whose middle point sits a
## quarter of the way across and `ARC_RISE` above the higher end.
static func arc_point(a: Vector2, b: Vector2, u: float) -> Vector2:
	var ctrl: Vector2 = Vector2(lerpf(a.x, b.x, 0.25), minf(a.y, b.y) - ARC_RISE)
	var v: float = 1.0 - u
	return a * v * v + ctrl * 2.0 * v * u + b * u * u


func _draw() -> void:
	for m: Mote in _motes:
		_draw_mote(m)
	for f: Flyer in _flyers:
		var age: float = clock - f.born
		if age <= 0.0 or age >= f.flight:
			continue
		var p: Vector2 = arc_point(f.from, f.to, smoothstep(0.0, 1.0, age / f.flight))
		var half: Vector2 = f.tex.get_size() * 0.5
		var at: Vector2 = (p - half).floor()
		if f.outlined:
			var white: Texture2D = BoardView.silhouette(f.tex)
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_texture(white, at + d)
		draw_texture(f.tex, at)
	for s: Array in _slashes:
		_draw_slash(s[0], s[1])


func _draw_mote(m: Mote) -> void:
	var age: float = clock - m.born
	if age <= 0.0 or age >= m.flight:
		return
	var share: float = age / m.flight
	var u: float = smoothstep(0.0, 1.0, share)
	var light: Color = m.tones[0]
	var dark: Color = m.tones[m.tones.size() - 1]
	if m.fizzle:
		if u > FIZZLE_AT:
			var p: Vector2 = arc_point(m.from, m.to, FIZZLE_AT).floor()
			if share < 0.9:
				draw_rect(Rect2(p, Vector2(1, 1)), dark)
			return
		draw_rect(Rect2(arc_point(m.from, m.to, u).floor(), Vector2(2, 2)), dark)
		return
	var mid: Color = m.tones[mini(1, m.tones.size() - 1)]
	var head: Vector2 = arc_point(m.from, m.to, u).floor()
	var was: Vector2 = arc_point(m.from, m.to, smoothstep(0.0, 1.0, maxf(share - TAIL_TIME / m.flight, 0.0))).floor()
	var back: Vector2 = was - head
	var length: int = mini(int(back.length()), TAIL_MAX)
	var dir: Vector2 = back.normalized() if length > 0 else Vector2.ZERO
	for i: int in range(length, 0, -1):
		var p: Vector2 = (head + dir * float(i)).floor()
		if i * 2 <= length:
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), mid)
		else:
			draw_rect(Rect2(p, Vector2(1, 1)), dark)
	draw_rect(Rect2(head - Vector2(1, 1), Vector2(3, 3)), mid)
	var ahead: Vector2 = -dir
	var lead: Vector2 = head + Vector2(signf(ahead.x) if absf(ahead.x) * 2.0 >= absf(ahead.y) else 0.0, signf(ahead.y) if absf(ahead.y) * 2.0 >= absf(ahead.x) else 0.0)
	draw_rect(Rect2(lead, Vector2(1, 1)), Pal.BRIGHT if age < FIRST_FRAME else light)


## A bright diagonal line, 2 px thick, top-left to bottom-right through the centre; it grows over steps
## 0 to 2 and is the lit rule at step 3.
func _draw_slash(c: Vector2i, step: int) -> void:
	var reach: int = 20
	var grown: int = [7, 14, 20, 20][clampi(step, 0, 3)]
	var colour: Color = Pal.BRIGHT if step < 3 else Pal.RULE_LIT
	for d: int in range(-reach, -reach + 2 * grown + 1):
		draw_rect(Rect2(c.x + d, c.y + d, 2, 1), colour)
