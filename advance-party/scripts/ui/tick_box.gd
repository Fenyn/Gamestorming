## A goal step's tick box: an outlined square, filled with the accent and a tick once done. The box
## sits on the middle of the first text line beside it, so it lines up with a name that wraps.
extends Control

@export var box: float = 16.0

var done: bool = false:
	set(value):
		if done == value:
			return
		done = value
		queue_redraw()


## The box's rect in this control's coordinates.
func box_rect() -> Rect2:
	var font: Font = get_theme_font(&"font", &"Label")
	var line: float = font.get_height(get_theme_font_size(&"font_size", &"Label"))
	var top: float = roundf((minf(line, size.y) - box) * 0.5)
	return Rect2(Vector2(roundf((size.x - box) * 0.5), maxf(top, 0.0)), Vector2(box, box))


func _draw() -> void:
	var r: Rect2 = box_rect()
	var accent: Color = get_theme_color(&"accent", &"Hud")
	if not done:
		draw_rect(r.grow(-0.5), get_theme_color(&"dim", &"Hud"), false, 1.5)
		return
	draw_rect(r, accent)
	var ink: Color = get_theme_color(&"marker_outline", &"Hud")
	var s: float = r.size.x
	var a: Vector2 = r.position + Vector2(s * 0.22, s * 0.52)
	var b: Vector2 = r.position + Vector2(s * 0.42, s * 0.72)
	var c: Vector2 = r.position + Vector2(s * 0.8, s * 0.3)
	draw_polyline(PackedVector2Array([a, b, c]), ink, 2.0, true)
