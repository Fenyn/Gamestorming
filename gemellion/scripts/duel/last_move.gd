extends Control
## Child of a board view. Draws a lit-rule outline round each cell the last command touched.

const Pal = preload("res://scripts/ui/pal.gd")

## Cells to outline, in the parent board's cell coordinates.
var cells: Array[Vector2i] = []


func show_cells(list: Array[Vector2i]) -> void:
	cells = list
	queue_redraw()


func _draw() -> void:
	var board: Control = get_parent()
	for v: Vector2i in cells:
		var r: Rect2 = board.cell_rect(v)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Pal.RULE_LIT)
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Pal.RULE_LIT)
		draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Pal.RULE_LIT)
		draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Pal.RULE_LIT)
