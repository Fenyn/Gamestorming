class_name Economy
extends RefCounted
## Mana, damage, Guard and Mend (rulings E1 to E4, E12, E17, E18, contracts section 7).
## Owner: task G3. Static only, on a `DuelState`. Every HP loss goes through `damage`, which is
## the one place a duel ends on HP (E17): it sets `state.over`, `state.winner`,
## `state.end_reason` and emits `duel_over`. Callers check `state.over` after any call that can
## deal damage and stop at once. Events go to `sink` with board -1.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true


## The scorer `Economy.scorer` hands out for a seat.
class SeatScorer extends CascadeScorer:
	var state: DuelState = null

	func _init(duel: DuelState, scoring_seat: int) -> void:
		super._init(scoring_seat)
		state = duel

	func score(record: MatchRecord, sink: EventSink) -> bool:
		Economy.score(state, record, sink)
		return not state.over


## Contracts section 7 for one record, scored for `record.scorer`: calls `score_gems` with the
## record's colour, its cell count and `GameEvent.MANA_MATCH`. Does nothing for scorer -1.
static func score(state: DuelState, record: MatchRecord, sink: EventSink) -> void:
	if record.scorer < 0:
		return
	score_gems(state, record.scorer, record.colour, record.cells.size(), GameEvent.MANA_MATCH, sink)


## E1, E2, E12: `count` gems of `colour` scored for `seat`.
## A mana colour gives `count * (mana_per_gem + affinity_bonus if seat has the affinity)`. When
## `seat` is hexed in that colour (`hex_turns > 0` and `hex_colour == colour`) the other seat gains
## that same amount instead, through `gain` with from hex, cut at its own cap. (No ruling settles
## Hex yet; rulings "Waiting for later classes" leaves it to the Thief wave, and this is the rule
## until then.) Otherwise `seat` gains it through `gain` with `from`, so a gain the cap cuts
## follows E1a.
## Skulls give no mana and deal `count * skull_damage` to the other seat through `damage` with
## source skull. `from` is the `mana.from` value: match or harvest. Nothing for count 0.
static func score_gems(state: DuelState, seat: int, colour: int, count: int, from: StringName, sink: EventSink) -> void:
	if count <= 0:
		return
	if colour == Gem.SKULL:
		damage(state, DuelState.enemy_of(seat), count * state.rules.skull_damage, GameEvent.DAMAGE_SKULL, sink)
		return
	if not Gem.is_mana(colour):
		return
	var data: SeatData = state.seat_of(seat)
	var per_gem: int = state.rules.mana_per_gem
	if data.has_affinity(colour):
		per_gem += state.rules.affinity_bonus
	var amount: int = count * per_gem
	if data.hex_turns > 0 and data.hex_colour == colour:
		gain(state, DuelState.enemy_of(seat), colour, amount, GameEvent.MANA_HEX, sink)
		return
	gain(state, seat, colour, amount, from, sink)


## The scorer the engine hands `Board.cascade` for `seat`'s own action on its own board: an
## inner class here that extends `CascadeScorer`, holds `state`, has `seat` = `seat`, and whose
## `score(record, sink)` calls `Economy.score(state, record, sink)` and returns `not state.over`.
## For seat -1, `CascadeScorer.nobody()`.
static func scorer(state: DuelState, seat: int) -> CascadeScorer:
	if seat < 0:
		return CascadeScorer.nobody()
	return SeatScorer.new(state, seat)


## E1, E1a: offers `amount` of `colour` to `seat` and keeps what fits under `cap_for`. An offer
## of 0 or less changes nothing and emits nothing. Any other offer emits exactly one `mana`
## {colour, amount (kept), total (after), lost (offered - kept), from} with seat = `seat`, even
## when the seat is already at the cap: then amount is 0 and lost is the whole offer. Returns the
## amount kept. The Hex redirect is `score_gems`'s job, not this one's.
static func gain(state: DuelState, seat: int, colour: int, amount: int, from: StringName, sink: EventSink) -> int:
	if not Gem.is_mana(colour):
		push_error("Economy.gain: %d is not a mana colour" % colour)
		return 0
	if amount <= 0:
		return 0
	var data: SeatData = state.seat_of(seat)
	var room: int = maxi(0, cap_for(state, seat, colour) - data.mana_of(colour))
	var kept: int = mini(amount, room)
	data.set_mana(colour, data.mana_of(colour) + kept)
	sink.add(GameEvent.MANA, seat, -1, {"colour": colour, "amount": kept, "total": data.mana_of(colour),
		"lost": amount - kept, "from": from})
	return kept


## True when `seat` holds at least `cost` in every colour.
static func can_pay(seat: SeatData, cost: PackedInt32Array) -> bool:
	for i: int in range(cost.size()):
		if cost[i] <= 0:
			continue
		if i >= Gem.MANA_COUNT or seat.mana[i] < cost[i]:
			return false
	return true


## Takes `cost` from `seat`. No event: the engine's `cast` event carries `paid`.
static func pay(state: DuelState, seat: int, cost: PackedInt32Array) -> void:
	var data: SeatData = state.seat_of(seat)
	if not can_pay(data, cost):
		push_error("Economy.pay: seat %d cannot pay" % seat)
		return
	for i: int in range(cost.size()):
		if cost[i] > 0:
			data.mana[i] -= cost[i]


## E3, E17: Guard absorbs first, the rest comes off HP (never below 0). Emits `damage`
## {amount (offered), absorbed (by Guard), hp (after), guard (after), source} with seat = the one
## hurt. At 0 HP: sets the duel over with the other seat as winner, reason `GameEvent.OVER_HP`,
## and emits `duel_over` {winner, reason} with seat -1. An amount of 0 or less emits nothing.
## Does nothing once the duel is over.
static func damage(state: DuelState, seat: int, amount: int, source: StringName, sink: EventSink) -> void:
	if state.over or amount <= 0:
		return
	var data: SeatData = state.seat_of(seat)
	var absorbed: int = mini(data.guard, amount)
	data.guard -= absorbed
	data.hp = maxi(0, data.hp - (amount - absorbed))
	sink.add(GameEvent.DAMAGE, seat, -1, {"amount": amount, "absorbed": absorbed, "hp": data.hp,
		"guard": data.guard, "source": source})
	if data.hp == 0:
		state.over = true
		state.winner = DuelState.enemy_of(seat)
		state.end_reason = GameEvent.OVER_HP
		sink.add(GameEvent.DUEL_OVER, -1, -1, {"winner": state.winner, "reason": GameEvent.OVER_HP})


## E4: Guard does not stack and has no time limit. The seat's Guard becomes `amount` only if
## that is larger. Emits `guard` {amount (offered), total (after)} either way.
static func add_guard(state: DuelState, seat: int, amount: int, sink: EventSink) -> void:
	if amount <= 0:
		return
	var data: SeatData = state.seat_of(seat)
	data.guard = maxi(data.guard, amount)
	sink.add(GameEvent.GUARD, seat, -1, {"amount": amount, "total": data.guard})


## Mend N (later classes): HP up by `amount`, never above `max_hp`. Emits `mend` {amount (healed), total}.
static func mend(state: DuelState, seat: int, amount: int, sink: EventSink) -> void:
	if amount <= 0:
		return
	var data: SeatData = state.seat_of(seat)
	var healed: int = mini(amount, maxi(0, data.max_hp - data.hp))
	data.hp += healed
	sink.add(GameEvent.MEND, seat, -1, {"amount": healed, "total": data.hp})


## Steal N (later classes): moves up to `amount` of `colour` from the other seat to `thief`
## (the thief's cap applies; mana over it is lost). Emits two `mana` events with from steal: the
## victim's loss as a negative amount, then the thief's gain. Returns the amount taken.
static func steal(state: DuelState, thief: int, colour: int, amount: int, sink: EventSink) -> int:
	if not Gem.is_mana(colour):
		push_error("Economy.steal: %d is not a mana colour" % colour)
		return 0
	var victim: int = DuelState.enemy_of(thief)
	var data: SeatData = state.seat_of(victim)
	var taken: int = mini(amount, data.mana_of(colour))
	if taken <= 0:
		return 0
	data.set_mana(colour, data.mana_of(colour) - taken)
	sink.add(GameEvent.MANA, victim, -1, {"colour": colour, "amount": -taken, "total": data.mana_of(colour),
		"lost": 0, "from": GameEvent.MANA_STEAL})
	gain(state, thief, colour, taken, GameEvent.MANA_STEAL, sink)
	return taken


## E18: `second` (the seat that did not move first) gains `rules.second_player_mana` in each of
## its affinity colours through `gain` with from gain.
static func start_mana(state: DuelState, second: int, sink: EventSink) -> void:
	for colour: int in state.seat_of(second).affinity:
		gain(state, second, colour, state.rules.second_player_mana, GameEvent.MANA_GAIN, sink)


## E1: the mana cap for `colour` on `seat`: `rules.affinity_cap` for an affinity colour, else
## `rules.mana_cap`.
static func cap_for(state: DuelState, seat: int, colour: int) -> int:
	return state.rules.cap(state.seat_of(seat).has_affinity(colour))
