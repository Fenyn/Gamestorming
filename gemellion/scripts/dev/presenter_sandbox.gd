extends Control
## Plays a seeded duel through the real referee and animates every update with the presenter, laid
## out as the duel screen is (seat panels above their boards), with the effect overlay and every
## presenter hook wired, for reviewing the motion. Dev flags (after `--`):
##   --dev-seed=N            duel seed (default 1)
##   --dev-players=ai|random (default ai)
##   --dev-classes=a,b       (default mason,fencer)
##   --dev-turns=N           play animated until turn N has been played, then quit (0: to the end)
##   --dev-speed=F           presenter speed (default 1)
##   --dev-anchors=off       no `anchor_for`: mana and damage land at the cells (the fallback)
##   --dev-sheet=<abs png>   animate ONE command and save contact sheets of every second frame;
##                           more sheets get _2, _3 before the extension. Run with --fixed-fps 60.
##   --dev-turn=N            with --dev-sheet: the command played in turn N
##   --dev-skip=K            with --dev-turn or --dev-find: the K-th matching command (default 0)
##   --dev-find=<what>       with --dev-sheet: the first command whose update has a feature:
##                           cascade (3+ waves from a swap), cascade2, line4, line5, stone, crack,
##                           skull (no Guard), guard (Guard absorbs), convert, harvest, shatter,
##                           surge, extra, reshuffle
##   --dev-fuse              start from a prepared position whose run ends in a Fuse blast and a thaw
##   --dev-stuck             start from a prepared position where the waiting seat's board has no
##                           legal swap, so the next turn starts with a reshuffle
##   --dev-crop=x,y,w,h      sheet frame crop (default the left half: seat panel and board)
##   --dev-zoom=1|2          sheet frame scale (default 1)
##   --dev-every=N           capture every N-th frame (default 2)
## Any dev flag moves the window off-screen and unfocused. It prints `SPIKE RESULT: PASS|FAIL`.

const Presenter = preload("res://scripts/duel/presenter.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const SeatPanel = preload("res://scripts/ui/seat_panel.gd")
const FxOverlay = preload("res://scripts/duel/fx/fx_overlay.gd")
const FloatQueue = preload("res://scripts/duel/float_queue.gd")
const Pal = preload("res://scripts/ui/pal.gd")
const Beats = preload("res://scripts/duel/anim/beats.gd")
const Beat = preload("res://scripts/duel/anim/beat.gd")
const DisplayState = preload("res://scripts/duel/anim/display_state.gd")

const AI_PATH: String = "res://ai/ai_player.gd"
const PORTRAIT_DIR: String = "res://assets/portraits/"
const COMMAND_CAP: int = 2000
const BREATH: float = 0.15
const SHEET_MAX: int = 1900
const SHEET_GAP: int = 2
const LABEL_H: int = 14
const STEP_60: float = 1.0 / 60.0
const CHIP_LIFE: float = 0.6
const REST_ORDER: Array[int] = [Gem.RED, Gem.YELLOW, Gem.GREEN, Gem.BLUE]
## 3x5 digits, row-major, for frame numbers under each sheet frame.
const DIGITS: Array[String] = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
	"101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]

var referee: Referee = null
var players: Array[DuelPlayer] = [null, null]
var rules: GameRules = null

var _dev: Dictionary = {}
## The history of the scan that found the command to capture, that command included.
var _found: Array[Dictionary] = []
var _seed: int = 1
var _class_ids: Array[StringName] = [&"mason", &"fencer"]
var _frame_log: Array[String] = []
var _floats: Array[FloatQueue] = []
var _chip_age: Array[float] = [-1.0, -1.0]

@onready var _presenter: Presenter = $Presenter
@onready var _boards: Array[BoardView] = [$BoardLeft, $BoardRight]
@onready var _seats: Array[SeatPanel] = [$SeatLeft, $SeatRight]
@onready var _overlay: FxOverlay = $FxOverlay
@onready var _info: Label = $Info


func _ready() -> void:
	rules = GameRules.load_default()
	_parse_dev_args()
	if not _dev.is_empty():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-4000, -4000))
	_floats = [FloatQueue.new(_seats[0].float_anchor()), FloatQueue.new(_seats[1].float_anchor())]
	_presenter.bind_boards(_boards)
	_presenter.bind_overlay(_overlay)
	_presenter.speed = float(_dev.get("speed", 1.0))
	_presenter.on_hp = _on_hp
	_presenter.on_mana = _on_mana
	_presenter.on_float = _on_float
	_presenter.on_seat = _on_seat
	if str(_dev.get("anchors", "on")) != "off":
		_presenter.anchor_for = _anchor_for
		_presenter.on_mana_gain = _on_mana_gain
		_presenter.on_hit = _on_hit
	_presenter.beat_started.connect(_on_beat)
	var reason: String = ""
	if _dev.has("sheet"):
		reason = await _run_sheet()
	else:
		reason = await _run_duel(int(_dev.get("turns", 0)))
	if _dev.is_empty():
		return
	print("SPIKE RESULT: PASS" if reason == "" else "SPIKE RESULT: FAIL " + reason)
	get_tree().quit(0 if reason == "" else 1)


func _parse_dev_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dev-seed="):
			_dev["seed"] = int(arg.substr(11))
		elif arg.begins_with("--dev-players="):
			_dev["players"] = arg.substr(14)
		elif arg.begins_with("--dev-classes="):
			_dev["classes"] = arg.substr(14)
		elif arg.begins_with("--dev-turns="):
			_dev["turns"] = int(arg.substr(12))
		elif arg.begins_with("--dev-speed="):
			_dev["speed"] = float(arg.substr(12))
		elif arg.begins_with("--dev-anchors="):
			_dev["anchors"] = arg.substr(14)
		elif arg.begins_with("--dev-sheet="):
			_dev["sheet"] = arg.substr(12)
		elif arg.begins_with("--dev-turn="):
			_dev["turn"] = int(arg.substr(11))
		elif arg.begins_with("--dev-skip="):
			_dev["skip"] = int(arg.substr(11))
		elif arg.begins_with("--dev-find="):
			_dev["find"] = arg.substr(11)
		elif arg == "--dev-fuse":
			_dev["fuse"] = true
		elif arg == "--dev-stuck":
			_dev["stuck"] = true
		elif arg.begins_with("--dev-crop="):
			_dev["crop"] = arg.substr(11)
		elif arg.begins_with("--dev-zoom="):
			_dev["zoom"] = int(arg.substr(11))
		elif arg.begins_with("--dev-every="):
			_dev["every"] = int(arg.substr(12))
	_seed = int(_dev.get("seed", 1))
	if _dev.has("classes"):
		var parts: PackedStringArray = str(_dev["classes"]).split(",")
		if parts.size() == 2:
			_class_ids = [StringName(parts[0]), StringName(parts[1])]


func _process(delta: float) -> void:
	var step: float = (_presenter.fixed_step if _presenter.fixed_step > 0.0 else delta) * _presenter.speed
	for s: int in range(2):
		_floats[s].advance(step)
		if _chip_age[s] >= 0.0:
			_chip_age[s] += step
			if _chip_age[s] >= CHIP_LIFE:
				_chip_age[s] = -1.0
				_seats[s].hide_chip()


# --- the duel ------------------------------------------------------------------------------------

func _new_referee() -> Referee:
	var r: Referee = Referee.new()
	if _prepared():
		r.setup_duel(_prepared_duel())
	else:
		r.setup(_class_ids, _seed)
	return r


func _prepared() -> bool:
	return _dev.has("fuse") or _dev.has("stuck")


func _make_players() -> void:
	for s: int in range(2):
		if str(_dev.get("players", "ai")) == "random":
			players[s] = RandomPlayer.new(_seed * 10 + s)
		else:
			var script: GDScript = load(AI_PATH)
			var made: Object = script.new(_seed * 10 + s, {})
			players[s] = made as DuelPlayer


func _start(r: Referee) -> void:
	referee = r
	referee.take_updates(0)
	referee.take_updates(1)
	var view: SeatView = referee.view_for(0)
	for s: int in range(2):
		var data: SeatData = view.seats[s]
		var def: ClassDef = ClassLoader.load_class(view.class_ids[s])
		var caps: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
		for i: int in range(Gem.MANA_COUNT):
			caps[i] = rules.cap(data.has_affinity(Gem.from_mana_index(i)))
		_seats[s].show_seat(data, caps, _mana_order(def), def.name, _portrait(def.id))
		_seats[s].set_active(s == view.active)
	_presenter.reset(view)


func _mana_order(def: ClassDef) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for g: int in def.affinity:
		order.append(g)
	for g: int in REST_ORDER:
		if not order.has(g):
			order.append(g)
	return order


func _portrait(id: StringName) -> Texture2D:
	var path: String = PORTRAIT_DIR + String(id) + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Plays computer seats, animating each update, until turn `limit` has been played or the duel ends.
func _run_duel(limit: int) -> String:
	_make_players()
	_start(_new_referee())
	var sent: int = 0
	while not referee.is_over():
		if limit > 0 and referee.view_for(0).turn > limit:
			break
		var seat: int = referee.active_seat()
		var pick: Dictionary = players[seat].choose(referee, seat)
		var why: String = referee.submit(seat, pick)
		if why != "":
			return "seat %d submit refused: %s" % [seat, why]
		var update: Array[GameEvent] = referee.take_updates(0)
		referee.take_updates(1)
		var view: SeatView = referee.view_for(0)
		var started: int = Time.get_ticks_msec()
		await _presenter.play(update, view)
		var took: int = Time.get_ticks_msec() - started
		var beats: Array[Beat] = _presenter.last_beats
		_info.text = "turn %d\n%d beats\n%.2f s planned\n%d ms played\npeak %d" % [view.turn, beats.size(), Beats.total(beats) / maxf(_presenter.speed, 0.001), took, _presenter.peak_particles]
		var diff: String = _presenter.display.diff_view(view)
		if diff != "":
			return "after turn %d the display differs: %s" % [view.turn, diff]
		sent += 1
		if sent > COMMAND_CAP:
			return "more than %d commands" % COMMAND_CAP
		await get_tree().create_timer(BREATH).timeout
	print("played %d commands to turn %d, resyncs %s" % [sent, referee.view_for(0).turn, str(_presenter.resyncs)])
	return ""


# --- one command as a contact sheet ----------------------------------------------------------------

func _run_sheet() -> String:
	var index: int = _find_command()
	if index < 0:
		return "no command matched (find %s, turn %s)" % [str(_dev.get("find", "")), str(_dev.get("turn", ""))]
	_make_players()
	var r: Referee = _new_referee()
	for i: int in range(index):
		var h: Dictionary = _found[i]
		var why: String = r.submit(int(h["seat"]), h)
		if why != "":
			return "replaying command %d was refused: %s" % [i, why]
	_start(r)
	await get_tree().create_timer(0.3).timeout
	var cmd: Dictionary = _found[index]
	print("command %d at turn %d by seat %d: %s" % [index, referee.view_for(0).turn, int(cmd["seat"]), str(cmd)])
	if referee.submit(int(cmd["seat"]), cmd) != "":
		return "the chosen command was refused"
	var update: Array[GameEvent] = referee.take_updates(0)
	referee.take_updates(1)
	var view: SeatView = referee.view_for(0)
	_presenter.fixed_step = STEP_60
	_presenter.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: _frame_log.append("%s" % kind))
	var frames: Array[Image] = []
	var labels: Array[String] = []
	var crop: Rect2i = _crop()
	var zoom: int = clampi(int(_dev.get("zoom", 1)), 1, 2)
	_presenter.play(update, view)
	var every: int = maxi(int(_dev.get("every", 2)), 1)
	var n: int = 0
	var tail: int = 0
	var played_frames: int = -1
	while tail < 8:
		await RenderingServer.frame_post_draw
		if played_frames < 0 and not _presenter.is_playing():
			played_frames = n
		if n % every == 0:
			var img: Image = get_viewport().get_texture().get_image().get_region(crop)
			img.convert(Image.FORMAT_RGBA8)
			if zoom > 1:
				img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
			frames.append(img)
			labels.append(_frame_log[_frame_log.size() - 1] if not _frame_log.is_empty() else "-")
		n += 1
		if not _presenter.is_playing() and _seats[0].fx_idle() and _seats[1].fx_idle():
			tail += 1
	var beats: Array[Beat] = _presenter.last_beats
	var plan: PackedStringArray = PackedStringArray()
	for b: Beat in beats:
		plan.append("%s w%d %.3f" % [b.kind, b.wave, b.duration])
	print("beats: ", ", ".join(plan))
	print("planned %.3f s at speed %.2f; play ended after %d frames (%.2f s at 60 fps); %d frames captured of %d; peak particles %d" % [
		Beats.total(beats), _presenter.speed, played_frames, float(played_frames) / 60.0, frames.size(), n, _presenter.peak_particles])
	var marks: PackedStringArray = PackedStringArray()
	for i: int in range(labels.size()):
		if i == 0 or labels[i] != labels[i - 1]:
			marks.append("%d:%s" % [i, labels[i]])
	print("first frame of each beat: ", " ".join(marks))
	var diff: String = _presenter.display.diff_view(view)
	if diff != "":
		return "the display differs from the view: " + diff
	return _save_sheets(frames, str(_dev["sheet"]))


## The index in a fresh duel's history of the command to capture. With a prepared position it is the
## first command, the first option whose update has the feature.
func _find_command() -> int:
	if _prepared():
		var probe: Referee = _new_referee()
		var seat: int = probe.active_seat()
		var what: String = str(_dev.get("find", "blast" if _dev.has("fuse") else "reshuffle"))
		for o: Dictionary in probe.options_for(seat):
			var r: Referee = _new_referee()
			r.take_updates(1)
			r.take_updates(0)
			r.submit(seat, o)
			if _has_feature(r.take_updates(0), what):
				_found = r.history.duplicate(true)
				return 0
		return -1
	_make_players()
	var r: Referee = _new_referee()
	r.take_updates(0)
	r.take_updates(1)
	var want_turn: int = int(_dev.get("turn", -1))
	var what: String = str(_dev.get("find", ""))
	var skip: int = int(_dev.get("skip", 0))
	var i: int = 0
	while not r.is_over() and i < COMMAND_CAP:
		var turn: int = r.view_for(0).turn
		var seat: int = r.active_seat()
		var pick: Dictionary = players[seat].choose(r, seat)
		if r.submit(seat, pick) != "":
			return -1
		var update: Array[GameEvent] = r.take_updates(0)
		r.take_updates(1)
		var hit: bool = (what == "" and turn == want_turn) or (what != "" and _has_feature(update, what))
		if hit:
			if skip <= 0:
				_found = r.history.duplicate(true)
				return i
			skip -= 1
		i += 1
	return -1


func _has_feature(update: Array[GameEvent], what: String) -> bool:
	var waves: int = 0
	var swap: bool = false
	var longest: int = 0
	for e: GameEvent in update:
		match e.type:
			GameEvent.SWAPPED:
				swap = true
			GameEvent.MATCHED:
				if e.cause == GameEvent.CAUSE_SWAP:
					waves = maxi(waves, e.wave)
					longest = maxi(longest, int(e.data["size"]))
			GameEvent.CRACKED:
				if what == "crack":
					return true
			GameEvent.MARK_PLACED:
				if what == "stone" and int(e.data["mark"]) == Mark.STONE:
					return true
			GameEvent.DAMAGE:
				var skull: bool = StringName(str(e.data["source"])) == GameEvent.DAMAGE_SKULL
				if what == "skull" and skull and int(e.data["absorbed"]) == 0:
					return true
				if what == "guard" and skull and int(e.data["absorbed"]) > 0:
					return true
			GameEvent.CONVERTED:
				if what == "convert":
					return true
			GameEvent.REMOVED:
				if what == str(e.data["reason"]) and (what == "harvest" or what == "shatter"):
					return true
			GameEvent.SURGE:
				if what == "surge":
					return true
			GameEvent.EXTRA_TURN:
				if what == "extra":
					return true
			GameEvent.RESHUFFLE:
				if what == "reshuffle":
					return true
			GameEvent.FUSE_BLAST:
				if what == "blast":
					return true
	match what:
		"cascade":
			return swap and waves >= 3
		"cascade2":
			return swap and waves >= 2
		"line4":
			return swap and longest == 4
		"line5":
			return swap and longest >= 5
	return false


## --dev-fuse: the first run ends with a Fuse at 0 blasting and a Stone thawing on the mover's board.
## --dev-stuck: the waiting seat's board holds a pattern with no legal swap.
func _prepared_duel() -> Duel:
	var classes: Array[ClassDef] = []
	for id: StringName in _class_ids:
		classes.append(ClassLoader.load_class(id))
	var d: Duel = Duel.new()
	d.setup(classes, _seed, rules)
	d.take_events()
	if _dev.has("fuse"):
		var board: BoardData = d.state.boards[d.state.active]
		var fuse: Cell = board.at(Vector2i(3, 5))
		fuse.mark = Mark.FUSE
		fuse.turns = 1
		fuse.applied_run = d.state.run - 1
		var stone: Cell = board.at(Vector2i(6, 1))
		stone.mark = Mark.STONE
		stone.turns = 1
		stone.applied_run = d.state.run - 1
	if _dev.has("stuck"):
		var waiting: BoardData = d.state.boards[1 - d.state.active]
		var rows: Array[Array] = [[Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW], [Gem.GREEN, Gem.YELLOW, Gem.RED, Gem.BLUE]]
		for r: int in range(waiting.rows):
			for c: int in range(waiting.cols):
				var pattern: Array = rows[r % 2]
				var cell: Cell = waiting.at(Vector2i(c, r))
				cell.clear()
				cell.gem = int(pattern[c % 4])
	return d


func _crop() -> Rect2i:
	if _dev.has("crop"):
		var p: PackedStringArray = str(_dev["crop"]).split(",")
		if p.size() == 4:
			return Rect2i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))
	return Rect2i(0, 0, 222, 352)


## Frames in reading order, each with its index under it, on sheets under `SHEET_MAX` px a side.
@warning_ignore("integer_division")
func _save_sheets(frames: Array[Image], path: String) -> String:
	if frames.is_empty():
		return "no frames"
	var fw: int = frames[0].get_width()
	var fh: int = frames[0].get_height() + LABEL_H
	var cols: int = maxi(1, (SHEET_MAX + SHEET_GAP) / (fw + SHEET_GAP))
	var rows: int = maxi(1, (SHEET_MAX + SHEET_GAP) / (fh + SHEET_GAP))
	var per: int = cols * rows
	var sheet_count: int = ceili(float(frames.size()) / float(per))
	for s: int in range(sheet_count):
		var count: int = mini(per, frames.size() - s * per)
		var used_rows: int = ceili(float(count) / float(cols))
		var w: int = mini(count, cols) * (fw + SHEET_GAP) - SHEET_GAP
		var h: int = used_rows * (fh + SHEET_GAP) - SHEET_GAP
		var sheet: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		sheet.fill(Pal.INK)
		for k: int in range(count):
			var i: int = s * per + k
			var at: Vector2i = Vector2i((k % cols) * (fw + SHEET_GAP), (k / cols) * (fh + SHEET_GAP))
			sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frames[i].get_size()), at)
			_print_number(sheet, i, at + Vector2i(2, fh - LABEL_H + 2))
		var out: String = path if s == 0 else path.get_basename() + "_%d.%s" % [s + 1, path.get_extension()]
		var err: int = sheet.save_png(out)
		if err != OK:
			return "saving %s failed: %d" % [out, err]
		print("SHEET %s (%dx%d, frames %d to %d)" % [out, w, h, s * per, s * per + count - 1])
	return ""


func _print_number(img: Image, n: int, at: Vector2i) -> void:
	var text: String = str(n)
	for k: int in range(text.length()):
		var glyph: String = DIGITS[int(text[k])]
		for gy: int in range(5):
			for gx: int in range(3):
				if glyph[gy * 3 + gx] != "1":
					continue
				for dy: int in range(2):
					for dx: int in range(2):
						img.set_pixel(at.x + k * 8 + gx * 2 + dx, at.y + gy * 2 + dy, Pal.TEXT)


# --- what the presenter calls ----------------------------------------------------------------------

func _cap(seat: int, colour: int) -> int:
	return rules.cap(_presenter.display.seats[seat].has_affinity(colour))


func _on_hp(seat: int, hp: int, guard: int) -> void:
	_seats[seat].set_hp(hp, _presenter.display.seats[seat].max_hp)
	_seats[seat].set_guard(guard)


func _on_mana(seat: int, colour: int, total: int) -> void:
	_seats[seat].set_mana_value(colour, total, _cap(seat, colour))


func _on_mana_gain(seat: int, colour: int, total: int, gained: int) -> void:
	_seats[seat].gain_mana(colour, total, _cap(seat, colour), gained)


func _on_hit(seat: int, hp: int, guard: int, hp_lost: int, guard_lost: int) -> void:
	_seats[seat].take_hit(hp, _presenter.display.seats[seat].max_hp, guard, hp_lost, guard_lost)


func _on_float(seat: int, text: String, kind: StringName) -> void:
	_floats[seat].push(text, kind)


func _on_seat(seat: int, data: SeatData) -> void:
	_seats[seat].set_status(data.ward, data.riposte_turns, data.daze_turns, data.hex_turns)


func _anchor_for(seat: int, what: StringName, colour: int) -> Vector2:
	return _seats[seat].anchor_point(what, colour)


func _on_beat(kind: StringName, data: Dictionary) -> void:
	var seat: int = int(data.get("seat", -1))
	match kind:
		Beat.SURGE:
			_chip(seat, "Surge")
		Beat.EXTRA_TURN:
			_chip(seat, "Extra turn")
		Beat.TURN:
			for i: int in range(2):
				_seats[i].set_active(i == seat)


func _chip(seat: int, text: String) -> void:
	if seat < 0 or seat > 1:
		return
	_seats[seat].show_chip(text, 1.0, 0)
	_chip_age[seat] = 0.0
