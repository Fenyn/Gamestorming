extends Node
## Scene smoke for the greybox duel screen. Every test drives the screen through its own handlers
## (on_cell, on_skill, on_cancel, on_hover) and reads the result from the referee's history and the
## screen's boards. No input event is pushed. Run:
##   godot --headless --path gemellion res://tests/scenes/greybox_smoke.tscn
## It prints `SPIKE RESULT: PASS` or `SPIKE RESULT: FAIL <n>` and quits.

const Screen = preload("res://scripts/greybox/duel_screen.gd")
const SCENE: PackedScene = preload("res://scenes/greybox/duel_greybox.tscn")
const LEFT: int = MOUSE_BUTTON_LEFT
const RIGHT: int = MOUSE_BUTTON_RIGHT
const HVH: int = 0

var checks: int = 0
var failures: Array[String] = []


func _ready() -> void:
	var names: Array[String] = []
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = str(m["name"])
		if n.begins_with("test_"):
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


## A duel of Mason (seat 0) and Fencer (seat 1) in which `active` is to move and holds the mana
## given as [red, blue, green, yellow]; the other seat holds none.
func referee_with(active: int, mana: Array[int]) -> Referee:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var d: Duel = Duel.new()
	d.setup(classes, 11, GameRules.load_default())
	d.state.active = active
	d.state.seats[0].mana = PackedInt32Array([0, 0, 0, 0])
	d.state.seats[1].mana = PackedInt32Array([0, 0, 0, 0])
	d.state.seats[active].mana = PackedInt32Array(mana)
	var r: Referee = Referee.new()
	r.setup_duel(d)
	return r


func screen_for(r: Referee) -> Screen:
	var s: Screen = SCENE.instantiate()
	add_child(s)
	s.start_with(r, HVH, 11)
	return s


func board_node(s: Screen, i: int) -> Control:
	return s.get_node("Board%d" % i)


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
	s.on_hover(1, Vector2i(3, 5))
	var mid: Array[Vector2i] = board_node(s, 1).outline
	eq(mid, [Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5)] as Array[Vector2i], "a column of 3 ending at the anchor")
	s.on_hover(1, Vector2i(3, 1))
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


# --- disabled buttons --------------------------------------------------------------------------

## Bug: a skill the seat cannot pay for is still cast, or opens an anchor pick.
func test_unaffordable_skill_button_submits_nothing() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	s.on_skill(0)
	s.on_skill(1)
	eq(r.history.size(), 0, "no cast reached the referee")
	eq(board_node(s, 1).legal.size(), 0, "no anchor pick opened")
	s.free()


## Bug: the button is disabled with no reason, and the hover leaves out the text or a keyword.
func test_unaffordable_skill_hover_gives_the_reason_then_the_text_then_the_keywords() -> void:
	var r: Referee = referee_with(0, [0, 0, 0, 0])
	var s: Screen = screen_for(r)
	var b: Button = s.get_node("KitActive/Skill1")
	eq(b.disabled, true, "Rubble is disabled with no mana")
	var expected: String = "Cannot pay: needs 4 blue, 8 yellow\n" \
		+ "Shatter every enemy Stone. Strike 3 each.\n" \
		+ "Shatter: Destroys gems on the enemy board. Nobody gains anything.\n" \
		+ "Stone: Can't be swapped or matched. A match next to it cracks it into a gem. Thaws after 3 of its owner's turns.\n" \
		+ "Strike: Deals N damage. Guard takes it first."
	eq(b.tooltip_text, expected, "reason, skill text, then one line per keyword in text order")
	s.free()


## Bug: a cooldown shows as a payment problem.
func test_skill_on_cooldown_names_the_count() -> void:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var d: Duel = Duel.new()
	d.setup(classes, 11, GameRules.load_default())
	d.state.active = 0
	d.state.seats[0].mana = PackedInt32Array([20, 20, 20, 20])
	d.state.seats[0].cooldowns = PackedInt32Array([0, 0, 0, 2])
	var r: Referee = Referee.new()
	r.setup_duel(d)
	var s: Screen = screen_for(r)
	var b: Button = s.get_node("KitActive/Skill3")
	eq(b.disabled, true, "Quarry is disabled while it cools down")
	eq(b.tooltip_text.begins_with("Cooldown 2\n"), true, "the hover starts with the cooldown count")
	s.on_skill(3)
	eq(r.history.size(), 0, "pressing it casts nothing")
	s.free()


## Bug: a dazed seat sees a payment reason.
func test_dazed_seat_skill_names_daze() -> void:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var d: Duel = Duel.new()
	d.setup(classes, 11, GameRules.load_default())
	d.state.active = 0
	d.state.seats[0].mana = PackedInt32Array([20, 20, 20, 20])
	d.state.seats[0].daze_turns = 1
	var r: Referee = Referee.new()
	r.setup_duel(d)
	var s: Screen = screen_for(r)
	var b: Button = s.get_node("KitActive/Skill2")
	eq(b.tooltip_text.begins_with("Dazed\n"), true, "the hover starts with Dazed")
	s.on_skill(2)
	eq(r.history.size(), 0, "a dazed seat casts nothing")
	s.free()


## Bug: the waiting seat's kit can be clicked.
func test_waiting_seats_skill_buttons_are_disabled() -> void:
	var r: Referee = referee_with(0, [20, 20, 20, 20])
	var s: Screen = screen_for(r)
	for i: int in range(4):
		var b: Button = s.get_node("KitOther/Skill%d" % i)
		eq(b.disabled, true, "skill %d of the waiting seat is not clickable" % i)
	s.free()


## Bug (X1): an Extra turn skill that is shut for the rest of the run shows "No legal target", or
## its button stays live in the Extra turn.
func test_extra_turn_skill_is_shut_for_the_rest_of_the_run() -> void:
	var r: Referee = referee_with(1, [20, 0, 0, 30])
	var s: Screen = screen_for(r)
	s.on_skill(1)
	eq(r.history.size(), 1, "Lunge was cast with Hold 15 yellow met (26 yellow left after paying)")
	eq(r.active_seat(), 1, "the Extra turn keeps Fencer to move")
	var b: Button = s.get_node("KitActive/Skill1")
	eq(b.disabled, true, "Lunge is disabled in the Extra turn even though it is affordable")
	eq(b.tooltip_text.begins_with("Cast this run\n"), true, "the hover starts with Cast this run")
	s.on_skill(1)
	eq(r.history.size(), 1, "clicking it again submits nothing")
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
	add_child(s)
	var timer: Timer = s.get_node("ComputerTimer")
	timer.wait_time = 0.02
	s.start_with(r, 1, 1)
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
	r.setup(Screen.CLASS_IDS, 1)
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
