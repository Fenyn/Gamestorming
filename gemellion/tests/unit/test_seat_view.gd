extends "res://tests/support/test_case.gd"
## Task G5b: `SeatView`, what a seat may see. Positions are small boards from the DSL; every
## expected value was worked out by hand. Seat 0 is Mason and seat 1 is Fencer from the golden
## fixture. Gem ids: red 1, blue 2, green 3, yellow 4, skull 5. Mana order: red, blue, green, yellow.

const Dsl = preload("res://tests/support/board_dsl.gd")
const Golden = preload("res://tests/integration/test_golden.gd")

const MASON: int = 0
const FENCER: int = 1

# A 3x2 board for Mason with a Stone (3 left, placed in run 4) over blue at (1,0).
const MASON_ROWS: Array[String] = ["R Bs3@4 G", "G R B"]
# Columns show Y, B, R next; column 0 also holds a hidden G behind its shown Y.
const MASON_SCRIPTS: Array[String] = ["Y G", "B", "R"]
const FENCER_ROWS: Array[String] = ["Y G R", "B S Y"]
const FENCER_SCRIPTS: Array[String] = ["G", "Y", "S"]
# Mason's quiet 4x3 board has one legal swap, (2,2)-(3,2).
const QUIET: Array[String] = ["B Y S G", "G S Y B", "R R G R"]
const QUIET_SCRIPTS: Array[String] = ["R", "B", "R", "Y"]
const SMALL: Array[String] = ["R R B", "G B R", "B G G"]
const SMALL_SCRIPTS: Array[String] = ["R", "B", "G"]


func test_view_shows_both_boards_and_every_seat_number_of_the_state() -> void:
	var st: DuelState = _prepared()

	var view: SeatView = SeatView.build(st, FENCER, [] as Array[Dictionary])

	eq(Dsl.dump(view.boards[MASON]), "R Bs3@4 G\nG R B", "Mason's board shows its cells and its Stone with count and run")
	eq(Dsl.dump(view.boards[FENCER]), "Y G R\nB S Y", "Fencer's board shows its cells")
	eq(view.boards[MASON].next_row(), PackedInt32Array([4, 2, 1]), "Mason's next-gem row is yellow, blue, red")
	eq(view.boards[FENCER].next_row(), PackedInt32Array([3, 4, 5]), "Fencer's next-gem row is green, yellow, skull")
	eq([view.seats[MASON].hp, view.seats[MASON].max_hp, view.seats[MASON].guard], [55, 70, 5], "Mason: 55 of 70 HP and 5 Guard")
	eq(view.seats[MASON].mana, PackedInt32Array([1, 2, 3, 4]), "Mason's mana by colour")
	eq(view.seats[MASON].cooldowns, PackedInt32Array([0, 2, 0, 0]), "Mason's payoff skill has 2 runs of cooldown")
	eq([view.seats[FENCER].daze_turns, view.seats[FENCER].ward], [1, true], "Fencer is Dazed for 1 run and holds a Ward")
	eq([view.seat, view.active, view.turn, view.run], [FENCER, MASON, 9, 5], "viewer seat, active seat, turn and run")
	eq(view.class_ids, [&"mason", &"fencer"] as Array[StringName], "class ids by seat")
	eq([view.over, view.winner], [false, -1], "the duel runs and has no winner")


func test_view_of_a_finished_duel_reports_over_and_the_winner() -> void:
	var st: DuelState = _prepared()
	st.over = true
	st.winner = FENCER

	var view: SeatView = SeatView.build(st, MASON, [] as Array[Dictionary])

	eq([view.over, view.winner], [true, FENCER], "a finished duel shows its winner")


func test_view_keeps_the_numbers_it_was_built_with_when_the_state_moves_on() -> void:
	var st: DuelState = _prepared()
	var view: SeatView = SeatView.build(st, MASON, [] as Array[Dictionary])

	st.seats[MASON].hp = 10
	st.boards[MASON].at(Vector2i(0, 0)).gem = Gem.SKULL
	st.turn = 12

	eq(view.seats[MASON].hp, 55, "a later change to the state's HP does not reach the view")
	eq(view.boards[MASON].gem_at(Vector2i(0, 0)), Gem.RED, "a later change to the state's board does not reach the view")
	eq(view.turn, 9, "a later change to the turn does not reach the view")


func test_view_carries_options_only_for_the_active_seat() -> void:
	var ref: Referee = _referee(_quiet_state())

	var mine: SeatView = ref.view_for(MASON)
	var theirs: SeatView = ref.view_for(FENCER)

	eq(mine.options, [Commands.swap(Vector2i(2, 2), Vector2i(3, 2))] as Array[Dictionary], "the active seat's view lists its one legal swap")
	eq(theirs.options, [] as Array[Dictionary], "the waiting seat's view lists no options")


func test_view_survives_the_wire_and_json() -> void:
	var ref: Referee = _referee(_quiet_state())
	var view: SeatView = ref.view_for(MASON)
	var sent: Dictionary = view.to_dict()

	var back: SeatView = SeatView.from_dict(sent)
	var through_json: Variant = JSON.parse_string(JSON.stringify(sent))
	var json_dict: Dictionary = through_json
	var back_json: SeatView = SeatView.from_dict(json_dict)

	eq(back.to_dict(), sent, "from_dict(to_dict()) rebuilds the same view")
	eq(back_json.to_dict(), sent, "a view that went through JSON text rebuilds the same view")
	eq(Dsl.dump(back_json.boards[MASON]), Dsl.dump(view.boards[MASON]), "the rebuilt board shows the same cells")
	eq(back_json.boards[FENCER].next_row(), view.boards[FENCER].next_row(), "the rebuilt board shows the same next-gem row")
	eq(back_json.options, view.options, "the rebuilt options are the same commands")


func test_n1_view_dict_holds_no_stream_seed_draw_count_queue_or_reshuffle_source() -> void:
	var duel: Duel = Duel.new()
	duel.setup([ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")] as Array[ClassDef], 424242, GameRules.load_default())
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	var hidden: Array[int] = [duel.state.seed_value]
	for b: BoardData in duel.state.boards:
		hidden.append(b.shuffle_seed)
		for s: GemStream in b.streams:
			hidden.append(s.seed_value)
	var banned_keys: Array[String] = ["seed", "drawn", "queue", "shuffle_seed", "shuffle_count", "streams", "seed_value"]

	var found: Array[String] = []
	_walk(ref.view_for(duel.active_seat()).to_dict(), "view", hidden, banned_keys, found)
	var control: Array[String] = []
	_walk(duel.state.boards[0].to_dict(), "full board", hidden, banned_keys, control)

	eq(found, [] as Array[String], "the view's dictionary holds no seed, draw count, queue or reshuffle source, as a key or a value")
	check(control.size() >= 8, "the same walk finds the hidden data in the full-state board form (%d hits), so a pass above means something" % control.size())


# --- helpers -------------------------------------------------------------------------------------

func _walk(v: Variant, path: String, hidden: Array[int], banned_keys: Array[String], found: Array[String]) -> void:
	match typeof(v):
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for k: Variant in d.keys():
				if banned_keys.has(str(k)):
					found.append("%s has the key %s" % [path, str(k)])
				_walk(d[k], "%s.%s" % [path, str(k)], hidden, banned_keys, found)
		TYPE_ARRAY:
			var a: Array = v
			for i: int in range(a.size()):
				_walk(a[i], "%s[%d]" % [path, i], hidden, banned_keys, found)
		TYPE_INT:
			var n: int = v
			if n > 1000 and hidden.has(n):
				found.append("%s holds the hidden value %d" % [path, n])


func _prepared() -> DuelState:
	var st: DuelState = _state(MASON_ROWS, FENCER_ROWS, MASON)
	Dsl.script_columns(st.boards[MASON], MASON_SCRIPTS)
	Dsl.script_columns(st.boards[FENCER], FENCER_SCRIPTS)
	st.seats[MASON].hp = 55
	st.seats[MASON].guard = 5
	st.seats[MASON].mana = PackedInt32Array([1, 2, 3, 4])
	st.seats[MASON].cooldowns[1] = 2
	st.seats[MASON].cooldown_runs[1] = 4
	st.seats[FENCER].daze_turns = 1
	st.seats[FENCER].daze_run = 4
	st.seats[FENCER].ward = true
	return st


func _quiet_state() -> DuelState:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	Dsl.script_columns(st.boards[FENCER], SMALL_SCRIPTS)
	return st


func _referee(st: DuelState) -> Referee:
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	return ref


func _state(mason_rows: Array[String], fencer_rows: Array[String], active: int) -> DuelState:
	var classes: Array[ClassDef] = [ClassDef.from_dict(Golden.MASON_DEF), ClassDef.from_dict(Golden.FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse("\n".join(PackedStringArray(mason_rows)), MASON), Dsl.parse("\n".join(PackedStringArray(fencer_rows)), FENCER)]
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var rules: GameRules = GameRules.from_dict({"board_cols": 8, "board_rows": 8, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": 300, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})
	var st: DuelState = DuelState.make(classes, boards, seats, rules)
	st.first = MASON
	st.active = active
	st.turn = 9
	st.run = 5
	return st
