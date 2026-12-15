extends Control
## Every UI widget in every state on one 640x360 page. With `-- --dev-shot=<absolute png path>` it
## goes off-screen, waits 0.3 s, saves the root viewport at 2x nearest, prints SPIKE RESULT and quits.

const SeatPanel = preload("res://scripts/ui/seat_panel.gd")
const TurnLabel = preload("res://scripts/ui/turn_label.gd")
const HoverPanel = preload("res://scripts/ui/hover_panel.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const SkillButton = preload("res://scripts/ui/skill_button.gd")

const SHOT_WAIT: float = 0.3

const PORTRAIT_MASON: Texture2D = preload("res://assets/portraits/mason.png")
const PORTRAIT_FENCER: Texture2D = preload("res://assets/portraits/fencer.png")
const ICON_WALL: Texture2D = preload("res://assets/icons/skills/wall.png")
const ICON_RUBBLE: Texture2D = preload("res://assets/icons/skills/rubble.png")
const ICON_BULWARK: Texture2D = preload("res://assets/icons/skills/bulwark.png")
const ICON_QUARRY: Texture2D = preload("res://assets/icons/skills/quarry.png")
const ICON_EDGE: Texture2D = preload("res://assets/icons/skills/edge.png")
const ICON_LUNGE: Texture2D = preload("res://assets/icons/skills/lunge.png")
const ICON_RIPOSTE: Texture2D = preload("res://assets/icons/skills/riposte.png")
const ICON_FEINT: Texture2D = preload("res://assets/icons/skills/feint.png")

const WALL_TEXT: String = "Convert Pattern to Stone.\nPer 10 green held: +1 Stone.\n\nStone: can't be swapped or matched.\nA match next to it cracks it."

@onready var _seat_left: SeatPanel = $SeatLeft
@onready var _seat_right: SeatPanel = $SeatRight
@onready var _turn: TurnLabel = $TurnLabel
@onready var _hover: HoverPanel = $HoverPanel
@onready var _board_left: BoardView = $BoardLeft
@onready var _board_right: BoardView = $BoardRight
@onready var _board_fuse: BoardView = $BoardFuse


func _ready() -> void:
	_fill_seats()
	_turn.set_turn(7)
	_hover.set_content("Wall", WALL_TEXT)
	_fill_kits()
	_fill_boards()
	_fill_fuse_row()
	var path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dev-shot="):
			path = arg.substr(11)
		elif arg == "--dev-controls":
			$Controls.visible = true
	if path != "":
		_shoot(path)


func _fill_seats() -> void:
	var mason: SeatData = SeatData.new()
	mason.hp = 62
	mason.max_hp = 70
	mason.mana = PackedInt32Array([6, 3, 18, 9])
	mason.ward = true
	mason.riposte_turns = 2
	_seat_left.show_seat(mason, PackedInt32Array([20, 20, 30, 30]), PackedInt32Array([Gem.GREEN, Gem.YELLOW, Gem.RED, Gem.BLUE]), "Mason", PORTRAIT_MASON)
	_seat_left.set_active(true)
	var fencer: SeatData = SeatData.new()
	fencer.hp = 54
	fencer.max_hp = 60
	fencer.mana = PackedInt32Array([21, 7, 4, 12])
	fencer.guard = 4
	fencer.daze_turns = 1
	fencer.hex_turns = 2
	_seat_right.show_seat(fencer, PackedInt32Array([30, 20, 20, 30]), PackedInt32Array([Gem.RED, Gem.YELLOW, Gem.GREEN, Gem.BLUE]), "Fencer", PORTRAIT_FENCER)
	_seat_right.set_active(false)


func _fill_kits() -> void:
	var left: Array[Array] = [
		["Wall", ICON_WALL, [4, 0, 6, 0]], ["Rubble", ICON_RUBBLE, [0, 4, 0, 8]],
		["Bulwark", ICON_BULWARK, [0, 0, 3, 5]], ["Quarry", ICON_QUARRY, [0, 4, 4, 0]]]
	var right: Array[Array] = [
		["Edge", ICON_EDGE, [6, 0, 3, 0]], ["Lunge", ICON_LUNGE, [5, 0, 0, 4]],
		["Riposte", ICON_RIPOSTE, [0, 4, 0, 5]], ["Feint", ICON_FEINT, [0, 0, 4, 6]]]
	for i: int in range(4):
		var a: SkillButton = get_node("Kit/Left%d" % i)
		var b: SkillButton = get_node("Kit/Right%d" % i)
		a.set_skill(left[i][0], left[i][1], PackedInt32Array(left[i][2]))
		b.set_skill(right[i][0], right[i][1], PackedInt32Array(right[i][2]))
	var left0: SkillButton = get_node("Kit/Left0")
	left0.armed = true
	var left1: SkillButton = get_node("Kit/Left1")
	left1.closed = true
	var left3: SkillButton = get_node("Kit/Left3")
	left3.closed = true
	left3.cooldown = 2
	var right1: SkillButton = get_node("Kit/Right1")
	right1.closed = true
	var right2: SkillButton = get_node("Kit/Right2")
	right2.closed = true
	right2.cooldown = 1
	var right3: SkillButton = get_node("Kit/Right3")
	right3.closed = true


func _plain_board(seed_value: int) -> BoardData:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: BoardData = BoardData.make(8, 8, 0)
	var pool: Array[int] = [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW, Gem.SKULL]
	for r: int in range(8):
		for c: int in range(8):
			var g: int = Gem.NONE
			while true:
				g = pool[rng.randi_range(0, pool.size() - 1)]
				if c >= 2 and b.gem_at(Vector2i(c - 1, r)) == g and b.gem_at(Vector2i(c - 2, r)) == g:
					continue
				if r >= 2 and b.gem_at(Vector2i(c, r - 1)) == g and b.gem_at(Vector2i(c, r - 2)) == g:
					continue
				break
			b.put(Vector2i(c, r), Cell.make(g))
	for c: int in range(8):
		b.streams[c].next = pool[rng.randi_range(0, pool.size() - 1)]
	return b


func _fill_boards() -> void:
	var left: BoardData = _plain_board(11)
	left.put(Vector2i(0, 1), Cell.make(Gem.BLUE, Mark.STONE, 2))
	left.put(Vector2i(5, 2), Cell.make(Gem.GREEN, Mark.LOCK, 2))
	left.put(Vector2i(6, 6), Cell.make(Gem.GREEN, Mark.FUSE, 3))
	left.put(Vector2i(2, 5), Cell.make(Gem.RED, Mark.FOG, 0))
	_board_left.set_board(left)
	_board_left.selected = Vector2i(3, 4)
	_board_left.legal = {Vector2i(1, 7): true, Vector2i(4, 0): true, Vector2i(6, 3): true}
	var column: Array[Vector2i] = [Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3)]
	_board_left.outline = column
	var right: BoardData = _plain_board(23)
	for r: int in range(5, 8):
		right.put(Vector2i(2, r), Cell.make(Gem.BLUE, Mark.STONE, 2))
	right.put(Vector2i(4, 1), Cell.make(Gem.RED, Mark.LOCK, 1))
	right.put(Vector2i(6, 3), Cell.make(Gem.RED, Mark.FUSE, 2))
	_board_right.set_board(right)


func _fill_fuse_row() -> void:
	var row: BoardData = BoardData.make(5, 1, 0)
	var gems: Array[int] = [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW, Gem.SKULL]
	for c: int in range(5):
		row.put(Vector2i(c, 0), Cell.make(gems[c], Mark.FUSE, 3))
		row.streams[c].next = gems[c]
	_board_fuse.set_board(row)


func _shoot(path: String) -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await get_tree().create_timer(SHOT_WAIT).timeout
	var img: Image = get_viewport().get_texture().get_image()
	var reason: String = ""
	if img.get_size() != Vector2i(640, 360):
		reason += "image is %s, not 640x360; " % img.get_size()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var err: int = img.save_png(path)
	if err != OK:
		reason += "save failed %d; " % err
	if reason == "":
		print("SPIKE RESULT: PASS")
		get_tree().quit(0)
	else:
		print("SPIKE RESULT: FAIL ", reason)
		get_tree().quit(1)
