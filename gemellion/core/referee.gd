class_name Referee
extends RefCounted
## Holds the one true `Duel` and speaks to seats only through views, options and events.
## Owner: task G5b. Hot-seat, a hosting client and a server all use it the same way.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

## Every accepted command, normalized (`Commands.normalize`), with its seat under "seat".
## A referee set up the same way and fed this list stands where this one stands.
var history: Array[Dictionary] = []

## The real duel, hidden refills and seed included. Nothing public returns it: a player is handed
## the referee and calls `sim_for`, `options_for` and `view_for` instead.
var _duel: Duel = null
## One queue of undelivered events per seat.
var _pending: Array[Array] = [[], []]


## Loads the classes with `ClassLoader.load_class` and the rules with `GameRules.load_default`,
## then `Duel.setup`. `class_ids` holds one id per seat.
func setup(class_ids: Array[StringName], seed_value: int) -> void:
	var classes: Array[ClassDef] = []
	for id: StringName in class_ids:
		classes.append(ClassLoader.load_class(id))
	var d: Duel = Duel.new()
	d.setup(classes, seed_value, GameRules.load_default())
	setup_duel(d)


## Wraps a duel a test already set up.
func setup_duel(prepared: Duel) -> void:
	_duel = prepared
	history = []
	_pending = [[], []]
	_collect()


## "" when accepted. Refused unless `seat` is active and the command matches one of
## `options_for(seat)` under `Commands.same`. A refusal changes nothing.
func submit(seat: int, command: Dictionary) -> String:
	if _duel == null:
		return "no duel has been set up"
	var why: String = _duel.apply(seat, command)
	if why != "":
		return why
	var entry: Dictionary = Commands.normalize(command)
	entry["seat"] = seat
	history.append(entry)
	_collect()
	return ""


## The events `seat` has not yet been handed, oldest first. Each seat has its own queue, filled
## from `duel.take_events()`; every event is public today, so both queues get the same events.
func take_updates(seat: int) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	if seat < 0 or seat >= _pending.size():
		return out
	for e: GameEvent in _pending[seat]:
		out.append(e)
	_pending[seat] = []
	return out


func view_for(seat: int) -> SeatView:
	return SeatView.build(_duel.state, seat, options_for(seat))


func options_for(seat: int) -> Array[Dictionary]:
	if _duel == null:
		return []
	return _duel.options(seat)


## The duel as `seat` may know it: `duel.clone()` with board b re-seeded by
## `Refill.reseed_hidden(board, SeedMix.derive(sample_seed, b))`, so every refill past the
## next-gem row, every scripted queue and each board's reshuffle source are replaced and the two
## boards get different futures; and the clone's `state.seed_value` set to `sample_seed`, because
## `Duel.setup` and `Refill.setup` derive every stream from the duel seed and a sim that kept it
## would let a player rebuild every future refill. Nothing in the returned duel may let a caller
## derive the real future. The shown next gems stay. Both seats see the same things today, so
## `seat` changes nothing until Fog. The same `sample_seed` gives the same sim. The AI gets duels
## from here and nowhere else.
func sim_for(seat: int, sample_seed: int) -> Duel:
	var sim: Duel = _duel.clone()
	for b: int in range(sim.state.boards.size()):
		Refill.reseed_hidden(sim.state.boards[b], SeedMix.derive(sample_seed, b))
	sim.state.seed_value = sample_seed
	return sim


func is_over() -> bool:
	return _duel != null and _duel.is_over()


func winner() -> int:
	if _duel == null:
		return -1
	return _duel.winner()


func active_seat() -> int:
	if _duel == null:
		return -1
	return _duel.active_seat()


func _collect() -> void:
	for e: GameEvent in _duel.take_events():
		for q: Array in _pending:
			q.append(e)
