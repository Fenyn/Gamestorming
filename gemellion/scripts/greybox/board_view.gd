extends Control
## Draws one board and its next-gem row from a `BoardData`, and reports clicks and hovers by cell.

signal cell_pressed(board: int, cell: Vector2i, button: int)
signal cell_hovered(board: int, cell: Vector2i)

const CELL: int = 24
const STRIP: int = 14
const NO_CELL: Vector2i = Vector2i(-1, -1)

const INK: Color = Color("#181425")
const PANEL: Color = Color("#262b44")
const RAISED: Color = Color("#323353")
const MARK: Color = Color("#3e3546")
const RULE: Color = Color("#7f708a")
const TEXT: Color = Color("#c7dcd0")
const BRIGHT: Color = Color("#ffffff")
const GEM_COLOURS: Array[Color] = [
	Color(0, 0, 0, 0), Color("#e83b3b"), Color("#4d9be6"), Color("#1ebc73"), Color("#f9c22b"), Color("#ffffff")]

@export var board_index: int = 0

var data: BoardData = null
## The first cell of a swap the player has picked, or NO_CELL.
var selected: Vector2i = NO_CELL
## Cells that may be picked as the anchor of the skill being cast.
var legal: Dictionary = {}
## Cells the hovered anchor would affect.
var outline: Array[Vector2i] = []


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_exited.connect(func() -> void: cell_hovered.emit(board_index, NO_CELL))


func set_board(b: BoardData) -> void:
	data = b
	queue_redraw()


func clear_marks() -> void:
	selected = NO_CELL
	legal = {}
	outline = []
	queue_redraw()


func cell_at(pos: Vector2) -> Vector2i:
	if data == null:
		return NO_CELL
	var c: Vector2i = Vector2i(floori(pos.x / CELL), floori((pos.y - STRIP) / CELL))
	if not data.in_bounds(c):
		return NO_CELL
	return c


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			cell_pressed.emit(board_index, cell_at(mb.position), mb.button_index)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		cell_hovered.emit(board_index, cell_at(mm.position))


func _cell_rect(v: Vector2i) -> Rect2:
	return Rect2(v.x * CELL, STRIP + v.y * CELL, CELL, CELL)


func _draw() -> void:
	if data == null:
		return
	var font: Font = get_theme_default_font()
	var fsize: int = get_theme_default_font_size()
	var row: PackedInt32Array = data.next_row()
	for c: int in range(row.size()):
		if row[c] > 0:
			draw_rect(Rect2(c * CELL + 7, 2, 10, 10), GEM_COLOURS[row[c]])
	for i: int in range(data.cells.size()):
		var v: Vector2i = data.pos_of(i)
		_draw_cell(v, data.cells[i], font, fsize)
	for v: Vector2i in outline:
		draw_rect(_cell_rect(v).grow(-1), BRIGHT, false, 2.0)
	for k: Variant in legal.keys():
		var v: Vector2i = k
		draw_rect(_cell_rect(v).grow(-1), TEXT, false, 1.0)
	if selected != NO_CELL:
		draw_rect(_cell_rect(selected), BRIGHT, false, 2.0)


func _draw_cell(v: Vector2i, cell: Cell, font: Font, fsize: int) -> void:
	var r: Rect2 = _cell_rect(v)
	draw_rect(r, PANEL if (v.x + v.y) % 2 == 0 else RAISED)
	if cell.gem == Gem.NONE:
		return
	var label: String = ""
	var label_colour: Color = INK
	match cell.mark:
		Mark.STONE:
			draw_rect(r.grow(-1), MARK)
			draw_rect(r.grow(-1), RULE, false, 1.0)
			label = "St%d" % cell.turns
			label_colour = BRIGHT
		Mark.FOG:
			draw_rect(r.grow(-1), MARK)
			draw_rect(r.grow(-1), RULE, false, 1.0)
			label = "Fg%d" % cell.turns
			label_colour = BRIGHT
		Mark.LOCK, Mark.FUSE:
			draw_rect(r.grow(-1), RULE)
			draw_rect(r.grow(-3), GEM_COLOURS[cell.gem])
			label = "%s%d" % ["L" if cell.mark == Mark.LOCK else "F", cell.turns]
		_:
			draw_rect(r.grow(-3), GEM_COLOURS[cell.gem])
			if cell.gem == Gem.SKULL:
				label = "S"
	if label == "":
		return
	var h: float = font.get_height(fsize)
	var base: float = r.position.y + (CELL - h) / 2.0 + font.get_ascent(fsize)
	draw_string(font, Vector2(r.position.x, floorf(base)), label, HORIZONTAL_ALIGNMENT_CENTER, CELL, fsize, label_colour)
