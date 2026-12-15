class_name Statuses
extends RefCounted
## Cooldowns, Daze, Riposte, Ward and Hex, the once-per-run rule for skills with an Extra turn
## step (X1), and the run-end ticks (rulings T1, E5 to E8, E10, E11, contracts section 5 END OF
## RUN steps 1 and 2). Owner: task G3; X1 added by G5a. Static only, on a
## `DuelState`. Every count records `state.run` when set and does not tick at the end of that run.
## Events go to `sink` with seat = the seat the status is on and board -1.
## E7a: a Daze reflected onto its caster lands in the caster's own run R, so by T1 it does not
## tick at the end of R, and the caster stays dazed for the rest of R and all of its next run.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true


## E5, E7, X1: the slot's cooldown is 0, the seat is not dazed, and no skill with an Extra turn
## step was cast from the slot in this run (`note_cast`). Cost is `Economy.can_pay`'s job.
static func slot_open(state: DuelState, seat: int, slot: int) -> bool:
	var data: SeatData = state.seat_of(seat)
	if slot < 0 or slot >= data.cooldowns.size():
		return false
	return data.cooldowns[slot] == 0 and not data.is_dazed() and data.extra_turn_cast_runs[slot] != state.run


## X1 (design rule 12): a skill with an Extra turn step can be cast once per run, whether or not
## that cast earned the Extra turn. When `skill` has one, records `state.run` in
## `extra_turn_cast_runs` for its slot, which shuts the slot until the seat's next run starts;
## does nothing for any other skill or a passive. The engine calls it for every cast, blocked and
## reflected ones included (E10). No event: the `cast` event says the same.
static func note_cast(state: DuelState, seat: int, skill: SkillDef) -> void:
	if skill.slot_index < 0 or not skill.grants_extra_turn():
		return
	state.seat_of(seat).extra_turn_cast_runs[skill.slot_index] = state.run


## E5: sets the slot's cooldown to `turns` and its run to `state.run`. Emits `cooldown`
## {slot, turns}. Does nothing for 0.
static func start_cooldown(state: DuelState, seat: int, slot: int, turns: int, sink: EventSink) -> void:
	if turns <= 0:
		return
	var data: SeatData = state.seat_of(seat)
	data.cooldowns[slot] = turns
	data.cooldown_runs[slot] = state.run
	sink.add(GameEvent.COOLDOWN, seat, -1, {"slot": slot, "turns": turns})


## E7: the seat can't cast while `daze_turns` is above 0. Sets `daze_turns` to `turns` (replacing
## any Daze) and `daze_run` to `state.run`. Emits `status` {name daze, turns, on true}.
static func apply_daze(state: DuelState, seat: int, turns: int, sink: EventSink) -> void:
	var data: SeatData = state.seat_of(seat)
	data.daze_turns = turns
	data.daze_run = state.run
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_DAZE, "turns": turns, "on": turns > 0})


## E6: Riposte on `seat` for `turns` of its own runs, replacing any Riposte there, with
## `riposte_run` = `state.run`. Emits `status` {name riposte, turns, on true}.
static func apply_riposte(state: DuelState, seat: int, turns: int, sink: EventSink) -> void:
	var data: SeatData = state.seat_of(seat)
	data.riposte_turns = turns
	data.riposte_run = state.run
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_RIPOSTE, "turns": turns, "on": turns > 0})


## E8: one Ward at most, no time limit. Emits `status` {name ward, turns 0, on true}.
static func apply_ward(state: DuelState, seat: int, sink: EventSink) -> void:
	state.seat_of(seat).ward = true
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_WARD, "turns": 0, "on": true})


## Hex (later classes): `seat` gains no `colour` mana for `turns` of its runs; the other seat
## gains it instead (`Economy.score_gems`). Sets `hex_colour`, `hex_turns`, `hex_run` =
## `state.run`, replacing any Hex. Emits `status` {name hex, turns, on true}.
static func apply_hex(state: DuelState, seat: int, colour: int, turns: int, sink: EventSink) -> void:
	var data: SeatData = state.seat_of(seat)
	data.hex_colour = colour
	data.hex_turns = turns
	data.hex_run = state.run
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_HEX, "turns": turns, "on": turns > 0})


## E8, E11: if `seat` has a Ward, uses it up, emits `status` {name ward, turns 0, on false} and
## returns true. False and no event otherwise.
static func use_ward(state: DuelState, seat: int, sink: EventSink) -> bool:
	var data: SeatData = state.seat_of(seat)
	if not data.ward:
		return false
	data.ward = false
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_WARD, "turns": 0, "on": false})
	return true


## E10: if `seat` has Riposte, uses it up (`riposte_turns` 0), emits `status` {name riposte,
## turns 0, on false} and returns true. False and no event otherwise.
static func use_riposte(state: DuelState, seat: int, sink: EventSink) -> bool:
	var data: SeatData = state.seat_of(seat)
	if not data.has_riposte():
		return false
	data.riposte_turns = 0
	sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_RIPOSTE, "turns": 0, "on": false})
	return true


## Contracts section 5 END OF RUN steps 1 and 2 for `seat`, whose run `state.run` is ending.
## Step 1, in the order Daze, Riposte, Hex: each one above 0 and not set in this run counts down 1
## and emits `status` {name, turns (after), on (turns > 0)}; at 0 it ends (Hex also clears
## `hex_colour`). Step 2, slots 0 to 3: each cooldown above 0 and not set in this run counts down
## 1 and emits `cooldown` {slot, turns (after)}. Ward has no count and never ticks.
static func tick_run_end(state: DuelState, seat: int, sink: EventSink) -> void:
	var data: SeatData = state.seat_of(seat)
	if data.daze_turns > 0 and data.daze_run != state.run:
		data.daze_turns -= 1
		sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_DAZE, "turns": data.daze_turns, "on": data.daze_turns > 0})
	if data.riposte_turns > 0 and data.riposte_run != state.run:
		data.riposte_turns -= 1
		sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_RIPOSTE, "turns": data.riposte_turns, "on": data.riposte_turns > 0})
	if data.hex_turns > 0 and data.hex_run != state.run:
		data.hex_turns -= 1
		if data.hex_turns == 0:
			data.hex_colour = Gem.NONE
		sink.add(GameEvent.STATUS, seat, -1, {"name": GameEvent.STATUS_HEX, "turns": data.hex_turns, "on": data.hex_turns > 0})
	for slot: int in range(data.cooldowns.size()):
		if data.cooldowns[slot] > 0 and data.cooldown_runs[slot] != state.run:
			data.cooldowns[slot] -= 1
			sink.add(GameEvent.COOLDOWN, seat, -1, {"slot": slot, "turns": data.cooldowns[slot]})
