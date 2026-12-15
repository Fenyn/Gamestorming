extends "res://tests/support/test_case.gd"
## Task G5b: `Referee` through its public API: refusals that change nothing, history, the per-seat
## update queues, replay, and the no-leak rules of `sim_for` (api.md section 4). Seat 0 is Mason and
## seat 1 is Fencer. Small positions come from the golden fixture and the DSL, so tuning the class
## files never moves them; the replay and no-leak tests use the class files on real boards.

const Dsl = preload("res://tests/support/board_dsl.gd")
const Golden = preload("res://tests/integration/test_golden.gd")

const MASON: int = 0
const FENCER: int = 1

# Mason's quiet 4x3 board: of its 17 adjacent pairs only (2,2)-(3,2) is legal (it makes R R R G).
const QUIET: Array[String] = ["B Y S G", "G S Y B", "R R G R"]
const QUIET_SCRIPTS: Array[String] = ["R", "B", "R", "Y"]
const SMALL: Array[String] = ["R R B", "G B R", "B G G"]
const SMALL_SCRIPTS: Array[String] = ["R", "B", "G"]

const SAMPLE_SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const REAL_SEED: int = 31337
const FUTURE: int = 6


# --- refusals ------------------------------------------------------------------------------------

func test_a_command_from_the_waiting_seat_is_refused_and_changes_nothing() -> void:
	var ref: Referee = _quiet_referee()
	var before: Array = _snapshot(ref)

	var why: String = ref.submit(FENCER, Commands.swap(Vector2i(0, 0), Vector2i(1, 0)))

	check(why != "", "Fencer moving on Mason's turn is refused with a reason")
	eq(_snapshot(ref), before, "the views, history and both update queues are the same after the refusal")


func test_a_command_outside_the_options_is_refused_and_changes_nothing() -> void:
	var ref: Referee = _quiet_referee()
	var before: Array = _snapshot(ref)

	var why: String = ref.submit(MASON, Commands.swap(Vector2i(0, 0), Vector2i(1, 0)))

	check(why != "", "a swap that makes no line is not one of Mason's options, so it is refused")
	eq(_snapshot(ref), before, "the views, history and both update queues are the same after the refusal")


func test_a_command_after_the_duel_is_over_is_refused_and_changes_nothing() -> void:
	var st: DuelState = _quiet_state()
	st.over = true
	st.winner = FENCER
	var ref: Referee = _referee(st)
	var before: Array = _snapshot(ref)

	var why: String = ref.submit(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2)))

	check(why != "", "a swap that would be legal is refused once the duel is over")
	eq(_snapshot(ref), before, "the views, history and both update queues are the same after the refusal")
	eq([ref.is_over(), ref.winner()], [true, FENCER], "the finished duel still reports its winner")


# --- history -------------------------------------------------------------------------------------

func test_an_accepted_command_enters_history_once_in_normal_form_with_its_seat() -> void:
	var ref: Referee = _quiet_referee()

	var why: String = ref.submit(MASON, {"type": "swap", "a": [3.0, 2.0], "b": [2.0, 2.0], "junk": 1})

	eq(why, "", "the legal swap is accepted although its cells came in reversed, as floats, with an extra key")
	eq(ref.history, [{"type": "swap", "a": [2, 2], "b": [3, 2], "seat": MASON}] as Array[Dictionary],
		"history holds one entry: the swap in reading order with whole numbers, the extra key dropped, and the seat")


func test_a_move_hands_the_turn_to_the_other_seat() -> void:
	var ref: Referee = _quiet_referee()

	ref.submit(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2)))

	eq(ref.active_seat(), FENCER, "after Mason's swap it is Fencer's turn")
	eq(ref.options_for(MASON), [] as Array[Dictionary], "Mason has no options on Fencer's turn")
	check(not ref.options_for(FENCER).is_empty(), "Fencer has options on its own turn")
	eq(ref.view_for(FENCER).options, ref.options_for(FENCER), "the view carries the same options")


# --- updates -------------------------------------------------------------------------------------

func test_each_seat_gets_every_event_once_and_in_order_whenever_it_asks() -> void:
	var ref: Referee = _referee(_quiet_state())
	var first_look: Array[GameEvent] = ref.take_updates(MASON)
	ref.submit(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2)))
	var second_look: Array[GameEvent] = ref.take_updates(MASON)
	var fencer_all: Array[GameEvent] = ref.take_updates(FENCER)
	var again: Array[GameEvent] = ref.take_updates(FENCER)

	eq(_dicts(fencer_all), _dicts(first_look) + _dicts(second_look),
		"Fencer, asking once at the end, gets what Mason got in two asks: the same events in the same order")
	eq(again, [] as Array[GameEvent], "an event is handed to a seat once: a second ask returns nothing")
	eq(first_look[first_look.size() - 1].type, GameEvent.TURN_START, "Mason's first batch ends with turn 1 starting")
	eq([second_look[0].type, second_look[0].data["a"], second_look[0].data["b"]], [GameEvent.SWAPPED, Vector2i(2, 2), Vector2i(3, 2)],
		"Mason's second batch opens with his swap")
	eq([second_look[second_look.size() - 1].type, second_look[second_look.size() - 1].data["turn"]], [GameEvent.TURN_START, 10],
		"and ends with Fencer's turn 10 starting")


# --- replay --------------------------------------------------------------------------------------

func test_a_fresh_referee_fed_the_history_gives_the_same_events_and_final_view() -> void:
	var problems: Array[String] = []
	for s: int in [3, 4, 9]:
		var a: Referee = _real_referee(s)
		var events_a: Array[Dictionary] = _dicts(a.take_updates(MASON))
		var picker: RandomPlayer = RandomPlayer.new(s + 100)
		for k: int in range(40):
			if a.is_over():
				break
			var why: String = a.submit(a.active_seat(), picker.choose(a, a.active_seat()))
			if why != "":
				problems.append("seed %d command %d refused: %s" % [s, k, why])
		events_a.append_array(_dicts(a.take_updates(MASON)))

		var b: Referee = _real_referee(s)
		var events_b: Array[Dictionary] = _dicts(b.take_updates(MASON))
		for entry: Dictionary in a.history:
			var why: String = b.submit(int(entry["seat"]), entry)
			if why != "":
				problems.append("seed %d replay of %s refused: %s" % [s, entry, why])
		events_b.append_array(_dicts(b.take_updates(MASON)))

		if events_a != events_b:
			problems.append("seed %d: the replay's events differ" % s)
		if a.view_for(MASON).to_dict() != b.view_for(MASON).to_dict() or a.history != b.history:
			problems.append("seed %d: the replay ends in a different view or history" % s)
		check(a.history.size() >= 30, "seed %d played %d commands, enough to mean something" % [s, a.history.size()])
	eq(problems, [] as Array[String], "replaying history on a fresh referee with the same seed reproduces every event and the final view")


# --- sim_for: no leak ----------------------------------------------------------------------------

func test_n1_sims_with_different_sample_seeds_agree_on_the_next_gem_rows_and_differ_after() -> void:
	var real: Duel = _real_duel(REAL_SEED)
	var ref: Referee = Referee.new()
	ref.setup_duel(real)
	var row_problems: Array[String] = []
	var differing: int = 0
	for s: int in SAMPLE_SEEDS:
		var one: Duel = ref.sim_for(MASON, s)
		var two: Duel = ref.sim_for(MASON, s + 1000)
		for b: int in range(2):
			var shown: PackedInt32Array = real.state.boards[b].next_row()
			if one.state.boards[b].next_row() != shown or two.state.boards[b].next_row() != shown:
				row_problems.append("sample %d board %d: a sim's next-gem row differs from the real one" % [s, b])
		if _future(one) != _future(two):
			differing += 1
	eq(row_problems, [] as Array[String], "every sim shows the real next-gem row on both boards")
	check(differing >= 19, "the futures past the shown row differ for %d of %d sample-seed pairs, at least 19 wanted" % [differing, SAMPLE_SEEDS.size()])


func test_n1_a_sim_future_differs_from_the_real_future() -> void:
	var real: Duel = _real_duel(REAL_SEED)
	var ref: Referee = Referee.new()
	ref.setup_duel(real)
	var same_as_real: int = 0
	for s: int in SAMPLE_SEEDS:
		if _future(ref.sim_for(MASON, s)) == _future(real):
			same_as_real += 1
	eq(same_as_real, 0, "no sample seed reproduces the real duel's refills past the shown row")


func test_sim_state_seed_is_the_sample_seed_and_never_the_real_one() -> void:
	var real: Duel = _real_duel(REAL_SEED)
	var ref: Referee = Referee.new()
	ref.setup_duel(real)

	var sim: Duel = ref.sim_for(MASON, 555)

	eq(sim.state.seed_value, 555, "the sim's seed_value is the sample seed")
	check(sim.state.seed_value != REAL_SEED, "the real seed does not appear in the sim")
	eq(real.state.seed_value, REAL_SEED, "the real duel keeps its own seed")


func test_the_same_sample_seed_gives_the_same_sim() -> void:
	var ref: Referee = _real_referee(REAL_SEED)

	var one: Duel = ref.sim_for(MASON, 77)
	var two: Duel = ref.sim_for(MASON, 77)

	eq(one.state.to_dict(), two.state.to_dict(), "one sample seed gives one sim, hidden refills included")


func test_the_hidden_state_of_a_sim_holds_nothing_of_the_real_streams() -> void:
	var real: Duel = _real_duel(REAL_SEED)
	var ref: Referee = Referee.new()
	ref.setup_duel(real)

	var sim: Duel = ref.sim_for(MASON, 4242)

	var shared: int = 0
	for b: int in range(2):
		check(sim.state.boards[b].shuffle_seed != real.state.boards[b].shuffle_seed, "board %d: the reshuffle source is re-seeded" % b)
		for c: int in range(8):
			if sim.state.boards[b].streams[c].seed_value == real.state.boards[b].streams[c].seed_value:
				shared += 1
	eq(shared, 0, "no column of either board keeps its real stream seed")


func test_playing_a_sim_to_its_end_leaves_the_real_duel_untouched() -> void:
	var real: Duel = _short_duel(8)
	var ref: Referee = Referee.new()
	ref.setup_duel(real)
	var view_before: Dictionary = ref.view_for(MASON).to_dict()
	var state_before: Dictionary = real.state.to_dict()

	var sim: Duel = ref.sim_for(MASON, 9)
	var moves: int = 0
	while not sim.is_over() and moves < 200:
		var opts: Array[Dictionary] = sim.options(sim.active_seat())
		sim.apply(sim.active_seat(), opts[SeedMix.roll(5, moves, opts.size())])
		moves += 1

	check(sim.is_over(), "the sim ran to its end (the turn limit is 8) in %d moves" % moves)
	eq(ref.view_for(MASON).to_dict(), view_before, "the real view is the same after the sim")
	eq(real.state.to_dict(), state_before, "the real duel, hidden streams included, is the same after the sim")
	eq([ref.is_over(), ref.history.size()], [false, 0], "the referee did not hear of the sim: still running, with no history")


# --- helpers -------------------------------------------------------------------------------------

## The views of both seats, the history, and what each queue still holds after a drain: a refusal
## must leave all of it as it was. Draining first means a stray event shows up in the next call.
func _snapshot(ref: Referee) -> Array:
	var out: Array = [ref.view_for(MASON).to_dict(), ref.view_for(FENCER).to_dict(), ref.history.duplicate(true)]
	out.append(_dicts(ref.take_updates(MASON)))
	out.append(_dicts(ref.take_updates(FENCER)))
	return out


func _dicts(events: Array[GameEvent]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: GameEvent in events:
		out.append(e.to_dict())
	return out


## Each board's columns' seeded gems after the shown one: what a stream would give next.
func _future(duel: Duel) -> Array:
	var out: Array = []
	for b: BoardData in duel.state.boards:
		for s: GemStream in b.streams:
			var gems: PackedInt32Array = s.upcoming(FUTURE, duel.state.rules.gem_weights)
			out.append(gems.slice(1))
	return out


func _real_duel(seed_value: int) -> Duel:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var duel: Duel = Duel.new()
	duel.setup(classes, seed_value, GameRules.load_default())
	return duel


## 6x6 boards and a turn limit of 8, so a duel ends fast.
func _short_duel(seed_value: int) -> Duel:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var rules: GameRules = GameRules.from_dict({"board_cols": 6, "board_rows": 6, "turn_limit": 8,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})
	var duel: Duel = Duel.new()
	duel.setup(classes, seed_value, rules)
	return duel


func _real_referee(seed_value: int) -> Referee:
	var ref: Referee = Referee.new()
	ref.setup([&"mason", &"fencer"] as Array[StringName], seed_value)
	return ref


func _quiet_state() -> DuelState:
	var classes: Array[ClassDef] = [ClassDef.from_dict(Golden.MASON_DEF), ClassDef.from_dict(Golden.FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse("\n".join(PackedStringArray(QUIET)), MASON), Dsl.parse("\n".join(PackedStringArray(SMALL)), FENCER)]
	Dsl.script_columns(boards[MASON], QUIET_SCRIPTS)
	Dsl.script_columns(boards[FENCER], SMALL_SCRIPTS)
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var rules: GameRules = GameRules.from_dict({"board_cols": 8, "board_rows": 8, "turn_limit": 300,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})
	var st: DuelState = DuelState.make(classes, boards, seats, rules)
	st.first = MASON
	st.active = MASON
	st.turn = 9
	st.run = 5
	return st


func _referee(st: DuelState) -> Referee:
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	return ref


## Mason to move on the quiet board; both update queues already drained of the setup events.
func _quiet_referee() -> Referee:
	var ref: Referee = _referee(_quiet_state())
	ref.take_updates(MASON)
	ref.take_updates(FENCER)
	return ref
