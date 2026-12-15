extends Control
## The duel setup screen: a class and a player for each seat, an optional seed, Start and Back.
## `commit` writes the choice to `Session`. With `-- --dev-shot=<png>` it saves a screenshot and
## quits; `--dev-hover=<seat>,<slot>` shows that skill's card in it and `--dev-alt` holds Alt.

const MenuLook = preload("res://scripts/menu/menu_look.gd")
const SkillCard = preload("res://scripts/ui/skill_card.gd")
const Seat = preload("res://scripts/menu/setup_seat.gd")

const MAX_SEED_DIGITS: int = 15
## The seat panels leave 192 px between their shadows, so the card is 190 wide and its keyword box
## opens below it.
const HOVER_X: int = 224
const HOVER_Y: int = 66
const KEYS_GAP: int = 4

@onready var _seats: Array[Seat] = [$SeatLeft, $SeatRight]
@onready var _card: SkillCard = $SkillCard
@onready var _seed: LineEdit = $Seed
@onready var _start: Button = $Start
@onready var _back: Button = $Back


func _ready() -> void:
	for i: int in range(_seats.size()):
		var seat: Seat = _seats[i]
		seat.select_class(Session.class_ids[i])
		seat.set_player(Session.players[i])
		seat.skill_hovered.connect(func(slot: int, over: bool) -> void: _show_hover(i, slot, over))
	for c: Control in [_start, _back]:
		MenuLook.focus_look(c)
	_seed.text_changed.connect(_on_seed_changed)
	_start.pressed.connect(func() -> void:
		if commit():
			Session.goto(Session.DUEL_SCENE))
	_back.pressed.connect(func() -> void: Session.goto(Session.TITLE_SCENE))
	_start.grab_focus()
	var shot: String = MenuLook.dev_arg("--dev-shot=")
	var hover: String = MenuLook.dev_arg("--dev-hover=")
	if hover != "":
		var parts: PackedStringArray = hover.split(",")
		if parts.size() == 2:
			_show_hover(int(parts[0]), int(parts[1]), true)
	if OS.get_cmdline_user_args().has("--dev-alt"):
		on_alt(true)
	if shot != "":
		MenuLook.shoot(self, shot)


## Writes the chosen classes, players and seed to `Session` and returns true. A seed that is not
## empty and not a whole number of at most 15 digits is refused: false, and `Session` is untouched.
## An empty seed is 0, which means the duel screen picks one.
func commit() -> bool:
	var seed_value: int = parse_seed(_seed.text)
	if seed_value < 0:
		_seed.grab_focus()
		return false
	var ids: Array[StringName] = [_seats[0].class_id(), _seats[1].class_id()]
	var who: Array[StringName] = [_seats[0].player(), _seats[1].player()]
	Session.class_ids = ids
	Session.players = who
	Session.seed_value = seed_value
	return true


## 0 for empty text, the number for digits only, -1 for anything else.
static func parse_seed(text: String) -> int:
	var t: String = text.strip_edges()
	if t == "":
		return 0
	if t.length() > MAX_SEED_DIGITS or not t.is_valid_int() or t.begins_with("-") or t.begins_with("+"):
		return -1
	return t.to_int()


func _show_hover(seat: int, slot: int, over: bool) -> void:
	if not over or seat < 0 or seat >= _seats.size() or slot < 0 or slot > 3:
		_card.visible = false
		return
	_card.show_card(_seats[seat].card_for(slot))
	_card.position = Vector2(HOVER_X, HOVER_Y)
	_card.place_keys(Vector2(0, _card.size.y + KEYS_GAP))
	_card.visible = true


## Alt held: the card shows its keyword box under it; released, the box hides.
func on_alt(held: bool) -> void:
	_card.set_detail(held)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.keycode == KEY_ALT and not k.echo:
			on_alt(k.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if _card != null:
			on_alt(false)


func _on_seed_changed(text: String) -> void:
	var kept: String = ""
	for ch: String in text:
		if ch >= "0" and ch <= "9":
			kept += ch
	if kept != text:
		var col: int = _seed.caret_column - (text.length() - kept.length())
		_seed.text = kept
		_seed.caret_column = maxi(col, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Session.goto(Session.TITLE_SCENE)
