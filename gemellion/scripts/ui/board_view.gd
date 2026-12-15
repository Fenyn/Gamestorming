extends Control
## One board in its frame with its next-gem strip above it. Draws a `BoardData` at native pixel size
## and reports clicks and hovers by cell. Cells are 24 px; the frame adds a 4 px margin and sits 26 px
## below the top of this control, under the strip. The control resizes itself to fit the board.
##
## Animation support (the presenter drives it; nothing here keeps time). With no effect set the view
## draws exactly what `data` says. A cell's content is its gem, or for a marked cell the mark fill, the
## mark and its count; the checkerboard under it stays home while the content moves.
## - `set_cell_fx(cell, fx)`: draw that cell's content offset, inset, faded, flashed, hidden, with its
##   count lifted, or showing another `Cell` (`CellFx`). Insets are whole pixels on each side.
## - `set_strip_fx(col, gem, flash)`: show another gem (or none) in the next-gem strip.
## - `add_sprite`, `move_sprite`, `remove_sprite`: a gem drawn anywhere, over every cell.
## - `set_shake(px)`: the whole board, strip and frame drawn `px` pixels off.
## - `set_frame_ring(colour, width)`: the frame's rule drawn in another colour for now.
## - `painter`: a callable that draws more effects over the cells (the presenter's particles).
## - `clear_fx()` drops every effect at once; `painter` stays and draws nothing at rest.
## Two states that last between effects, both off by default:
## - `turn_look`: LOOK_ACTIVE draws the frame's rule in the lit colour; LOOK_WAITING draws every gem,
##   mark and cell one tone darker on its own ramp (`dimmed`), so the board stays on its palette. The
##   cursor, anchors and outline keep their own colours.
## - `idle_motion`: the selected gem bobs 1 px and a Fuse at 1 blinks its count, on a slow cycle.

signal cell_pressed(board: int, cell: Vector2i, button: int)
signal cell_hovered(board: int, cell: Vector2i)

const Pal = preload("res://scripts/ui/pal.gd")

const CELL: int = 24
const FRAME_X: int = 4
const FRAME_Y: int = 26
const NO_CELL: Vector2i = Vector2i(-1, -1)
## `set_strip_fx` gem value that keeps the strip's own gem.
const STRIP_OWN: int = -1

const TEX_MARK_CELL: Texture2D = preload("res://assets/ui/mark_cell.png")
const TEX_CURSOR: Texture2D = preload("res://assets/ui/cursor.png")
const TEX_LEGAL: Texture2D = preload("res://assets/ui/cell_legal.png")
const TEX_STONE: Texture2D = preload("res://assets/marks/stone.png")
const TEX_LOCK: Texture2D = preload("res://assets/marks/lock.png")
const TEX_FUSE: Texture2D = preload("res://assets/marks/fuse.png")
const TEX_FOG: Texture2D = preload("res://assets/marks/fog.png")
const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")
const DIGIT_SIZE: int = 9

## Offsets inside a 24 px cell. A Fuse keeps its gem clear: the gem sits up and left, the bomb sprite
## (14 px wide, 16 px tall) in the bottom-right corner, the count at the top right.
const GEM_PLAIN: Vector2 = Vector2(4, 4)
const GEM_FUSED: Vector2 = Vector2(2, 2)
const BOMB_AT: Vector2 = Vector2(7, 6)
const LOCK_AT: Vector2 = Vector2(14, 12)
const DIGIT_LEFT: float = 3.0
const DIGIT_TOP: float = 1.0
const DIGIT_RIGHT: float = 22.0

const LOOK_NONE: int = 0
const LOOK_ACTIVE: int = 1
const LOOK_WAITING: int = 2
## The frame's rule is its outer 2 px.
const FRAME_RULE: int = 2
## The UI palette from dark to light by luminance: a waiting board draws each of these as the one before it.
const UI_RAMP: Array[Color] = [Pal.INK, Pal.PANEL, Pal.RAISED, Pal.MARK, Pal.HOVER, Pal.RULE_DIM, Pal.RULE, Pal.RULE_LIT, Pal.TEXT, Pal.BRIGHT]
## Seconds per frame of the idle cycle (bob, Fuse blink).
const IDLE_STEP: float = 0.3


## How one cell's content is drawn this frame. Every field at its default draws it as it is.
class CellFx:
	## Whole pixels from its home.
	var offset: Vector2i = Vector2i.ZERO
	## Whole pixels taken off each side of the main sprite (and of the mark fill): 2 draws a 16 px
	## gem at 12 px. Negative grows it. While either part is above 0 the small overlays (padlock,
	## bomb, count) are not drawn.
	var inset: Vector2i = Vector2i.ZERO
	var alpha: float = 1.0
	## 0 to 1: the main sprite's silhouette in the bright colour over it.
	var flash: float = 0.0
	var hidden: bool = false
	## The count drawn this many pixels higher.
	var digit_lift: int = 0
	## Draw this content instead of the cell's own; null for the cell's own.
	var show: Cell = null

	func is_plain() -> bool:
		return offset == Vector2i.ZERO and inset == Vector2i.ZERO and alpha >= 1.0 and flash <= 0.0 and not hidden and digit_lift == 0 and show == null


## A gem drawn outside any cell.
class GemSprite:
	var gem: int = Gem.NONE
	var at: Vector2i = Vector2i.ZERO
	var alpha: float = 1.0
	var flash: float = 0.0


@export var board_index: int = 0

var data: BoardData = null
## The cell the player has picked, drawn with the bright cursor, or NO_CELL.
var selected: Vector2i = NO_CELL:
	set(v):
		selected = v
		_redraw()
## Cells that may be picked as the anchor of the skill being cast. The keys are Vector2i.
var legal: Dictionary = {}:
	set(v):
		legal = v
		_redraw()
## Cells the hovered anchor would affect.
var outline: Array[Vector2i] = []:
	set(v):
		outline = v
		_redraw()
## Whose turn the board shows: LOOK_NONE, LOOK_ACTIVE or LOOK_WAITING.
var turn_look: int = LOOK_NONE:
	set(v):
		turn_look = v
		_redraw()
## Draws effects over the cells: called with the canvas to draw on, in this control's pixels.
var painter: Callable = Callable()
## The slow idle cycle: the selected gem bobs, a Fuse at 1 blinks its count.
var idle_motion: bool = false:
	set(v):
		idle_motion = v
		_idle_clock = 0.0
		_idle_phase = 0
		set_process(v)
		_redraw()

var _frame_ring: Color = Color(0, 0, 0, 0)
var _frame_ring_width: int = FRAME_RULE
var _idle_clock: float = 0.0
var _idle_phase: int = 0

## Vector2i -> CellFx.
var _cell_fx: Dictionary = {}
## Column -> Vector2(gem, flash).
var _strip_fx: Dictionary = {}
## Sprite id -> GemSprite. Drawn in id order.
var _sprites: Dictionary = {}
var _next_sprite: int = 1
var _shake: Vector2i = Vector2i.ZERO

## Texture -> its silhouette in the bright colour, built once per texture.
static var _silhouettes: Dictionary = {}
## Texture -> its one-tone-darker copy, built once per texture.
static var _dims: Dictionary = {}

@onready var _strip: Panel = $Strip
@onready var _shadow: ColorRect = $Shadow
@onready var _frame: Panel = $Frame
@onready var _grid: Control = $Grid


func _ready() -> void:
	_grid.draw.connect(_draw_grid)
	gui_input.connect(_on_gui_input)
	mouse_exited.connect(func() -> void: cell_hovered.emit(board_index, NO_CELL))
	set_process(idle_motion)
	_layout()


func _process(delta: float) -> void:
	if not idle_motion:
		return
	_idle_clock += delta
	var phase: int = int(_idle_clock / IDLE_STEP) % 2
	if phase != _idle_phase:
		_idle_phase = phase
		if _has_idle_target():
			_redraw()


func set_board(b: BoardData) -> void:
	data = b
	_layout()
	_redraw()


func clear_marks() -> void:
	selected = NO_CELL
	legal = {}
	outline = []


## The cell under `pos` (this control's local pixels), or NO_CELL.
func cell_at(pos: Vector2) -> Vector2i:
	if data == null:
		return NO_CELL
	var local: Vector2 = pos - Vector2(FRAME_X, FRAME_Y + FRAME_X)
	var c: Vector2i = Vector2i(floori(local.x / CELL), floori(local.y / CELL))
	if not data.in_bounds(c):
		return NO_CELL
	return c


## The pixel rectangle of a cell in this control's local pixels.
func cell_rect(v: Vector2i) -> Rect2:
	return Rect2(FRAME_X + v.x * CELL, FRAME_Y + FRAME_X + v.y * CELL, CELL, CELL)


# --- animation support -------------------------------------------------------------------------

## The top-left of a plain cell's gem, in this control's local pixels.
func gem_origin(v: Vector2i) -> Vector2i:
	return Vector2i(cell_rect(v).position + GEM_PLAIN)


## The top-left of a column's gem in the next-gem strip.
func strip_origin(col: int) -> Vector2i:
	return Vector2i(2 * FRAME_X + col * CELL, FRAME_X)


## Sets the effect on one cell, replacing any there. A plain `CellFx` removes it.
func set_cell_fx(v: Vector2i, fx: CellFx) -> void:
	if fx == null or fx.is_plain():
		_cell_fx.erase(v)
	else:
		_cell_fx[v] = fx
	_redraw()


## The effect on a cell, or null.
func cell_fx(v: Vector2i) -> CellFx:
	if not _cell_fx.has(v):
		return null
	var fx: CellFx = _cell_fx[v]
	return fx


## The strip shows `gem` in column `col` (`Gem.NONE` for nothing, `STRIP_OWN` for its own) with
## `flash` (0 to 1) over it.
func set_strip_fx(col: int, gem: int, flash: float = 0.0) -> void:
	if gem == STRIP_OWN and flash <= 0.0:
		_strip_fx.erase(col)
	else:
		_strip_fx[col] = Vector2(gem, flash)
	_redraw()


## Adds a gem drawn with its top-left at `at` (this control's pixels), over every cell. Returns its id.
func add_sprite(gem: int, at: Vector2i, alpha: float = 1.0, flash: float = 0.0) -> int:
	var s: GemSprite = GemSprite.new()
	s.gem = gem
	s.at = at
	s.alpha = alpha
	s.flash = flash
	var id: int = _next_sprite
	_next_sprite += 1
	_sprites[id] = s
	_redraw()
	return id


func move_sprite(id: int, at: Vector2i, alpha: float = 1.0, flash: float = 0.0) -> void:
	if not _sprites.has(id):
		return
	var s: GemSprite = _sprites[id]
	s.at = at
	s.alpha = alpha
	s.flash = flash
	_redraw()


func remove_sprite(id: int) -> void:
	_sprites.erase(id)
	_redraw()


## Draws the whole board, strip and frame `px` pixels off their place.
func set_shake(px: Vector2i) -> void:
	if px == _shake:
		return
	_shake = px
	_layout()


## The frame's rule in `colour`, `width` px from its outer edge, until `clear_fx`. A clear colour
## gives the rule back.
func set_frame_ring(colour: Color, width: int = FRAME_RULE) -> void:
	_frame_ring = colour
	_frame_ring_width = width
	_redraw()


## Redraws, for a `painter` whose effects moved.
func refresh_fx() -> void:
	_redraw()


## Drops every cell effect, strip effect, sprite, the frame ring and the shake.
func clear_fx() -> void:
	var had_shake: bool = _shake != Vector2i.ZERO
	_cell_fx.clear()
	_strip_fx.clear()
	_sprites.clear()
	_frame_ring = Color(0, 0, 0, 0)
	_shake = Vector2i.ZERO
	if had_shake:
		_layout()
	_redraw()


## True while any effect is set.
func has_fx() -> bool:
	return not _cell_fx.is_empty() or not _strip_fx.is_empty() or not _sprites.is_empty() or _shake != Vector2i.ZERO or _frame_ring.a > 0.0


## The frame's rectangle in this control's pixels, before any shake.
func frame_rect() -> Rect2i:
	var cols: int = 8 if data == null else data.cols
	var rows: int = 8 if data == null else data.rows
	return Rect2i(0, FRAME_Y, cols * CELL + 2 * FRAME_X, rows * CELL + 2 * FRAME_X)


# --- drawing -----------------------------------------------------------------------------------

func _redraw() -> void:
	if _grid != null:
		_grid.queue_redraw()


func _layout() -> void:
	if _grid == null:
		return
	var cols: int = 8 if data == null else data.cols
	var rows: int = 8 if data == null else data.rows
	var frame_size: Vector2 = Vector2(cols * CELL + 2 * FRAME_X, rows * CELL + 2 * FRAME_X)
	var off: Vector2 = Vector2(_shake)
	_strip.position = off
	_strip.size = Vector2(frame_size.x, CELL)
	_frame.position = Vector2(0, FRAME_Y) + off
	_frame.size = frame_size
	_shadow.position = Vector2(2, FRAME_Y + 2) + off
	_shadow.size = frame_size
	custom_minimum_size = Vector2(frame_size.x, FRAME_Y + frame_size.y)
	size = custom_minimum_size
	_grid.position = off
	_grid.size = size


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			cell_pressed.emit(board_index, cell_at(mb.position), mb.button_index)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		cell_hovered.emit(board_index, cell_at(mm.position))


## Backgrounds first, then contents, so content drawn away from its cell is never covered by a
## neighbour's background. Nothing drawn without an effect leaves its own cell, so with no effect the
## two passes give the same pixels as drawing cell by cell.
func _draw_grid() -> void:
	if data == null:
		return
	for c: int in range(data.cols):
		_draw_strip_gem(c)
	for i: int in range(data.cells.size()):
		var v: Vector2i = data.pos_of(i)
		var fx: CellFx = cell_fx(v)
		var cell: Cell = data.cells[i] if fx == null or fx.show == null else fx.show
		if fx != null or cell.gem == Gem.NONE or cell.mark == Mark.NONE:
			_grid.draw_rect(Rect2(cell_rect(v).position, Vector2(CELL, CELL)), _tone(Pal.PANEL if (v.x + v.y) % 2 == 0 else Pal.RAISED))
	for i: int in range(data.cells.size()):
		var v: Vector2i = data.pos_of(i)
		_draw_content(v, data.cells[i], cell_fx(v))
	var ids: Array = _sprites.keys()
	ids.sort()
	for id: Variant in ids:
		var s: GemSprite = _sprites[id]
		var tex: Texture2D = Pal.gem_texture(s.gem)
		if tex != null:
			_draw_sprite(tex, Vector2(s.at), Vector2i.ZERO, s.alpha, s.flash)
	var ring: Color = _frame_ring
	var ring_width: int = _frame_ring_width
	if ring.a <= 0.0 and turn_look == LOOK_ACTIVE:
		ring = Pal.RULE_LIT
		ring_width = FRAME_RULE
	if ring.a > 0.0:
		_ring(frame_rect(), ring, ring_width)
	if painter.is_valid():
		painter.call(_grid)
	for v: Vector2i in outline:
		_grid.draw_texture(TEX_CURSOR, cell_rect(v).position)
	for k: Variant in legal.keys():
		var v: Vector2i = k
		_grid.draw_texture(TEX_LEGAL, cell_rect(v).position)
	if selected != NO_CELL:
		_grid.draw_texture(TEX_CURSOR, cell_rect(selected).position)


func _draw_strip_gem(c: int) -> void:
	var gem: int = data.next_gem(c)
	var flash: float = 0.0
	if _strip_fx.has(c):
		var sfx: Vector2 = _strip_fx[c]
		if int(sfx.x) != STRIP_OWN:
			gem = int(sfx.x)
		flash = sfx.y
	var tex: Texture2D = Pal.gem_texture(gem)
	if tex != null:
		_draw_sprite(tex, Vector2(strip_origin(c)), Vector2i.ZERO, 1.0, flash)


func _draw_content(v: Vector2i, own: Cell, fx: CellFx) -> void:
	var cell: Cell = own
	var off: Vector2i = Vector2i.ZERO
	var inset: Vector2i = Vector2i.ZERO
	var alpha: float = 1.0
	var flash: float = 0.0
	var lift: int = 0
	if fx != null:
		if fx.hidden:
			return
		if fx.show != null:
			cell = fx.show
		off = fx.offset
		inset = fx.inset
		alpha = fx.alpha
		flash = fx.flash
		lift = fx.digit_lift
	if cell.gem == Gem.NONE:
		return
	if fx == null and idle_motion and _idle_phase == 1 and v == selected:
		off = Vector2i(0, -1)
	var o: Vector2 = cell_rect(v).position + Vector2(off)
	if cell.mark == Mark.NONE:
		_draw_sprite(Pal.gem_texture(cell.gem), o + GEM_PLAIN, inset, alpha, flash)
		return
	var overlays: bool = inset.x <= 0 and inset.y <= 0
	_draw_sprite(TEX_MARK_CELL, o, inset, alpha, 0.0)
	match cell.mark:
		Mark.STONE:
			_draw_sprite(TEX_STONE, o + GEM_PLAIN, inset, alpha, flash)
			if overlays:
				_digit(o + Vector2(0, -lift), cell.turns, false, alpha)
		Mark.FOG:
			_draw_sprite(TEX_FOG, o + GEM_PLAIN, inset, alpha, flash)
		Mark.LOCK:
			_draw_sprite(Pal.gem_texture(cell.gem), o + GEM_PLAIN, inset, alpha, flash)
			if overlays:
				_grid.draw_texture(_look(TEX_LOCK), o + LOCK_AT, Color(1, 1, 1, alpha))
				_digit(o + Vector2(0, -lift), cell.turns, false, alpha)
		Mark.FUSE:
			_draw_sprite(Pal.gem_texture(cell.gem), o + GEM_FUSED, inset, alpha, flash)
			if overlays:
				_grid.draw_texture(_look(TEX_FUSE), o + BOMB_AT, Color(1, 1, 1, alpha))
				var blink: bool = fx == null and idle_motion and _idle_phase == 1 and cell.turns == 1
				_digit(o + Vector2(0, -lift), cell.turns, true, alpha, Pal.RULE_DIM if blink else Pal.BRIGHT)


## The frame's rule ring, `w` px wide, in `colour`.
func _ring(r: Rect2i, colour: Color, w: int) -> void:
	_grid.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, w), colour)
	_grid.draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), colour)
	_grid.draw_rect(Rect2(r.position.x, r.position.y + w, w, r.size.y - 2 * w), colour)
	_grid.draw_rect(Rect2(r.end.x - w, r.position.y + w, w, r.size.y - 2 * w), colour)


## True when the idle cycle has something to move: a selected gem or a Fuse at 1.
func _has_idle_target() -> bool:
	if data == null:
		return false
	if selected != NO_CELL:
		return true
	for c: Cell in data.cells:
		if c.mark == Mark.FUSE and c.turns == 1:
			return true
	return false


## A texture at native size, or `inset` whole pixels smaller on each side, faded by `alpha`, with its
## bright silhouette over it at `flash`.
func _draw_sprite(tex: Texture2D, at: Vector2, inset: Vector2i, alpha: float, flash: float) -> void:
	var rect: Rect2 = Rect2(at + Vector2(inset), tex.get_size() - 2 * Vector2(inset))
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var tint: Color = Color(1, 1, 1, alpha)
	if inset == Vector2i.ZERO:
		_grid.draw_texture(_look(tex), at, tint)
	else:
		_grid.draw_texture_rect(_look(tex), rect, false, tint)
	if flash > 0.0:
		_grid.draw_texture_rect(silhouette(tex), rect, false, Color(1, 1, 1, clampf(flash, 0.0, 1.0) * alpha))


func _digit(o: Vector2, n: int, right: bool, alpha: float = 1.0, tone: Color = Pal.BRIGHT) -> void:
	var baseline: float = o.y + DIGIT_TOP + FONT_BOLD.get_ascent(DIGIT_SIZE)
	var colour: Color = _tone(tone) if alpha >= 1.0 else Color(_tone(tone), alpha)
	if right:
		_grid.draw_string(FONT_BOLD, Vector2(o.x, baseline), str(n), HORIZONTAL_ALIGNMENT_RIGHT, DIGIT_RIGHT, DIGIT_SIZE, colour)
	else:
		_grid.draw_string(FONT_BOLD, Vector2(o.x + DIGIT_LEFT, baseline), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, DIGIT_SIZE, colour)


## `tex` as this board draws it now: its darker copy on a waiting board.
func _look(tex: Texture2D) -> Texture2D:
	return dimmed(tex) if turn_look == LOOK_WAITING else tex


## A UI palette colour as this board draws it now: one step down `UI_RAMP` on a waiting board.
func _tone(c: Color) -> Color:
	if turn_look != LOOK_WAITING:
		return c
	var i: int = UI_RAMP.find(c)
	return UI_RAMP[i - 1] if i > 0 else c


## `tex` with every opaque colour stepped to the next darker colour of the texture's own (by
## `Color.get_luminance`, ties by red, green, blue); its darkest goes one step down `UI_RAMP` when it is a
## UI colour, else to ink (or stays, when darker than ink).
static func dimmed(tex: Texture2D) -> Texture2D:
	if _dims.has(tex):
		var cached: Texture2D = _dims[tex]
		return cached
	var img: Image = _copy_of(tex)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var found: Dictionary = {}
	var colours: Array[Color] = []
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var key: Color = Color(c, 1.0)
			if not found.has(key):
				found[key] = true
				colours.append(key)
	colours.sort_custom(_darker_first)
	var step_down: Dictionary = {}
	for i: int in range(colours.size()):
		if i > 0:
			step_down[colours[i]] = colours[i - 1]
		else:
			var r: int = UI_RAMP.find(colours[0])
			if r > 0:
				step_down[colours[0]] = UI_RAMP[r - 1]
			else:
				step_down[colours[0]] = Pal.INK if colours[0].get_luminance() > Pal.INK.get_luminance() else colours[0]
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var to: Color = step_down[Color(c, 1.0)]
			img.set_pixel(x, y, Color(to, c.a))
	var out: ImageTexture = ImageTexture.create_from_image(img)
	_dims[tex] = out
	return out


static func _darker_first(a: Color, b: Color) -> bool:
	var la: float = a.get_luminance()
	var lb: float = b.get_luminance()
	if la != lb:
		return la < lb
	if a.r != b.r:
		return a.r < b.r
	if a.g != b.g:
		return a.g < b.g
	return a.b < b.b


## Every opaque pixel of `tex` in the bright colour, the rest clear.
static func silhouette(tex: Texture2D) -> Texture2D:
	if _silhouettes.has(tex):
		var cached: Texture2D = _silhouettes[tex]
		return cached
	var img: Image = _copy_of(tex)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var a: float = img.get_pixel(x, y).a
			img.set_pixel(x, y, Color(Pal.BRIGHT, 1.0) if a > 0.0 else Color(0, 0, 0, 0))
	var out: ImageTexture = ImageTexture.create_from_image(img)
	_silhouettes[tex] = out
	return out


## A copy of `tex`'s pixels to change freely. Without a renderer (headless) `get_image` hands back the
## texture's own image, so changing it would change the sprite.
static func _copy_of(tex: Texture2D) -> Image:
	var img: Image = Image.new()
	img.copy_from(tex.get_image())
	return img
