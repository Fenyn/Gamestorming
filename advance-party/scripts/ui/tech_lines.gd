## The lines of the research tree, routed by the research screen with square bends. Each leaves
## the right edge of the earlier node and ends in a dot on the left edge of the later one. A line
## from a finished tech is drawn brighter, over the others.
extends Control

const WIDTH: float = 2.0

## [corners, done] in this control's coordinates.
var _links: Array = []


func set_links(links: Array) -> void:
	if links == _links:
		return
	_links = links
	queue_redraw()


func link_count() -> int:
	return _links.size()


func _draw() -> void:
	var line: Color = get_theme_color(&"line", &"Hud")
	var done: Color = get_theme_color(&"line_done", &"Hud")
	for pass_done: bool in [false, true]:
		for link: Array in _links:
			if bool(link[1]) != pass_done:
				continue
			var points: PackedVector2Array = link[0]
			var c: Color = done if pass_done else line
			draw_polyline(points, c, WIDTH)
			draw_circle(points[points.size() - 1], WIDTH * 1.6, c)
