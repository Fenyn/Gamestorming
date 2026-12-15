extends Control
## The duel screen. It drives one `Referee` and submits only commands that are in `options_for`.
## Classes, players and seed come from `Session`. Dev flags (after `--`): --dev-mode=cvc|hvc|hvh,
## --dev-players=ai|random, --dev-seed=N, --dev-classes=a,b, --dev-turns=N (computer against
## computer, 0 plays to the end), --dev-human-swaps=N, --dev-hover=<slot>, --dev-alt (holds Alt),
## --dev-shot=<absolute png path>, --dev-speed=<factor>, --dev-anim=on|off (off unless given),
## --dev-sheet=<absolute png path> with --dev-sheet-turn=<n> (plays to turn n without animation, then
## plays that one command animated and saves a contact sheet of the screen every second frame; more
## sheets get _2, _3 before the extension), --dev-crop=x,y,w,h (the sheet's frame area),
## --dev-sheet-scale=1|2 (each frame drawn that many times larger, nearest), --dev-sheet-commands=N
## (animate N commands in a row), --dev-sheet-every=N (every N-th frame, default 2),
## --dev-sheet-find=<what> with --dev-sheet-skip=K (instead of a turn,
## the K-th computer command whose update has: cascade (3+ waves from a swap), skull (skull damage
## Guard does not touch), guard (skull damage Guard takes some of), extra (an Extra turn), cast (a cast
## with no anchor), cast=<skill id>).
## Run sheets with --fixed-fps 60.
##
## A command plays as motion: `_submit` sends it to the referee, takes the update once, and the
## presenter draws it while input is locked (`_busy`). A click or Space or Enter then skips the play.
## When it ends the screen redraws everything from the view, shows the command's rows in the feed and
## outlines what it touched, then `input_ready` fires and the computer timer may start.

signal input_ready
## A click that did nothing: a swap that is not an option, a shut skill, a cell that is no anchor.
signal click_refused

const Describe = preload("res://scripts/duel/describe.gd")
const Hovers = preload("res://scripts/duel/hovers.gd")
const SeatPanel = preload("res://scripts/ui/seat_panel.gd")
const TurnLabel = preload("res://scripts/ui/turn_label.gd")
const HoverPanel = preload("res://scripts/ui/hover_panel.gd")
const SkillCard = preload("res://scripts/ui/skill_card.gd")
const EventFeed = preload("res://scripts/ui/event_feed.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const SkillButton = preload("res://scripts/ui/skill_button.gd")
const LastMove = preload("res://scripts/duel/last_move.gd")
const Presenter = preload("res://scripts/duel/presenter.gd")
const Beat = preload("res://scripts/duel/anim/beat.gd")
const Portraits = preload("res://scripts/duel/portraits.gd")
const FloatQueue = preload("res://scripts/duel/float_queue.gd")
const FxOverlay = preload("res://scripts/duel/fx/fx_overlay.gd")
const ContactSheet = preload("res://scripts/duel/contact_sheet.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")

const AI_PATH: String = "res://ai/ai_player.gd"
const ICON_DIR: String = "res://assets/icons/skills/"
## Seconds at the play's own speed that a word chip, a pained face and a cast face stay.
const CHIP_LIFE: float = 0.6
const CHIP_FADE_AT: float = 0.4
const CHIP_POP: float = 0.08
const HURT_LIFE: float = 0.4
const CAST_LIFE: float = 0.45
## Pixels a second Guard's numbers rise: they start beside the Guard mark, near the panel's top edge.
const GUARD_FLOAT_RISE: float = 6.0
const FAST_SPEED: float = 2.0
const SHEET_STEP: float = 1.0 / 60.0
const SHEET_FRAME_CAP: int = 3000
const IDLE_WAIT: float = 30.0
const COMMAND_CAP: int = 5000
const NO_CELL: Vector2i = Vector2i(-1, -1)
const SHOT_WAIT: float = 0.3
const HOVER_X: int = 217
const HOVER_TOP: int = 36
const HOVER_GAP: int = 4
const KIT_TOP: int = 122
const KIT_STEP: int = 44
const KIT_HEIGHT: int = 40
## The keyword box sits beside the card over the hovered kit's own board, lined up with that board's
## frame, and stays above KEYS_BOTTOM.
const KEYS_X: Array[int] = [12, 426]
const KEYS_BOTTOM: int = 358
const NO_MOVE: String = "Computer seat has no move"
const STATUS_ICONS: Dictionary = {
	&"guard": "res://assets/icons/skills/bulwark.png",
	&"ward": "res://assets/icons/ui/ward.png",
	&"riposte": "res://assets/icons/skills/riposte.png",
	&"daze": "res://assets/icons/ui/daze.png",
	&"hex": "res://assets/marks/hex.png",
}
## Mana rows after the class's affinity colours.
const REST_ORDER: Array[int] = [Gem.RED, Gem.YELLOW, Gem.GREEN, Gem.BLUE]

## A test sets this false before adding the screen, then calls `start_with`.
var autostart: bool = true
var referee: Referee = null
var defs: Array[ClassDef] = []
var rules: GameRules = null
var seed_value: int = 1
## HUMAN, AI or RANDOM behind each seat.
var kinds: Array[StringName] = [Session.HUMAN, Session.AI]
var class_ids: Array[StringName] = [&"mason", &"fencer"]
var players: Array[DuelPlayer] = [null, null]
var view: SeatView = null
## Commands the screen refused to send because they were not in `options_for`.
var refused: int = 0
## "normal", "fast" or "off" (the Animation setting). `start_duel` takes it from the settings file;
## `start_with` applies whatever it holds.
var animation: String = "normal"
## Multiplies the presenter's speed (--dev-speed).
var speed_scale: float = 1.0
## Where `start_duel` reads the Animation setting from.
var settings_path: String = SettingsStore.PATH

var _busy: bool = false
var _epoch: int = 0
## Per seat: HP's numbers (damage, heal) rise from the HP bar, Guard's from the Guard mark.
var _floats: Array[FloatQueue] = []
var _guard_floats: Array[FloatQueue] = []
var _chip_age: Array[float] = [-1.0, -1.0]
var _chip_text: Array[String] = ["", ""]
var _pose: Array[StringName] = [Portraits.IDLE, Portraits.IDLE]
var _pose_left: Array[float] = [0.0, 0.0]
var _end_pose: Array[StringName] = [Portraits.IDLE, Portraits.IDLE]
var _dev_ai: Array[DuelPlayer] = [null, null]
var _plan: Array[String] = []
## The kit button flashing for a cast beat (seat, slot), and whether it was shut before.
var _flash: Vector2i = NO_CELL
var _flash_was_closed: bool = false

var _selected: Vector2i = NO_CELL
var _pending_slot: int = -1
var _anchor_map: Dictionary = {}
var _alt: bool = false
var _frozen: bool = false
var _paused: bool = false
var _dev: Dictionary = {}
var _hover_board: int = -1
var _hover_cell: Vector2i = NO_CELL
var _hover_skill: Vector2i = NO_CELL
var _hover_chip_seat: int = -1
var _hover_chip_key: StringName = &""

@onready var _boards: Array[BoardView] = [$BoardLeft, $BoardRight]
@onready var _last: Array[LastMove] = [$BoardLeft/Last, $BoardRight/Last]
@onready var _seats: Array[SeatPanel] = [$SeatLeft, $SeatRight]
@onready var _turn_label: TurnLabel = $TurnLabel
@onready var _hover: HoverPanel = $HoverPanel
@onready var _card: SkillCard = $SkillCard
@onready var _feed: EventFeed = $Feed
@onready var _timer: Timer = $ComputerTimer
@onready var presenter: Presenter = $Presenter
@onready var _overlay: FxOverlay = $FxOverlay
@onready var _pass_button: Button = $PassButton
@onready var _end_panel: Control = $EndPanel
@onready var _winner_label: Label = $EndPanel/Winner
@onready var _pause_panel: Control = $PausePanel
@onready var _kit: Array[Array] = [
	[$Kit/Left0, $Kit/Left1, $Kit/Left2, $Kit/Left3],
	[$Kit/Right0, $Kit/Right1, $Kit/Right2, $Kit/Right3]]


func _ready() -> void:
	rules = GameRules.load_default()
	for i: int in range(2):
		_seats[i].chip_hovered.connect(_on_chip_hovered.bind(i))
		_boards[i].cell_pressed.connect(on_cell)
		_boards[i].cell_hovered.connect(on_hover)
		for s: int in range(4):
			var b: SkillButton = _kit[i][s]
			b.pressed.connect(_on_kit_pressed.bind(i, s))
			b.hovered.connect(_on_kit_hovered.bind(i, s))
	_pass_button.pressed.connect(on_pass)
	$EndPanel/Rematch.pressed.connect(_on_new_duel)
	$EndPanel/Title.pressed.connect(_on_title)
	$PausePanel/Box/Resume.pressed.connect(_on_resume)
	$PausePanel/Box/NewDuel.pressed.connect(_on_new_duel)
	$PausePanel/Box/Title.pressed.connect(_on_title)
	_timer.timeout.connect(_computer_step)
	presenter.bind_boards(_boards)
	presenter.bind_overlay(_overlay)
	presenter.anchor_for = _anchor_for
	presenter.on_hp = _on_present_hp
	presenter.on_mana = _on_present_mana
	presenter.on_mana_gain = _on_present_gain
	presenter.on_hit = _on_present_hit
	presenter.on_status = _on_present_status
	presenter.on_float = _on_present_float
	presenter.on_seat = _on_present_seat
	presenter.beat_started.connect(_on_beat_started)
	presenter.beat_finished.connect(_on_beat_finished)
	_floats = [FloatQueue.new(_seats[0].float_anchor()), FloatQueue.new(_seats[1].float_anchor())]
	_guard_floats = [FloatQueue.new(_seats[0].guard_float_anchor(), GUARD_FLOAT_RISE), FloatQueue.new(_seats[1].guard_float_anchor(), GUARD_FLOAT_RISE)]
	_parse_dev_args()
	_apply_dev_choices()
	if _dev.has("shot") or _dev.has("turns") or _dev.has("human_turns") or _dev.has("sheet"):
		_run_dev()
		return
	if autostart:
		start_duel(int(_dev.get("seed", Session.seed_value)))


func _parse_dev_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dev-seed="):
			_dev["seed"] = int(arg.substr(11))
		elif arg.begins_with("--dev-mode="):
			_dev["mode"] = arg.substr(11)
		elif arg.begins_with("--dev-players="):
			_dev["players"] = arg.substr(14)
		elif arg.begins_with("--dev-classes="):
			_dev["classes"] = arg.substr(14)
		elif arg.begins_with("--dev-turns="):
			_dev["turns"] = int(arg.substr(12))
		elif arg.begins_with("--dev-human-swaps="):
			_dev["human_turns"] = int(arg.substr(18))
		elif arg.begins_with("--dev-hover="):
			_dev["hover"] = int(arg.substr(12))
		elif arg.begins_with("--dev-turn-label="):
			_dev["turn_label"] = int(arg.substr(17))
		elif arg == "--dev-pause":
			_dev["pause"] = true
		elif arg == "--dev-alt":
			_dev["alt"] = true
		elif arg.begins_with("--dev-shot="):
			_dev["shot"] = arg.substr(11)
		elif arg.begins_with("--dev-speed="):
			_dev["speed"] = float(arg.substr(12))
		elif arg.begins_with("--dev-anim="):
			_dev["anim"] = arg.substr(11)
		elif arg.begins_with("--dev-sheet="):
			_dev["sheet"] = arg.substr(12)
		elif arg.begins_with("--dev-sheet-turn="):
			_dev["sheet_turn"] = int(arg.substr(17))
		elif arg.begins_with("--dev-sheet-scale="):
			_dev["sheet_scale"] = clampi(int(arg.substr(18)), 1, 2)
		elif arg.begins_with("--dev-sheet-commands="):
			_dev["sheet_commands"] = maxi(int(arg.substr(21)), 1)
		elif arg.begins_with("--dev-sheet-find="):
			_dev["sheet_find"] = arg.substr(17)
		elif arg.begins_with("--dev-sheet-skip="):
			_dev["sheet_skip"] = maxi(int(arg.substr(17)), 0)
		elif arg.begins_with("--dev-sheet-every="):
			_dev["sheet_every"] = maxi(int(arg.substr(18)), 1)
		elif arg.begins_with("--dev-crop="):
			_dev["crop"] = arg.substr(11)
	var dev_run: bool = _dev.has("human_turns") or _dev.has("turns") or _dev.has("shot") or _dev.has("sheet")
	if not _dev.has("mode") and dev_run:
		_dev["mode"] = "hvc" if _dev.has("human_turns") else "cvc"
	if _dev.has("speed"):
		speed_scale = maxf(float(_dev["speed"]), 0.01)
	if not _dev.is_empty():
		animation = "normal" if str(_dev.get("anim", "off")) == "on" else "off"


## Classes and the player kinds: the session's, then the dev flags over them.
func _apply_dev_choices() -> void:
	class_ids = []
	for id: StringName in Session.class_ids:
		class_ids.append(id)
	kinds = []
	for k: StringName in Session.players:
		kinds.append(k)
	if _dev.has("classes"):
		var parts: PackedStringArray = str(_dev["classes"]).split(",")
		if parts.size() == 2:
			class_ids = [StringName(parts[0]), StringName(parts[1])]
	var computer: StringName = Session.AI
	for k: StringName in kinds:
		if k != Session.HUMAN:
			computer = k
	if _dev.has("players"):
		computer = Session.RANDOM if str(_dev["players"]) == "random" else Session.AI
	if _dev.has("mode"):
		match str(_dev["mode"]):
			"hvh":
				kinds = [Session.HUMAN, Session.HUMAN]
			"cvc":
				kinds = [computer, computer]
			_:
				kinds = [Session.HUMAN, computer]
	elif _dev.has("players"):
		for i: int in range(kinds.size()):
			if kinds[i] != Session.HUMAN:
				kinds[i] = computer


# --- starting a duel ---------------------------------------------------------------------------

## A new duel of the current classes and players. Seed 0 picks one from the clock; the seed used is
## written to `Session.seed_value`.
func start_duel(new_seed: int) -> void:
	var s: int = new_seed if new_seed != 0 else _clock_seed()
	Session.seed_value = s
	if _dev.is_empty():
		animation = str(SettingsStore.load_from(settings_path)["animation"])
	var r: Referee = Referee.new()
	r.setup(class_ids, s)
	start_with(r, kinds, s)


func _clock_seed() -> int:
	var t: int = int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()
	return maxi(t % 2147483647, 1)


## Takes a referee that is already set up (a test may have prepared the duel).
func start_with(r: Referee, new_kinds: Array[StringName], new_seed: int) -> void:
	_epoch += 1
	_busy = false
	_timer.stop()
	referee = r
	kinds = new_kinds
	seed_value = new_seed
	Session.last_winner = -1
	defs = []
	class_ids = []
	for id: StringName in referee.view_for(0).class_ids:
		defs.append(ClassLoader.load_class(id))
		class_ids.append(id)
	_feed.clear()
	_set_paused(false)
	_hover_board = -1
	_hover_cell = NO_CELL
	_hover_skill = NO_CELL
	_clear_input()
	_clear_fx()
	_clear_last()
	_build_players()
	_drain_events()
	_apply_animation()
	_refresh()
	presenter.reset(referee.view_for(0))
	_schedule()


func _apply_animation() -> void:
	presenter.animate = animation != "off"
	presenter.speed = (FAST_SPEED if animation == "fast" else 1.0) * speed_scale
	for seat: SeatPanel in _seats:
		seat.fx_speed = presenter.speed


## Leaving the screen (Title from the pause panel) while a play runs: the presenter's next frame
## would ask a node that is out of the tree for its tree, so the play is told to end first.
func _exit_tree() -> void:
	_epoch += 1
	if presenter != null:
		presenter.skip()


func _clear_last() -> void:
	var none: Array[Vector2i] = []
	for node: LastMove in _last:
		node.show_cells(none)


func _build_players() -> void:
	for s: int in range(2):
		players[s] = null if kinds[s] == Session.HUMAN else _make_player(kinds[s], s)


func _make_player(kind: StringName, seat: int) -> DuelPlayer:
	if kind == Session.RANDOM:
		return RandomPlayer.new(seed_value + seat)
	var script: GDScript = load(AI_PATH)
	var made: Object = script.new(seed_value + seat, {})
	return made as DuelPlayer


func _on_new_duel() -> void:
	start_duel(0)


func _on_title() -> void:
	Session.goto(Session.TITLE_SCENE)


# --- pause -------------------------------------------------------------------------------------

## Escape: cancels a pending pick first; with nothing to cancel it opens or closes the pause panel.
func on_escape() -> void:
	if referee == null:
		return
	if _paused:
		_on_resume()
		return
	if _pending_slot >= 0 or _selected != NO_CELL:
		on_cancel()
		return
	if referee.is_over():
		return
	_set_paused(true)


func _on_resume() -> void:
	_set_paused(false)
	_schedule()


func _set_paused(on: bool) -> void:
	_paused = on
	_pause_panel.visible = on
	if on:
		_timer.stop()
		_hover_skill = NO_CELL
		_hover_cell = NO_CELL
		_hover_chip_seat = -1
		_update_hover()


# --- the computer seat -------------------------------------------------------------------------

func _is_human(seat: int) -> bool:
	return seat >= 0 and seat < players.size() and players[seat] == null


func _schedule() -> void:
	if _busy or _frozen or _paused or referee == null or referee.is_over() or _is_human(referee.active_seat()):
		_timer.stop()
		return
	if _timer.is_stopped():
		_timer.start()


func _computer_step() -> void:
	if referee == null or referee.is_over() or _frozen or _paused or _busy:
		return
	var seat: int = referee.active_seat()
	if _is_human(seat):
		return
	var pick: Dictionary = players[seat].choose(referee, seat)
	if pick.is_empty() or _submit(seat, pick) != "":
		push_error("computer seat %d gave no usable option" % seat)
		_feed.push([Describe.message_row(NO_MOVE)] as Array[Dictionary])
		_refresh()


# --- submitting --------------------------------------------------------------------------------

## Sends `option` only when it is one of `options_for(seat)`. "" when it was applied. Every applied
## command, a human's or the computer's, plays as motion, then marks what it touched and reschedules
## the computer. With `redraw` false (dev autoplay) nothing is drawn.
func _submit(seat: int, option: Dictionary, redraw: bool = true) -> String:
	if _busy:
		return "busy"
	if _find_option(seat, option).is_empty():
		refused += 1
		return "not in options"
	var touched_board: int = -1
	var touched: Array[Vector2i] = []
	if Commands.is_swap(option):
		touched_board = seat
		touched = [Commands.cell(option, "a"), Commands.cell(option, "b")]
	elif Commands.is_cast(option) and Commands.has_anchor(option):
		var slot: int = Commands.slot_of(option)
		touched_board = _target_board(seat, slot)
		touched = _covered(seat, slot, Commands.cell(option, "anchor"))
	var why: String = referee.submit(seat, option)
	if why != "":
		return why
	_clear_input()
	var update: Array[GameEvent] = referee.take_updates(0)
	referee.take_updates(1)
	var rows: Array[Dictionary] = Describe.rows_for(update, defs)
	if not redraw:
		_set_last(touched_board, touched)
		_feed.push(rows)
		_schedule()
		return ""
	_busy = true
	_clear_last()
	_present(update, rows, touched_board, touched)
	return ""


## Plays one command's update, then syncs the screen from the view. With animation off the whole
## call finishes before it returns. A new duel started meanwhile ends it with nothing more written.
func _present(update: Array[GameEvent], rows: Array[Dictionary], touched_board: int, touched: Array[Vector2i]) -> void:
	var epoch: int = _epoch
	await presenter.play(update, referee.view_for(0))
	if epoch != _epoch:
		return
	_busy = false
	_refresh()
	_set_last(touched_board, touched)
	_feed.push(rows)
	_schedule()
	input_ready.emit()


func _set_last(board: int, cells: Array[Vector2i]) -> void:
	var none: Array[Vector2i] = []
	for i: int in range(2):
		_last[i].show_cells(cells if i == board else none)


## True while a command's update plays and input is locked.
func is_busy() -> bool:
	return _busy


## True when nothing plays and no effect of any kind is left on screen (`_fx_idle`).
func is_at_rest() -> bool:
	return not _busy and _fx_idle()


## Stops the play that is running and clears what it drew. A click or Space or Enter does this.
func skip_play() -> void:
	if not _busy:
		return
	presenter.skip()
	_clear_fx()


func _find_option(seat: int, cmd: Dictionary) -> Dictionary:
	for o: Dictionary in referee.options_for(seat):
		if Commands.same(o, cmd):
			return o
	return {}


## The events waiting when a duel starts (the setup): nothing acted, so the feed gets no row.
func _drain_events() -> void:
	_feed.push(Describe.rows_for(referee.take_updates(0), defs))
	referee.take_updates(1)


# --- input handlers ----------------------------------------------------------------------------

func _clear_input() -> void:
	_selected = NO_CELL
	_pending_slot = -1
	_anchor_map = {}
	for b: BoardView in _boards:
		b.clear_marks()
	_sync_armed()


func _sync_armed() -> void:
	var active: int = -1 if referee == null else referee.active_seat()
	for seat: int in range(2):
		for slot: int in range(4):
			var b: SkillButton = _kit[seat][slot]
			b.armed = seat == active and slot == _pending_slot


func on_cell(board: int, cell: Vector2i, button: int) -> void:
	if referee == null or _paused:
		return
	if _busy:
		if button == MOUSE_BUTTON_LEFT:
			skip_play()
		return
	if referee.is_over():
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
		return
	var first: Vector2i = _selected
	_selected = NO_CELL
	_boards[board].selected = NO_CELL
	if first == cell:
		return
	var opt: Dictionary = _find_option(seat, Commands.swap(first, cell))
	if not opt.is_empty():
		_submit(seat, opt)
	else:
		click_refused.emit()


func _on_kit_pressed(seat: int, slot: int) -> void:
	if _busy:
		skip_play()
		return
	if referee != null and seat == referee.active_seat():
		on_skill(slot)


func on_skill(slot: int) -> void:
	if referee == null or referee.is_over() or _paused or _busy:
		return
	var seat: int = referee.active_seat()
	if not _is_human(seat) or slot < 0 or slot > 3:
		return
	var button: SkillButton = _kit[seat][slot]
	if button.closed:
		click_refused.emit()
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
	_sync_armed()
	_update_hover()


func on_cancel() -> void:
	_clear_input()
	_update_hover()


func on_pass() -> void:
	if referee == null or _paused:
		return
	if _busy:
		skip_play()
		return
	if referee.is_over():
		return
	var seat: int = referee.active_seat()
	if _is_human(seat) and _pass_button.visible and not _pass_button.disabled:
		_submit(seat, Commands.pass_turn())


func on_hover(board: int, cell: Vector2i) -> void:
	_hover_board = board
	_hover_cell = cell
	if _pending_slot >= 0:
		var seat: int = referee.active_seat()
		var target: int = _target_board(seat, _pending_slot)
		var outline: Array[Vector2i] = []
		if board == target and _anchor_map.has(cell):
			var anchor: Vector2i = _anchor_map[cell]
			outline = _covered(seat, _pending_slot, anchor)
		_boards[target].outline = outline
	_update_hover()


func _on_kit_hovered(over: bool, seat: int, slot: int) -> void:
	if over:
		_hover_skill = Vector2i(seat, slot)
	elif _hover_skill == Vector2i(seat, slot):
		_hover_skill = NO_CELL
	_update_hover()


func _click_anchor(seat: int, board: int, cell: Vector2i) -> void:
	if board != _target_board(seat, _pending_slot) or not _anchor_map.has(cell):
		click_refused.emit()
		return
	var anchor: Vector2i = _anchor_map[cell]
	_submit(seat, Commands.cast(_pending_slot, anchor))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			on_escape()
		elif k.pressed and not k.echo and _busy and not _paused and (k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
			skip_play()
			get_viewport().set_input_as_handled()


## Alt is read before any control can take it, so the keyword box follows the key wherever focus is.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.keycode == KEY_ALT and not k.echo:
			on_alt(k.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		on_alt(false)


## Alt held: the skill card shows its keyword box; released, the box hides.
func on_alt(held: bool) -> void:
	_alt = held
	if _card != null:
		_card.set_detail(held)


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
	var active: int = maxi(referee.active_seat(), 0)
	var over: bool = referee.is_over()
	view = referee.view_for(active)
	_set_end_poses(referee.winner(), over)
	for i: int in range(2):
		_boards[i].set_board(view.boards[i])
		_refresh_seat(i, active, over)
		_refresh_kit(i, active, over)
	_turn_label.set_turn(view.turn)
	var only_pass: bool = view.options.size() == 1 and Commands.is_pass(view.options[0])
	_pass_button.visible = only_pass and not over
	_pass_button.disabled = not _is_human(active)
	_end_panel.visible = over
	if over:
		var winner: int = referee.winner()
		_winner_label.text = defs[winner].name if winner >= 0 else "Draw"
		Session.last_winner = winner
	_update_hover()


func _refresh_seat(seat: int, active: int, over: bool) -> void:
	var data: SeatData = view.seats[seat]
	var def: ClassDef = defs[seat]
	var caps: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	for i: int in range(Gem.MANA_COUNT):
		caps[i] = rules.cap(data.has_affinity(Gem.from_mana_index(i)))
	_seats[seat].show_seat(data, caps, _mana_order(def), def.name, _face(seat))
	_seats[seat].set_active(seat == active and not over)


## The class's affinity colours in the class file's order, then the others.
func _mana_order(def: ClassDef) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for g: int in def.affinity:
		order.append(g)
	for g: int in REST_ORDER:
		if not order.has(g):
			order.append(g)
	return order


## The portrait for the seat's pose: the end of the duel's glad and sad frames over a passing pose.
func _face(seat: int) -> Texture2D:
	var pose: StringName = _end_pose[seat] if _end_pose[seat] != Portraits.IDLE else _pose[seat]
	return Portraits.texture_for(defs[seat].id, pose)


func _apply_faces() -> void:
	if defs.size() < 2:
		return
	for seat: int in range(2):
		_seats[seat].set_portrait(_face(seat))


## Glad for the winner, sad for the loser; both plain in a draw or while the duel runs.
func _set_end_poses(winner: int, over: bool) -> void:
	for seat: int in range(2):
		if not over or winner < 0:
			_end_pose[seat] = Portraits.IDLE
		else:
			_end_pose[seat] = Portraits.WIN if seat == winner else Portraits.LOSE


func _icon(id: StringName) -> Texture2D:
	var path: String = ICON_DIR + String(id) + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Column `seat` of buttons shows that seat's class. Only the seat to move, when a person sits
## behind it, has castable buttons.
func _refresh_kit(seat: int, active: int, over: bool) -> void:
	var def: ClassDef = defs[seat]
	var data: SeatData = view.seats[seat]
	var mine: bool = seat == active and not over
	var casts: Dictionary = {}
	if mine:
		for o: Dictionary in view.options:
			if Commands.is_cast(o):
				casts[Commands.slot_of(o)] = true
	for s: int in range(4):
		var skill: SkillDef = def.skills[s]
		var b: SkillButton = _kit[seat][s]
		b.set_skill(skill.name, _icon(skill.id), skill.cost)
		b.set_shortfall(Hovers.shortfall(skill.cost, data.mana))
		b.closed = not (mine and _is_human(seat) and casts.has(s))
		b.cooldown = data.cooldowns[s]
		b.armed = mine and _pending_slot == s


## The header chip of a skill's card: why the button is shut, or "" (a cost the seat cannot meet shows
## on the pips instead). Dazed and a running cooldown show for either seat; Cast this run and No
## target only for the person to move.
func _skill_reason(seat: int, slot: int) -> String:
	var b: SkillButton = _kit[seat][slot]
	var to_move: bool = seat == referee.active_seat() and not referee.is_over() and _is_human(seat)
	return Hovers.closed_reason(view, seat, slot, defs[seat], b.closed, to_move)


# --- what the presenter drives -------------------------------------------------------------------

## While an update plays the seat panels change only through these, at the moment the motion says.
func _on_present_hp(seat: int, hp: int, guard: int) -> void:
	_seats[seat].set_hp(hp, presenter.display.seats[seat].max_hp)
	_seats[seat].set_guard(guard)


func _on_present_mana(seat: int, colour: int, total: int) -> void:
	_seats[seat].set_mana_value(colour, total, _cap(seat, colour))


## Mana arriving with its motes: the row flashes, counts up and shows `+gained`.
func _on_present_gain(seat: int, colour: int, total: int, gained: int) -> void:
	_seats[seat].gain_mana(colour, total, _cap(seat, colour), gained)


## A hit landing: Guard's share and HP's share each come on their own. A seat that loses HP shows its
## pained face.
func _on_present_hit(seat: int, hp: int, guard: int, hp_lost: int, guard_lost: int) -> void:
	_seats[seat].take_hit(hp, presenter.display.seats[seat].max_hp, guard, hp_lost, guard_lost)
	if hp_lost > 0:
		_set_pose(seat, Portraits.HURT, HURT_LIFE)


func _on_present_status(seat: int, key: StringName, count: int) -> void:
	_seats[seat].pop_status(key, count)


## HP's numbers rise from the HP bar, Guard's from the Guard mark.
func _on_present_float(seat: int, text: String, kind: StringName) -> void:
	if kind == Presenter.FLOAT_GUARD or kind == Presenter.FLOAT_GUARD_UP:
		_guard_floats[seat].push(text, kind)
	else:
		_floats[seat].push(text, kind)


## Where the presenter's motes and flyers land, in screen pixels.
func _anchor_for(seat: int, what: StringName, colour: int) -> Vector2:
	return _seats[seat].anchor_point(what, colour)


func _cap(seat: int, colour: int) -> int:
	return rules.cap(presenter.display.seats[seat].has_affinity(colour))


## Statuses on the panel and the cooldown count on each skill button. A button's open or shut look
## waits for the end of the play.
func _on_present_seat(seat: int, data: SeatData) -> void:
	_seats[seat].set_status(data.ward, data.riposte_turns, data.daze_turns, data.hex_turns)
	for slot: int in range(4):
		var b: SkillButton = _kit[seat][slot]
		b.cooldown = data.cooldowns[slot]


func _on_beat_started(kind: StringName, data: Dictionary) -> void:
	var seat: int = int(data.get("seat", -1))
	match kind:
		Beat.SURGE:
			_pop_chip(seat, Describe.WORD_SURGE)
		Beat.EXTRA_TURN:
			_pop_chip(seat, Hovers.EXTRA_TURN)
		Beat.TURN:
			for i: int in range(2):
				_seats[i].set_active(i == seat)
		Beat.CAST:
			_set_pose(seat, Portraits.CAST, CAST_LIFE)
			_flash_button(seat, int(data.get("slot", -1)))
		Beat.DUEL_OVER:
			_set_end_poses(int(data.get("winner", -1)), true)
			for i: int in range(2):
				_seats[i].set_active(false)
			_apply_faces()


func _on_beat_finished(kind: StringName) -> void:
	if kind == Beat.CAST:
		_release_flash()


## The cast skill's button takes its hover look for the cast beat. A shut button (the computer's kit)
## is drawn open meanwhile, since a shut button has no hover look.
func _flash_button(seat: int, slot: int) -> void:
	_release_flash()
	if seat < 0 or seat > 1 or slot < 0 or slot > 3:
		return
	var b: SkillButton = _kit[seat][slot]
	_flash = Vector2i(seat, slot)
	_flash_was_closed = b.closed
	b.closed = false
	b.armed = true


func _release_flash() -> void:
	if _flash == NO_CELL:
		return
	var b: SkillButton = _kit[_flash.x][_flash.y]
	_flash = NO_CELL
	b.armed = false
	b.closed = _flash_was_closed
	_sync_armed()


func _pop_chip(seat: int, text: String) -> void:
	if seat < 0 or seat > 1:
		return
	_chip_text[seat] = text
	_chip_age[seat] = 0.0
	_seats[seat].show_chip(text, 1.0, 2)


func _set_pose(seat: int, pose: StringName, life: float) -> void:
	if seat < 0 or seat > 1 or defs.size() < 2:
		return
	_pose[seat] = pose
	_pose_left[seat] = life
	_seats[seat].set_portrait(_face(seat))


func _process(delta: float) -> void:
	if presenter == null or referee == null:
		return
	var step: float = presenter.fixed_step if presenter.fixed_step > 0.0 else delta
	if presenter.animate:
		step *= presenter.speed
	_advance_fx(step)


func _advance_fx(step: float) -> void:
	for seat: int in range(2):
		_floats[seat].advance(step)
		_guard_floats[seat].advance(step)
		if _chip_age[seat] >= 0.0:
			_chip_age[seat] += step
			if _chip_age[seat] >= CHIP_LIFE:
				_chip_age[seat] = -1.0
				_seats[seat].hide_chip()
			else:
				var alpha: float = 1.0 if _chip_age[seat] < CHIP_FADE_AT else 0.5
				_seats[seat].show_chip(_chip_text[seat], alpha, 2 if _chip_age[seat] < CHIP_POP else 0)
		if _pose_left[seat] > 0.0:
			_pose_left[seat] -= step
			if _pose_left[seat] <= 0.0:
				_pose[seat] = Portraits.IDLE
				_seats[seat].set_portrait(_face(seat))


## True when no float, chip, passing face, seat panel effect (count, flash, ghost band, pop) or
## presenter effect (particle, mote, flyer) is left.
func _fx_idle() -> bool:
	for seat: int in range(2):
		if _floats[seat].count() > 0 or _guard_floats[seat].count() > 0 or _chip_age[seat] >= 0.0 or _pose_left[seat] > 0.0:
			return false
		if not _seats[seat].fx_idle():
			return false
	return presenter.effects_idle()


## Drops every float, chip, passing face and seat panel effect and the cast flash at once; the panels
## show the values their effects were heading for.
func _clear_fx() -> void:
	for seat: int in range(2):
		_floats[seat].clear()
		_guard_floats[seat].clear()
		_seats[seat].clear_fx()
		_chip_age[seat] = -1.0
		_seats[seat].hide_chip()
		_pose[seat] = Portraits.IDLE
		_pose_left[seat] = 0.0
	_release_flash()
	_sync_armed()
	_apply_faces()


# --- the hover panel ---------------------------------------------------------------------------

## A marked cell under the mouse, else a status mark under the mouse (both in the small panel at the
## top slot), else the skill button under the mouse or the skill being aimed (the skill card), else
## nothing.
func _update_hover() -> void:
	if view == null:
		return
	var seat: int = -1
	var slot: int = -1
	var mark_title: String = _mark_title()
	if mark_title != "":
		var m: int = view.boards[_hover_board].at(_hover_cell).mark
		_show_panel(mark_title, Hovers.rule_of(Mark.name_of(m)), Hovers.mark_icon(m))
		return
	if _hover_chip_seat >= 0:
		var chip: Array[String] = _chip_content(_hover_chip_seat, _hover_chip_key)
		if not chip.is_empty():
			_show_panel(chip[0], chip[1], _status_icon(_hover_chip_key))
			return
	if _hover_skill != NO_CELL:
		seat = _hover_skill.x
		slot = _hover_skill.y
	elif _pending_slot >= 0:
		seat = referee.active_seat()
		slot = _pending_slot
	if seat < 0:
		_hover.visible = false
		_card.visible = false
		return
	_show_card(seat, slot)


## "Stone 2" for the marked cell under the mouse, "" when there is none.
func _mark_title() -> String:
	if _hover_board < 0 or _hover_cell == NO_CELL:
		return ""
	var data: BoardData = view.boards[_hover_board]
	if not data.in_bounds(_hover_cell):
		return ""
	var cell: Cell = data.at(_hover_cell)
	if cell.mark == Mark.NONE:
		return ""
	return "%s %d" % [Mark.name_of(cell.mark).capitalize(), cell.turns]


## The small panel for a mark or a status, at the top slot.
func _show_panel(title: String, body: String, icon: Texture2D) -> void:
	_card.visible = false
	_hover.set_content(title, body, icon)
	_hover.position = Vector2(HOVER_X, HOVER_TOP)
	_hover.visible = true


## The skill card. It sits below its row when the row is one of the top two and above it when it is
## one of the bottom two, so it never covers the hovered button's row. Its keyword box (Alt) sits
## beside it over the kit owner's board.
func _show_card(seat: int, slot: int) -> void:
	_hover.visible = false
	_card.show_card(Hovers.duel_card(view, seat, slot, defs[seat], _skill_reason(seat, slot)))
	_card.position = Vector2(HOVER_X, _card_y(slot, int(_card.size.y)))
	var keys: Vector2 = _card.keys_size()
	var ky: float = minf(0.0, KEYS_BOTTOM - _card.position.y - keys.y)
	_card.place_keys(Vector2(KEYS_X[seat] - _card.position.x, ky))
	_card.set_detail(_alt)
	_card.visible = true


func _card_y(slot: int, height: int) -> int:
	var row: int = KIT_TOP + slot * KIT_STEP
	if slot < 2:
		return row + KIT_HEIGHT + HOVER_GAP
	return row - HOVER_GAP - height


func _status_icon(key: StringName) -> Texture2D:
	var path: String = str(STATUS_ICONS.get(key, ""))
	return load(path) as Texture2D if path != "" else null


func _on_chip_hovered(key: StringName, over: bool, seat: int) -> void:
	if over:
		_hover_chip_seat = seat
		_hover_chip_key = key
	elif _hover_chip_seat == seat and _hover_chip_key == key:
		_hover_chip_seat = -1
	_update_hover()


## [title, rule] for a status mark of `seat` that is showing, or an empty list.
func _chip_content(seat: int, key: StringName) -> Array[String]:
	var data: SeatData = view.seats[seat]
	var out: Array[String] = []
	match key:
		&"guard":
			if data.guard > 0:
				out = ["Guard %d" % data.guard, Hovers.rule_of("guard")]
		&"ward":
			if data.ward:
				out = ["Ward", Hovers.rule_of("ward")]
		&"riposte":
			if data.riposte_turns > 0:
				out = ["Riposte %d" % data.riposte_turns, Hovers.rule_of("riposte")]
		&"daze":
			if data.daze_turns > 0:
				out = ["Daze %d" % data.daze_turns, Hovers.rule_of("daze")]
		&"hex":
			if data.hex_turns > 0:
				out = ["Hex %s %d" % [Gem.name_of(data.hex_colour), data.hex_turns], Hovers.rule_of("hex")]
	return out


# --- dev run -----------------------------------------------------------------------------------

func _run_dev() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	var human_run: bool = _dev.has("human_turns")
	_frozen = not human_run
	start_duel(int(_dev.get("seed", Session.seed_value)))
	var reason: String = ""
	if _dev.has("sheet"):
		_finish(await _run_sheet())
		return
	if human_run:
		reason = await _play_human_turns(int(_dev["human_turns"]))
		if reason == "" and not await _wait_idle(IDLE_WAIT):
			reason = "the last play did not end within %d s" % int(IDLE_WAIT)
	elif _dev.has("turns"):
		reason = _autoplay(int(_dev["turns"]))
		presenter.reset(referee.view_for(0))
	_refresh()
	if _dev.has("hover"):
		_hover_skill = Vector2i(maxi(referee.active_seat(), 0), int(_dev["hover"]))
		_update_hover()
	if _dev.has("alt"):
		on_alt(true)
	if _dev.has("turn_label"):
		_turn_label.set_turn(int(_dev["turn_label"]))
	if _dev.has("pause"):
		on_escape()
	if reason == "" and _dev.has("turns") and int(_dev["turns"]) == 0 and not referee.is_over():
		reason = "the duel did not end"
	if not _dev.has("shot"):
		_finish(reason)
		return
	await get_tree().create_timer(SHOT_WAIT).timeout
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(640, 360):
		reason += "image is %s, not 640x360; " % img.get_size()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var err: int = img.save_png(str(_dev["shot"]))
	if err != OK:
		reason += "save failed %d; " % err
	_finish(reason)


func _finish(reason: String) -> void:
	print("turn %d, duel over: %s, winner: %d, commands: %d" % [referee.view_for(maxi(referee.active_seat(), 0)).turn, str(referee.is_over()), referee.winner(), referee.history.size()])
	if reason == "":
		print("SPIKE RESULT: PASS")
		get_tree().quit(0)
	else:
		print("SPIKE RESULT: FAIL ", reason)
		get_tree().quit(1)


## Waits on timers until a human seat is to move or the duel is over. False after `seconds`.
func _wait_for_human(seconds: float) -> bool:
	var waited: float = 0.0
	while not referee.is_over() and (_busy or not _is_human(referee.active_seat())):
		if waited > seconds:
			return false
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return true


## Waits until no play runs and no float, chip or passing face is left. False after `seconds`.
func _wait_idle(seconds: float) -> bool:
	var waited: float = 0.0
	while _busy or not _fx_idle():
		if waited > seconds:
			return false
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return true


## Dev: plays computer commands without animation to turn `--dev-sheet-turn` (or up to the command
## `--dev-sheet-find` names), then plays the next `--dev-sheet-commands` commands animated one frame at
## 1/60 s, saving the screen every second frame as a contact sheet.
func _run_sheet() -> String:
	var scripted: Array[Dictionary] = []
	var lead: int = -1
	if _dev.has("sheet_find"):
		lead = _find_sheet_command(str(_dev["sheet_find"]), int(_dev.get("sheet_skip", 0)), int(_dev.get("sheet_commands", 1)), scripted)
		if lead < 0:
			return "no command has %s" % str(_dev["sheet_find"])
		for i: int in range(lead):
			var h: Dictionary = scripted[i]
			var why: String = _submit(int(h["seat"]), h, false)
			if why != "":
				return "lead-in command %d refused: %s" % [i, why]
	else:
		var target: int = int(_dev.get("sheet_turn", 1))
		var sent: int = 0
		while not referee.is_over() and referee.view_for(maxi(referee.active_seat(), 0)).turn < target:
			var lead_seat: int = referee.active_seat()
			var why: String = _submit(lead_seat, _dev_pick(lead_seat))
			if why != "":
				return "seat %d lead-in command refused: %s" % [lead_seat, why]
			sent += 1
			if sent > COMMAND_CAP:
				return "turn %d was not reached within %d commands" % [target, COMMAND_CAP]
	if referee.is_over():
		return "the duel ended before the sheet's command"
	animation = "normal"
	_apply_animation()
	presenter.reset(referee.view_for(0))
	_refresh()
	await get_tree().create_timer(SHOT_WAIT).timeout
	presenter.fixed_step = SHEET_STEP
	presenter.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: _plan.append(String(kind)))
	var crop: Rect2i = _sheet_crop()
	var zoom: int = int(_dev.get("sheet_scale", 1))
	var every: int = int(_dev.get("sheet_every", 2))
	var frames: Array[Image] = []
	var n: int = 0
	for k: int in range(int(_dev.get("sheet_commands", 1))):
		if referee.is_over():
			break
		var seat: int = referee.active_seat()
		var pick: Dictionary = scripted[lead + k] if lead >= 0 and lead + k < scripted.size() else _dev_pick(seat)
		print("command %d at turn %d by seat %d: %s" % [referee.history.size(), view.turn, seat, str(pick)])
		var why_not: String = _submit(seat, pick)
		if why_not != "":
			return "the sheet command was refused: " + why_not
		var tail: int = 0
		while tail < 4 and n < SHEET_FRAME_CAP:
			await RenderingServer.frame_post_draw
			if n % every == 0:
				var img: Image = get_viewport().get_texture().get_image().get_region(crop)
				img.convert(Image.FORMAT_RGBA8)
				if zoom > 1:
					img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
				frames.append(img)
			n += 1
			if not _busy and _fx_idle():
				tail += 1
	print("beats: ", ", ".join(PackedStringArray(_plan)))
	print("%d frames captured (every %d of %d)" % [frames.size(), every, n])
	return ContactSheet.save(frames, str(_dev["sheet"]))


## Plays a separate duel of the same seed and classes with the computer on both seats until the
## `skip`-th command whose update has `what`, then `more - 1` commands after it. Fills `history` with
## every command played and returns the found command's index, or -1.
func _find_sheet_command(what: String, skip: int, more: int, history: Array[Dictionary]) -> int:
	var probe: Referee = Referee.new()
	probe.setup(class_ids, seed_value)
	probe.take_updates(0)
	probe.take_updates(1)
	var ais: Array[DuelPlayer] = [_make_player(Session.AI, 0), _make_player(Session.AI, 1)]
	var found: int = -1
	var left: int = skip
	while not probe.is_over() and probe.history.size() < COMMAND_CAP:
		var seat: int = probe.active_seat()
		var pick: Dictionary = ais[seat].choose(probe, seat)
		if probe.submit(seat, pick) != "":
			return -1
		var update: Array[GameEvent] = probe.take_updates(0)
		probe.take_updates(1)
		if found >= 0:
			if probe.history.size() >= found + more:
				break
			continue
		if _sheet_feature(seat, pick, update, what):
			if left <= 0:
				found = probe.history.size() - 1
				if more <= 1:
					break
			else:
				left -= 1
	for h: Dictionary in probe.history:
		history.append(h)
	return found


## True when `update` (from `seat`'s `pick`) has the feature a sheet asks for.
func _sheet_feature(seat: int, pick: Dictionary, update: Array[GameEvent], what: String) -> bool:
	if what.begins_with("cast"):
		if not Commands.is_cast(pick) or Commands.has_anchor(pick):
			return false
		if what == "cast":
			return true
		return String(defs[seat].skills[Commands.slot_of(pick)].id) == what.substr(5)
	var waves: int = 0
	for e: GameEvent in update:
		match e.type:
			GameEvent.MATCHED:
				if e.cause == GameEvent.CAUSE_SWAP:
					waves = maxi(waves, e.wave)
			GameEvent.DAMAGE:
				var skull: bool = StringName(str(e.data["source"])) == GameEvent.DAMAGE_SKULL
				if what == "skull" and skull and int(e.data["absorbed"]) == 0:
					return true
				if what == "guard" and skull and int(e.data["absorbed"]) > 0:
					return true
			GameEvent.EXTRA_TURN:
				if what == "extra":
					return true
	return what == "cascade" and Commands.is_swap(pick) and waves >= 3


func _sheet_crop() -> Rect2i:
	if _dev.has("crop"):
		var p: PackedStringArray = str(_dev["crop"]).split(",")
		if p.size() == 4:
			return Rect2i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))
	return Rect2i(0, 0, 640, 360)


## The computer's pick for `seat` in dev runs, also for a seat a person sits behind.
func _dev_pick(seat: int) -> Dictionary:
	if players[seat] != null:
		return players[seat].choose(referee, seat)
	if _dev_ai[seat] == null:
		_dev_ai[seat] = _make_player(Session.AI, seat)
	return _dev_ai[seat].choose(referee, seat)


## Dev: plays `count` human turns through the click handlers (a legal swap, else a pass), the
## computer answering through the real timer.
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
	if _is_human(0) or _is_human(1):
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
