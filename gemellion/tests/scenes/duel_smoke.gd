extends Node
## Scene smoke for the duel screen. Every test drives the screen through its own handlers
## (on_cell, on_skill, on_cancel, on_hover, on_escape, the widgets' signals) and reads the result from
## the referee's history and the screen's nodes. No input event is pushed. Run:
##   godot --headless --path gemellion res://tests/scenes/duel_smoke.tscn
## It prints `SPIKE RESULT: PASS` or `SPIKE RESULT: FAIL <n>` and quits.

const Screen = preload("res://scripts/duel/duel_screen.gd")
const Pal = preload("res://scripts/ui/pal.gd")
const SkillButton = preload("res://scripts/ui/skill_button.gd")
const SkillCard = preload("res://scripts/ui/skill_card.gd")
const EventFeed = preload("res://scripts/ui/event_feed.gd")
const Describe = preload("res://scripts/duel/describe.gd")
const PatternIcon = preload("res://scripts/ui/pattern_icon.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")
const SeatPanel = preload("res://scripts/ui/seat_panel.gd")
const Portraits = preload("res://scripts/duel/portraits.gd")
const FloatQueue = preload("res://scripts/duel/float_queue.gd")
const ManaBar = preload("res://scripts/ui/mana_bar.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const FxOverlay = preload("res://scripts/duel/fx/fx_overlay.gd")
const SCENE: PackedScene = preload("res://scenes/duel/duel.tscn")
const STONE_ICON: Texture2D = preload("res://assets/marks/stone.png")
const LEFT: int = MOUSE_BUTTON_LEFT
const RIGHT: int = MOUSE_BUTTON_RIGHT

var checks: int = 0
var failures: Array[String] = []
## The seat panels as they stood the moment the presenter finished, before the screen's own redraw.
var _snap: Dictionary = {}


func _ready() -> void:
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var names: Array[String] = []
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = str(m["name"])
		if n.begins_with("test_") and (only == "" or n.contains(only)):
			names.append(n)
	for n: String in names:
		await call(n)
	print("%d checks, %d failures" % [checks, failures.size()])
	for f: String in failures:
		print("FAIL ", f)
	if failures.is_empty():
		print("SPIKE RESULT: PASS")
	else:
		print("SPIKE RESULT: FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


# --- helpers -----------------------------------------------------------------------------------

func eq(actual: Variant, expected: Variant, msg: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


func is_true(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func two_humans() -> Array[StringName]:
	return [Session.HUMAN, Session.HUMAN]


func human_and_ai() -> Array[StringName]:
	return [Session.HUMAN, Session.AI]


## A duel of Mason (seat 0) and Fencer (seat 1) in which `active` is to move and holds the mana
## given as [red, blue, green, yellow]; the other seat holds none.
func referee_with(active: int, mana: Array[int]) -> Referee:
	return _referee_from(_duel_with(active, mana))


func _duel_with(active: int, mana: Array[int]) -> Duel:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var d: Duel = Duel.new()
	d.setup(classes, 11, GameRules.load_default())
	d.state.active = active
	d.state.seats[0].mana = PackedInt32Array([0, 0, 0, 0])
	d.state.seats[1].mana = PackedInt32Array([0, 0, 0, 0])
	d.state.seats[active].mana = PackedInt32Array(mana)
	return d


func _referee_from(d: Duel) -> Referee:
	var r: Referee = Referee.new()
	r.setup_duel(d)
	return r


## The older tests read the result of a command the moment the handler returns, so they run with
## Animation off, where a command finishes before the handler returns.
func screen_for(r: Referee) -> Screen:
	var s: Screen = SCENE.instantiate()
	s.autostart = false
	s.animation = "off"
	s.settings_path = off_settings_path()
	add_child(s)
	s.start_with(r, two_humans(), 11)
	return s


func off_settings_path() -> String:
	var path: String = OS.get_temp_dir().path_join("gemellion_duel_smoke_off.cfg")
	SettingsStore.save_to(path, {"animation": "off"})
	return path


func board_node(s: Screen, i: int) -> Control:
	return s.get_node("BoardLeft" if i == 0 else "BoardRight")


func last_cells(s: Screen, i: int) -> Array[Vector2i]:
	var node: Control = s.get_node(("BoardLeft" if i == 0 else "BoardRight") + "/Last")
	return node.cells


func kit(s: Screen, seat: int, slot: int) -> Button:
	return s.get_node("Kit/%s%d" % ["Left" if seat == 0 else "Right", slot])


func hover_title(s: Screen) -> String:
	var l: Label = s.get_node("HoverPanel/Title")
	return l.text


func hover_body(s: Screen) -> String:
	var l: Label = s.get_node("HoverPanel/Body")
	return l.text


func hover_visible(s: Screen) -> bool:
	var c: Control = s.get_node("HoverPanel")
	return c.visible


func card(s: Screen) -> SkillCard:
	return s.get_node("SkillCard")


func card_name(s: Screen) -> String:
	var l: Label = s.get_node("SkillCard/Name")
	return l.text


func card_rect(s: Screen) -> Rect2:
	var c: Control = card(s)
	return Rect2(c.position, c.size)


## The keyword box's rect on the screen.
func keys_rect(s: Screen) -> Rect2:
	var k: Control = s.get_node("SkillCard/Keys")
	return Rect2(k.global_position, k.size)


func feed(s: Screen) -> EventFeed:
	return s.get_node("Feed")


## The texts of a feed row's tokens, left to right.
func token_texts(row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var tokens: Array = row["tokens"]
	for t: Variant in tokens:
		var token: Dictionary = t
		out.append(str(token["text"]))
	return out


func token_kinds(row: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	var tokens: Array = row["tokens"]
	for t: Variant in tokens:
		var token: Dictionary = t
		out.append(StringName(token["kind"]))
	return out


func stones_on(r: Referee, board: int) -> int:
	return r.view_for(0).boards[board].count_mark(Mark.STONE)


func first_swap(r: Referee, seat: int) -> Dictionary:
	for o: Dictionary in r.options_for(seat):
		if Commands.is_swap(o):
			return o
	return {}


## An adjacent pair on `seat`'s board that is not among its options.
func illegal_adjacent_pair(r: Referee, seat: int) -> Array[Vector2i]:
	var legal: Array[Dictionary] = r.options_for(seat)
	for row: int in range(8):
		for col: int in range(7):
			var a: Vector2i = Vector2i(col, row)
			var b: Vector2i = Vector2i(col + 1, row)
			var listed: bool = false
			for o: Dictionary in legal:
				if Commands.same(o, Commands.swap(a, b)):
					listed = true
			if not listed:
				return [a, b]
	return []


# --- swaps -------------------------------------------------------------------------------------

## Bug: the handler pairs the wrong cells, or never submits, so a legal swap does nothing.
func test_clicking_two_cells_of_a_legal_swap_submits_that_swap() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	eq(r.history.size(), 1, "one command reached the referee")
	eq(Commands.type_of(r.history[0]), "swap", "the command is a swap")
	eq(Commands.same(r.history[0], opt), true, "it is the swap that was clicked")
	eq(s.view.turn, 2, "the screen shows the next turn")
	s.free()


## Bug: the second click only works in reading order.
func test_clicking_the_pair_in_reverse_order_submits_the_same_swap() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	eq(r.history.size(), 1, "one command reached the referee")
	eq(Commands.same(r.history[0], opt), true, "it is the swap that was clicked")
	s.free()


## Bug: the screen builds a swap for any adjacent pair and lets the referee refuse it, or applies it.
func test_adjacent_pair_that_is_not_an_option_submits_nothing() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var pair: Array[Vector2i] = illegal_adjacent_pair(r, 0)
	is_true(pair.size() == 2, "the board has an adjacent pair that is not a legal swap")
	s.on_cell(0, pair[0], LEFT)
	s.on_cell(0, pair[1], LEFT)
	eq(r.history.size(), 0, "nothing reached the referee")
	eq(s.view.turn, 1, "the turn did not move")
	eq(s.refused, 0, "the screen never tried to send it")
	s.free()


## Bug: cells that are not next to each other are swapped or the screen submits them.
func test_two_cells_far_apart_submit_nothing() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	s.on_cell(0, Vector2i(0, 0), LEFT)
	s.on_cell(0, Vector2i(7, 7), LEFT)
	eq(r.history.size(), 0, "nothing reached the referee")
	s.free()


## Bug: after a failed pair the first click stays selected, so the next legal pair is read as a
## different pair and fails.
func test_a_failed_pair_clears_the_selection() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Vector2i(0, 0), LEFT)
	s.on_cell(0, Vector2i(7, 7), LEFT)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	eq(r.history.size(), 1, "the legal pair clicked afterwards went through")
	s.free()


## Bug: a click on the waiting seat's board starts a swap for the seat to move.
func test_clicking_the_other_board_does_not_start_a_swap() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(1, Commands.cell(opt, "a"), LEFT)
	s.on_cell(1, Commands.cell(opt, "b"), LEFT)
	eq(r.history.size(), 0, "a pair on the other board is not a swap")
	s.free()


# --- anchored skills ---------------------------------------------------------------------------

## Bug: an anchored skill is cast at once with no anchor, or the pick never reaches the referee.
func test_anchored_skill_waits_for_a_click_on_a_legal_anchor_then_casts_there() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	eq(r.history.size(), 0, "choosing Wall casts nothing yet")
	eq(board_node(s, 1).legal.size(), 64, "every cell of the enemy board is a legal Wall anchor")
	eq(board_node(s, 0).legal.size(), 0, "the caster's own board shows no anchors")
	s.on_cell(1, Vector2i(3, 5), LEFT)
	eq(r.history.size(), 1, "the click cast the skill")
	eq(r.history[0]["anchor"], [3, 5], "the cast is anchored at the clicked cell")
	eq(r.history[0]["slot"], 0, "the cast is slot 0")
	var enemy: BoardData = r.view_for(0).boards[1]
	eq(enemy.mark_at(Vector2i(3, 5)), Mark.STONE, "Wall made a Stone at the anchor")
	eq(enemy.mark_at(Vector2i(3, 3)), Mark.STONE, "and a Stone two cells up")
	eq(enemy.mark_at(Vector2i(3, 2)), Mark.NONE, "and none three cells up")
	s.free()


## Bug: the pick accepts a click on the caster's own board.
func test_anchor_click_on_the_wrong_board_casts_nothing() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cell(0, Vector2i(3, 5), LEFT)
	eq(r.history.size(), 0, "Wall is aimed at the enemy board, so a click on the own board is ignored")
	s.free()


## Bug: the outline ignores the board edge (P1) or the class Pattern.
func test_hover_on_an_anchor_outlines_the_pattern_clipped_at_the_edge() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	board_node(s, 1).cell_hovered.emit(1, Vector2i(3, 5))
	var mid: Array[Vector2i] = board_node(s, 1).outline
	eq(mid, [Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5)] as Array[Vector2i], "a column of 3 ending at the anchor")
	board_node(s, 1).cell_hovered.emit(1, Vector2i(3, 1))
	var top: Array[Vector2i] = board_node(s, 1).outline
	eq(top, [Vector2i(3, 0), Vector2i(3, 1)] as Array[Vector2i], "an anchor in row 1 covers two cells")
	s.free()


## Bug: Escape or right click leaves the pick open and the next click casts.
func test_cancel_closes_the_anchor_pick() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cancel()
	s.on_cell(1, Vector2i(3, 5), LEFT)
	eq(r.history.size(), 0, "a click after Escape casts nothing")
	eq(board_node(s, 1).legal.size(), 0, "the anchors are no longer shown")
	s.free()


func test_right_click_closes_the_anchor_pick() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 5), RIGHT)
	s.on_cell(1, Vector2i(3, 5), LEFT)
	eq(r.history.size(), 0, "a left click after a right click casts nothing")
	s.free()


## Bug: the skill button keeps its armed look after the pick is cancelled, or never gets it.
func test_the_skill_button_is_armed_only_while_its_anchor_pick_is_open() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	var wall: SkillButton = kit(s, 0, 0)
	s.on_skill(0)
	eq(wall.armed, true, "Wall holds the hover look while it waits for a target")
	s.on_cancel()
	eq(wall.armed, false, "the look is released when the pick is cancelled")
	s.free()


## Bug: a row Pattern only accepts a click on column 0, the one cell the option lists.
func test_row_pattern_click_anywhere_in_the_row_casts_at_the_row_start() -> void:
	var r: Referee = referee_with(1, [6, 0, 3, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cell(1, Vector2i(5, 2), LEFT)
	eq(r.history.size(), 1, "Edge was cast")
	eq(r.history[0]["anchor"], [0, 2], "the click in column 5 stands for the row's option at column 0")
	eq(r.history[0]["seat"], 1, "Fencer cast it")
	s.free()


## Bug: a skill that needs no target waits for a click.
func test_skill_without_anchor_casts_at_once() -> void:
	var r: Referee = referee_with(0, [0, 4, 3, 5])
	var s: Screen = screen_for(r)
	s.on_skill(2)
	eq(r.history.size(), 1, "Bulwark was cast")
	eq(r.history[0].has("anchor"), false, "with no anchor")
	eq(r.view_for(0).seats[0].guard, 8, "Guard 8 (5 yellow held after paying: 0 yellow left, so no bonus)")
	s.free()


# --- closed buttons ----------------------------------------------------------------------------

## Bug: a skill the seat cannot pay for is still cast, or opens an anchor pick.
func test_unaffordable_skill_button_submits_nothing() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_skill(1)
	eq(r.history.size(), 0, "no cast reached the referee")
	eq(board_node(s, 1).legal.size(), 0, "no anchor pick opened")
	s.free()


## Bug: a skill the seat cannot pay for gets a sentence or a chip instead of a mark on the pips, or the
## pips do not say how much is missing.
func test_unaffordable_skill_card_marks_each_short_cost_with_the_missing_amount_and_no_chip() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var b: SkillButton = kit(s, 0, 1)
	eq(b.closed, true, "Rubble is closed with no mana")
	b.hovered.emit(true)
	eq(card_name(s), "Rubble", "the card is Rubble's")
	eq(card(s).reason_text(), "", "a skill that cannot be paid for has no reason chip")
	eq(card(s).pips_shown(), [[Gem.YELLOW, 8, true, "-8"], [Gem.BLUE, 4, true, "-4"]] as Array[Array], "8 yellow and 4 blue, both short by all of it")
	eq(card(s).body_text(), "Shatter every enemy Stone. Strike 3 each.", "the body is the skill's own text and nothing else")
	s.free()


## Bug: an open button shows a reason chip, or the keyword rules show at rest.
func test_open_skill_card_has_no_chip_and_no_keyword_rules_at_rest() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	var b: SkillButton = kit(s, 0, 0)
	eq(b.closed, false, "Wall is castable with 10 red and 10 green")
	b.hovered.emit(true)
	eq(card_name(s), "Wall", "the card is Wall's")
	eq(card(s).reason_text(), "", "no reason chip on an open button")
	eq(card(s).body_text(), "Convert Pattern to Stone. Per 10 green held: +1 Stone.", "the body is Wall's text")
	eq(card(s).keys_visible(), false, "the keyword rules wait for Alt")
	s.free()


## Bug: the card stays up after the mouse leaves the button.
func test_skill_card_hides_when_the_mouse_leaves_the_skill_button() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	eq(card(s).visible, false, "nothing hovered, so the card is hidden")
	var b: SkillButton = kit(s, 0, 0)
	b.hovered.emit(true)
	eq(card(s).visible, true, "the card shows while the button is hovered")
	b.hovered.emit(false)
	eq(card(s).visible, false, "the card hides on leave")
	s.free()


## Bug: hovering a Stone shows nothing, the wrong count, or no icon.
func test_hovering_a_marked_cell_shows_its_icon_rule_and_count() -> void:
	var d: Duel = _duel_with(0, [0, 0, 0, 0])
	d.state.boards[1].put(Vector2i(2, 3), Cell.make(Gem.RED, Mark.STONE, 2))
	var s: Screen = screen_for(_referee_from(d))
	board_node(s, 1).cell_hovered.emit(1, Vector2i(2, 3))
	eq(hover_visible(s), true, "the panel shows over a marked cell")
	eq(hover_title(s), "Stone 2", "the title is the mark and its count")
	eq(hover_body(s).begins_with("Can't be swapped or matched."), true, "the body is the Stone rule")
	var icon: TextureRect = s.get_node("HoverPanel/Icon")
	eq(icon.texture, STONE_ICON, "the icon is the Stone mark")
	board_node(s, 1).cell_hovered.emit(1, Vector2i(2, 4))
	eq(hover_visible(s), false, "a plain cell shows nothing")
	s.free()


## Bug: the 9x11 padlock is stretched to fill a 16 px box, which breaks the one pixel scale.
func test_lock_hover_icon_is_drawn_at_its_own_size() -> void:
	var d: Duel = _duel_with(0, [0, 0, 0, 0])
	d.state.boards[0].put(Vector2i(1, 1), Cell.make(Gem.BLUE, Mark.LOCK, 1))
	var s: Screen = screen_for(_referee_from(d))
	board_node(s, 0).cell_hovered.emit(0, Vector2i(1, 1))
	eq(hover_title(s), "Lock 1", "the title is the mark and its count")
	var icon: TextureRect = s.get_node("HoverPanel/Icon")
	eq(icon.size, Vector2(9, 11), "the padlock keeps its 9x11 size")
	eq(icon.position, Vector2(9, 7), "centred in the 16 px box at (6, 5) on whole pixels")
	s.free()


## Bug: a cooldown shows as a payment problem.
func test_skill_on_cooldown_names_the_count_in_its_chip() -> void:
	var d: Duel = _duel_with(0, [20, 20, 20, 20])
	d.state.seats[0].cooldowns = PackedInt32Array([0, 0, 0, 2])
	var r: Referee = _referee_from(d)
	var s: Screen = screen_for(r)
	var b: SkillButton = kit(s, 0, 3)
	eq(b.closed, true, "Quarry is closed while it cools down")
	eq(b.cooldown, 2, "the button shows the 2 turns left")
	b.hovered.emit(true)
	eq(card(s).reason_text(), "Cooldown 2", "the card's chip is the cooldown count")
	s.on_skill(3)
	eq(r.history.size(), 0, "pressing it casts nothing")
	s.free()


## Bug: a dazed seat sees a payment reason.
func test_dazed_seat_skill_card_chip_is_dazed() -> void:
	var d: Duel = _duel_with(0, [20, 20, 20, 20])
	d.state.seats[0].daze_turns = 1
	var r: Referee = _referee_from(d)
	var s: Screen = screen_for(r)
	kit(s, 0, 2).hovered.emit(true)
	eq(card(s).reason_text(), "Dazed", "the card's chip is Dazed")
	s.on_skill(2)
	eq(r.history.size(), 0, "a dazed seat casts nothing")
	s.free()


## Bug: the waiting seat's kit can be clicked, or its card shows a reason meant for the seat to move.
func test_waiting_seats_skill_buttons_are_closed_and_give_no_reason() -> void:
	var r: Referee = referee_with(0, [20, 20, 20, 20])
	var s: Screen = screen_for(r)
	for i: int in range(4):
		eq(kit(s, 1, i).disabled, true, "skill %d of the waiting seat is not clickable" % i)
	kit(s, 1, 0).hovered.emit(true)
	eq(card_name(s), "Edge", "the waiting seat's skill still shows its card")
	eq(card(s).reason_text(), "", "with no reason chip")
	eq(card(s).body_text(), "Convert red gems in Pattern to Skull. Cooldown 2.", "and Edge's text")
	s.free()


## Bug (X1): an Extra turn skill that is shut for the rest of the run shows "No target", or
## its button stays live in the Extra turn.
func test_extra_turn_skill_is_shut_for_the_rest_of_the_run() -> void:
	var r: Referee = referee_with(1, [20, 0, 0, 30])
	var s: Screen = screen_for(r)
	s.on_skill(1)
	eq(r.history.size(), 1, "Lunge was cast with Hold 15 yellow met (26 yellow left after paying)")
	eq(r.active_seat(), 1, "the Extra turn keeps Fencer to move")
	var b: SkillButton = kit(s, 1, 1)
	eq(b.closed, true, "Lunge is closed in the Extra turn even though it is affordable")
	b.hovered.emit(true)
	eq(card(s).reason_text(), "Cast this run", "the card's chip is Cast this run")
	s.on_skill(1)
	eq(r.history.size(), 1, "clicking it again submits nothing")
	s.free()


func hover_rect(s: Screen) -> Rect2:
	var c: Control = s.get_node("HoverPanel")
	return Rect2(c.position, c.size)


## Bug: the card for a top-row skill starts over the button instead of below its row. Rows start at
## y=122 and 166 and are 40 tall, so the card starts 4 px under: 166 and 210.
func test_card_of_a_top_two_skill_sits_below_its_row() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	kit(s, 0, 0).hovered.emit(true)
	eq(card_rect(s).position, Vector2(217, 166), "Wall (row at 122) puts the card at y=166")
	kit(s, 0, 0).hovered.emit(false)
	kit(s, 0, 1).hovered.emit(true)
	eq(card_rect(s).position, Vector2(217, 210), "Rubble (row at 166) puts the card at y=210")
	s.free()


## Bug: the card for a bottom-row skill hangs below the row or overlaps it. Rows at 210 and 254 end
## the card at 206 and 250.
func test_card_of_a_bottom_two_skill_ends_above_its_row() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	kit(s, 0, 2).hovered.emit(true)
	eq(card_rect(s).end.y, 206.0, "Bulwark (row at 210) puts the card's bottom edge at 206")
	kit(s, 0, 2).hovered.emit(false)
	kit(s, 0, 3).hovered.emit(true)
	eq(card_rect(s).end.y, 250.0, "Quarry (row at 254) puts the card's bottom edge at 250")
	s.free()


## Bug: some card, or its keyword box with Alt held, covers its own button or leaves the screen.
func test_no_skill_card_or_keyword_box_covers_its_own_button_or_leaves_the_screen() -> void:
	var r: Referee = referee_with(0, [20, 20, 20, 20])
	var s: Screen = screen_for(r)
	s.on_alt(true)
	for seat: int in range(2):
		for slot: int in range(4):
			var b: SkillButton = kit(s, seat, slot)
			b.hovered.emit(true)
			var c: Rect2 = card_rect(s)
			var k: Rect2 = keys_rect(s)
			var button: Rect2 = Rect2(b.global_position, b.size)
			is_true(not c.intersects(button), "seat %d slot %d: the card %s covers its button %s" % [seat, slot, str(c), str(button)])
			is_true(not k.intersects(button), "seat %d slot %d: the keyword box %s covers its button %s" % [seat, slot, str(k), str(button)])
			is_true(c.position.y >= 30.0 and c.end.y <= 358.0, "seat %d slot %d: the card %s is inside the screen" % [seat, slot, str(c)])
			is_true(k.position.y >= 30.0 and k.end.y <= 358.0 and k.position.x >= 0.0 and k.end.x <= 640.0, "seat %d slot %d: the keyword box %s is inside the screen" % [seat, slot, str(k)])
			b.hovered.emit(false)
	s.free()


# --- live numbers on the card ------------------------------------------------------------------

## Wall's card for Mason holding `green` green and 4 red; returns the Stone chip's value, then casts
## Wall at D1 (column 3, bottom row) and returns the Stones on the Fencer's board.
func wall_chip_then_stones(green: int) -> Array[String]:
	var r: Referee = referee_with(0, [4, 0, green, 0])
	var s: Screen = screen_for(r)
	kit(s, 0, 0).hovered.emit(true)
	var chip: String = card(s).outcome_value(0)
	kit(s, 0, 0).hovered.emit(false)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 7), LEFT)
	var placed: int = stones_on(r, 1)
	s.free()
	return [chip, str(placed)]


## Bug (E13): the Stone count reads mana before paying, so 25 green (19 after paying 6) shows +2.
func test_e13_wall_card_with_25_green_shows_4_stones_and_the_cast_places_4() -> void:
	eq(wall_chip_then_stones(25), ["4", "4"] as Array[String], "19 green after paying: 3 + 1 Stones on the card and on the board")


## Bug (E13): the bonus rounds the wrong way or misses the edge: 26 green is 20 after paying, +2.
func test_e13_wall_card_with_26_green_shows_5_stones_and_the_cast_places_5() -> void:
	eq(wall_chip_then_stones(26), ["5", "5"] as Array[String], "20 green after paying: 3 + 2 Stones on the card and on the board")


## Lunge's card for Fencer holding `red` red and `yellow` yellow; returns the Strike chip's value,
## then casts Lunge and returns the HP Mason lost.
func lunge_chip_then_damage(red: int, yellow: int) -> Array[String]:
	var r: Referee = referee_with(1, [red, 0, 0, yellow])
	var s: Screen = screen_for(r)
	kit(s, 1, 1).hovered.emit(true)
	var chip: String = card(s).outcome_value(0)
	kit(s, 1, 1).hovered.emit(false)
	var before: int = r.view_for(1).seats[0].hp
	s.on_skill(1)
	var lost: int = before - r.view_for(1).seats[0].hp
	s.free()
	return [chip, str(lost)]


## Bug (E13): Lunge's Strike reads red before paying, so 12 red (7 after paying 5) shows +1.
func test_e13_lunge_card_with_12_red_shows_strike_4_and_the_cast_deals_4() -> void:
	eq(lunge_chip_then_damage(12, 4), ["4", "4"] as Array[String], "7 red after paying: Strike 4 on the card and 4 off Mason's HP")


## Bug (E13): the per-8 bonus misses its edge: 13 red is 8 after paying, +1.
func test_e13_lunge_card_with_13_red_shows_strike_5_and_the_cast_deals_5() -> void:
	eq(lunge_chip_then_damage(13, 4), ["5", "5"] as Array[String], "8 red after paying: Strike 5 on the card and 5 off Mason's HP")


## Bug (E13): the Extra turn chip reads yellow before paying, so 18 yellow (14 after paying 4) looks met.
func test_e13_lunge_extra_turn_chip_is_dim_one_short_and_the_turn_passes() -> void:
	var r: Referee = referee_with(1, [5, 0, 0, 18])
	var s: Screen = screen_for(r)
	kit(s, 1, 1).hovered.emit(true)
	eq(card(s).outcome_value(1), "Extra turn", "the second chip is the Hold's Extra turn")
	eq(card(s).outcome_lit(1), false, "14 yellow after paying is under 15, so it is dim")
	eq(card(s).outcome_missing(1), "-1", "one yellow short")
	kit(s, 1, 1).hovered.emit(false)
	s.on_skill(1)
	eq(r.active_seat(), 0, "the cast earned no Extra turn: Mason is to move")
	s.free()


## Bug: the chip stays dim at the edge, where 19 yellow leaves exactly 15 after paying.
func test_e13_lunge_extra_turn_chip_is_lit_at_exactly_15_after_paying_and_the_turn_stays() -> void:
	var r: Referee = referee_with(1, [5, 0, 0, 19])
	var s: Screen = screen_for(r)
	kit(s, 1, 1).hovered.emit(true)
	eq(card(s).outcome_lit(1), true, "15 yellow after paying meets Hold 15, so it is lit")
	eq(card(s).outcome_missing(1), "", "nothing is missing")
	kit(s, 1, 1).hovered.emit(false)
	s.on_skill(1)
	eq(r.active_seat(), 1, "the cast earned the Extra turn: Fencer is still to move")
	s.free()


## Bug: Rubble's Strike ignores the Stones on the board (the `each` rider), so the card shows 0.
func test_rubble_card_with_two_enemy_stones_shows_strike_6_and_the_cast_deals_6() -> void:
	var d: Duel = _duel_with(0, [0, 4, 0, 8])
	d.state.boards[1].put(Vector2i(0, 7), Cell.make(Gem.RED, Mark.STONE, 2))
	d.state.boards[1].put(Vector2i(1, 7), Cell.make(Gem.BLUE, Mark.STONE, 2))
	var r: Referee = _referee_from(d)
	var s: Screen = screen_for(r)
	kit(s, 0, 1).hovered.emit(true)
	eq(card(s).outcome_value(0), "6", "two Stones, Strike 3 each")
	kit(s, 0, 1).hovered.emit(false)
	s.on_skill(1)
	eq(60 - r.view_for(0).seats[1].hp, 6, "the cast took 6 off Fencer's 60")
	s.free()


## Bug: the Pattern row draws a generic shape instead of the class's own. On the 5x5 grid Mason's
## column of 3 stands in column 2 with the picked cell at its foot; Fencer's row fills row 2.
func test_pattern_diagram_draws_each_classs_own_shape() -> void:
	var icon: Control = PatternIcon.new()
	icon.pattern = {"kind": "column_from_bottom", "length": 3}
	eq(icon.lit_cells(), [Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)] as Array[Vector2i], "Mason: a column of 3, the picked cell last at the bottom")
	icon.pattern = {"kind": "row"}
	eq(icon.lit_cells(), [Vector2i(0, 2), Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(2, 2)] as Array[Vector2i], "Fencer: the whole middle row, the picked cell last")
	icon.free()


## Bug: a skill with no rider still gets an outcome row, which repeats its text.
func test_skill_with_no_rider_has_no_outcome_row() -> void:
	var r: Referee = referee_with(1, [20, 20, 20, 20])
	var s: Screen = screen_for(r)
	kit(s, 1, 2).hovered.emit(true)
	eq(card_name(s), "Riposte", "the card is Riposte's")
	eq(card(s).outcome_count(), 0, "Riposte. Lasts 3. has nothing that varies")
	s.free()


## Bug: a cost met exactly is marked short, or a cost one short is not, on the button or on the card.
func test_short_cost_is_marked_on_the_button_and_the_card_and_an_exact_cost_is_not() -> void:
	var r: Referee = referee_with(0, [4, 0, 5, 0])
	var s: Screen = screen_for(r)
	var wall: SkillButton = kit(s, 0, 0)
	eq(wall.is_short(Gem.mana_index(Gem.GREEN)), true, "5 green for a cost of 6: the button marks green")
	eq(wall.is_short(Gem.mana_index(Gem.RED)), false, "4 red for a cost of 4: the button leaves red plain")
	wall.hovered.emit(true)
	eq(card(s).pips_shown(), [[Gem.GREEN, 6, true, "-1"], [Gem.RED, 4, false, ""]] as Array[Array], "the card marks green one short and leaves red plain")
	s.free()


## Bug: the waiting seat's buttons hide what it cannot afford, so the player cannot read its next turn.
func test_waiting_seats_button_marks_a_cost_it_cannot_meet() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	eq(kit(s, 1, 1).is_short(Gem.mana_index(Gem.RED)), true, "Fencer with no red: Lunge's 5 red is marked")
	s.free()


# --- Alt ----------------------------------------------------------------------------------------

## Bug: Alt does nothing, or the keyword box stays after Alt is let go.
func test_alt_shows_the_keyword_rows_and_letting_go_hides_them() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	kit(s, 0, 0).hovered.emit(true)
	s.on_alt(true)
	eq(card(s).keys_visible(), true, "Alt held: the keyword box shows")
	eq(card(s).key_names(), ["Convert", "Pattern", "Stone", "Per held"] as Array[String], "one row per keyword in Wall's text, in text order")
	s.on_alt(false)
	eq(card(s).keys_visible(), false, "Alt let go: the box hides")
	s.free()


## Bug: Alt pressed before the mouse reaches a button is forgotten when the card opens.
func test_alt_held_before_hovering_opens_the_card_with_its_keyword_rows() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_alt(true)
	kit(s, 1, 3).hovered.emit(true)
	eq(card(s).keys_visible(), true, "the Feint card opens with its keyword box")
	eq(card(s).key_names(), ["Daze", "Cooldown"] as Array[String], "Feint's keywords")
	s.free()


## Bug: the keyword box covers the kit or the wrong board. Left kit: over the left board (x 12 to 212);
## right kit: over the right board (x 426 to 626).
func test_keyword_box_sits_over_the_hovered_kits_own_board() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_alt(true)
	kit(s, 0, 0).hovered.emit(true)
	is_true(keys_rect(s).position.x >= 12.0 and keys_rect(s).end.x <= 212.0, "Mason's box %s is over the left board" % str(keys_rect(s)))
	kit(s, 0, 0).hovered.emit(false)
	kit(s, 1, 0).hovered.emit(true)
	is_true(keys_rect(s).position.x >= 426.0 and keys_rect(s).end.x <= 626.0, "Fencer's box %s is over the right board" % str(keys_rect(s)))
	s.free()


## Bug: a marked cell's hover follows the skill rule and lands on the kit.
func test_marked_cell_hover_takes_the_top_slot() -> void:
	var d: Duel = _duel_with(0, [0, 0, 0, 0])
	d.state.boards[1].put(Vector2i(2, 3), Cell.make(Gem.RED, Mark.STONE, 2))
	var s: Screen = screen_for(_referee_from(d))
	board_node(s, 1).cell_hovered.emit(1, Vector2i(2, 3))
	eq(hover_rect(s).position, Vector2(217, 36), "the panel is at (217,36)")
	s.free()


## Bug: a status mark has no hover, or shows without its count.
func test_status_chip_hover_shows_the_keyword_line_and_count_in_the_top_slot() -> void:
	var d: Duel = _duel_with(0, [0, 0, 0, 0])
	d.state.seats[0].riposte_turns = 2
	var s: Screen = screen_for(_referee_from(d))
	var seat_panel: Control = s.get_node("SeatLeft")
	seat_panel.chip_hovered.emit(&"riposte", true)
	eq(hover_title(s), "Riposte 2", "the title is the status and its count")
	eq(hover_body(s).begins_with("The next enemy skill cast at you"), true, "the body is the Riposte rule")
	eq(hover_rect(s).position, Vector2(217, 36), "the panel is at (217,36)")
	seat_panel.chip_hovered.emit(&"riposte", false)
	eq(hover_visible(s), false, "the panel hides on leave")
	seat_panel.chip_hovered.emit(&"daze", true)
	eq(hover_visible(s), false, "a status the seat does not have shows nothing")
	s.free()


func divider_span(s: Screen, turn: int) -> Vector2:
	var t: Control = s.get_node("TurnLabel")
	t.set_turn(turn)
	var left: Control = s.get_node("TurnLabel/Left")
	var right: Control = s.get_node("TurnLabel/Right")
	return Vector2(left.global_position.x, right.global_position.x + right.size.x)


## Bug: a long turn number pushes a divider over a seat panel. The panels end at x=212 (214 with the
## shadow) and the right one starts at 426.
func test_turn_label_dividers_stay_between_the_seat_panels() -> void:
	var s: Screen = screen_for(referee_with(0, [0, 0, 0, 0]))
	for turn: int in [1, 10, 128, 300]:
		var span: Vector2 = divider_span(s, turn)
		is_true(span.x >= 214.0 and span.y <= 426.0, "turn %d: dividers span %s, inside 214 to 426" % [turn, str(span)])
	s.free()


# --- seat panels -------------------------------------------------------------------------------

func mana_texts(s: Screen, seat: int) -> Array[String]:
	var out: Array[String] = []
	for i: int in range(4):
		var l: Label = s.get_node("%s/Info/Mana%d/Value" % ["SeatLeft" if seat == 0 else "SeatRight", i])
		out.append(l.text)
	return out


func mana_icons(s: Screen, seat: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for i: int in range(4):
		var t: TextureRect = s.get_node("%s/Info/Mana%d/Icon" % ["SeatLeft" if seat == 0 else "SeatRight", i])
		out.append(t.texture)
	return out


## Bug: the rows follow gem order instead of the class's affinity, or an affinity row gets the cap of 20.
func test_mana_rows_list_affinity_colours_first_with_caps_30_then_the_others_with_20() -> void:
	var r: Referee = referee_with(0, [6, 3, 18, 9])
	var s: Screen = screen_for(r)
	eq(mana_texts(s, 0), ["18/30", "9/30", "6/20", "3/20"] as Array[String], "Mason: green and yellow at 30, then red and blue at 20")
	eq(mana_icons(s, 0), [Pal.GEM_GREEN, Pal.GEM_YELLOW, Pal.GEM_RED, Pal.GEM_BLUE] as Array[Texture2D], "Mason's rows run green, yellow, red, blue")
	eq(mana_texts(s, 1), ["0/30", "0/30", "0/20", "0/20"] as Array[String], "Fencer: red and yellow at 30, then green and blue at 20")
	eq(mana_icons(s, 1), [Pal.GEM_RED, Pal.GEM_YELLOW, Pal.GEM_GREEN, Pal.GEM_BLUE] as Array[Texture2D], "Fencer's rows run red, yellow, green, blue")
	s.free()


func name_colour(s: Screen, seat: int) -> Color:
	var l: Label = s.get_node("%s/Info/Name" % ("SeatLeft" if seat == 0 else "SeatRight"))
	return l.get_theme_color("font_color")


## Bug: both names stay bright, or the bright one is the seat that just moved.
func test_the_seat_to_move_has_the_bright_name_and_the_turn_label_reads_the_turn() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	eq(name_colour(s, 0), Pal.BRIGHT, "seat 0 to move is bright")
	eq(name_colour(s, 1), Pal.TEXT, "seat 1 waiting is in the text colour")
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	eq(name_colour(s, 0), Pal.TEXT, "after the swap seat 0 is dimmed")
	eq(name_colour(s, 1), Pal.BRIGHT, "and seat 1 is bright")
	var label: Label = s.get_node("TurnLabel/Label")
	eq(label.text, "Turn 2", "the turn label reads Turn 2")
	s.free()


# --- event feed and last move ------------------------------------------------------------------

func defs_mf() -> Array[ClassDef]:
	return [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]


func ev(type: StringName, seat: int, data: Dictionary) -> GameEvent:
	return GameEvent.make(type, seat, -1, &"swap", 1, data)


## Bug: a cascade gives one row per event, or splits one colour's gains, or puts the damage on the
## actor's row so it reads as the actor's loss.
func test_feed_groups_a_swap_into_the_actors_row_and_the_hurt_seats_row() -> void:
	var events: Array[GameEvent] = [
		ev(GameEvent.SWAPPED, 0, {"a": Vector2i(0, 0), "b": Vector2i(1, 0)}),
		ev(GameEvent.MANA, 0, {"colour": Gem.GREEN, "amount": 6, "total": 6, "lost": 0, "from": &"match"}),
		ev(GameEvent.MATCHED, 0, {"cells": [Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7)] as Array[Vector2i], "colour": Gem.SKULL, "size": 3}),
		ev(GameEvent.DAMAGE, 1, {"amount": 3, "absorbed": 0, "hp": 57, "guard": 0, "source": &"skull"}),
		ev(GameEvent.MANA, 0, {"colour": Gem.GREEN, "amount": 2, "total": 8, "lost": 0, "from": &"match"}),
		ev(GameEvent.MANA, 0, {"colour": Gem.YELLOW, "amount": 4, "total": 4, "lost": 0, "from": &"match"}),
		ev(GameEvent.EXTRA_TURN, 0, {"source": &"match"}),
	]
	var rows: Array[Dictionary] = Describe.rows_for(events, defs_mf())
	eq(rows.size(), 2, "one row for Mason, one for Fencer")
	eq(rows[0]["name"], "Mason", "the actor's row comes first")
	eq(token_texts(rows[0]), ["+8", "+4", "", "Extra turn"] as Array[String], "green 6 + 2 as one +8, yellow +4, a bare skull, then Extra turn")
	eq(token_kinds(rows[0]), [Describe.GEM, Describe.GEM, Describe.SKULLS, Describe.WORD] as Array[StringName], "two gains, the skulls that hit, the word")
	eq(rows[1]["name"], "Fencer", "the second row is the seat that was hurt")
	eq(token_texts(rows[1]), ["-3"] as Array[String], "Fencer lost 3 HP")


## Bug (E1a): a gain the cap cut to 0 leaves the actor's row empty, so it is unclear who moved.
func test_feed_shows_a_gain_the_cap_cut_to_nothing_as_plus_zero() -> void:
	var events: Array[GameEvent] = [
		ev(GameEvent.SWAPPED, 0, {"a": Vector2i(0, 0), "b": Vector2i(1, 0)}),
		ev(GameEvent.MANA, 0, {"colour": Gem.GREEN, "amount": 0, "total": 30, "lost": 6, "from": &"match"}),
	]
	var rows: Array[Dictionary] = Describe.rows_for(events, defs_mf())
	eq(rows.size(), 1, "nothing happened to Fencer, so one row")
	eq(token_texts(rows[0]), ["+0"] as Array[String], "green at its cap gains +0")


## Bug: a capped colour fills a row that already says what changed with a +0.
func test_feed_drops_a_capped_colour_when_the_row_has_a_real_gain() -> void:
	var events: Array[GameEvent] = [
		ev(GameEvent.SWAPPED, 0, {"a": Vector2i(0, 0), "b": Vector2i(1, 0)}),
		ev(GameEvent.MANA, 0, {"colour": Gem.GREEN, "amount": 0, "total": 30, "lost": 6, "from": &"match"}),
		ev(GameEvent.MANA, 0, {"colour": Gem.YELLOW, "amount": 4, "total": 4, "lost": 0, "from": &"match"}),
	]
	var rows: Array[Dictionary] = Describe.rows_for(events, defs_mf())
	eq(token_texts(rows[0]), ["+4"] as Array[String], "only yellow +4; the capped green adds nothing")


## Bug (E3): damage Guard absorbs is counted as HP lost.
func test_feed_splits_a_strike_into_hp_lost_and_guard_used_on_the_hurt_seats_row() -> void:
	var events: Array[GameEvent] = [
		GameEvent.make(GameEvent.CAST, 1, -1, &"lunge", 0, {"skill": &"lunge", "slot": 1, "paid": PackedInt32Array([5, 0, 0, 4])}),
		GameEvent.make(GameEvent.DAMAGE, 0, -1, &"lunge", 0, {"amount": 6, "absorbed": 2, "hp": 66, "guard": 0, "source": &"strike"}),
	]
	var rows: Array[Dictionary] = Describe.rows_for(events, defs_mf())
	eq(token_texts(rows[0]), ["Lunge"] as Array[String], "Fencer's row is the cast skill")
	eq(rows[1]["name"], "Mason", "Mason's row carries the hit")
	eq(token_texts(rows[1]), ["-4", "-2"] as Array[String], "4 off HP and 2 off Guard")


## Bug: a cast is shown as a swap, or the Stones it placed land on the caster's row.
func test_feed_row_for_wall_is_the_skill_then_the_stones_on_the_enemy_row() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 7), LEFT)
	var rows: Array[Dictionary] = feed(s).rows
	eq(rows.size(), 2, "the cast made two rows")
	eq(token_texts(rows[0]), ["Wall"] as Array[String], "Mason's row is the skill")
	eq(rows[1]["name"], "Fencer", "the Stones show on Fencer's row")
	eq(token_texts(rows[1]), ["+3"] as Array[String], "three Stones (4 green after paying, no bonus)")
	s.free()


## Property: through any run of commands the feed never holds more than four rows, never starts with
## the tail of a wrapped row, and each command adds at most two named rows.
func test_feed_never_shows_more_than_four_rows() -> void:
	var seed_value: int = 7
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var r: Referee = referee_with(0, [8, 8, 8, 8])
	var s: Screen = screen_for(r)
	for step: int in range(60):
		if r.is_over():
			break
		var seat: int = r.active_seat()
		var options: Array[Dictionary] = r.options_for(seat)
		var o: Dictionary = options[rng.randi_range(0, options.size() - 1)]
		if Commands.is_swap(o):
			s.on_cell(seat, Commands.cell(o, "a"), LEFT)
			s.on_cell(seat, Commands.cell(o, "b"), LEFT)
		elif Commands.is_cast(o):
			s.on_skill(Commands.slot_of(o))
			if Commands.has_anchor(o):
				s.on_cell(1 - seat if defs_mf()[seat].skill(Commands.slot_of(o)).anchor == SkillDef.ANCHOR_ENEMY_CELL else seat, Commands.cell(o, "anchor"), LEFT)
		else:
			s.on_pass()
		var rows: Array[Dictionary] = feed(s).rows
		is_true(rows.size() <= 4, "seed %d step %d: the feed shows %d rows" % [seed_value, step, rows.size()])
		is_true(rows.is_empty() or str(rows[0]["name"]) != "", "seed %d step %d: the top row is the tail of a wrapped row" % [seed_value, step])
		var named_fresh: int = 0
		for row: Dictionary in rows:
			if bool(row["fresh"]) and str(row["name"]) != "":
				named_fresh += 1
		is_true(named_fresh <= 2, "seed %d step %d: one command added %d named rows" % [seed_value, step, named_fresh])
	s.free()


## Same result by two paths: the gems on the actor's row for a real swap add up to the mana the
## actor's seat gained.
func test_feed_gems_for_a_real_swap_equal_the_mana_the_actor_gained() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var before: PackedInt32Array = r.view_for(0).seats[0].mana.duplicate()
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	var after: PackedInt32Array = r.view_for(0).seats[0].mana
	var gained: int = 0
	for i: int in range(4):
		gained += after[i] - before[i]
	var shown: int = 0
	var rows: Array[Dictionary] = feed(s).rows
	var tokens: Array = rows[0]["tokens"]
	for t: Variant in tokens:
		var token: Dictionary = t
		if token["kind"] == Describe.GEM:
			shown += int(token["value"])
	eq(rows[0]["name"], "Mason", "the swap's first row is Mason's")
	eq(shown, gained, "the gem numbers on Mason's row add up to the mana Mason gained")
	s.free()


## Bug: the last swap is not outlined, or only one of its cells is.
func test_a_swap_outlines_both_cells_on_the_swapping_seats_board() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	var marked: Array[Vector2i] = last_cells(s, 0)
	eq(marked.size(), 2, "two cells are outlined on the swapping board")
	eq(marked.has(Commands.cell(opt, "a")) and marked.has(Commands.cell(opt, "b")), true, "they are the two swapped cells")
	eq(last_cells(s, 1).size(), 0, "the other board has no outline")
	s.free()


## Bug: a cast outlines the wrong board or only the anchor.
func test_a_cast_outlines_the_cells_it_covered_on_the_target_board() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 5), LEFT)
	var marked: Array[Vector2i] = last_cells(s, 1)
	eq(marked.size(), 3, "Wall covers three cells")
	eq(marked.has(Vector2i(3, 3)) and marked.has(Vector2i(3, 4)) and marked.has(Vector2i(3, 5)), true, "the column ending at the anchor")
	eq(last_cells(s, 0).size(), 0, "the caster's board has no outline")
	s.free()


## Bug: the outline of an earlier move stays when the other seat moves.
func test_the_next_command_replaces_the_outline() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var first: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(first, "a"), LEFT)
	s.on_cell(0, Commands.cell(first, "b"), LEFT)
	var second: Dictionary = first_swap(r, 1)
	s.on_cell(1, Commands.cell(second, "a"), LEFT)
	s.on_cell(1, Commands.cell(second, "b"), LEFT)
	eq(last_cells(s, 0).size(), 0, "seat 0's outline is gone")
	eq(last_cells(s, 1).has(Commands.cell(second, "a")), true, "seat 1's swap is outlined")
	s.free()


## Bug: a pair the referee refuses wipes the outline of the last real move.
func test_a_refused_pair_leaves_the_outline_alone() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var first: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(first, "a"), LEFT)
	s.on_cell(0, Commands.cell(first, "b"), LEFT)
	var pair: Array[Vector2i] = illegal_adjacent_pair(r, 1)
	s.on_cell(1, pair[0], LEFT)
	s.on_cell(1, pair[1], LEFT)
	eq(last_cells(s, 0).size(), 2, "the earlier outline is still there")
	s.free()


# --- end of the duel ---------------------------------------------------------------------------

func finished_screen(winner: int) -> Screen:
	var d: Duel = _duel_with(0, [0, 0, 0, 0])
	d.state.over = true
	d.state.winner = winner
	return screen_for(_referee_from(d))


func end_visible(s: Screen) -> bool:
	var c: Control = s.get_node("EndPanel")
	return c.visible


## Bug: the end panel names the wrong seat, or never shows, or Session keeps the old winner.
func test_end_panel_names_the_winning_class_and_session_records_the_seat() -> void:
	var s: Screen = finished_screen(1)
	eq(end_visible(s), true, "the end panel shows when the duel is over")
	var l: Label = s.get_node("EndPanel/Winner")
	eq(l.text, "Fencer", "seat 1 won, so the panel names Fencer")
	eq(Session.last_winner, 1, "Session.last_winner holds the winning seat")
	Session.last_winner = -1
	s.free()


## Bug: a draw names a class, or no winner is recorded as seat 0.
func test_end_panel_reads_draw_when_nobody_won() -> void:
	var s: Screen = finished_screen(-1)
	var l: Label = s.get_node("EndPanel/Winner")
	eq(l.text, "Draw", "no winner reads Draw")
	eq(Session.last_winner, -1, "Session.last_winner is -1 for a draw")
	s.free()


## Bug: Rematch reuses the finished referee, keeps the end panel, or keeps the old seed.
func test_rematch_starts_a_new_duel_of_the_same_classes_with_a_new_seed() -> void:
	var s: Screen = finished_screen(0)
	var old: Referee = s.referee
	var rematch: Button = s.get_node("EndPanel/Rematch")
	rematch.pressed.emit()
	eq(s.referee != old, true, "a new referee is running")
	eq(s.referee.is_over(), false, "the new duel is not over")
	eq(s.referee.history.size(), 0, "no command has been played in it")
	eq(end_visible(s), false, "the end panel is hidden")
	eq(s.defs[0].name + "/" + s.defs[1].name, "Mason/Fencer", "the classes are the same")
	eq(Session.seed_value != 0 and Session.seed_value != 11, true, "a new seed was picked and written to Session")
	Session.seed_value = 0
	s.free()


# --- pause -------------------------------------------------------------------------------------

func pause_visible(s: Screen) -> bool:
	var c: Control = s.get_node("PausePanel")
	return c.visible


## Bug: Escape does nothing, or does not close the panel again.
func test_escape_with_nothing_to_cancel_opens_and_closes_the_pause_panel() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	eq(pause_visible(s), false, "the pause panel starts closed")
	s.on_escape()
	eq(pause_visible(s), true, "Escape opened it")
	s.on_escape()
	eq(pause_visible(s), false, "Escape closed it")
	s.free()


## Bug: the pause panel swallows the Escape that should cancel a pending anchor.
func test_escape_cancels_a_pending_anchor_before_it_opens_the_pause_panel() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_escape()
	eq(pause_visible(s), false, "the first Escape only cancelled the pick")
	eq(board_node(s, 1).legal.size(), 0, "the anchors are gone")
	s.on_escape()
	eq(pause_visible(s), true, "the second Escape opens the panel")
	s.free()


## Bug: the board still takes clicks under the pause panel.
func test_the_board_takes_no_clicks_while_paused() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_escape()
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	eq(r.history.size(), 0, "no swap went through while the panel was open")
	s.free()


## Bug: New duel from the pause panel keeps the old duel, or the panel stays open.
func test_new_duel_from_the_pause_panel_starts_a_fresh_duel() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var opt: Dictionary = first_swap(r, 0)
	s.on_cell(0, Commands.cell(opt, "a"), LEFT)
	s.on_cell(0, Commands.cell(opt, "b"), LEFT)
	s.on_escape()
	var new_duel: Button = s.get_node("PausePanel/Box/NewDuel")
	new_duel.pressed.emit()
	eq(s.referee != r, true, "a new referee is running")
	eq(s.referee.history.size(), 0, "it has no commands yet")
	eq(pause_visible(s), false, "the panel closed")
	eq(last_cells(s, 0).size(), 0, "the old outline is gone")
	Session.seed_value = 0
	s.free()


# --- hand-over to the computer seat through the real timer -----------------------------------------

## Waits on timers until the human seat (0) is to move or the duel is over. False after `seconds`.
func wait_for_human(s: Screen, seconds: float) -> bool:
	var waited: float = 0.0
	while not s.referee.is_over() and s.referee.active_seat() != 0:
		if waited > seconds:
			return false
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return true


func hvc_screen(r: Referee) -> Screen:
	var s: Screen = SCENE.instantiate()
	s.autostart = false
	s.animation = "off"
	s.settings_path = off_settings_path()
	add_child(s)
	var timer: Timer = s.get_node("ComputerTimer")
	timer.wait_time = 0.02
	s.start_with(r, human_and_ai(), 1)
	return s


func computer_moves(r: Referee) -> int:
	var n: int = 0
	for h: Dictionary in r.history:
		if int(h["seat"]) == 1:
			n += 1
	return n


## Bug: a human move that passes the turn never starts the computer timer, so the duel stops
## (soft lock seen in Human vs computer, seed 1, AI on the right).
func test_computer_answers_every_human_swap_through_the_timer() -> void:
	var r: Referee = Referee.new()
	r.setup([&"mason", &"fencer"] as Array[StringName], 1)
	var s: Screen = hvc_screen(r)
	var played: int = 0
	for i: int in range(10):
		var back: bool = await wait_for_human(s, 20.0)
		is_true(back, "turn %d: control came back to the human within 20 s (active seat %d, turn %d)" % [i, r.active_seat(), s.view.turn])
		if not back or r.is_over():
			break
		var opt: Dictionary = first_swap(r, 0)
		var before: int = r.history.size()
		s.on_cell(0, Commands.cell(opt, "a"), LEFT)
		s.on_cell(0, Commands.cell(opt, "b"), LEFT)
		is_true(r.history.size() > before, "turn %d: the human swap reached the referee" % i)
		played += 1
	is_true(played == 10 or r.is_over(), "ten human turns were played (played %d)" % played)
	is_true(computer_moves(r) >= 10, "the computer moved at least once per human turn (moves %d)" % computer_moves(r))
	s.free()


## Bug: the skill-button path hands the turn over without starting the computer timer.
func test_computer_replies_after_a_human_cast() -> void:
	var r: Referee = referee_with(0, [0, 0, 3, 5])
	var s: Screen = hvc_screen(r)
	s.on_skill(2)
	eq(r.history.size(), 1, "Bulwark was cast")
	var back: bool = await wait_for_human(s, 20.0)
	is_true(back, "control came back to the human within 20 s")
	is_true(computer_moves(r) >= 1, "the computer replied (moves %d)" % computer_moves(r))
	s.free()


## Bug: the computer's own move is not outlined, so the human cannot see what it did.
func test_the_computers_move_is_outlined_on_its_board() -> void:
	var r: Referee = referee_with(0, [0, 0, 3, 5])
	var s: Screen = hvc_screen(r)
	s.on_skill(2)
	var back: bool = await wait_for_human(s, 20.0)
	is_true(back, "control came back to the human within 20 s")
	eq(last_cells(s, 1).size() > 0 or last_cells(s, 0).size() > 0, true, "the computer's last swap or cast is outlined")
	s.free()


# --- the whole screen against random handling ---------------------------------------------------

## Property: whatever is clicked, the referee only ever receives one of its own options, one
## command per handler call at most, and the screen never has to refuse its own command.
func test_random_clicks_only_send_commands_from_options() -> void:
	var seed_value: int = 42
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var r: Referee = referee_with(0, [8, 8, 8, 8])
	var s: Screen = screen_for(r)
	var sent: int = 0
	for step: int in range(600):
		if r.is_over():
			break
		var seat: int = r.active_seat()
		var before: Array[Dictionary] = r.options_for(seat)
		var size_before: int = r.history.size()
		var roll: int = rng.randi_range(0, 9)
		if roll < 4:
			var o: Dictionary = before[rng.randi_range(0, before.size() - 1)]
			if Commands.is_swap(o):
				s.on_cell(seat, Commands.cell(o, "a"), LEFT)
				s.on_cell(seat, Commands.cell(o, "b"), LEFT)
			else:
				s.on_pass()
		elif roll < 6:
			s.on_skill(rng.randi_range(0, 3))
		elif roll < 9:
			s.on_cell(rng.randi_range(0, 1), Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7)), LEFT)
		else:
			s.on_cancel()
		var grew: int = r.history.size() - size_before
		is_true(grew <= 1, "seed %d step %d: one handler call sent %d commands" % [seed_value, step, grew])
		if grew == 1:
			sent += 1
			var ok: bool = false
			for o: Dictionary in before:
				if Commands.same(o, r.history[size_before]):
					ok = true
			is_true(ok, "seed %d step %d: sent %s, which was not in the options" % [seed_value, step, str(r.history[size_before])])
	is_true(sent > 20, "seed %d: the clicks sent at least 20 commands (sent %d)" % [seed_value, sent])
	eq(s.refused, 0, "seed %d: the screen never built a command outside the options" % seed_value)
	s.free()


# --- animated play -----------------------------------------------------------------------------------

func normal_settings_path() -> String:
	var path: String = OS.get_temp_dir().path_join("gemellion_duel_smoke_normal.cfg")
	SettingsStore.save_to(path, {"animation": "normal"})
	return path


## A screen with Animation on. `speed` multiplies the presenter's speed: 1 plays in real time.
func animated_screen(r: Referee, who: Array[StringName], speed: float) -> Screen:
	var s: Screen = SCENE.instantiate()
	s.autostart = false
	s.animation = "normal"
	s.speed_scale = speed
	s.settings_path = normal_settings_path()
	add_child(s)
	var timer: Timer = s.get_node("ComputerTimer")
	timer.wait_time = 0.02
	s.start_with(r, who, 1)
	return s


## Waits frames until nothing plays and no float, chip or passing face is left. False after `seconds`.
func wait_rest(s: Screen, seconds: float) -> bool:
	var start: int = Time.get_ticks_msec()
	while not s.is_at_rest():
		if Time.get_ticks_msec() - start > int(seconds * 1000.0):
			return false
		await get_tree().process_frame
	return true


func wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func float_anchor(s: Screen, seat: int) -> Control:
	return s.get_node("%s/Info/HpRow/FloatAnchor" % ("SeatLeft" if seat == 0 else "SeatRight"))


## The first float on `seat`'s HP row, or null after `seconds`.
func wait_float(s: Screen, seat: int, seconds: float) -> Label:
	var start: int = Time.get_ticks_msec()
	while float_anchor(s, seat).get_child_count() == 0:
		if Time.get_ticks_msec() - start > int(seconds * 1000.0):
			return null
		await get_tree().process_frame
	return float_anchor(s, seat).get_child(0) as Label


func seat_node(s: Screen, seat: int) -> SeatPanel:
	return s.get_node("SeatLeft" if seat == 0 else "SeatRight")


func hp_text(s: Screen, seat: int) -> String:
	var l: Label = s.get_node("%s/Info/HpRow/Value" % ("SeatLeft" if seat == 0 else "SeatRight"))
	return l.text


func face(s: Screen, seat: int) -> Texture2D:
	var t: TextureRect = s.get_node("%s/Side/Portrait" % ("SeatLeft" if seat == 0 else "SeatRight"))
	return t.texture


## Clicks `o` through the screen's handlers, the way a person would.
func click_option(s: Screen, seat: int, o: Dictionary) -> void:
	if Commands.is_swap(o):
		s.on_cell(seat, Commands.cell(o, "a"), LEFT)
		s.on_cell(seat, Commands.cell(o, "b"), LEFT)
	elif Commands.is_cast(o):
		s.on_skill(Commands.slot_of(o))
		if Commands.has_anchor(o):
			var target: int = 1 - seat if defs_mf()[seat].skill(Commands.slot_of(o)).anchor == SkillDef.ANCHOR_ENEMY_CELL else seat
			s.on_cell(target, Commands.cell(o, "anchor"), LEFT)
	else:
		s.on_pass()


## Fencer to move holding 5 red and `yellow` yellow, Mason at `hp`: Lunge costs 5 red and 4 yellow, strikes
## for 3 + 1 per 8 red held after paying (so 4 with 12 red, 7 after paying) and has Hold 15 yellow for an Extra turn.
func lunge_referee(red: int, yellow: int, mason_hp: int) -> Referee:
	var d: Duel = _duel_with(1, [red, 0, 0, yellow])
	d.state.seats[0].hp = mason_hp
	return _referee_from(d)


# --- the values the widgets hold ---------------------------------------------------------------------

func label_at(s: Screen, path: String) -> String:
	var l: Label = s.get_node(path)
	return l.text


## Every seat panel number, bar, chip and skill cooldown: what the presenter's callables write. With
## `ends`, each bar and number as it will stand once its effect (a count, a pale band) ends, and the
## Guard mark as it will show then.
func panel_values(s: Screen, ends: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for seat: int in range(2):
		var base: String = "SeatLeft" if seat == 0 else "SeatRight"
		var panel: SeatPanel = seat_node(s, seat)
		var hp: ManaBar = s.get_node(base + "/Info/HpRow/Bar")
		out["hp%d" % seat] = [hp.target() if ends else hp.value, hp.max_value, label_at(s, base + "/Info/HpRow/Value")]
		var guard: Control = s.get_node(base + "/Info/GuardRow")
		var guard_count: Label = s.get_node(base + "/Info/GuardRow/Count")
		if ends:
			out["guard%d" % seat] = [guard.visible and panel.end_text(guard_count) != "0", panel.end_text(guard_count)]
		else:
			out["guard%d" % seat] = [guard.visible, guard_count.text]
		for i: int in range(4):
			var row: Control = s.get_node("%s/Info/Mana%d" % [base, i])
			var bar: ManaBar = row.get_node("Bar")
			var value: Label = row.get_node("Value")
			out["mana%d_%d" % [seat, i]] = [row.visible, bar.kind, bar.target() if ends else bar.value, bar.max_value, panel.end_text(value) if ends else value.text]
		var ward: Control = s.get_node(base + "/Side/Chips/Ward")
		out["ward%d" % seat] = ward.visible
		for chip: String in ["Riposte", "Daze", "Hex"]:
			var c: Control = s.get_node("%s/Side/Chips/%s" % [base, chip])
			out["%s%d" % [chip, seat]] = [c.visible, label_at(s, "%s/Side/Chips/%s/Count" % [base, chip])]
		for slot: int in range(4):
			var button: SkillButton = kit(s, seat, slot)
			out["cooldown%d_%d" % [seat, slot]] = button.cooldown
	return out


## Everything panel_values holds, plus the boards, the kit buttons, the turn label, the Pass button, the
## end panel and the name colours.
func screen_values(s: Screen) -> Dictionary:
	var out: Dictionary = panel_values(s)
	for i: int in range(2):
		var b: BoardView = board_node(s, i)
		out["board%d" % i] = b.data.to_dict()
		out["board%d_fx" % i] = b.has_fx()
		out["name%d" % i] = name_colour(s, i)
		for slot: int in range(4):
			var k: SkillButton = kit(s, i, slot)
			out["kit%d_%d" % [i, slot]] = [k.closed, k.disabled, k.armed]
	out["turn"] = label_at(s, "TurnLabel/Label")
	var pass_button: Button = s.get_node("PassButton")
	out["pass"] = [pass_button.visible, pass_button.disabled]
	out["end"] = end_visible(s)
	return out


## The keys whose values differ between two dictionaries.
func differing(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in a.keys():
		if not b.has(k) or a[k] != b[k]:
			out.append(str(k))
	return out


func _on_play_finished(s: Screen) -> void:
	_snap = panel_values(s, true)


func guard_float_anchor(s: Screen, seat: int) -> Control:
	return s.get_node("%s/Info/GuardFloatAnchor" % ("SeatLeft" if seat == 0 else "SeatRight"))


func overlay(s: Screen) -> FxOverlay:
	return s.get_node("FxOverlay")


## Every effect still on the screen: presenter particles and shapes, motes and flyers, a board effect,
## a seat panel effect, a bar's count or pale band, a float, a word chip.
func leftovers(s: Screen) -> Array[String]:
	var out: Array[String] = []
	if not s.presenter.effects_idle():
		out.append("a presenter particle or shape")
	if overlay(s).mote_count() > 0 or not overlay(s).is_idle():
		out.append("a mote or flyer")
	for i: int in range(2):
		if board_node(s, i).has_fx():
			out.append("board %d effect" % i)
		var panel: SeatPanel = seat_node(s, i)
		if not panel.fx_idle():
			out.append("seat %d panel effect" % i)
		for bar: Node in panel.find_children("Bar", "", true, false):
			var b: ManaBar = bar as ManaBar
			if b != null and not b.fx_idle():
				out.append("seat %d %s count or pale band" % [i, b.get_parent().name])
		if float_anchor(s, i).get_child_count() > 0:
			out.append("seat %d HP float" % i)
		if guard_float_anchor(s, i).get_child_count() > 0:
			out.append("seat %d Guard float" % i)
		if panel.chip_shown() != "":
			out.append("seat %d word chip" % i)
	return out


## Property, same result by two paths: after each of 30 commands the panel widgets as they will stand
## once their effects end, taken the moment the presenter finishes, and the whole screen once it is at
## rest, equal a screen built fresh from the view; and when `is_at_rest()` says so, no effect of any kind
## is left. Bug: a callable that writes the wrong number, cap, chip or cooldown, a float, mote, particle,
## count or pale band left behind, or `is_at_rest` blind to one of them.
func test_screen_equals_a_fresh_screen_after_every_command_of_a_30_command_duel() -> void:
	var seed_value: int = 5
	var r: Referee = Referee.new()
	r.setup([&"mason", &"fencer"] as Array[StringName], seed_value)
	var s: Screen = animated_screen(r, two_humans(), 30.0)
	s.presenter.finished.connect(_on_play_finished.bind(s))
	var players: Array[DuelPlayer] = [RandomPlayer.new(seed_value), RandomPlayer.new(seed_value + 1)]
	var panel_problems: Array[String] = []
	var rest_problems: Array[String] = []
	var left: Array[String] = []
	var played: int = 0
	for n: int in range(30):
		if r.is_over():
			break
		var seat: int = r.active_seat()
		click_option(s, seat, players[seat].choose(r, seat))
		is_true(await wait_rest(s, 20.0), "seed %d command %d: the screen came to rest within 20 s" % [seed_value, n])
		for k: String in leftovers(s):
			left.append("command %d: %s" % [n, k])
		var fresh: Screen = screen_for(r)
		for k: String in differing(_snap, panel_values(fresh)):
			panel_problems.append("command %d: %s" % [n, k])
		for k: String in differing(screen_values(s), screen_values(fresh)):
			rest_problems.append("command %d: %s" % [n, k])
		fresh.free()
		played += 1
	is_true(played >= 25, "seed %d: at least 25 commands were played (played %d)" % [seed_value, played])
	eq(panel_problems, [] as Array[String], "seed %d: at the presenter's finish the seat panels were heading for what a fresh screen shows" % seed_value)
	eq(rest_problems, [] as Array[String], "seed %d: at rest the whole screen held what a fresh screen shows" % seed_value)
	eq(left, [] as Array[String], "seed %d: at rest no effect of any kind was left" % seed_value)
	s.free()


## Each mana number on screen, seat 0's rows then seat 1's, top to bottom.
func mana_numbers(s: Screen) -> Array[int]:
	var out: Array[int] = []
	for seat: int in range(2):
		for i: int in range(4):
			var l: Label = s.get_node("%s/Info/Mana%d/Value" % ["SeatLeft" if seat == 0 else "SeatRight", i])
			out.append(int(l.text.get_slice("/", 0)))
	return out


## What the view holds for each row of `mana_numbers`, by the row's gem.
func view_mana_numbers(s: Screen, r: Referee) -> Array[int]:
	var out: Array[int] = []
	for seat: int in range(2):
		for i: int in range(4):
			var bar: ManaBar = s.get_node("%s/Info/Mana%d/Bar" % ["SeatLeft" if seat == 0 else "SeatRight", i])
			out.append(r.view_for(0).seats[seat].mana_of(bar.kind))
	return out


## Property over 30 seeded commands at 4 times speed, sampled every frame until rest: each mana number is
## never above the larger of what it showed before the command and what the view holds after it; in a
## swap's play, where mana only rises, it never goes down; at rest it shows the view's value. Bug: a
## count that overshoots, a gain sent with a running sum, or the end-of-play redraw snapping a counting
## number to its total while the count drags it back.
func test_mana_numbers_never_pass_their_final_value_mid_play_and_end_on_it() -> void:
	var seed_value: int = 9
	var r: Referee = Referee.new()
	r.setup([&"mason", &"fencer"] as Array[StringName], seed_value)
	var s: Screen = animated_screen(r, two_humans(), 4.0)
	var players: Array[DuelPlayer] = [RandomPlayer.new(seed_value), RandomPlayer.new(seed_value + 1)]
	var problems: Array[String] = []
	var played: int = 0
	for n: int in range(30):
		if r.is_over():
			break
		var seat: int = r.active_seat()
		var pick: Dictionary = players[seat].choose(r, seat)
		var before: Array[int] = mana_numbers(s)
		click_option(s, seat, pick)
		var after: Array[int] = view_mana_numbers(s, r)
		var last: Array[int] = before.duplicate()
		var start: int = Time.get_ticks_msec()
		while not s.is_at_rest() and Time.get_ticks_msec() - start < 20000:
			await get_tree().process_frame
			var now: Array[int] = mana_numbers(s)
			for k: int in range(now.size()):
				if now[k] > maxi(before[k], after[k]):
					problems.append("command %d row %d: showed %d, above %d before and %d after" % [n, k, now[k], before[k], after[k]])
				if Commands.is_swap(pick) and now[k] < last[k]:
					problems.append("command %d row %d: went down from %d to %d in a swap" % [n, k, last[k], now[k]])
			last = now
		if mana_numbers(s) != after:
			problems.append("command %d: at rest %s, the view holds %s" % [n, str(mana_numbers(s)), str(after)])
		played += 1
	is_true(played >= 25, "seed %d: at least 25 commands were played (played %d)" % [seed_value, played])
	eq(problems.slice(0, 5), [] as Array[String], "seed %d: no mana number passed its final value or ended off it" % seed_value)
	s.free()


# --- input while a command plays ---------------------------------------------------------------------

## Bug: clicks during a play reach the referee, so a second command lands on a board that is still
## moving (the referee already says seat 1 is to move).
func test_a_swap_clicked_while_an_update_plays_is_not_sent_and_one_clicked_after_it_is() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	click_option(s, 0, first_swap(r, 0))
	eq(s.is_busy(), true, "the first swap is playing")
	var second: Dictionary = first_swap(r, 1)
	click_option(s, 1, second)
	eq(r.history.size(), 1, "the swap clicked mid-play did not reach the referee")
	is_true(await wait_rest(s, 20.0), "the screen came to rest within 20 s")
	click_option(s, 1, second)
	eq(r.history.size(), 2, "the same swap clicked after the play went through")
	await wait_rest(s, 20.0)
	s.free()


## Bug: the click that ends a play also selects the gem under it, so the player's next click swaps
## the wrong pair. Lunge's damage float is on screen when the click lands.
func test_a_click_while_an_update_plays_skips_it_and_selects_no_gem() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(1)
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "the damage float appeared")
	s.on_cell(0, Vector2i(2, 3), LEFT)
	await wait_frames(3)
	eq(s.presenter.is_playing(), false, "the click ended the play within three frames")
	eq(s.is_busy(), false, "input is open again")
	eq(board_node(s, 0).selected, Vector2i(-1, -1), "the click selected no gem")
	eq(float_anchor(s, 0).get_child_count(), 0, "the float is gone")
	eq(hp_text(s, 0), "66/70", "the skipped play shows the final HP")
	eq(r.history.size(), 1, "only the cast reached the referee")
	s.free()


## Bug: Space or Enter does not skip, or any key does.
func test_space_and_enter_skip_the_play_and_another_key_does_not() -> void:
	for row: Array in [[KEY_SPACE, true], [KEY_ENTER, true], [KEY_A, false]]:
		var r: Referee = lunge_referee(12, 4, 70)
		var s: Screen = animated_screen(r, two_humans(), 1.0)
		s.on_skill(1)
		var key: InputEventKey = InputEventKey.new()
		key.keycode = int(row[0]) as Key
		key.pressed = true
		s._unhandled_input(key)
		await wait_frames(3)
		eq(s.presenter.is_playing(), not bool(row[1]), "key %d: the play %s" % [int(row[0]), "ended" if bool(row[1]) else "went on"])
		await wait_rest(s, 20.0)
		s.free()


## Bug: with the computer's turn next, the timer fires while the update plays, or never again.
## Ten human turns against the AI at seed 1, at 40 times speed. A play's command count is read on the
## presenter's own signals: at its first beat, at every beat after, and at `finished`; a command that
## reaches the referee in between moved mid-play.
func test_the_computer_moves_only_after_the_presenter_finishes_and_always_moves_after_it() -> void:
	var r: Referee = Referee.new()
	r.setup([&"mason", &"fencer"] as Array[StringName], 1)
	var s: Screen = animated_screen(r, human_and_ai(), 40.0)
	var mid_play_moves: Array[String] = []
	var at_first_beat: Array[int] = [-1]
	s.presenter.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void:
		if at_first_beat[0] < 0:
			at_first_beat[0] = r.history.size()
		elif r.history.size() != at_first_beat[0]:
			mid_play_moves.append("%s beat: %d commands, %d when the play began" % [kind, r.history.size(), at_first_beat[0]]))
	s.presenter.finished.connect(func() -> void:
		if at_first_beat[0] >= 0 and r.history.size() != at_first_beat[0]:
			mid_play_moves.append("finished: %d commands, %d when the play began" % [r.history.size(), at_first_beat[0]])
		at_first_beat[0] = -1)
	var played: int = 0
	for i: int in range(11):
		var start: int = Time.get_ticks_msec()
		while not r.is_over() and (r.active_seat() != 0 or s.is_busy()):
			if Time.get_ticks_msec() - start > 20000:
				break
			await get_tree().process_frame
		is_true(r.is_over() or (r.active_seat() == 0 and not s.is_busy()), "turn %d: control came back to the human within 20 s" % i)
		if r.is_over() or r.active_seat() != 0 or i == 10:
			break
		click_option(s, 0, first_swap(r, 0))
		played += 1
	eq(mid_play_moves, [] as Array[String], "the computer never moved while the presenter was playing")
	is_true(played == 10 or r.is_over(), "ten human turns were played (played %d)" % played)
	is_true(computer_moves(r) >= 10, "the computer answered every human turn (moves %d)" % computer_moves(r))
	await wait_rest(s, 20.0)
	s.free()


## Bug: a new duel started mid-play keeps the old play's float, chip, flash or face, or lets the old
## play write its final state over the new boards.
func test_rematch_pressed_mid_play_starts_a_clean_duel() -> void:
	var r: Referee = lunge_referee(5, 19, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(1)
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "the damage float was on screen before the rematch")
	var rematch: Button = s.get_node("EndPanel/Rematch")
	rematch.pressed.emit()
	eq(s.referee != r, true, "a new referee is running")
	eq(s.referee.history.size(), 0, "no command has been played in it")
	eq(float_anchor(s, 0).get_child_count() + float_anchor(s, 1).get_child_count(), 0, "no float is left")
	eq(seat_node(s, 0).chip_shown() + seat_node(s, 1).chip_shown(), "", "no word chip is left")
	eq(kit(s, 1, 1).armed, false, "the cast flash is released")
	eq(s.is_busy(), false, "input is open")
	await wait_frames(10)
	eq(s.presenter.is_playing(), false, "the old play has stopped")
	eq(s.presenter.display.diff_view(s.referee.view_for(0)), "", "the presenter's copy is the new duel's")
	eq(board_node(s, 0).data.equals(s.referee.view_for(0).boards[0]), true, "the left board shows the new duel")
	eq(board_node(s, 1).data.equals(s.referee.view_for(0).boards[1]), true, "the right board shows the new duel")
	eq(board_node(s, 0).has_fx() or board_node(s, 1).has_fx(), false, "no effect is left on a board")
	eq(leftovers(s), [] as Array[String], "no mote, flyer, particle, panel effect, pale band, float or chip of the old play is left")
	eq(hp_text(s, 0), "70/70", "Mason has full HP in the new duel")
	eq(get_tree().get_processed_tweens().size(), 0, "no tween is running")
	Session.seed_value = 0
	s.free()


## Bug: Title mid-play (the scene change takes the screen out of the tree, then frees it) leaves the old
## play running against a screen that is gone, or leaves nodes behind. The screen leaves mid-hit and is
## freed two frames later, as a scene change does.
func test_leaving_the_screen_mid_play_ends_the_play_and_leaves_no_node_behind() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(1)
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "the hit was on screen when the screen left")
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	remove_child(s)
	await wait_frames(2)
	eq(s.presenter.is_playing(), false, "the play ended once the screen left")
	s.free()
	await wait_frames(2)
	eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), orphans, "no node of the screen or its play is left behind")
	eq(get_tree().get_processed_tweens().size(), 0, "no tween is running")


## Bug: with Animation off a new effect still runs: a mote, flyer or particle, a seat panel count, pop or
## pale band, a Guard float, a turn look or the idle motion. Fencer's Lunge strikes Mason for 4 into Guard 2.
func test_with_animation_off_no_overlay_panel_or_board_effect_is_made() -> void:
	var d: Duel = _duel_with(1, [12, 0, 0, 4])
	d.state.seats[0].guard = 2
	var s: Screen = screen_for(_referee_from(d))
	s.on_skill(1)
	eq(hp_text(s, 0), "68/70", "the hit landed: Guard took 2 of 4")
	eq(leftovers(s), [] as Array[String], "no mote, flyer, particle, panel effect, pale band, float or chip")
	eq(s.presenter.peak_particles, 0, "no particle was made")
	eq([board_node(s, 0).turn_look, board_node(s, 1).turn_look, board_node(s, 0).idle_motion, board_node(s, 1).idle_motion],
		[BoardView.LOOK_NONE, BoardView.LOOK_NONE, false, false], "no turn look and no idle motion")
	s.free()


## Bug: Guard's share floats from the HP bar, or the HP number is no larger than the others. Fencer's
## Lunge strikes Mason for 4 into Guard 2: -2 rises beside the Guard mark, then -2 from the HP bar in the
## larger face.
func test_a_strike_into_guard_floats_guards_share_at_the_guard_mark_and_hps_share_larger_at_the_hp_bar() -> void:
	var d: Duel = _duel_with(1, [12, 0, 0, 4])
	d.state.seats[0].guard = 2
	var s: Screen = animated_screen(_referee_from(d), two_humans(), 1.0)
	s.on_skill(1)
	await wait_float(s, 0, 5.0)
	eq([float_texts(guard_float_anchor(s, 0)), float_texts(float_anchor(s, 0))], [["-2"], ["-2"]], "2 off Guard at the Guard mark, 2 off HP at the HP bar")
	is_true(tallest_float(float_anchor(s, 0)) > tallest_float(guard_float_anchor(s, 0)),
		"the HP number (%s tall) is taller than Guard's (%s)" % [str(tallest_float(float_anchor(s, 0))), str(tallest_float(guard_float_anchor(s, 0)))])
	await wait_rest(s, 20.0)
	s.free()


func float_texts(anchor: Control) -> Array[String]:
	var out: Array[String] = []
	for c: Node in anchor.get_children():
		var l: Label = c as Label
		out.append(l.text)
	return out


## The tallest number's height under `anchor`, 0 for none.
func tallest_float(anchor: Control) -> float:
	var h: float = 0.0
	for c: Node in anchor.get_children():
		var l: Label = c as Label
		h = maxf(h, l.get_minimum_size().y)
	return h


## Bug: the pained face shows for a hit Guard took whole, where no HP was lost. Lunge for 4 into Guard 10,
## every frame until rest.
func test_a_hit_guard_takes_whole_never_shows_the_pained_face() -> void:
	var d: Duel = _duel_with(1, [12, 0, 0, 4])
	d.state.seats[0].guard = 10
	var s: Screen = animated_screen(_referee_from(d), two_humans(), 1.0)
	var hurt: Texture2D = Portraits.texture_for(&"mason", Portraits.HURT)
	s.on_skill(1)
	var pained: Array[bool] = [false]
	var start: int = Time.get_ticks_msec()
	while not s.is_at_rest() and Time.get_ticks_msec() - start < 20000:
		pained[0] = pained[0] or face(s, 0) == hurt
		await get_tree().process_frame
	eq([pained[0], hp_text(s, 0), label_at(s, "SeatLeft/Info/GuardRow/Count")], [false, "70/70", "6"], "Guard 10 took the 4 whole: no pained face, HP 70, Guard 6")
	s.free()


## Bug: the screen never hears a status land, so Mason's Daze shows only as its beat ends, with no pop.
## Fencer's Feint: the frame Mason's Daze chip first shows, his panel is running its pop.
func test_a_daze_shows_on_its_target_with_its_pop_as_it_lands() -> void:
	var s: Screen = animated_screen(referee_with(1, [0, 0, 4, 6]), two_humans(), 1.0)
	var chip: Control = s.get_node("SeatLeft/Side/Chips/Daze")
	s.on_skill(3)
	var start: int = Time.get_ticks_msec()
	while not chip.visible and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
	eq([chip.visible, seat_node(s, 0).fx_idle()], [true, false], "Mason's Daze chip appeared with its pop running")
	await wait_rest(s, 20.0)
	s.free()


# --- the seat panels follow the motion ---------------------------------------------------------------

## Bug: the HP value is written when the command is sent, so the number drops before the hit. Fencer's
## Lunge takes 4 off Mason's 70.
func test_hp_and_the_damage_float_step_together_at_the_damage_beat() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	eq(hp_text(s, 0), "70/70", "Mason starts at 70")
	s.on_skill(1)
	eq(r.view_for(0).seats[0].hp, 66, "the referee already holds 66")
	eq(hp_text(s, 0), "70/70", "the panel still shows 70 at the cast")
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "a float rose from Mason's HP row")
	eq(float_label.text, "-4", "it reads -4")
	eq(hp_text(s, 0), "66/70", "the value stepped the moment the float showed")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(hp_text(s, 0), "66/70", "and stays at 66")
	s.free()


## Bug: the Extra turn chip lands on the wrong seat, or stays after the beat.
func test_the_extra_turn_chip_shows_beside_the_acting_seat_and_goes() -> void:
	var r: Referee = lunge_referee(5, 19, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(1)
	var start: int = Time.get_ticks_msec()
	while seat_node(s, 1).chip_shown() == "" and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
	eq(seat_node(s, 1).chip_shown(), "Extra turn", "Fencer, who cast, shows the chip")
	eq(seat_node(s, 0).chip_shown(), "", "Mason shows none")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(seat_node(s, 1).chip_shown(), "", "the chip is gone at rest")
	s.free()


## Bug: the cast button does not flash, flashes on the wrong seat's kit, or stays lit after the cast beat.
func test_a_cast_flashes_its_own_button_for_the_cast_beat_only() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(1)
	eq(kit(s, 1, 1).armed, true, "Lunge shows its hover look as the cast beat starts")
	eq(kit(s, 0, 1).armed, false, "Mason's button in the same slot does not")
	eq(kit(s, 1, 0).armed, false, "Fencer's other buttons do not")
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "the damage beat came")
	eq(kit(s, 1, 1).armed, false, "by the damage beat the flash is over")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	s.free()


## Bug: the cast flash goes on the acting seat's kit when the caster is the left seat, or needs an anchor click first.
func test_a_cast_with_an_anchor_flashes_the_left_kit() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 5), LEFT)
	eq(r.history.size(), 1, "Wall was cast")
	eq(kit(s, 0, 0).armed, true, "Wall flashes in Mason's kit")
	eq(kit(s, 1, 0).armed, false, "Fencer's first button does not")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(kit(s, 0, 0).armed, false, "the flash is gone at rest")
	s.free()


## A computer seat that casts the skill in `slot` whenever it is to move.
class CastSlot extends DuelPlayer:
	var slot: int = 0

	func _init(for_slot: int) -> void:
		slot = for_slot

	func choose(referee: Referee, seat: int) -> Dictionary:
		for o: Dictionary in referee.options_for(seat):
			if Commands.is_cast(o) and Commands.slot_of(o) == slot:
				return o
		return {}


## Bug: the computer's cast is not shown, because its kit is shut and a shut button has no hover look.
## The button is drawn open for the cast beat, and shut again after it.
func test_the_computers_shut_button_flashes_open_for_its_cast_and_is_shut_again_after() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, human_and_ai(), 1.0)
	s.players[1] = CastSlot.new(1)
	eq(kit(s, 1, 1).closed, true, "a computer seat's buttons are always shut")
	var start: int = Time.get_ticks_msec()
	while not kit(s, 1, 1).armed and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
	eq(r.history.size(), 1, "the computer cast Lunge")
	eq(kit(s, 1, 1).armed, true, "Lunge shows its hover look")
	eq(kit(s, 1, 1).disabled, false, "and is drawn open meanwhile")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(kit(s, 1, 1).closed, true, "Lunge is shut again")
	eq(kit(s, 1, 1).armed, false, "and plain")
	s.free()


## Bug: the hurt seat keeps its plain face through the hit, or keeps the pained one after.
func test_the_hurt_seat_shows_its_pained_face_while_the_damage_plays_and_then_its_own() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	var plain: Texture2D = face(s, 0)
	s.on_skill(1)
	var float_label: Label = await wait_float(s, 0, 5.0)
	is_true(float_label != null, "the hit landed")
	eq(face(s, 0), Portraits.texture_for(&"mason", Portraits.HURT), "Mason shows his hurt frame")
	is_true(face(s, 0) != plain, "which is not his plain frame")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(face(s, 0), plain, "Mason's plain frame is back at rest")
	s.free()


## Bug: the caster keeps its plain face through its own cast.
func test_the_caster_shows_its_cast_face_as_the_cast_starts() -> void:
	var r: Referee = lunge_referee(12, 4, 70)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	var plain: Texture2D = face(s, 1)
	s.on_skill(1)
	eq(face(s, 1), Portraits.texture_for(&"fencer", Portraits.CAST), "Fencer shows its cast frame")
	is_true(face(s, 1) != plain, "which is not its plain frame")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(face(s, 1), plain, "the plain frame is back at rest")
	s.free()


## Bug: the end panel shows before the last beat, or the winner and loser keep their plain faces.
## Lunge for 4 on Mason at 3 HP ends the duel for Fencer.
func test_the_end_panel_waits_for_the_play_and_the_winner_and_loser_keep_glad_and_sad_faces() -> void:
	var r: Referee = lunge_referee(12, 4, 3)
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	var plain_winner: Texture2D = face(s, 1)
	var plain_loser: Texture2D = face(s, 0)
	s.on_skill(1)
	eq(r.is_over(), true, "the referee has ended the duel")
	eq(end_visible(s), false, "the end panel is not up while the play runs")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	eq(end_visible(s), true, "the end panel shows when the play is over")
	eq(face(s, 1), Portraits.texture_for(&"fencer", Portraits.WIN), "the winner shows its glad frame")
	eq(face(s, 0), Portraits.texture_for(&"mason", Portraits.LOSE), "the loser shows its sad frame")
	is_true(face(s, 1) != plain_winner and face(s, 0) != plain_loser, "neither is its plain frame")
	Session.last_winner = -1
	s.free()


## Bug: the outline of the last command stays during the next play, or the new one shows too early.
func test_the_last_move_outline_clears_when_a_play_starts_and_shows_when_it_ends() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = animated_screen(r, two_humans(), 20.0)
	click_option(s, 0, first_swap(r, 0))
	is_true(await wait_rest(s, 20.0), "the first command came to rest")
	eq(last_cells(s, 0).size(), 2, "the first swap is outlined on board 0")
	click_option(s, 1, first_swap(r, 1))
	eq(last_cells(s, 0).size() + last_cells(s, 1).size(), 0, "no outline while the second command plays")
	is_true(await wait_rest(s, 20.0), "the second command came to rest")
	eq(last_cells(s, 0).size(), 0, "the first outline is gone")
	eq(last_cells(s, 1).size(), 2, "the second swap is outlined on board 1")
	s.free()


## Bug: the name highlight jumps to the new seat when the command is sent, not at the turn change.
func test_the_name_highlight_moves_at_the_turn_beat() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = animated_screen(r, two_humans(), 1.0)
	click_option(s, 0, first_swap(r, 0))
	eq(name_colour(s, 0), Pal.BRIGHT, "Mason's name is still bright as the swap starts")
	eq(name_colour(s, 1), Pal.TEXT, "Fencer's name is not")
	var start: int = Time.get_ticks_msec()
	while name_colour(s, 1) != Pal.BRIGHT and Time.get_ticks_msec() - start < 10000:
		await get_tree().process_frame
	eq(name_colour(s, 1), Pal.BRIGHT, "Fencer's name lights at the turn beat")
	eq(s.is_busy(), true, "while the play is still running")
	eq(name_colour(s, 0), Pal.TEXT, "and Mason's dims")
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	s.free()


## Bug: the feed shows the rows of an earlier command, or none, after an animated cast.
func test_the_feed_shows_the_rows_of_the_command_just_played_after_an_animated_cast() -> void:
	var r: Referee = referee_with(0, [10, 0, 10, 0])
	var s: Screen = animated_screen(r, two_humans(), 20.0)
	s.on_skill(0)
	s.on_cell(1, Vector2i(3, 7), LEFT)
	is_true(await wait_rest(s, 20.0), "the screen came to rest")
	var rows: Array[Dictionary] = feed(s).rows
	eq(rows.size(), 2, "the cast made two rows")
	eq(token_texts(rows[0]), ["Wall"] as Array[String], "Mason's row is the skill")
	eq(token_texts(rows[1]), ["+3"] as Array[String], "Fencer's row is three Stones")
	s.free()


## Bug: Animation off still plays beats, so tests and fast players wait on it.
func test_with_animation_off_a_command_is_finished_when_the_handler_returns() -> void:
	var r: Referee = lunge_referee(5, 19, 70)
	var s: Screen = screen_for(r)
	s.on_skill(1)
	eq(s.is_at_rest(), true, "no play, float or chip is left the moment the cast returns")
	eq(hp_text(s, 0), "66/70", "Mason's HP already shows the hit")
	eq(float_anchor(s, 0).get_child_count(), 0, "no float was made")
	s.free()


## Bug: the Animation setting is ignored, or Fast is not twice as fast.
func test_start_duel_takes_the_animation_setting_from_the_settings_file() -> void:
	for row: Array in [["off", false, 1.0], ["fast", true, 2.0], ["normal", true, 1.0]]:
		var path: String = OS.get_temp_dir().path_join("gemellion_duel_smoke_row.cfg")
		SettingsStore.save_to(path, {"animation": row[0]})
		var s: Screen = SCENE.instantiate()
		s.autostart = false
		s.settings_path = path
		add_child(s)
		s.start_duel(7)
		eq(s.presenter.animate, row[1], "%s: animate is %s" % [row[0], str(row[1])])
		eq(s.presenter.speed, row[2], "%s: speed is %s" % [row[0], str(row[2])])
		Session.seed_value = 0
		s.free()
		DirAccess.remove_absolute(path)


# --- floats and faces --------------------------------------------------------------------------------

## Bug: two numbers on one seat start on top of each other. The second must start a full line
## (the label's own height) above or below where the first has risen to.
func test_two_floats_of_one_seat_never_overlap() -> void:
	var anchor: Control = Control.new()
	add_child(anchor)
	var q: FloatQueue = FloatQueue.new(anchor)
	q.push("-3", &"damage")
	q.push("-2", &"guard")
	eq(anchor.get_child_count(), 1, "the second number waits while the first is just starting")
	var first: Label = anchor.get_child(0)
	var height: float = first.get_minimum_size().y
	var steps: int = 0
	while anchor.get_child_count() < 2 and steps < 100:
		q.advance(0.01)
		steps += 1
	eq(anchor.get_child_count(), 2, "the second number started within a second")
	var second: Label = anchor.get_child(1)
	is_true(second.position.y - first.position.y >= height, "the second starts %s px under the first, a line is %s" % [str(second.position.y - first.position.y), str(height)])
	anchor.free()


## Bug: a cleared queue keeps its waiting numbers, which float in after a skip or a new duel.
func test_clearing_a_float_queue_removes_shown_and_waiting_numbers() -> void:
	var anchor: Control = Control.new()
	add_child(anchor)
	var q: FloatQueue = FloatQueue.new(anchor)
	q.push("-3", &"damage")
	q.push("+2", &"heal")
	q.clear()
	q.advance(2.0)
	eq(anchor.get_child_count(), 0, "no number is on screen")
	eq(q.count(), 0, "none is waiting")
	anchor.free()


## Bug: a typo in data/portraits.json (a pose missing, a frame number with no file) silently shows the plain portrait.
func test_every_class_in_the_portrait_table_has_all_five_poses_with_a_frame_file() -> void:
	for id: StringName in [&"mason", &"fencer"]:
		for pose: StringName in [Portraits.IDLE, Portraits.HURT, Portraits.CAST, Portraits.WIN, Portraits.LOSE]:
			var frame: int = Portraits.frame_of(id, pose)
			is_true(frame > 0 and FileAccess.file_exists("res://assets/portraits/%s_%d.png" % [id, frame]), "%s %s has a frame file (frame %d)" % [id, pose, frame])


## A class with no row keeps its one portrait.
func test_a_class_with_no_portrait_row_shows_its_one_portrait() -> void:
	eq(Portraits.frame_of(&"thief", Portraits.HURT), 0, "thief has no row, so no frame")
	eq(Portraits.texture_for(&"thief", Portraits.HURT).resource_path, "res://assets/portraits/thief.png", "its portrait is thief.png")
