class_name ResolveCtx
extends RefCounted
## The context a skill's or a passive's steps resolve in (contracts sections 3 and 5). The engine
## builds one per cast or passive after paying, then for each step: `begin_step`, `Riders.resolve`,
## skip the step when the result has "skip" true, `VerbRegistry.apply`, then for each seat b in
## order 0, 1 with `touched_board(b)`: `Board.cascade(state.boards[b], Economy.scorer(state, s))`
## with s = `scorer_for(step)` when b is `board_for(step)`, else -1. It stops at once when
## `state.over` (E17). A verb never cascades itself; it reports through `touch` and
## `grant_extra_turn`.
## Reflection (E10, E10a): `reflect` sends enemy-aimed steps to the caster. Areas are computed on
## the board the step hits, with the same anchor and the caster's Pattern, so a Pattern lands on
## the same cells, and a whole-board area ("every Stone") reads the caster's own board: a
## reflected Rubble shatters the caster's own Stones and strikes the caster for each.

const NO_ANCHOR: Vector2i = Vector2i(-1, -1)

var state: DuelState = null
var caster: int = 0
## The seat enemy-aimed steps hit: the caster's enemy, or the caster when reflected (E10).
var target: int = 1
var skill: SkillDef = null
var anchor: Vector2i = NO_ANCHOR
## A skill id, or `GameEvent.CAUSE_PASSIVE`.
var cause: StringName = &""
var reflected: bool = false
var events: EventSink = null
## E13: the caster's mana right after paying. Riders read this, never live mana, so a Harvest's
## mana does not feed a later step's Hold (and a reflected skill reads the caster's mana, E10).
var mana: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Set by the `extra_turn` verb. The engine turns it into the turn's one Extra turn (M6).
var grant_extra_turn: bool = false
## Boards the current step changed, by seat. Cleared by `begin_step`.
var touched: Array[bool] = [false, false]
## The cells the most recent board step changed, reading order, and how many. A step that
## touches no board leaves them as they were, so an `each` rider reads the step before it.
var affected: Array[Vector2i] = []
var count: int = 0


## A context for a cast or a passive by `caster`. Snapshots the caster's mana as it is now, so
## the engine builds it after paying.
static func make(duel_state: DuelState, caster_seat: int, def: SkillDef, at: Vector2i, ctx_cause: StringName, sink: EventSink) -> ResolveCtx:
	var c: ResolveCtx = ResolveCtx.new()
	c.state = duel_state
	c.caster = caster_seat
	c.target = 1 - caster_seat
	c.skill = def
	c.anchor = at
	c.cause = ctx_cause
	c.events = sink
	c.mana = duel_state.seats[caster_seat].mana.duplicate()
	return c


## E10: enemy-aimed steps now hit the caster and the caster's board.
func reflect() -> void:
	target = caster
	reflected = true


func enemy() -> int:
	return 1 - caster


## The step aims at the enemy seat or board (before any reflection).
func aims_enemy(step: Dictionary) -> bool:
	return SkillDef.step_aims_enemy(step)


## The board a board step works on: "own" is the caster's, "enemy" is `target`'s.
func board_for(step: Dictionary) -> int:
	if str(step.get("board", "")) == SkillDef.AIM_OWN:
		return caster
	return target


## The seat a seat step works on: "self" is the caster, "enemy" is `target`.
func seat_for(step: Dictionary) -> int:
	if str(step.get("target", "")) == SkillDef.AIM_SELF:
		return caster
	return target


func data_for(step: Dictionary) -> BoardData:
	return state.boards[board_for(step)]


## Who the cascade after this step scores for: the caster for a step aimed at its own board,
## nobody otherwise (contracts sections 5 and 7). A reflected step is enemy-aimed, so nobody; a
## step aimed at the caster's own board resolves as usual even in a reflected skill (E10).
func scorer_for(step: Dictionary) -> int:
	if str(step.get("board", "")) == SkillDef.AIM_OWN:
		return caster
	return -1


## The caster's class Pattern. A reflected step keeps it and the anchor, so it hits the same cells.
func pattern() -> Dictionary:
	return state.classes[caster].pattern


func begin_step() -> void:
	touched = [false, false]


## Verbs call this after changing cells on `board`, even with an empty list, so `count` is honest.
func touch(board: int, cells: Array[Vector2i]) -> void:
	affected = cells.duplicate()
	count = cells.size()
	if not cells.is_empty():
		touched[board] = true


func touched_board(board: int) -> bool:
	return touched[board]
