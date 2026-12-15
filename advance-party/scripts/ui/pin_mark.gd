## The mark on a pinned build menu entry or hand recipe: a round head on a short pin, in the accent.
extends Control


func _draw() -> void:
	var accent: Color = get_theme_color(&"accent", &"Hud")
	var r: float = minf(size.x, size.y) * 0.32
	var head: Vector2 = Vector2(size.x * 0.5, r + 1.0)
	draw_line(head, Vector2(head.x, size.y - 1.0), accent, 2.0, true)
	draw_circle(head, r, accent, true, -1.0, true)
