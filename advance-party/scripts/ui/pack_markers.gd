## A marker for each dropped pack with its distance. A pack in view gets its marker a fixed gap
## above its top on screen, or below it when there is no room above, and none at all within reach,
## where the look prompt names it. A pack off screen or behind the camera gets its marker on the
## screen edge, on the side the pack lies, with an arrow pointing out. A marker never sits on the
## HUD parts the HUD names in set_keep_out: one that would moves past them.
extends Control

const UiText = preload("res://scripts/ui/ui_text.gd")
## Pixel sizes of the drawing: the diamond's outline, where the edge arrow starts and ends past the
## diamond, and the space between the diamond and the distance text.
const OUTLINE: float = 3.0
const ARROW_FROM: float = 6.0
const ARROW_TO: float = 24.0
const LABEL_GAP: float = 8.0

## dropped_pack.tscn: the beacon on the mast tops out 1.31 m above the pack's base, and the case's
## collider is 0.62 x 0.36 m; 0.36 m either side covers it at any turn.
@export var pack_top: float = 1.31
@export var pack_half_width: float = 0.36
## Within this many metres of the camera a pack in view has no marker. It matches the InteractRay
## in player.tscn, the range at which the look prompt names the pack.
@export var reach: float = 4.0
## Presentation choices: the edge inset, the diamond's size, the gap between a marker and the pack
## on screen, and the gap between a marker's drawing and the HUD parts it must not cover.
@export var margin: float = 56.0
@export var radius: float = 13.0
@export var gap: float = 10.0
@export var keep_gap: float = 6.0

## {position: Vector2, text: String, edge: bool, dir: Vector2, label_above: bool, hidden: false}
## per pack shown, as last drawn.
var _marks: Array[Dictionary] = []
## Rects in this control's coordinates that markers stay clear of.
var _keep_out: Array[Rect2] = []


## `rects` are global rects of HUD parts the markers must not cover.
func set_keep_out(rects: Array) -> void:
	var origin: Vector2 = get_global_rect().position
	var local: Array[Rect2] = []
	for r: Variant in rects:
		var rr: Rect2 = r
		local.append(Rect2(rr.position - origin, rr.size))
	_keep_out = local


func refresh(sim: Sim) -> void:
	var marks: Array[Dictionary] = []
	var cam: Camera3D = get_viewport().get_camera_3d()
	if sim != null and cam != null:
		for p: Dictionary in sim.dropped_packs():
			var pos: Variant = p.get("position")
			if not pos is Array or (pos as Array).size() < 3:
				continue
			var a: Array = pos
			var m: Dictionary = place(cam, Vector3(float(a[0]), float(a[1]), float(a[2])))
			if not bool(m["hidden"]):
				marks.append(m)
	if marks != _marks:
		_marks = marks
		queue_redraw()


func marks() -> Array[Dictionary]:
	return _marks


## Where the marker for a pack whose base is at `world` goes on this control, and its distance
## text. `hidden` is true when the pack is in view and within reach, or when no spot clear of it is
## left on screen.
func place(cam: Camera3D, world: Vector3) -> Dictionary:
	var text: String = UiText.METRES % roundi(cam.global_position.distance_to(world))
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var inner: Rect2 = rect.grow(-margin)
	var box: Rect2 = pack_box(cam, world)
	var in_view: bool = box.has_area() and box.intersects(rect)
	if _hides_in_reach() and _nearest(cam, world) <= reach and (in_view or _corner_seen(cam, world, rect)):
		return _mark(Vector2.ZERO, text, false, Vector2.ZERO, false, true)
	if in_view:
		var half: float = radius + OUTLINE
		var x: float = clampf(box.get_center().x, inner.position.x, inner.end.x)
		for above: bool in [true, false]:
			var y: float = box.position.y - gap - half if above else box.end.y + gap + half
			if y < inner.position.y or y > inner.end.y:
				continue
			var m: Dictionary = _cleared(_mark(Vector2(x, y).round(), text, false, Vector2.ZERO, above, false))
			var drawn: Rect2 = mark_rect(m)
			if not drawn.intersects(box) and rect.encloses(drawn):
				return m
		return _mark(Vector2.ZERO, text, false, Vector2.ZERO, false, true)
	var local: Vector3 = cam.global_transform.affine_inverse() * world
	var dir: Vector2 = Vector2(local.x, -local.y)
	if dir.length_squared() < 1e-8:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var half_size: Vector2 = inner.size * 0.5
	var t: float = INF
	if absf(dir.x) > 1e-6:
		t = minf(t, half_size.x / absf(dir.x))
	if absf(dir.y) > 1e-6:
		t = minf(t, half_size.y / absf(dir.y))
	return _cleared(_mark((rect.get_center() + dir * t).round(), text, true, dir, dir.y > 0.5, false))


## The pack's bounding rect on this control, or an empty rect when any part of it is behind the
## camera.
func pack_box(cam: Camera3D, world: Vector3) -> Rect2:
	var origin: Vector2 = get_global_rect().position
	var box: Rect2 = Rect2()
	for corner: int in 8:
		var p: Vector3 = _corner(world, corner)
		if cam.is_position_behind(p):
			return Rect2()
		var s: Vector2 = cam.unproject_position(p) - origin
		box = Rect2(s, Vector2.ZERO) if corner == 0 else box.expand(s)
	return box


func _corner(world: Vector3, corner: int) -> Vector3:
	return world + Vector3(pack_half_width if (corner & 1) != 0 else -pack_half_width, pack_top if (corner & 2) != 0 else 0.0,
		pack_half_width if (corner & 4) != 0 else -pack_half_width)


## True when a corner of the pack's box is in front of the camera and on `rect`, for a pack partly
## behind the camera, which has no box on screen.
func _corner_seen(cam: Camera3D, world: Vector3, rect: Rect2) -> bool:
	var origin: Vector2 = get_global_rect().position
	for corner: int in 8:
		var p: Vector3 = _corner(world, corner)
		if not cam.is_position_behind(p) and rect.has_point(cam.unproject_position(p) - origin):
			return true
	return false


## Everything marker `m` draws: diamond, outline, arrow and distance text, on this control.
func mark_rect(m: Dictionary) -> Rect2:
	var p: Vector2 = m["position"]
	var half: float = radius + OUTLINE
	var r: Rect2 = Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0)
	if bool(m["edge"]):
		for q: Vector2 in _arrow(p, m["dir"], true):
			r = r.expand(q)
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = get_theme_font_size(&"font_size", &"Label")
	var w: float = font.get_string_size(str(m["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var base: Vector2 = _label_at(m, w, font, font_size)
	var label: Rect2 = Rect2(base - Vector2(0.0, font.get_ascent(font_size)), Vector2(w, font.get_height(font_size)))
	return r.merge(label.grow(3.0))


func _mark(p: Vector2, text: String, edge: bool, dir: Vector2, label_above: bool, hidden: bool) -> Dictionary:
	return {"position": p, "text": text, "edge": edge, "dir": dir, "label_above": label_above, "hidden": hidden}


func _hides_in_reach() -> bool:
	return true


## Metres from the camera to the nearest point of the pack's box.
func _nearest(cam: Camera3D, world: Vector3) -> float:
	var c: Vector3 = cam.global_position
	var lo: Vector3 = world - Vector3(pack_half_width, 0.0, pack_half_width)
	var hi: Vector3 = world + Vector3(pack_half_width, pack_top, pack_half_width)
	return c.distance_to(c.clamp(lo, hi))


## The text's baseline start for marker `m` with text `w` wide.
func _label_at(m: Dictionary, w: float, font: Font, font_size: int) -> Vector2:
	var p: Vector2 = m["position"]
	var half: float = radius + OUTLINE
	if bool(m["label_above"]):
		return Vector2(p.x - w * 0.5, p.y - half - LABEL_GAP - font.get_descent(font_size))
	return Vector2(p.x - w * 0.5, p.y + half + LABEL_GAP + font.get_ascent(font_size))


## `m` moved until its drawing keeps keep_gap from every keep-out rect. Past the first rect it meets
## it goes up, down, left or right: the first of those that stays on screen and clear of every rect,
## else the first that stays on screen, which the next pass moves on from. Plates stacked closer
## than a marker's height would otherwise pass it back and forth. Gives up after one pass per rect.
func _cleared(m: Dictionary) -> Dictionary:
	var screen: Rect2 = Rect2(Vector2.ZERO, size)
	for i: int in _keep_out.size() + 1:
		var drawn: Rect2 = mark_rect(m)
		var zone: Rect2 = Rect2()
		var hit: bool = false
		for r: Rect2 in _keep_out:
			if drawn.intersects(r.grow(keep_gap)):
				zone = r.grow(keep_gap)
				hit = true
				break
		if not hit:
			return m
		var p: Vector2 = m["position"]
		var ways: Array[Vector2] = [Vector2(p.x, floorf(p.y + zone.position.y - drawn.end.y)), Vector2(p.x, ceilf(p.y + zone.end.y - drawn.position.y)),
			Vector2(floorf(p.x + zone.position.x - drawn.end.x), p.y), Vector2(ceilf(p.x + zone.end.x - drawn.position.x), p.y)]
		var pick: int = -1
		for w: int in ways.size():
			var at: Rect2 = Rect2(drawn.position + ways[w] - p, drawn.size)
			if not screen.encloses(at):
				continue
			if pick < 0:
				pick = w
			if _clear_of_all(at):
				pick = w
				break
		if pick < 0:
			pick = 0 if drawn.position.y + ways[0].y - p.y >= 0.0 else 1
		m["position"] = ways[pick]
	return m


func _clear_of_all(drawn: Rect2) -> bool:
	for r: Rect2 in _keep_out:
		if drawn.intersects(r.grow(keep_gap)):
			return false
	return true


## The edge arrow's three corners for a marker at `p` pointing along `d`: its outline, or its fill.
func _arrow(p: Vector2, d: Vector2, outline: bool) -> PackedVector2Array:
	var side: Vector2 = d.orthogonal()
	var base: Vector2 = p + d * (radius + ARROW_FROM)
	var tip: Vector2 = p + d * (radius + ARROW_TO)
	if outline:
		return PackedVector2Array([tip + d * 3.5, base - d * 2.0 + side * 13.5, base - d * 2.0 - side * 13.5])
	return PackedVector2Array([tip, base + side * 10.0, base - side * 10.0])


func _draw() -> void:
	if _marks.is_empty():
		return
	var fill: Color = get_theme_color(&"accent", &"Hud")
	var outline: Color = get_theme_color(&"marker_outline", &"Hud")
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = get_theme_font_size(&"font_size", &"Label")
	for m: Dictionary in _marks:
		var p: Vector2 = m["position"]
		var o: float = radius + OUTLINE
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -o), p + Vector2(o, 0), p + Vector2(0, o), p + Vector2(-o, 0)]), outline)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -radius), p + Vector2(radius, 0),
			p + Vector2(0, radius), p + Vector2(-radius, 0)]), fill)
		if bool(m["edge"]):
			draw_colored_polygon(_arrow(p, m["dir"], true), outline)
			draw_colored_polygon(_arrow(p, m["dir"], false), fill)
		var text: String = m["text"]
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var at: Vector2 = _label_at(m, w, font, font_size)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 5, outline)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
