extends RefCounted
## Groups an update's events into beats a person can follow, in event order, and times them. A beat
## starts with the event that names it and takes the events that belong with it (`_joins`):
## - SWAP: swapped.
## - MATCH: one wave's matched records on one board, then the Stones they crack.
## - CLEAR: that wave's removal, then the mana and skull damage it scored.
## - FALL: one fell.
## - CAST: a cooldown the cast starts, the cast, an enemy Ward or Riposte used up, blocked, reflected.
## - PLACE, CONVERT, RESET: one step's marks placed, gems converted, counts set.
## - REMOVE: a Harvest or Shatter, then what the Harvest scored.
## - DAMAGE (a Strike), GUARD, MEND, MANA (a gain or steal outside a match), STATUS (put on by a skill).
## - SURGE: surge and passive. EXTRA_TURN, TURN_END, TURN (turn_start), PASS, RESHUFFLE.
## - TICK: the end-of-run counts (statuses, cooldowns, marks) and thaws.
## - BLAST: fuse_blast, its damage and its removal.
## - DUEL_OVER: always its own beat, and nothing follows it.

const Beat = preload("res://scripts/duel/anim/beat.gd")
const DisplayState = preload("res://scripts/duel/anim/display_state.gd")
const Timing = preload("res://scripts/duel/anim/timing.gd")


## The beats of `events` played from `start`, which is not changed. Each beat's `after` is the
## next beat's `before` (the same object; neither is changed afterwards).
static func build(start: DisplayState, events: Array[GameEvent]) -> Array[Beat]:
	var out: Array[Beat] = []
	var state: DisplayState = start.clone()
	var shown: DisplayState = state.clone()
	var cur: Beat = null
	for e: GameEvent in events:
		if cur == null or not _joins(e, cur):
			if cur != null:
				shown = state.clone()
				cur.after = shown
				out.append(cur)
			cur = Beat.new()
			cur.kind = _kind_for(e)
			cur.before = shown
			cur.wave = e.wave
		cur.events.append(e)
		state.apply(e)
	if cur != null:
		cur.after = state.clone()
		out.append(cur)
	for i: int in range(out.size()):
		var b: Beat = out[i]
		_where(b)
		if b.kind == Beat.MATCH:
			for e: GameEvent in b.of_type(GameEvent.MATCHED):
				b.size = maxi(b.size, int(e.data.get("size", 0)))
		elif b.kind == Beat.CLEAR and i > 0 and out[i - 1].kind == Beat.MATCH and out[i - 1].board == b.board:
			b.size = out[i - 1].size
			b.cracked = out[i - 1].cells_of(GameEvent.CRACKED)
			b.records = out[i - 1].of_type(GameEvent.MATCHED)
	_anchor(out)
	for b: Beat in out:
		b.duration = Timing.duration_of(b)
	return out


## Total seconds at speed 1.
static func total(beats: Array[Beat]) -> float:
	var t: float = 0.0
	for b: Beat in beats:
		t += b.duration
	return t


## The kind a beat that starts with `e` has.
static func _kind_for(e: GameEvent) -> StringName:
	match e.type:
		GameEvent.SWAPPED:
			return Beat.SWAP
		GameEvent.MATCHED, GameEvent.CRACKED:
			return Beat.MATCH
		GameEvent.REMOVED:
			match StringName(str(e.data.get("reason", ""))):
				GameEvent.REMOVED_MATCH:
					return Beat.CLEAR
				GameEvent.REMOVED_BLAST:
					return Beat.BLAST
			return Beat.REMOVE
		GameEvent.FELL:
			return Beat.FALL
		GameEvent.CONVERTED:
			return Beat.CONVERT
		GameEvent.MARK_PLACED:
			return Beat.PLACE
		GameEvent.MARK_CHANGED:
			return Beat.RESET
		GameEvent.MARK_TICK, GameEvent.MARK_EXPIRED:
			return Beat.TICK
		GameEvent.FUSE_BLAST:
			return Beat.BLAST
		GameEvent.MANA:
			return Beat.MANA
		GameEvent.DAMAGE:
			return Beat.DAMAGE
		GameEvent.GUARD:
			return Beat.GUARD
		GameEvent.MEND:
			return Beat.MEND
		GameEvent.STATUS:
			return Beat.TICK if e.cause == GameEvent.CAUSE_TICK else Beat.STATUS
		GameEvent.COOLDOWN:
			return Beat.TICK if e.cause == GameEvent.CAUSE_TICK else Beat.CAST
		GameEvent.CAST, GameEvent.BLOCKED, GameEvent.REFLECTED:
			return Beat.CAST
		GameEvent.SURGE, GameEvent.PASSIVE:
			return Beat.SURGE
		GameEvent.EXTRA_TURN:
			return Beat.EXTRA_TURN
		GameEvent.TURN_END:
			return Beat.TURN_END
		GameEvent.TURN_START:
			return Beat.TURN
		GameEvent.RESHUFFLE:
			return Beat.RESHUFFLE
		GameEvent.DUEL_OVER:
			return Beat.DUEL_OVER
		GameEvent.PASSED:
			return Beat.PASS
	return StringName(e.type)


## True when `e` belongs to the beat `cur` rather than starting a new one.
static func _joins(e: GameEvent, cur: Beat) -> bool:
	match e.type:
		GameEvent.MATCHED:
			return cur.kind == Beat.MATCH and cur.wave == e.wave and _same_board(cur, e) and not cur.has(GameEvent.CRACKED)
		GameEvent.CRACKED:
			return cur.kind == Beat.MATCH and _same_board(cur, e)
		GameEvent.REMOVED:
			return cur.kind == Beat.BLAST and _same_board(cur, e) and StringName(str(e.data.get("reason", ""))) == GameEvent.REMOVED_BLAST
		GameEvent.MANA:
			return cur.kind == Beat.CLEAR or cur.kind == Beat.REMOVE or cur.kind == Beat.MANA
		GameEvent.DAMAGE:
			match StringName(str(e.data.get("source", ""))):
				GameEvent.DAMAGE_SKULL:
					return cur.kind == Beat.CLEAR or cur.kind == Beat.REMOVE
				GameEvent.DAMAGE_BLAST:
					return cur.kind == Beat.BLAST
			return false
		GameEvent.MARK_PLACED:
			return cur.kind == Beat.PLACE and _same_board(cur, e)
		GameEvent.MARK_CHANGED:
			return cur.kind == Beat.RESET and _same_board(cur, e)
		GameEvent.MARK_TICK, GameEvent.MARK_EXPIRED:
			return cur.kind == Beat.TICK
		GameEvent.STATUS:
			if e.cause == GameEvent.CAUSE_TICK:
				return cur.kind == Beat.TICK
			# An enemy Ward or Riposte used up by the cast (on false); a status the skill puts on
			# is a beat of its own.
			return cur.kind == Beat.CAST and not bool(e.data.get("on", false))
		GameEvent.COOLDOWN:
			return e.cause == GameEvent.CAUSE_TICK and cur.kind == Beat.TICK
		GameEvent.CAST:
			return cur.kind == Beat.CAST and not cur.has(GameEvent.CAST)
		GameEvent.BLOCKED, GameEvent.REFLECTED:
			return cur.kind == Beat.CAST
		GameEvent.PASSIVE:
			return cur.kind == Beat.SURGE
	return false


static func _same_board(cur: Beat, e: GameEvent) -> bool:
	for x: GameEvent in cur.events:
		if x.board >= 0:
			return x.board == e.board
	return true


## A targeted cast's anchor goes on its CAST beat and on the PLACE, CONVERT and REMOVE beats its
## steps make (same cause). The CAST beat takes the board of the first of those.
static func _anchor(beats: Array[Beat]) -> void:
	var cast: Beat = null
	for b: Beat in beats:
		if b.kind == Beat.CAST:
			cast = null
			var lead: GameEvent = b.lead()
			if lead != null and lead.type == GameEvent.CAST and lead.data.has("anchor"):
				var at: Vector2i = lead.data["anchor"]
				b.anchor = at
				cast = b
			continue
		if cast == null or b.events[0].cause != cast.lead().cause:
			if b.kind == Beat.TURN_END:
				cast = null
			continue
		if b.kind == Beat.PLACE or b.kind == Beat.CONVERT or b.kind == Beat.REMOVE:
			b.anchor = cast.anchor
			if cast.board < 0:
				cast.board = b.board


## The beat's board and seat: the first event's that is not -1.
static func _where(b: Beat) -> void:
	for e: GameEvent in b.events:
		if b.board < 0 and e.board >= 0:
			b.board = e.board
		if b.seat < 0 and e.seat >= 0:
			b.seat = e.seat
