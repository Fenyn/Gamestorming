extends "res://tests/support/test_case.gd"
## Task G5b: whole duels on real 8x8 boards with the class files, both seats played by
## `RandomPlayer` through the `Referee`. Even seeds seat Mason first in seat 0, odd seeds Fencer.
## Every failure message names its seed, so `Referee.setup` with that seed and players seeded
## `PLAYER_SALT` replay the case.

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const PLAYER_SALT: int = 4100
## A guard against a stuck duel: the turn limit is 300, so no run needs more commands than this.
const MAX_COMMANDS: int = 400


@warning_ignore("integer_division")
func test_whole_duels_between_random_players_end_cleanly_and_replay_exactly() -> void:
	var problems: Array[String] = []
	var by_hp: int = 0
	var by_limit: int = 0
	var lengths: Array[int] = []
	var casts: int = 0
	var swaps: int = 0
	var started: int = Time.get_ticks_msec()
	for s: int in SEEDS:
		var ids: Array[StringName] = [&"mason", &"fencer"]
		if s % 2 != 0:
			ids.reverse()
		var ref: Referee = Referee.new()
		ref.setup(ids, s)
		var players: Array[RandomPlayer] = [RandomPlayer.new(SeedMix.derive(s, PLAYER_SALT)), RandomPlayer.new(SeedMix.derive(s, PLAYER_SALT + 1))]
		var reason: StringName = &""
		var commands: int = 0
		while not ref.is_over() and commands < MAX_COMMANDS:
			var seat: int = ref.active_seat()
			var pick: Dictionary = players[seat].choose(ref, seat)
			if pick.is_empty():
				problems.append("seed %d command %d: no option for the active seat %d" % [s, commands, seat])
				break
			var why: String = ref.submit(seat, pick)
			if why != "":
				problems.append("seed %d command %d: an offered option was refused: %s" % [s, commands, why])
				break
			commands += 1
			for e: GameEvent in ref.take_updates(seat):
				if e.type == GameEvent.DUEL_OVER:
					reason = StringName(str(e.data["reason"]))
			ref.take_updates(1 - seat)
		if not ref.is_over():
			problems.append("seed %d: not over after %d commands" % [s, commands])
			continue
		if reason == GameEvent.OVER_HP:
			by_hp += 1
		elif reason == GameEvent.OVER_TURN_LIMIT:
			by_limit += 1
		else:
			problems.append("seed %d: the duel ended for the reason '%s'" % [s, reason])
		var turns: int = ref.view_for(0).turn
		lengths.append(turns)
		for entry: Dictionary in ref.history:
			if Commands.is_cast(entry):
				casts += 1
			elif Commands.is_swap(entry):
				swaps += 1

		var again: Referee = Referee.new()
		again.setup(ids, s)
		for entry: Dictionary in ref.history:
			var why: String = again.submit(int(entry["seat"]), entry)
			if why != "":
				problems.append("seed %d: replaying %s was refused: %s" % [s, entry, why])
				break
		if again.winner() != ref.winner() or again.view_for(0).turn != turns or not again.is_over():
			problems.append("seed %d: the replay ends with winner %d at turn %d, over %s; the duel had winner %d at turn %d" % [
				s, again.winner(), again.view_for(0).turn, again.is_over(), ref.winner(), turns])
	var elapsed: int = Time.get_ticks_msec() - started

	if lengths.is_empty():
		lengths.append(0)
	lengths.sort()
	print("FUZZ SUMMARY: %d duels, %d ended by HP, %d by the turn limit, turns shortest %d, median %d, longest %d, %d casts against %d swaps, %d ms" % [
		SEEDS.size(), by_hp, by_limit, lengths[0], lengths[lengths.size() / 2], lengths[lengths.size() - 1], casts, swaps, elapsed])
	eq(problems, [] as Array[String], "every duel ends by HP or the turn limit with options at every turn, and replays to the same winner and turn count")
	eq(by_hp + by_limit, SEEDS.size(), "every duel is counted as ended by HP or by the turn limit")
