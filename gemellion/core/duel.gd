class_name Duel
extends RefCounted
## The turn engine: contracts section 5 on a `DuelState`. Owner: task G5a. It joins the board
## (G1), the economy and statuses (G3), the verbs (G4a) and riders, areas and classes (G4b).
## Every event goes into `sink`; `take_events` hands them out. Golden tests stay pending while
## `IMPLEMENTED` is false; G5a flips it when `tests/integration/test_golden.gd` passes.
##
## `apply` runs, in this order (rulings in brackets):
## ACTION, swap (sink.cause swap): `Board.swap`, then `Board.cascade(own board,
##   Economy.scorer(state, seat))`.
## ACTION, cast (sink.cause skill id): `Economy.pay`, `Statuses.start_cooldown(slot,
##   skill.cooldown)`, `Statuses.note_cast` (X1: a skill with an Extra turn step is shut for the
##   rest of the run, blocked and reflected casts included), emit `cast` {skill, slot, anchor (only
##   when the skill has one), paid}. If the
##   skill is hostile [E9]: `Statuses.use_ward(enemy)` -> emit `blocked` {skill} and run no steps
##   [E10, E11]; else `Statuses.use_riposte(enemy)` -> emit `reflected` {skill} and `ctx.reflect()`.
##   The caster's own Ward and Riposte are never checked, so a reflected skill can't be blocked or
##   reflected again. Then the steps, as `ResolveCtx` describes.
## ACTION, pass [M9a] (only when it is the seat's one option): emit `passed` {} with an empty cause.
##   It earns nothing; END OF TURN follows as for any turn.
## Extra turn sources [M5, M6]: a cascade's `extra_turn` (source match), `ctx.grant_extra_turn`
##   after a step (source rider), a passive's grant (source passive). The first one to fire sets
##   `turn_extra` and `turn_extra_source`; later ones change nothing. A cascade's `surge` sets
##   `turn_surge`.
## AFTER THE ACTION [M7, M8, M8a, C1]: if `turn_surge` and the active class has a passive with
##   trigger surge, and not (`passive.grants_extra_turn()` and `passive_fired_turn == turn - 1`):
##   emit `surge` {id class id} and `passive` {id passive id}, both with the action's cause (`swap`
##   or the skill id), set `passive_fired_turn` to `turn`, then resolve the passive's steps with
##   sink.cause `passive` (`GameEvent.CAUSE_PASSIVE`, also the ctx cause), cascades included. The
##   passive is never blocked or reflected, and a Surge its own cascade sets does nothing more this
##   turn. M8 binds only a passive with an Extra turn step, so Mason's fires on turns in a row; when
##   M8 stops a passive, neither `surge` nor `passive` is emitted [M8a]. Then sink.cause goes back
##   to the action's cause and, if `turn_extra`, `extra_turn` {source} is emitted once with it,
##   whatever its source [C1].
## END OF TURN: emit `turn_end` {turn}. With an Extra turn the seat stays and nothing ticks [T1],
##   except after turn `rules.turn_limit`: then the Extra turn is dropped and END OF RUN follows
##   [M10a]. The `extra_turn` event of that turn has already been emitted and stays.
## END OF RUN (sink.cause tick), contracts section 5 steps 1 to 4: `Statuses.tick_run_end(active)`
##   (steps 1 and 2). Step 3 runs in two passes [K7a]. Pass a is `Marks.tick_run_end(active board,
##   run)`: every mark counts down in reading order, a Stone or Lock at 0 expires, and the cells
##   whose Fuse reached 0 come back. Pass b: for each of those cells in order [K8], skipping any
##   Fuse an earlier blast removed (the cell holds no Fuse any more) [K7]: emit `fuse_blast` {cell},
##   then `Economy.damage(owner, rules.fuse_blast_damage, blast)`, stopping at once if that ends
##   the duel [E17], then `Marks.blast`. Step 4: one `Board.cascade(that board,
##   CascadeScorer.nobody())` [K11], which does nothing when no Stone thawed and nothing blasted.
##   Then the other seat becomes active and `run` goes up by 1.
## NEXT TURN: if the turn that just ended was turn `rules.turn_limit`, the duel ends as a draw
##   instead [M10, M10a]: `over`, winner -1, end_reason turn_limit, emit `duel_over` {winner -1,
##   reason turn_limit} with seat -1, and no `turn_start`. Otherwise `turn` + 1, per-turn flags
##   clear (`turn_is_extra` true for an Extra turn), then the M9 check on the active seat's board
##   at every turn start, Extra turns included: `Board.reshuffle` when it has no legal swap. A
##   reshuffle that finds no playable arrangement leaves the board as it is and the seat plays on
##   [M9a]. Then emit `turn_start` {turn, run, extra}.
## E17: after any call that can deal damage, stop at once when `state.over`. No later step,
##   cascade, passive, `extra_turn`, `turn_end`, tick or `turn_start` follows; `duel_over` is the
##   last event. A blast at the end of the limit turn that takes a seat to 0 ends the duel on HP,
##   with no draw.
## Event seats: `swapped`, `passed`, `surge`, `passive`, `extra_turn`, `turn_start` and `turn_end`
## carry the active seat; `cast`, `blocked` and `reflected` the caster; `fuse_blast` and `reshuffle`
## the board's owner, with board = the owner. Turn bookkeeping events (`turn_start`, `turn_end`,
## `passed`, `reshuffle`, a turn-limit `duel_over`) and setup events carry an empty cause.
## Randomness: after `setup`, nothing reads `state.seed_value`. Refills come from each column's
## stream and reshuffles from each board's `shuffle_seed`, which is what `Referee.sim_for`
## re-seeds.

const IMPLEMENTED: bool = true

## `setup` derives the first-player roll from `SeedMix.derive(seed_value, _FIRST_SALT)` and board
## b's seed from `SeedMix.derive(seed_value, _BOARD_SALT + b)`.
const _FIRST_SALT: int = 0
const _BOARD_SALT: int = 1

var state: DuelState = null
var sink: EventSink = EventSink.new()


## A new duel from a seed: boards from `Board.create` (N3) with seeds derived from `seed_value`,
## one per seat; seats from `SeatData.from_class`; `rules` and `classes` shared, not copied; the
## first player `SeedMix.roll(<a seed derived from seed_value>, 0, 2)` (E18); `turn` 1, `run` 1;
## the second player's mana through `Economy.start_mana`; then turn 1 starts as NEXT TURN
## describes, M9 check included. `classes` holds one class per seat. The same arguments always
## give the same duel. `state.seed_value` keeps `seed_value` for replays and is read nowhere else.
## Refuses, with a push_error and the duel left as it was, a list that is not two classes, a
## missing class (a class file `ClassLoader` refused) or missing rules.
func setup(classes: Array[ClassDef], seed_value: int, rules: GameRules) -> void:
	var problem: String = _setup_problem(classes, rules)
	if problem != "":
		push_error("Duel.setup: " + problem)
		return
	var boards: Array[BoardData] = []
	var seats: Array[SeatData] = []
	for s: int in range(classes.size()):
		boards.append(Board.create(s, SeedMix.derive(seed_value, _BOARD_SALT + s), rules))
		seats.append(SeatData.from_class(classes[s]))
	var st: DuelState = DuelState.make(classes, boards, seats, rules)
	st.seed_value = seed_value
	st.first = SeedMix.roll(SeedMix.derive(seed_value, _FIRST_SALT), 0, 2)
	st.active = st.first
	st.turn = 1
	st.run = 1
	state = st
	sink.cause = &""
	sink.wave = 0
	Economy.start_mana(state, DuelState.enemy_of(state.first), sink)
	_start_turn(false)


## Starts from a prepared state (tests, scripted duels, replays) and takes it as-is, with no
## clone: turn `start.turn` begins for `start.active` as NEXT TURN describes, without adding 1 to
## the turn: per-turn flags clear except `turn_is_extra`, which the state sets, then the M9 check,
## then `turn_start` {turn, run, extra}. `start.run` and every count are used as given. A state
## that is already over is taken with no events.
func setup_state(start: DuelState) -> void:
	if start == null:
		push_error("Duel.setup_state: no state")
		return
	state = start
	sink.cause = &""
	sink.wave = 0
	if state.over:
		return
	_start_turn(state.turn_is_extra)


## Every legal command for `seat`, in wire form (`Commands`), empty when it is not that seat's turn
## or the duel is over. Swaps first, in `Board.legal_swaps` order, then casts by slot. A slot is
## listed when `Statuses.slot_open` and `Economy.can_pay` allow it (E5, E7, X1): once with no anchor
## for a skill that needs none, else once per anchor from `Areas.anchors(skill, caster pattern,
## board)`, where board is the enemy's for `enemy_cell` and the caster's for `own_cell`. M9a: when
## that leaves nothing, the one option is `Commands.pass_turn()`.
func options(seat: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state == null or state.over or seat != state.active:
		return out
	for s: Vector4i in Board.legal_swaps(state.boards[seat], state.rules):
		out.append(Commands.swap(Vector2i(s.x, s.y), Vector2i(s.z, s.w)))
	var def: ClassDef = state.classes[seat]
	for slot: int in range(def.skills.size()):
		if not _castable(seat, slot):
			continue
		var skill: SkillDef = def.skills[slot]
		if not skill.needs_anchor():
			out.append(Commands.cast(slot))
			continue
		for at: Vector2i in _anchors(seat, skill):
			out.append(Commands.cast(slot, at))
	if out.is_empty():
		out.append(Commands.pass_turn())
	return out


## Runs one command (the pipeline above) and everything that follows it up to the next decision.
## Returns "" when applied, otherwise why it was refused: not the active seat, the duel is over,
## or the command is not in `options(seat)` under `Commands.same`, with the reason it is not (a
## shut slot names its ruling: E5, E7 or X1). A refusal changes nothing and emits nothing.
func apply(seat: int, command: Dictionary) -> String:
	if state == null:
		return "no duel has been set up"
	if state.over:
		return "the duel is over"
	if seat != state.active:
		return "it is seat %d's turn, not seat %d's" % [state.active, seat]
	var cmd: Dictionary = Commands.normalize(command)
	if cmd.is_empty():
		return "%s is not a well-formed command" % str(command)
	var why: String = _refusal(seat, cmd)
	if why != "":
		return why
	_play(seat, cmd)
	return ""


## Every event since the last call, oldest first.
func take_events() -> Array[GameEvent]:
	return sink.take()


func is_over() -> bool:
	return state != null and state.over


## The winning seat; -1 for a draw and -1 while the duel runs.
func winner() -> int:
	if state == null or not state.over:
		return -1
	return state.winner


## -1 before a duel is set up.
func active_seat() -> int:
	if state == null:
		return -1
	return state.active


## A duel that plays on identically from here: a cloned state and an empty sink. The clone holds
## every hidden refill and the seed, so no player may see it; `Referee.sim_for` re-seeds one
## before handing it out.
func clone() -> Duel:
	var d: Duel = Duel.new()
	if state != null:
		d.state = state.clone()
	return d


# --- setup -----------------------------------------------------------------------------------

func _setup_problem(classes: Array[ClassDef], rules: GameRules) -> String:
	if rules == null:
		return "no rules"
	if classes.size() != 2:
		return "needs one class per seat, got %d" % classes.size()
	for s: int in range(classes.size()):
		if classes[s] == null:
			return "seat %d has no class" % s
	return ""


# --- the action ------------------------------------------------------------------------------

## "" when the normalized command `cmd` is in `options(seat)`, otherwise why it is not. Checked
## without building the whole list (a full `Board.legal_swaps` costs far more than one
## `Board.can_swap`), through the same helpers `options` uses:
## - a normalized swap has `a` first in reading order, so it is listed exactly when
##   `Board.can_swap` allows it (which also checks that the cells are adjacent);
## - a cast is listed when its slot is castable and it carries an anchor exactly when the skill
##   needs one, from that skill's anchors;
## - a pass is listed only when nothing else is.
func _refusal(seat: int, cmd: Dictionary) -> String:
	if Commands.is_swap(cmd):
		var a: Vector2i = Commands.cell(cmd, "a")
		var b: Vector2i = Commands.cell(cmd, "b")
		if Board.can_swap(state.boards[seat], a, b, state.rules):
			return ""
		return "swapping %s and %s is not a legal swap" % [a, b]
	if Commands.is_cast(cmd):
		return _cast_refusal(seat, cmd)
	if _only_pass(seat):
		return ""
	return "a pass is offered only when the seat can neither swap nor cast (M9a)"


func _cast_refusal(seat: int, cmd: Dictionary) -> String:
	var def: ClassDef = state.classes[seat]
	var slot: int = Commands.slot_of(cmd)
	if slot < 0 or slot >= def.skills.size():
		return "seat %d has no skill in slot %d" % [seat, slot]
	var skill: SkillDef = def.skills[slot]
	if not _castable(seat, slot):
		return "%s can't be cast now: %s" % [skill.id, _shut_reason(seat, slot, skill)]
	if not skill.needs_anchor():
		if Commands.has_anchor(cmd):
			return "%s takes no anchor" % skill.id
		return ""
	if not Commands.has_anchor(cmd):
		return "%s needs an anchor" % skill.id
	var at: Vector2i = Commands.cell(cmd, "anchor")
	if not _anchors(seat, skill).has(at):
		return "%s can't be cast at %s" % [skill.id, at]
	return ""


## Why `_castable` is false for a slot. The order only picks the message; `_castable` decides.
func _shut_reason(seat: int, slot: int, skill: SkillDef) -> String:
	var data: SeatData = state.seats[seat]
	if data.is_dazed():
		return "seat %d is dazed (E7)" % seat
	if data.cooldowns[slot] > 0:
		return "%d runs of cooldown are left (E5)" % data.cooldowns[slot]
	if data.extra_turn_cast_runs[slot] == state.run:
		return "it has an Extra turn step and was already cast in this run (X1)"
	return "seat %d can't pay its cost" % seat


## M9a: no legal swap, and no slot that `options` would list.
func _only_pass(seat: int) -> bool:
	if Board.has_legal_swap(state.boards[seat], state.rules):
		return false
	var def: ClassDef = state.classes[seat]
	for slot: int in range(def.skills.size()):
		if _castable(seat, slot) and (not def.skills[slot].needs_anchor() or not _anchors(seat, def.skills[slot]).is_empty()):
			return false
	return true


## E5, E7, X1 and the cost: the slot is open and the seat can pay.
func _castable(seat: int, slot: int) -> bool:
	return Statuses.slot_open(state, seat, slot) and Economy.can_pay(state.seats[seat], state.classes[seat].skills[slot].cost)


## The anchors `options` lists for an anchored skill: on the enemy board for `enemy_cell`, on the
## caster's own for `own_cell`.
func _anchors(seat: int, skill: SkillDef) -> Array[Vector2i]:
	return Areas.anchors(skill, state.classes[seat].pattern, _anchor_board(seat, skill))


func _play(seat: int, cmd: Dictionary) -> void:
	var cause: StringName = &""
	if Commands.is_swap(cmd):
		cause = GameEvent.CAUSE_SWAP
		sink.cause = cause
		var board: BoardData = state.boards[seat]
		Board.swap(board, Commands.cell(cmd, "a"), Commands.cell(cmd, "b"), sink)
		_note(Board.cascade(board, Economy.scorer(state, seat), state.rules, sink))
	elif Commands.is_cast(cmd):
		var skill: SkillDef = state.classes[seat].skill(Commands.slot_of(cmd))
		cause = skill.id
		_cast(seat, skill, Commands.cell(cmd, "anchor"))
	else:
		sink.cause = &""
		sink.add(GameEvent.PASSED, seat, -1, {})
	if state.over:
		return
	_after_action(seat, cause)
	if state.over:
		return
	_end_turn(seat)


func _cast(seat: int, skill: SkillDef, anchor: Vector2i) -> void:
	sink.cause = skill.id
	Economy.pay(state, seat, skill.cost)
	Statuses.start_cooldown(state, seat, skill.slot_index, skill.cooldown, sink)
	Statuses.note_cast(state, seat, skill)
	var data: Dictionary = {"skill": skill.id, "slot": skill.slot_index, "paid": skill.cost.duplicate()}
	if skill.needs_anchor():
		data["anchor"] = anchor
	sink.add(GameEvent.CAST, seat, -1, data)
	var ctx: ResolveCtx = ResolveCtx.make(state, seat, skill, anchor, skill.id, sink)
	if skill.hostile:
		var enemy: int = DuelState.enemy_of(seat)
		if Statuses.use_ward(state, enemy, sink):
			sink.add(GameEvent.BLOCKED, seat, -1, {"skill": skill.id})
			return
		if Statuses.use_riposte(state, enemy, sink):
			sink.add(GameEvent.REFLECTED, seat, -1, {"skill": skill.id})
			ctx.reflect()
	_resolve(ctx, skill.steps, GameEvent.EXTRA_RIDER)


## Contracts section 5 "for each step", for a cast or a passive. `grant_source` is the Extra turn
## source an `extra_turn` step reports.
func _resolve(ctx: ResolveCtx, steps: Array[Dictionary], grant_source: StringName) -> void:
	for step: Dictionary in steps:
		ctx.begin_step()
		var resolved: Dictionary = Riders.resolve(step, ctx)
		if bool(resolved.get("skip", false)):
			continue
		VerbRegistry.apply(ctx, resolved)
		if state.over:
			return
		if ctx.grant_extra_turn:
			_grant_extra(grant_source)
		var aimed: int = ctx.board_for(resolved)
		for b: int in range(state.boards.size()):
			if not ctx.touched_board(b):
				continue
			var scorer: int = ctx.scorer_for(resolved) if b == aimed else -1
			_note(Board.cascade(state.boards[b], Economy.scorer(state, scorer), state.rules, sink))
			if state.over:
				return


func _note(res: CascadeResult) -> void:
	if res.extra_turn:
		_grant_extra(GameEvent.EXTRA_MATCH)
	if res.surge:
		state.turn_surge = true


## M6, M6a: the first source to fire is the turn's one Extra turn.
func _grant_extra(source: StringName) -> void:
	if state.turn_extra:
		return
	state.turn_extra = true
	state.turn_extra_source = source


func _after_action(seat: int, cause: StringName) -> void:
	sink.cause = cause
	if state.turn_surge:
		_fire_surge_passive(seat, cause)
		if state.over:
			return
	if state.turn_extra:
		sink.cause = cause
		sink.add(GameEvent.EXTRA_TURN, seat, -1, {"source": state.turn_extra_source})


func _fire_surge_passive(seat: int, cause: StringName) -> void:
	var def: ClassDef = state.classes[seat]
	var passive: SkillDef = def.passive
	if passive == null or passive.trigger != SkillDef.TRIGGER_SURGE:
		return
	var data: SeatData = state.seats[seat]
	if passive.grants_extra_turn() and data.passive_fired_turn == state.turn - 1:
		return
	sink.add(GameEvent.SURGE, seat, -1, {"id": def.id})
	sink.add(GameEvent.PASSIVE, seat, -1, {"id": passive.id})
	data.passive_fired_turn = state.turn
	sink.cause = GameEvent.CAUSE_PASSIVE
	var ctx: ResolveCtx = ResolveCtx.make(state, seat, passive, ResolveCtx.NO_ANCHOR, GameEvent.CAUSE_PASSIVE, sink)
	_resolve(ctx, passive.steps, GameEvent.EXTRA_PASSIVE)
	sink.cause = cause


# --- end of turn, end of run, next turn ------------------------------------------------------

func _end_turn(seat: int) -> void:
	sink.cause = &""
	sink.add(GameEvent.TURN_END, seat, -1, {"turn": state.turn})
	var last: bool = state.turn >= state.rules.turn_limit
	if state.turn_extra and not last:
		state.turn += 1
		_start_turn(true)
		return
	_end_run(seat)
	if state.over:
		return
	state.active = DuelState.enemy_of(seat)
	state.run += 1
	if last:
		_draw_at_turn_limit()
		return
	state.turn += 1
	_start_turn(false)


## Contracts section 5 END OF RUN steps 1 to 4 for `seat`, while `state.run` is the ending run.
func _end_run(seat: int) -> void:
	sink.cause = GameEvent.CAUSE_TICK
	Statuses.tick_run_end(state, seat, sink)
	var board: BoardData = state.boards[seat]
	for v: Vector2i in Marks.tick_run_end(board, state.run, sink):
		if board.mark_at(v) != Mark.FUSE:
			continue
		sink.add(GameEvent.FUSE_BLAST, seat, seat, {"cell": v})
		Economy.damage(state, seat, state.rules.fuse_blast_damage, GameEvent.DAMAGE_BLAST, sink)
		if state.over:
			return
		Marks.blast(board, v, sink)
	Board.cascade(board, CascadeScorer.nobody(), state.rules, sink)


func _draw_at_turn_limit() -> void:
	state.over = true
	state.winner = -1
	state.end_reason = GameEvent.OVER_TURN_LIMIT
	sink.cause = &""
	sink.add(GameEvent.DUEL_OVER, -1, -1, {"winner": -1, "reason": GameEvent.OVER_TURN_LIMIT})


## NEXT TURN for `state.turn` and `state.active`, both already set.
func _start_turn(extra: bool) -> void:
	state.turn_is_extra = extra
	state.turn_extra = false
	state.turn_extra_source = &""
	state.turn_surge = false
	sink.cause = &""
	var board: BoardData = state.boards[state.active]
	if not Board.has_legal_swap(board, state.rules):
		Board.reshuffle(board, state.rules, sink)
	sink.add(GameEvent.TURN_START, state.active, -1, {"turn": state.turn, "run": state.run, "extra": extra})


func _anchor_board(seat: int, skill: SkillDef) -> BoardData:
	if skill.anchor == SkillDef.ANCHOR_OWN_CELL:
		return state.boards[seat]
	return state.boards[DuelState.enemy_of(seat)]
