extends "res://tests/support/test_case.gd"
## Task G6: the AI over whole duels and over many positions, on real 8x8 boards with the class
## files and the profile files. The match plays the AI against `RandomPlayer`; the other two tests
## take positions from seeded duels between random picks and check rules that must hold in every
## position. Every failure message names its seed, so `Referee.setup` with that seed, the same
## class order and players seeded from `PLAYER_SALT` replay the case.

const AiPlayer = preload("res://ai/ai_player.gd")

## Twelve duels: the AI plays Mason in even ones and Fencer in odd ones, and sits in seat 0 for
## duels 0, 1, 4, 5, 8, 9 and in seat 1 for the rest, so each class meets each seat three times.
const MATCH_SEEDS: Array[int] = [101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112]
## Against a coin-flip player, 10 or more wins in 12 comes up 79 times in 4096 (1.9%), so passing
## this bar says the AI is stronger than random; a sound one-ply AI should clear it with room left
## for profile tuning.
const WIN_BAR: int = 10
const PLAYER_SALT: int = 6100
## A guard against a stuck duel: the turn limit is 300, so no duel needs more commands than this.
const MAX_COMMANDS: int = 400
const POSITION_SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
## Random picks played before a position is tested, so mana, marks and cooldowns are in play.
const WARMUP: int = 14
const AI_SEED: int = 4242
const FUTURE: int = 6


@warning_ignore("integer_division")
func test_the_ai_beats_the_random_player_and_every_duel_ends_cleanly() -> void:
	var problems: Array[String] = []
	var wins: int = 0
	var wins_as: Dictionary = {&"mason": 0, &"fencer": 0}
	var draws: int = 0
	var lengths: Array[int] = []
	var casts: int = 0
	var swaps: int = 0
	var choices: int = 0
	var usec_total: int = 0
	var usec_max: int = 0
	for n: int in range(MATCH_SEEDS.size()):
		var s: int = MATCH_SEEDS[n]
		var ai_class: StringName = &"mason" if n % 2 == 0 else &"fencer"
		var other: StringName = &"fencer" if n % 2 == 0 else &"mason"
		var ai_seat: int = (n / 2) % 2
		var ids: Array[StringName] = [ai_class, other]
		if ai_seat == 1:
			ids.reverse()
		var ref: Referee = Referee.new()
		ref.setup(ids, s)
		var ai: DuelPlayer = AiPlayer.new(SeedMix.derive(s, PLAYER_SALT))
		var rnd: RandomPlayer = RandomPlayer.new(SeedMix.derive(s, PLAYER_SALT + 1))
		var commands: int = 0
		while not ref.is_over() and commands < MAX_COMMANDS:
			var seat: int = ref.active_seat()
			var pick: Dictionary = {}
			if seat == ai_seat:
				var opts: Array[Dictionary] = ref.options_for(seat)
				var started: int = Time.get_ticks_usec()
				pick = ai.choose(ref, seat)
				var spent: int = Time.get_ticks_usec() - started
				usec_total += spent
				usec_max = maxi(usec_max, spent)
				choices += 1
				if not opts.has(pick):
					problems.append("seed %d command %d: the AI picked %s, which is not among its %d options" % [s, commands, pick, opts.size()])
					break
				if Commands.is_cast(pick):
					casts += 1
				elif Commands.is_swap(pick):
					swaps += 1
			else:
				pick = rnd.choose(ref, seat)
			var why: String = ref.submit(seat, pick)
			if why != "":
				problems.append("seed %d command %d: seat %d's pick %s was refused: %s" % [s, commands, seat, pick, why])
				break
			commands += 1
		if not ref.is_over():
			problems.append("seed %d: not over after %d commands" % [s, commands])
			continue
		lengths.append(ref.view_for(0).turn)
		if ref.winner() == ai_seat:
			wins += 1
			wins_as[ai_class] = int(wins_as[ai_class]) + 1
		elif ref.winner() < 0:
			draws += 1

	if lengths.is_empty():
		lengths.append(0)
	lengths.sort()
	var games: int = MATCH_SEEDS.size()
	print("AI DUELS: the AI won %d of %d against the random player (as Mason %d of %d, as Fencer %d of %d), %d draws; median length %d turns (shortest %d, longest %d); AI casts %d against %d swaps; %.1f ms per AI choice on average, %.1f at most, over %d choices" % [
		wins, games, int(wins_as[&"mason"]), games / 2, int(wins_as[&"fencer"]), games / 2, draws,
		lengths[lengths.size() / 2], lengths[0], lengths[lengths.size() - 1], casts, swaps,
		float(usec_total) / 1000.0 / float(maxi(choices, 1)), float(usec_max) / 1000.0, choices])
	eq(problems, [] as Array[String], "every duel ends with every AI pick one of its options and every pick accepted")
	check(wins >= WIN_BAR, "the AI won %d of %d duels against the random player; at least %d wanted" % [wins, games, WIN_BAR])


func test_the_choice_is_the_same_when_only_the_hidden_refills_differ() -> void:
	var problems: Array[String] = []
	var vacuous: int = 0
	for s: int in POSITION_SEEDS:
		var real: Duel = _position(s)
		var twin: Duel = real.clone()
		for b: int in range(twin.state.boards.size()):
			Refill.reseed_hidden(twin.state.boards[b], SeedMix.derive(s, 900 + b))
		twin.state.seed_value = SeedMix.derive(s, 950)
		var ref_real: Referee = _referee(real)
		var ref_twin: Referee = _referee(twin)
		var seat: int = real.active_seat()
		if ref_real.view_for(seat).to_dict() != ref_twin.view_for(seat).to_dict():
			problems.append("seed %d: the twin duel should look the same to seat %d" % [s, seat])
			continue
		if _future(real) == _future(twin):
			vacuous += 1
		var from_real: Dictionary = AiPlayer.new(AI_SEED).choose(ref_real, seat)
		var from_twin: Dictionary = AiPlayer.new(AI_SEED).choose(ref_twin, seat)
		if from_real != from_twin:
			problems.append("seed %d: the AI picked %s in the real duel and %s in its twin, which differs only past the next-gem row" % [s, from_real, from_twin])
	eq(vacuous, 0, "every twin's refills past the next-gem row differ from the real duel's")
	eq(problems, [] as Array[String], "two duels that look the same to the seat get the same choice")


func test_choosing_leaves_the_real_duel_and_the_referee_as_they_were() -> void:
	var problems: Array[String] = []
	for s: int in POSITION_SEEDS:
		var real: Duel = _position(s)
		var ref: Referee = _referee(real)
		var seat: int = real.active_seat()
		var state_before: Dictionary = real.state.to_dict()
		var views_before: Array = [ref.view_for(0).to_dict(), ref.view_for(1).to_dict()]
		var history_before: Array[Dictionary] = ref.history.duplicate(true)
		var opts: Array[Dictionary] = ref.options_for(seat)

		var pick: Dictionary = AiPlayer.new(AI_SEED + s).choose(ref, seat)

		if not opts.has(pick):
			problems.append("seed %d: the pick %s is not one of the %d options" % [s, pick, opts.size()])
		if real.state.to_dict() != state_before:
			problems.append("seed %d: the real duel changed, hidden refills included" % s)
		if [ref.view_for(0).to_dict(), ref.view_for(1).to_dict()] != views_before or ref.history != history_before:
			problems.append("seed %d: a view or the history changed" % s)
		if not ref.take_updates(0).is_empty() or not ref.take_updates(1).is_empty():
			problems.append("seed %d: choosing queued events for a seat" % s)
	eq(problems, [] as Array[String], "choose returns one of the options and leaves the real duel, both views, the history and the update queues as they were")


## A duel from the class files at `seed_value`, Mason in seat 0 for even seeds and Fencer for odd
## ones, after `WARMUP` seeded random picks. Its events are drained.
func _position(seed_value: int) -> Duel:
	var ids: Array[StringName] = [&"mason", &"fencer"]
	if seed_value % 2 != 0:
		ids.reverse()
	var classes: Array[ClassDef] = [ClassLoader.load_class(ids[0]), ClassLoader.load_class(ids[1])]
	var duel: Duel = Duel.new()
	duel.setup(classes, seed_value, GameRules.load_default())
	for k: int in range(WARMUP):
		if duel.is_over():
			break
		var opts: Array[Dictionary] = duel.options(duel.active_seat())
		duel.apply(duel.active_seat(), opts[SeedMix.roll(seed_value, k, opts.size())])
	duel.take_events()
	return duel


func _referee(duel: Duel) -> Referee:
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	ref.take_updates(0)
	ref.take_updates(1)
	return ref


## Each board's columns' gems after the shown one.
func _future(duel: Duel) -> Array:
	var out: Array = []
	for b: BoardData in duel.state.boards:
		for st: GemStream in b.streams:
			out.append(st.upcoming(FUTURE, duel.state.rules.gem_weights).slice(1))
	return out
