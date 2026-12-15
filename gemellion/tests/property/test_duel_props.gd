extends "res://tests/support/test_case.gd"
## Task G5a: what holds for every duel, over a fixed list of seeds. Each seed sets up Mason and
## Fencer from the class files (seat order by seed) on 6x6 boards and plays picks seeded from
## `PICK_SALT`, each an entry of `Duel.options`. Every failure names its seed and the command
## number, so `_duel(seed)` and the same picks replay the case. The boards are 6x6 rather than 8x8
## only to keep the file fast: `Board.legal_swaps` takes about 7 ms on 8x8.

const Gen = preload("res://tests/support/gen.gd")

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 17, 19, 23, 29, 31, -7, -1000003]
const COMMANDS: int = 25
const SIDE: int = 6
const PICK_SALT: int = 777
const CANDIDATE_SALT: int = 778
const CANDIDATES: int = 4
## E1: the caps of the design. `Gen.rules` leaves them at the `GameRules` defaults.
const MANA_CAP: int = 20
const AFFINITY_CAP: int = 30
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]


func test_every_command_of_a_seeded_duel_keeps_the_invariants() -> void:
	var problems: Array[String] = []
	var swaps: int = 0
	var casts: int = 0
	for s: int in SEEDS.slice(0, 12):
		var duel: Duel = _duel(s)
		for k: int in range(COMMANDS):
			var opts: Array[Dictionary] = duel.options(duel.active_seat())
			problems.append_array(_invariant_problems(duel, opts, "seed %d before command %d" % [s, k]))
			if duel.is_over():
				break
			var cmd: Dictionary = opts[_roll(s, PICK_SALT, k, opts.size())]
			var why: String = duel.apply(duel.active_seat(), cmd)
			if why != "":
				problems.append("seed %d command %d: %s was offered but refused: %s" % [s, k, cmd, why])
				break
			if Commands.is_swap(cmd):
				swaps += 1
			elif Commands.is_cast(cmd):
				casts += 1
		problems.append_array(_invariant_problems(duel, duel.options(duel.active_seat()), "seed %d at the end" % s))
	eq(problems, [] as Array[String],
		"before and after every command: both boards full with no standing match and every mark count at 1 or more; mana within 0 and the cap; HP within 0 and max; no count below 0; options for the active seat only")
	check(swaps >= 150 and casts >= 50, "the seeds played %d swaps and %d casts, enough to reach both kinds of action" % [swaps, casts])


func test_apply_accepts_a_command_exactly_when_options_lists_it() -> void:
	var problems: Array[String] = []
	var accepted: int = 0
	var refused: int = 0
	for s: int in SEEDS.slice(12, 18):
		var duel: Duel = _duel(s)
		for k: int in range(15):
			if duel.is_over():
				break
			var seat: int = duel.active_seat()
			var opts: Array[Dictionary] = duel.options(seat)
			for j: int in range(CANDIDATES):
				var cand: Dictionary = _candidate(duel, opts, s, k * CANDIDATES + j)
				var listed: bool = _listed(opts, cand)
				var ok: bool = duel.clone().apply(seat, cand) == ""
				if ok != listed:
					problems.append("seed %d command %d: %s is %s but apply %s it" % [s, k, cand, "listed" if listed else "not listed", "accepted" if ok else "refused"])
				if ok:
					accepted += 1
				else:
					refused += 1
			duel.apply(seat, opts[_roll(s, PICK_SALT, k, opts.size())])
	eq(problems, [] as Array[String], "apply accepts a command exactly when options lists it, whatever the command")
	check(accepted >= 80 and refused >= 150, "the candidates were accepted %d times and refused %d times" % [accepted, refused])


func test_a_seeded_duel_replayed_with_the_same_picks_gives_the_same_events() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS.slice(0, 4):
		var first: Array = _played_log(_duel(s), s, 0)
		var again: Array = _played_log(_duel(s), s, 0)
		if first != again:
			problems.append("seed %d: the replay's events differ at %s" % [s, _first_difference(first, again)])
	eq(problems, [] as Array[String], "the same seed and the same picks always give the same event log, setup events included")


func test_a_clone_taken_mid_duel_plays_on_exactly_as_the_original() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS.slice(4, 8):
		var duel: Duel = _duel(s)
		_played_log(duel, s, 0, 10)
		var copy: Duel = duel.clone()
		var original_log: Array = _played_log(duel, s, 10)
		var clone_log: Array = _played_log(copy, s, 10)
		if original_log != clone_log:
			problems.append("seed %d: after command 10 the clone's events differ at %s" % [s, _first_difference(original_log, clone_log)])
	eq(problems, [] as Array[String], "a clone given the same picks emits the same events as the duel it was taken from")


func test_e18_the_same_seed_gives_the_same_start_and_either_seat_can_move_first() -> void:
	var problems: Array[String] = []
	var firsts: Array[int] = []
	for s: int in SEEDS:
		var a: Duel = _duel(s)
		var b: Duel = _duel(s)
		if a.state.to_dict() != b.state.to_dict() or _wire(a.take_events()) != _wire(b.take_events()):
			problems.append("seed %d: two setups differ" % s)
		if not firsts.has(a.state.first):
			firsts.append(a.state.first)
	eq(problems, [] as Array[String], "E18: a seed always gives the same first player, boards and setup events")
	firsts.sort()
	eq(firsts, [0, 1] as Array[int], "E18: over the seeds, each seat moves first at least once")


# --- generators ------------------------------------------------------------------------------------

## Even seeds seat Mason first, odd seeds Fencer, so both classes play both seats.
func _duel(seed_value: int) -> Duel:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	if seed_value % 2 != 0:
		classes.reverse()
	var duel: Duel = Duel.new()
	duel.setup(classes, seed_value, Gen.rules(SIDE, SIDE))
	return duel


func _roll(seed_value: int, salt: int, k: int, n: int) -> int:
	return SeedMix.roll(SeedMix.derive(seed_value, salt), k, n)


## A seeded command of any kind: an offered option, a swap of a cell with any neighbour (or a cell
## off the board), a cast of slot 0 to 4 with no anchor, an anchor on the board or one off it, or
## a pass.
@warning_ignore("integer_division")
func _candidate(duel: Duel, opts: Array[Dictionary], seed_value: int, n: int) -> Dictionary:
	var r: int = SeedMix.derive(SeedMix.derive(seed_value, CANDIDATE_SALT), n)
	var cell: Vector2i = Vector2i(r % SIDE, (r / 8) % SIDE)
	match (r / 64) % 4:
		0:
			return opts[(r / 256) % opts.size()]
		1:
			return Commands.swap(cell, cell + STEPS[(r / 256) % STEPS.size()])
		2:
			var slot: int = (r / 256) % 5
			match (r / 2048) % 3:
				0:
					return Commands.cast(slot)
				1:
					return Commands.cast(slot, cell)
			return Commands.cast(slot, Vector2i(SIDE, cell.y))
	return Commands.pass_turn()


func _listed(opts: Array[Dictionary], cmd: Dictionary) -> bool:
	for opt: Dictionary in opts:
		if Commands.same(opt, cmd):
			return true
	return false


## Every event `duel` emits (setup events included when `from` is 0) while it plays picks `from`
## to `to` - 1, in wire form.
func _played_log(duel: Duel, seed_value: int, from: int, to: int = COMMANDS) -> Array:
	var out: Array = _wire(duel.take_events())
	for k: int in range(from, to):
		if duel.is_over():
			break
		var opts: Array[Dictionary] = duel.options(duel.active_seat())
		duel.apply(duel.active_seat(), opts[_roll(seed_value, PICK_SALT, k, opts.size())])
		out.append_array(_wire(duel.take_events()))
	return out


# --- invariants -------------------------------------------------------------------------------------

## `opts` is `duel.options(duel.active_seat())`, which the caller has already built.
func _invariant_problems(duel: Duel, opts: Array[Dictionary], label: String) -> Array[String]:
	var out: Array[String] = []
	var st: DuelState = duel.state
	if not st.over:
		for b: BoardData in st.boards:
			if b.has_empty():
				out.append("%s: board %d has an empty cell" % [label, b.owner])
			if Matcher.has_match(b, st.rules):
				out.append("%s: a match stands on board %d" % [label, b.owner])
			for c: Cell in b.cells:
				if c.has_mark() and c.turns < 1:
					out.append("%s: a mark on board %d has %d left" % [label, b.owner, c.turns])
	for s: int in range(st.seats.size()):
		var seat: SeatData = st.seats[s]
		for colour: int in Gem.MANA_COLOURS:
			var cap: int = AFFINITY_CAP if seat.affinity.has(colour) else MANA_CAP
			if seat.mana_of(colour) < 0 or seat.mana_of(colour) > cap:
				out.append("%s: seat %d holds %d %s, outside 0 to %d" % [label, s, seat.mana_of(colour), Gem.name_of(colour), cap])
		if seat.hp < 0 or seat.hp > seat.max_hp or (seat.hp == 0 and not st.over):
			out.append("%s: seat %d at %d of %d HP" % [label, s, seat.hp, seat.max_hp])
		var counts: Array[int] = [seat.guard, seat.daze_turns, seat.riposte_turns, seat.hex_turns]
		for n: int in seat.cooldowns:
			counts.append(n)
		for n: int in counts:
			if n < 0:
				out.append("%s: seat %d has a count of %d" % [label, s, n])
	var other: int = 1 - duel.active_seat()
	if st.over and not (opts.is_empty() and duel.options(other).is_empty()):
		out.append("%s: the duel is over but a seat has options" % label)
	if not st.over and (opts.is_empty() or not duel.options(other).is_empty()):
		out.append("%s: the active seat has %d options and the other %d" % [label, opts.size(), duel.options(other).size()])
	return out


func _wire(events: Array[GameEvent]) -> Array:
	var out: Array = []
	for e: GameEvent in events:
		out.append(e.to_dict())
	return out


func _first_difference(a: Array, b: Array) -> String:
	for i: int in range(mini(a.size(), b.size())):
		if a[i] != b[i]:
			return "event %d: %s against %s" % [i, a[i], b[i]]
	return "the lengths: %d against %d events" % [a.size(), b.size()]
