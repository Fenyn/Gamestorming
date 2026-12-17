class_name BugSketch
extends Control
## Freehand marks over the frozen frame. Strokes are kept in screenshot pixels so
## render_marked() can burn them into a copy of the image at full resolution.

const COLOR: Color = Color(1.0, 0.15, 0.15)
const WIDTH_PX: float = 4.0

var _image_size: Vector2 = Vector2.ONE
var _strokes: Array[PackedVector2Array] = []
var _drawing: bool = false


func begin(image_size: Vector2i) -> void:
	_image_size = Vector2(image_size)
	clear()


func clear() -> void:
	_strokes.clear()
	_drawing = false
	queue_redraw()


func has_marks() -> bool:
	return not _strokes.is_empty()


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_drawing = button.pressed
		if button.pressed:
			_strokes.append(PackedVector2Array([_to_image(button.position)]))
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _drawing and not _strokes.is_empty():
		_strokes[_strokes.size() - 1].append(_to_image(motion.position))
		queue_redraw()
		accept_event()


func _draw() -> void:
	var s: float = _scale()
	for stroke: PackedVector2Array in _strokes:
		var points: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in stroke:
			points.append(_to_local(p))
		if points.size() == 1:
			draw_circle(points[0], WIDTH_PX * s * 0.5, COLOR)
		else:
			draw_polyline(points, COLOR, WIDTH_PX * s, true)


## Returns a copy of shot with the marks drawn in, or null when there are none.
func render_marked(shot: Image) -> Image:
	if shot == null or _strokes.is_empty():
		return null
	var out: Image = shot.duplicate() as Image
	if out.is_compressed():
		out.decompress()
	out.convert(Image.FORMAT_RGBA8)
	var r: int = int(ceil(WIDTH_PX * 0.5))
	for stroke: PackedVector2Array in _strokes:
		for i: int in stroke.size():
			var a: Vector2 = stroke[i]
			var b: Vector2 = stroke[mini(i + 1, stroke.size() - 1)]
			var steps: int = maxi(1, int(a.distance_to(b)))
			for step: int in steps + 1:
				var p: Vector2 = a.lerp(b, float(step) / float(steps))
				out.fill_rect(Rect2i(int(p.x) - r, int(p.y) - r, r * 2, r * 2), COLOR)
	return out


# Screen <-> screenshot mapping for a TextureRect set to keep aspect, centered.
func _scale() -> float:
	return minf(size.x / _image_size.x, size.y / _image_size.y)


func _offset() -> Vector2:
	return (size - _image_size * _scale()) * 0.5


func _to_image(local: Vector2) -> Vector2:
	return (local - _offset()) / _scale()


func _to_local(image_point: Vector2) -> Vector2:
	return image_point * _scale() + _offset()
