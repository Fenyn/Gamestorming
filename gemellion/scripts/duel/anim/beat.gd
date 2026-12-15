extends RefCounted
## One step of an update a person can follow: its events in order, the display state before the
## first of them and after the last, and how long it plays at speed 1. `beats.gd` builds them.

const DisplayState = preload("res://scripts/duel/anim/display_state.gd")

const NO_ANCHOR: Vector2i = Vector2i(-1, -1)

## Beat kinds.
const SWAP: StringName = &"swap"                # swapped
const MATCH: StringName = &"match"              # one wave's matched records and the Stones they crack
const CLEAR: StringName = &"clear"              # that wave's removal and what it scored (mana, skull damage)
const FALL: StringName = &"fall"                # fell: drops and refills
const CAST: StringName = &"cast"                # cooldown, cast, an enemy Ward or Riposte used, blocked, reflected
const PLACE: StringName = &"place"              # mark_placed on one board
const CONVERT: StringName = &"convert"          # converted
const REMOVE: StringName = &"remove"            # a Harvest or Shatter and what the Harvest scored
const RESET: StringName = &"reset"              # mark_changed (a count set by a skill)
const DAMAGE: StringName = &"damage"            # a Strike
const GUARD: StringName = &"guard"
const MEND: StringName = &"mend"
const MANA: StringName = &"mana"                # a gain or steal outside a match
const STATUS: StringName = &"status"            # a status a skill put on
const SURGE: StringName = &"surge"              # surge and passive
const EXTRA_TURN: StringName = &"extra_turn"
const TURN_END: StringName = &"turn_end"
const TICK: StringName = &"tick"                # end of run: statuses, cooldowns and marks count down, thaws
const BLAST: StringName = &"blast"              # fuse_blast, its damage, its removal
const RESHUFFLE: StringName = &"reshuffle"
const TURN: StringName = &"turn"                # turn_start
const DUEL_OVER: StringName = &"duel_over"
const PASS: StringName = &"pass"

var kind: StringName = &""
var events: Array[GameEvent] = []
var before: DisplayState = null
var after: DisplayState = null
## Seconds at speed 1.
var duration: float = 0.0
## The cascade wave, 0 outside one.
var wave: int = 0
## The board it happens on, -1 when none.
var board: int = -1
## The seat it is about: the first event's seat that is not -1.
var seat: int = -1
## MATCH and CLEAR: the longest line in the wave.
var size: int = 0
## CLEAR: the Stones the wave's MATCH beat cracked, which break back to their gems as it clears.
var cracked: Array[Vector2i] = []
## CLEAR: the wave's `matched` events (cells, colour, size), from its MATCH beat.
var records: Array[GameEvent] = []
## The cell a targeted cast was aimed at, on `board`: set on the CAST beat and on the PLACE,
## CONVERT and REMOVE beats of that cast. NO_ANCHOR otherwise.
var anchor: Vector2i = Vector2i(-1, -1)


## `cells` ordered by distance from `anchor` (nearest first, ties in their own order); as given
## when there is no anchor.
func from_anchor(cells: Array[Vector2i]) -> Array[Vector2i]:
	if anchor == NO_ANCHOR:
		return cells
	var out: Array[Vector2i] = []
	var far: int = 0
	for v: Vector2i in cells:
		far = maxi(far, absi(v.x - anchor.x) + absi(v.y - anchor.y))
	for d: int in range(far + 1):
		for v: Vector2i in cells:
			if absi(v.x - anchor.x) + absi(v.y - anchor.y) == d:
				out.append(v)
	return out


func has(type: StringName) -> bool:
	for e: GameEvent in events:
		if e.type == type:
			return true
	return false


func of_type(type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type == type:
			out.append(e)
	return out


## Every cell named by the `cell` or `cells` data of events of `type`, once each, in event order.
func cells_of(type: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e: GameEvent in events:
		if e.type != type:
			continue
		if e.data.has("cell"):
			var v: Vector2i = e.data["cell"]
			if not out.has(v):
				out.append(v)
		if e.data.has("cells"):
			var list: Array[Vector2i] = e.data["cells"]
			for v: Vector2i in list:
				if not out.has(v):
					out.append(v)
	return out


## The event the beat is named for: the cast for CAST, the surge for SURGE, else the first event.
func lead() -> GameEvent:
	var want: StringName = &""
	match kind:
		CAST:
			want = GameEvent.CAST
		SURGE:
			want = GameEvent.SURGE
	for e: GameEvent in events:
		if want == &"" or e.type == want:
			return e
	return events[0] if not events.is_empty() else null


## What `beat_started` carries: the lead event's data plus seat, board, wave, and for a cast
## whether it was blocked or reflected.
func signal_data() -> Dictionary:
	var d: Dictionary = {}
	var e: GameEvent = lead()
	if e != null:
		d = e.data.duplicate()
		d["cause"] = e.cause
	d["seat"] = seat
	d["board"] = board
	d["wave"] = wave
	if kind == CAST:
		d["blocked"] = has(GameEvent.BLOCKED)
		d["reflected"] = has(GameEvent.REFLECTED)
	var hits: Array[GameEvent] = of_type(GameEvent.DAMAGE)
	if not hits.is_empty():
		d["hurt"] = hits[0].seat
	return d
