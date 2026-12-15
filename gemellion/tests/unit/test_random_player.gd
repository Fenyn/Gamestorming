extends "res://tests/support/test_case.gd"
## Task G5b: `RandomPlayer`. A pick is always one of the referee's options, the same seed gives the
## same picks, and different seeds give different ones. The positions are real 8x8 starts (Mason
## against Fencer), which have well over 10 legal swaps.

const Dsl = preload("res://tests/support/board_dsl.gd")
const Golden = preload("res://tests/integration/test_golden.gd")

const MASON: int = 0
const FENCER: int = 1
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]


func test_every_pick_is_one_of_the_options_the_referee_offered() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS:
		var ref: Referee = _referee(s)
		var player: RandomPlayer = RandomPlayer.new(s)
		for k: int in range(25):
			if ref.is_over():
				break
			var seat: int = ref.active_seat()
			var opts: Array[Dictionary] = ref.options_for(seat)
			var pick: Dictionary = player.choose(ref, seat)
			if not opts.has(pick):
				problems.append("seed %d pick %d: %s is not among the %d options" % [s, k, pick, opts.size()])
				break
			ref.submit(seat, pick)
	eq(problems, [] as Array[String], "every pick over 25 turns of 8 duels is an element of options_for")


func test_the_same_seed_gives_the_same_picks() -> void:
	var ref: Referee = _referee(5)
	var one: RandomPlayer = RandomPlayer.new(99)
	var two: RandomPlayer = RandomPlayer.new(99)

	var picks_one: Array[Dictionary] = []
	var picks_two: Array[Dictionary] = []
	for k: int in range(12):
		picks_one.append(one.choose(ref, ref.active_seat()))
		picks_two.append(two.choose(ref, ref.active_seat()))

	eq(picks_one, picks_two, "two players with seed 99 pick the same 12 options from the same position")


func test_different_seeds_give_different_picks() -> void:
	var ref: Referee = _referee(5)
	var one: RandomPlayer = RandomPlayer.new(1)
	var two: RandomPlayer = RandomPlayer.new(2)

	var picks_one: Array[Dictionary] = []
	var picks_two: Array[Dictionary] = []
	for k: int in range(12):
		picks_one.append(one.choose(ref, ref.active_seat()))
		picks_two.append(two.choose(ref, ref.active_seat()))

	check(picks_one != picks_two, "seeds 1 and 2 pick different options somewhere in 12 picks")


func test_picks_spread_over_the_options_and_do_not_stick_to_one() -> void:
	var ref: Referee = _referee(5)
	var player: RandomPlayer = RandomPlayer.new(3)
	var seen: Array[Dictionary] = []
	for k: int in range(30):
		var pick: Dictionary = player.choose(ref, ref.active_seat())
		if not seen.has(pick):
			seen.append(pick)

	check(seen.size() >= 6, "30 picks from a position with many options land on %d different options, 6 or more wanted" % seen.size())


func test_a_pick_for_the_waiting_seat_is_empty() -> void:
	var ref: Referee = _referee(5)
	var waiting: int = 1 - ref.active_seat()
	var player: RandomPlayer = RandomPlayer.new(3)

	var pick: Dictionary = player.choose(ref, waiting)

	eq(pick, {}, "the waiting seat has no options, so the player picks nothing")


func test_a_single_option_is_picked_whatever_the_seed() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS:
		var ref: Referee = _quiet_referee()
		var pick: Dictionary = RandomPlayer.new(s).choose(ref, MASON)
		if pick != Commands.swap(Vector2i(2, 2), Vector2i(3, 2)):
			problems.append("seed %d picked %s" % [s, pick])
	eq(problems, [] as Array[String], "Mason's only legal swap is (2,2)-(3,2); every seed picks it")


func _referee(seed_value: int) -> Referee:
	var ref: Referee = Referee.new()
	ref.setup([&"mason", &"fencer"] as Array[StringName], seed_value)
	return ref


func _quiet_referee() -> Referee:
	var classes: Array[ClassDef] = [ClassDef.from_dict(Golden.MASON_DEF), ClassDef.from_dict(Golden.FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse("B Y S G\nG S Y B\nR R G R", MASON), Dsl.parse("R R B\nG B R\nB G G", FENCER)]
	Dsl.script_columns(boards[MASON], ["R", "B", "R", "Y"] as Array[String])
	Dsl.script_columns(boards[FENCER], ["R", "B", "G"] as Array[String])
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var rules: GameRules = GameRules.from_dict({"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})
	var st: DuelState = DuelState.make(classes, boards, seats, rules)
	st.first = MASON
	st.active = MASON
	st.turn = 9
	st.run = 5
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	return ref
