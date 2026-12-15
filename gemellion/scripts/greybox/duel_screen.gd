extends Control
## The greybox duel screen. It drives one `Referee` and submits only commands that are in
## `options_for`. Dev flags (after `--`): --dev-seed=N, --dev-mode=cvc|hvc|hvh,
## --dev-players=random|ai, --dev-turns=N (0 plays to the end), --dev-shot=<absolute png path>.

const Describe = preload("res://scripts/greybox/describe.gd")
const Hovers = preload("res://scripts/greybox/hovers.gd")

const AI_PATH: String = "res://ai/ai_player.gd"
const CLASS_IDS: Array[StringName] = [&"mason", &"fencer"]
const MODE_HVH: int = 0
const MODE_HVC: int = 1
const MODE_CVC: int = 2
const PLAYER_AI: int = 0
const PLAYER_RANDOM: int = 1
const LOG_LINES: int = 7
const LOG_KEEP: int = 80
const COMMAND_CAP: int = 5000
const NO_CELL: Vector2i = Vector2i(-1, -1)

const TEXT_HEX: String = "#c7dcd0"
const MANA_HEX: Array[String] = ["#e83b3b", "#4d9be6", "#1ebc73", "#f9c22b"]

## Set by tests and `start_duel`; the screen reads the duel only through it.
var referee: Referee = null
var defs: Array[ClassDef] = []
var rules: GameRules = null
var mode: int = MODE_HVC
var seed_value: int = 1
var players: Array[DuelPlayer] = [null, null]
var view: SeatView = null
## Commands the screen refused to send because they were not in `options_for`.
var refused: int = 0

var _selected: Vector2i = NO_CELL
var _pending_slot: int = -1
var _anchor_map: Dictionary = {}
var _log: Array[String] = []
var _frozen: bool = false
var _dev: Dictionary = {}

@onready var _boards: Array[Control] = [$Board0, $Board1]
@onready var _timer: Timer = $ComputerTimer
@onready var _turn_label: Label = $TurnLabel
@onready var _log_label: Label = $Log
@onready var _pass_button: Button = $PassButton
@onready var _seed_edit: LineEdit = $TopBar/SeedEdit
@onready var _mode_option: OptionButton = $TopBar/ModeOption
@onready var _player_option: Array[OptionButton] = [$TopBar/Seat0Option, $TopBar/Seat1Option]
@onready var _end_panel: Panel = $EndPanel
@onready var _winner_label: Label = $EndPanel/WinnerLabel
@onready var _kit_head: Array[Label] = [$KitHeadActive, $KitHeadOther]
@onready var _kit: Array[Array] = [
	[$KitActive/Skill0, $KitActive/Skill1, $KitActive/Skill2, $KitActive/Skill3],
	[$KitOther/Skill0, $KitOther/Skill1, $KitOther/Skill2, $KitOther/Skill3]]


func _ready() -> void:
	rules = GameRules.load_default()
	for i: int in range(2):
		_boards[i].cell_pressed.connect(on_cell)
		_boards[i].cell_hovered.connect(on_hover)
		_player_option[i].item_selected.connect(_on_player_option)
	for a: int in range(2):
		for s: int in range(4):
			var b: Button = _kit[a][s]
			if a == 0:
				b.pressed.connect(on_skill.bind(s))
	$TopBar/NewDuelButton.pressed.connect(_on_new_duel_pressed)
	$EndPanel/EndNewDuel.pressed.connect(_on_new_duel_pressed)
	_pass_button.pressed.connect(on_pass)
	_mode_option.item_selected.connect(_on_mode_selected)
	_timer.timeout.connect(_computer_step)
	_mode_option.select(MODE_HVC)
	_parse_dev_args()
	if _dev.has("mode"):
		_mode_option.select(int(_dev["mode"]))
	if _dev.has("players"):
		_player_option[0].select(int(_dev["players"]))
		_player_option[1].select(int(_dev["players"]))
	if _dev.has("seed"):
		_seed_edit.text = str(_dev["seed"])
	else:
		_seed_edit.text = str(seed_value)
	if _dev.has("shot") or _dev.has("turns") or _dev.has("human_turns"):
		_run_dev()
		return
	_start_from_controls()


func _parse_dev_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dev-seed="):
			_dev["seed"] = int(arg.substr(11))
		elif arg.begins_with("--dev-mode="):
			var m: String = arg.substr(11)
			_dev["mode"] = {"hvh": MODE_HVH, "hvc": MODE_HVC, "cvc": MODE_CVC}.get(m, MODE_HVC)
		elif arg.begins_with("--dev-players="):
			_dev["players"] = PLAYER_RANDOM if arg.substr(14) == "random" else PLAYER_AI
		elif arg.begins_with("--dev-turns="):
			_dev["turns"] = int(arg.substr(12))
		elif arg.begins_with("--dev-human-swaps="):
			_dev["human_turns"] = int(arg.substr(18))
		elif arg.begins_with("--dev-shot="):
			_dev["shot"] = arg.substr(11)


# --- starting a duel ---------------------------------------------------------------------------

func _start_from_controls() -> void:
	var s: int = seed_value
	if _seed_edit.text.is_valid_int():
		s = _seed_edit.text.to_int()
	start_duel(_mode_option.selected, s)


func start_duel(new_mode: int, new_seed: int) -> void:
	var r: Referee = Referee.new()
	r.setup(CLASS_IDS, new_seed)
	start_with(r, new_mode, new_seed)


## Takes a referee that is already set up (a test may have prepared the duel).
func start_with(r: Referee, new_mode: int, new_seed: int) -> void:
	referee = r
	mode = new_mode
	seed_value = new_seed
	_seed_edit.text = str(new_seed)
	_mode_option.select(new_mode)
	defs = []
	for id: StringName in referee.view_for(0).class_ids:
		defs.append(ClassLoader.load_class(id))
	_log = []
	_clear_input()
	_build_players()
	_drain_events()
	_refresh()
	_schedule()


func _build_players() -> void:
	for s: int in range(2):
		var human: bool = mode == MODE_HVH or (mode == MODE_HVC and s == 0)
		players[s] = null if human else _make_player(_player_option[s].selected, s)


func _make_player(kind: int, seat: int) -> DuelPlayer:
	if kind == PLAYER_RANDOM:
		return RandomPlayer.new(seed_value + seat)
	var script: GDScript = load(AI_PATH)
	var made: Object = script.new(seed_value + seat, {})
	return made as DuelPlayer


func _on_new_duel_pressed() -> void:
	_start_from_controls()


func _on_mode_selected(index: int) -> void:
	mode = index
	_build_players()
	_clear_input()
	_refresh()
	_schedule()


func _on_player_option(_index: int) -> void:
	if referee == null:
		return
	_build_players()
	_schedule()


# --- the computer seat -------------------------------------------------------------------------

func _is_human(seat: int) -> bool:
	return seat >= 0 and seat < players.size() and players[seat] == null


func _schedule() -> void:
	if _frozen or referee == null or referee.is_over() or _is_human(referee.active_seat()):
		_timer.stop()
		return
	if _timer.is_stopped():
		_timer.start()


func _computer_step() -> void:
	if referee == null or referee.is_over() or _frozen:
		return
	var seat: int = referee.active_seat()
	if _is_human(seat):
		return
	var pick: Dictionary = players[seat].choose(referee, seat)
	if pick.is_empty() or _submit(seat, pick) != "":
		push_error("computer seat %d gave no usable option" % seat)
		_log.append("Computer seat has no move")
		_refresh()


# --- submitting --------------------------------------------------------------------------------

## Sends `option` only when it is one of `options_for(seat)`. "" when it was applied.
func _submit(seat: int, option: Dictionary, redraw: bool = true) -> String:
	if _find_option(seat, option).is_empty():
		refused += 1
		return "not in options"
	var why: String = referee.submit(seat, option)
	if why != "":
		return why
	_clear_input()
	_drain_events()
	if redraw:
		_refresh()
	_schedule()
	return ""


func _find_option(seat: int, cmd: Dictionary) -> Dictionary:
	for o: Dictionary in referee.options_for(seat):
		if Commands.same(o, cmd):
			return o
	return {}


func _drain_events() -> void:
	for e: GameEvent in referee.take_updates(0):
		var text: String = Describe.line(e, defs)
		if text != "":
			_log.append(text)
	referee.take_updates(1)
	if _log.size() > LOG_KEEP:
		_log = _log.slice(_log.size() - LOG_KEEP)


# --- input handlers ----------------------------------------------------------------------------

func _clear_input() -> void:
	_selected = NO_CELL
	_pending_slot = -1
	_anchor_map = {}
	for b: Control in _boards:
		b.clear_marks()


func on_cell(board: int, cell: Vector2i, button: int) -> void:
	if referee == null or referee.is_over():
		return
	if button == MOUSE_BUTTON_RIGHT:
		on_cancel()
		return
	if button != MOUSE_BUTTON_LEFT or cell == NO_CELL:
		return
	var seat: int = referee.active_seat()
	if not _is_human(seat):
		return
	if _pending_slot >= 0:
		_click_anchor(seat, board, cell)
		return
	if board != seat:
		return
	if _selected == NO_CELL:
		_selected = cell
		_boards[board].selected = cell
		_boards[board].queue_redraw()
		return
	var first: Vector2i = _selected
	_selected = NO_CELL
	_boards[board].selected = NO_CELL
	_boards[board].queue_redraw()
	if first == cell:
		return
	var opt: Dictionary = _find_option(seat, Commands.swap(first, cell))
	if not opt.is_empty():
		_submit(seat, opt)


func on_skill(slot: int) -> void:
	if referee == null or referee.is_over():
		return
	var seat: int = referee.active_seat()
	if not _is_human(seat) or slot < 0 or slot > 3:
		return
	var button: Button = _kit[0][slot]
	if button.disabled:
		return
	if _pending_slot == slot:
		on_cancel()
		return
	var anchors: Array[Vector2i] = []
	var plain: Dictionary = {}
	for o: Dictionary in referee.options_for(seat):
		if not Commands.is_cast(o) or Commands.slot_of(o) != slot:
			continue
		if Commands.has_anchor(o):
			anchors.append(Commands.cell(o, "anchor"))
		else:
			plain = o
	if not plain.is_empty():
		_submit(seat, plain)
		return
	if anchors.is_empty():
		return
	_clear_input()
	_pending_slot = slot
	_anchor_map = _build_anchor_map(seat, slot, anchors)
	var target: int = _target_board(seat, slot)
	_boards[target].legal = _anchor_map
	_boards[target].queue_redraw()


func on_cancel() -> void:
	_clear_input()


func on_pass() -> void:
	if referee == null or referee.is_over():
		return
	var seat: int = referee.active_seat()
	if _is_human(seat) and _pass_button.visible and not _pass_button.disabled:
		_submit(seat, Commands.pass_turn())


func on_hover(board: int, cell: Vector2i) -> void:
	if _pending_slot < 0:
		return
	var seat: int = referee.active_seat()
	var target: int = _target_board(seat, _pending_slot)
	var outline: Array[Vector2i] = []
	if board == target and _anchor_map.has(cell):
		var anchor: Vector2i = _anchor_map[cell]
		outline = _covered(seat, _pending_slot, anchor)
	_boards[target].outline = outline
	_boards[target].queue_redraw()


func _click_anchor(seat: int, board: int, cell: Vector2i) -> void:
	if board != _target_board(seat, _pending_slot) or not _anchor_map.has(cell):
		return
	var anchor: Vector2i = _anchor_map[cell]
	var slot: int = _pending_slot
	_submit(seat, Commands.cast(slot, anchor))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and k.keycode == KEY_ESCAPE:
			on_cancel()


## 0 or 1: the board a pending skill's anchor is picked on.
func _target_board(seat: int, slot: int) -> int:
	if defs[seat].skills[slot].anchor == SkillDef.ANCHOR_OWN_CELL:
		return seat
	return 1 - seat


## The cells the first anchored step covers when cast at `anchor`.
func _covered(seat: int, slot: int, anchor: Vector2i) -> Array[Vector2i]:
	var def: ClassDef = defs[seat]
	var board: BoardData = view.boards[_target_board(seat, slot)]
	for st: Dictionary in def.skills[slot].steps:
		var area: Variant = st.get("area", null)
		if typeof(area) != TYPE_DICTIONARY:
			continue
		var ad: Dictionary = area
		match str(ad.get("kind", "")):
			"pattern":
				return Areas.pattern_cells(def.pattern, anchor, board.cols, board.rows, 0)
			"row":
				return board.row_cells(anchor.y)
			"column":
				return board.column_cells(anchor.x)
			"cell":
				return [anchor]
	return [anchor]


## Every cell a click may land on, mapped to the option anchor it stands for: an anchor maps to
## itself first, then the other cells its area covers (a Fencer row anchor is column 0).
func _build_anchor_map(seat: int, slot: int, anchors: Array[Vector2i]) -> Dictionary:
	var map: Dictionary = {}
	for a: Vector2i in anchors:
		map[a] = a
	for a: Vector2i in anchors:
		for c: Vector2i in _covered(seat, slot, a):
			if not map.has(c):
				map[c] = a
	return map


# --- drawing the state -------------------------------------------------------------------------

func _refresh() -> void:
	var active: int = referee.active_seat()
	view = referee.view_for(maxi(active, 0))
	for i: int in range(2):
		_boards[i].set_board(view.boards[i])
	for s: int in range(2):
		_refresh_panel(s)
	var over: bool = referee.is_over()
	var other: int = 1 - maxi(active, 0)
	_turn_label.text = "Turn %d: %s" % [view.turn, defs[maxi(active, 0)].name] if not over else "Turn %d" % view.turn
	_refresh_kit(0, maxi(active, 0), over)
	_refresh_kit(1, other, over)
	var only_pass: bool = view.options.size() == 1 and Commands.is_pass(view.options[0])
	_pass_button.visible = only_pass and not over
	_pass_button.disabled = not _is_human(active)
	var shown: Array[String] = _log.slice(maxi(_log.size() - LOG_LINES, 0))
	_log_label.text = "\n".join(shown)
	_end_panel.visible = over
	if over:
		_winner_label.text = defs[referee.winner()].name if referee.winner() >= 0 else "Draw"


func _refresh_panel(s: int) -> void:
	var data: SeatData = view.seats[s]
	var p: Node = get_node("Panel%d" % s)
	var name_label: Label = p.get_node("Name")
	name_label.text = defs[s].name
	name_label.add_theme_color_override("font_color", Color.WHITE if s == referee.active_seat() else Color(TEXT_HEX))
	p.get_node("Hp").text = "%d/%d" % [data.hp, data.max_hp]
	p.get_node("Guard").text = "Guard %d" % data.guard if data.guard > 0 else ""
	for i: int in range(Gem.MANA_COUNT):
		var colour: int = Gem.from_mana_index(i)
		var cap: int = rules.cap(data.has_affinity(colour))
		p.get_node("Mana%d" % i).text = "%d/%d" % [data.mana[i], cap]
	var parts: Array[String] = []
	if data.ward:
		parts.append("Ward")
	if data.riposte_turns > 0:
		parts.append("Riposte %d" % data.riposte_turns)
	if data.daze_turns > 0:
		parts.append("Daze %d" % data.daze_turns)
	if data.hex_turns > 0:
		parts.append("Hex %s %d" % [Gem.name_of(data.hex_colour), data.hex_turns])
	var status: Label = p.get_node("Status")
	status.text = "  ".join(parts)
	status.tooltip_text = "\n".join(Hovers.keyword_lines(status.text))


## Row `a` of buttons (0 the seat to move, 1 the other) shows `seat`'s class.
func _refresh_kit(a: int, seat: int, over: bool) -> void:
	var def: ClassDef = defs[seat]
	var data: SeatData = view.seats[seat]
	_kit_head[a].text = def.name
	var mine: bool = a == 0 and not over
	var human: bool = mine and _is_human(seat)
	var casts: Dictionary = {}
	if mine:
		for o: Dictionary in view.options:
			if Commands.is_cast(o):
				casts[Commands.slot_of(o)] = true
	for s: int in range(4):
		var skill: SkillDef = def.skills[s]
		var b: Button = _kit[a][s]
		var castable: bool = casts.has(s)
		b.disabled = not (human and castable)
		b.modulate = Color(1, 1, 1, 0.55) if not mine else (Color(1, 1, 1, 0.75) if b.disabled else Color(1, 1, 1, 1))
		var tip: String = Hovers.skill_hover(skill.text)
		if mine and not castable:
			tip = _reason(data, s, skill) + "\n" + tip
		b.tooltip_text = tip
		var rt: RichTextLabel = b.get_node("Text")
		rt.text = _skill_markup(skill, TEXT_HEX)


func _skill_markup(skill: SkillDef, colour: String) -> String:
	var text: String = "[color=%s]%s[/color]" % [colour, skill.name]
	for i: int in range(Gem.MANA_COUNT):
		if skill.cost[i] > 0:
			text += "  [color=%s]%d[/color]" % [MANA_HEX[i], skill.cost[i]]
	return text


func _reason(data: SeatData, slot: int, skill: SkillDef) -> String:
	if data.daze_turns > 0:
		return "Dazed"
	if data.cooldowns[slot] > 0:
		return "Cooldown %d" % data.cooldowns[slot]
	if data.extra_turn_cast_runs[slot] == view.run:
		return "Cast this run"
	if not Economy.can_pay(data, skill.cost):
		var need: Array[String] = []
		for i: int in range(Gem.MANA_COUNT):
			if skill.cost[i] > data.mana[i]:
				need.append("%d %s" % [skill.cost[i], Gem.name_of(Gem.from_mana_index(i))])
		return "Cannot pay: needs " + ", ".join(need)
	return "No legal target"


# --- dev run -----------------------------------------------------------------------------------

func _run_dev() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	var human_run: bool = _dev.has("human_turns")
	_frozen = not human_run
	var default_mode: int = MODE_HVC if human_run else MODE_CVC
	var new_mode: int = int(_dev.get("mode", default_mode))
	start_duel(new_mode, int(_dev.get("seed", seed_value)))
	var reason: String = ""
	if human_run:
		reason = await _play_human_turns(int(_dev["human_turns"]))
	elif _dev.has("turns"):
		reason = _autoplay(int(_dev["turns"]))
	_refresh()
	if reason == "" and _dev.has("turns") and int(_dev["turns"]) == 0 and not referee.is_over():
		reason = "the duel did not end"
	if not _dev.has("shot"):
		_finish(reason)
		return
	await get_tree().create_timer(0.3).timeout
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(640, 360):
		reason += "image is %s, not 640x360; " % img.get_size()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var err: int = img.save_png(str(_dev["shot"]))
	if err != OK:
		reason += "save failed %d; " % err
	_finish(reason)


func _finish(reason: String) -> void:
	print("turn %d, duel over: %s, winner: %d, commands: %d" % [view.turn, str(referee.is_over()), referee.winner(), referee.history.size()])
	if reason == "":
		print("SPIKE RESULT: PASS")
		get_tree().quit(0)
	else:
		print("SPIKE RESULT: FAIL ", reason)
		get_tree().quit(1)


## Waits on timers until a human seat is to move or the duel is over. False after `seconds`.
func _wait_for_human(seconds: float) -> bool:
	var waited: float = 0.0
	while not referee.is_over() and not _is_human(referee.active_seat()):
		if waited > seconds:
			return false
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return true


## Dev: plays `count` human turns through the click handlers (a legal swap, else the first option),
## the computer answering through the real timer.
func _play_human_turns(count: int) -> String:
	for i: int in range(count):
		if not await _wait_for_human(30.0):
			return "the computer did not hand the turn back within 30 s (human turn %d)" % i
		if referee.is_over():
			break
		var seat: int = referee.active_seat()
		var opt: Dictionary = {}
		for o: Dictionary in referee.options_for(seat):
			if Commands.is_swap(o):
				opt = o
				break
		if not opt.is_empty():
			on_cell(seat, Commands.cell(opt, "a"), MOUSE_BUTTON_LEFT)
			on_cell(seat, Commands.cell(opt, "b"), MOUSE_BUTTON_LEFT)
		else:
			on_pass()
	if not await _wait_for_human(30.0):
		return "the computer did not hand the turn back after the last human turn"
	var computer_moves: int = 0
	for h: Dictionary in referee.history:
		if not _is_human(int(h["seat"])):
			computer_moves += 1
	if computer_moves == 0:
		return "the computer never moved"
	return ""


## Plays computer seats with no delay until turn `limit` has been played, or to the end for 0.
func _autoplay(limit: int) -> String:
	if mode != MODE_CVC:
		return "autoplay needs computer against computer"
	var sent: int = 0
	while not referee.is_over():
		if limit > 0 and referee.view_for(referee.active_seat()).turn > limit:
			break
		var seat: int = referee.active_seat()
		var pick: Dictionary = players[seat].choose(referee, seat)
		if pick.is_empty():
			return "seat %d gave no option" % seat
		var why: String = _submit(seat, pick, false)
		if why != "":
			return "seat %d submit refused: %s" % [seat, why]
		sent += 1
		if sent > COMMAND_CAP:
			return "more than %d commands" % COMMAND_CAP
	return ""
