extends RefCounted
## Beat lengths at speed 1, in seconds, and the fall plan the presenter draws. `duration_of` is what
## `beats.gd` writes into `Beat.duration`, and the presenter draws inside that span, so the two
## agree. Motion is stepped: one pixel-art step is `STEP` (two frames at 60 fps).

const Beat = preload("res://scripts/duel/anim/beat.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")

const STEP: float = 1.0 / 30.0

const FRAME: float = 1.0 / 60.0

const SWAP: float = 0.12
## A wave's flash before it pops: a half-bright step, then white; a line of 4 or more stays white longer.
const MATCH: float = 2.0 * STEP
const MATCH_BIG: float = 3.0 * STEP
## The still moment before wave 2 and later, so each wave reads on its own.
const WAVE_GAP: float = 0.05
## The pop: the hit-stop (`hit_stop`), then a white shape and the shards, then the cell is empty.
const CLEAR: float = 2.0 * STEP
const CLEAR_BIG: float = 2.0 * STEP
## Hit-stops: everything holds for this long at the moment of a pop or a blast.
const HIT_LINE_4: float = 2.0 * FRAME
const HIT_LINE_5: float = 3.0 * FRAME
const HIT_WAVE_2: float = 1.0 * FRAME
const HIT_WAVE_3: float = 2.0 * FRAME
const HIT_BLAST: float = 3.0 * FRAME
## Mana motes and flying skulls: flight time and the spacing between them.
const MOTE_FLIGHT: float = 0.24
const MOTE_GAP: float = 0.02
const FLYER_FLIGHT: float = 0.26
const FLYER_GAP: float = 0.02
## A Strike's slash: three growing steps and one fading step, then the hit.
const SLASH: float = 3.0 * STEP
## After the last beat, play waits this long at most for motes and shards still in the air.
const TAIL_MAX: float = 1.0
## Falls accelerate from rest: a drop of one cell takes about 0.077 s, of eight about 0.22 s.
const GRAVITY: float = 8000.0
## Gems leave the next-gem strip one after another, this far apart.
const SPAWN_GAP: float = 0.045
## The time a gem leaving the strip takes to fall its own height (16 px); the new next gem shows then.
const STRIP_CLEAR: float = 0.0632
## The landing squash.
const LAND: float = STEP
const CAST: float = 0.2
const PLACE_GAP: float = 0.04
## A Stone drops in two steps, squashes and throws dust, then settles: four steps.
const PLACE_POP: float = 4.0 * STEP
const CONVERT_GAP: float = 0.03
const CONVERT_FLIP: float = 0.125
## Harvest and Shatter: Stones shake, then everything crumbles.
const REMOVE_SHAKE: float = 0.05
const REMOVE: float = REMOVE_SHAKE + 2.0 * STEP
const RESET: float = 0.15
## Damage: Guard takes its share first, then HP after `GUARD_FIRST`.
const DAMAGE: float = 0.3
const GUARD_FIRST: float = 0.12
const GUARD: float = 0.2
const MEND: float = 0.2
const MANA: float = 0.15
## A status put on: a status on the other seat flies there in `STATUS_FLIGHT` and pops as it lands.
const STATUS: float = 0.3
const STATUS_FLIGHT: float = 0.24
## Banner beats: the caller shows its banner. A Surge bursts a ring out of the seat's frame; an Extra
## turn runs a white line round it in `EXTRA_SWEEP`, then holds the frame white for `EXTRA_HOLD`.
const SURGE: float = 0.25
const EXTRA_TURN: float = 0.3
const EXTRA_SWEEP: float = 0.2
const EXTRA_HOLD: float = 2.0 * STEP
## End of run: counts bump; a thaw or an expired Lock shakes for `THAW_SHAKE`, then breaks.
const TICK: float = 0.12
const THAW_SHAKE: float = 0.12
const THAW: float = 0.2
## Fuse blast: the five cells flash until `BLAST_POP`, then pop; the board shakes for six steps.
const BLAST: float = 0.24
const BLAST_POP: float = 0.06
const RESHUFFLE_OUT: float = 0.15
const RESHUFFLE_HOLD: float = 0.03
const RESHUFFLE: float = 0.33
const TURN: float = 0.1
const DUEL_OVER: float = 0.5
const PASS: float = 0.25


## One gem's way down in a `fell`: from `height` pixels above its home, starting at `start`.
class Drop:
	var cell: Vector2i = Vector2i.ZERO
	var height: int = 0
	var start: float = 0.0
	var land: float = 0.0
	var spawned: bool = false
	## For a spawned gem: 0 for the first to leave the strip in its column.
	var order: int = 0


## The hold at the start of a CLEAR or BLAST beat: the largest of a line of 4 or 5 and the wave's own.
static func hit_stop(beat: Beat) -> float:
	match beat.kind:
		Beat.CLEAR:
			var h: float = 0.0
			if beat.size >= 5:
				h = HIT_LINE_5
			elif beat.size == 4:
				h = HIT_LINE_4
			if beat.wave >= 3:
				h = maxf(h, HIT_WAVE_3)
			elif beat.wave == 2:
				h = maxf(h, HIT_WAVE_2)
			return h
		Beat.BLAST:
			return HIT_BLAST
	return 0.0


static func duration_of(beat: Beat) -> float:
	return motion_of(beat) + hit_stop(beat)


## The beat's length without its hit-stop: the time its motion is drawn over.
static func motion_of(beat: Beat) -> float:
	match beat.kind:
		Beat.SWAP:
			return SWAP
		Beat.MATCH:
			return (MATCH_BIG if beat.size >= 4 else MATCH) + (WAVE_GAP if beat.wave >= 2 else 0.0)
		Beat.CLEAR:
			return CLEAR_BIG if beat.size >= 4 else CLEAR
		Beat.FALL:
			var fell: Array[GameEvent] = beat.of_type(GameEvent.FELL)
			return fall_duration(drops(fell[0])) if not fell.is_empty() else 0.0
		Beat.CAST:
			return CAST
		Beat.PLACE:
			return maxi(beat.events.size() - 1, 0) * PLACE_GAP + PLACE_POP
		Beat.CONVERT:
			return maxi(beat.cells_of(GameEvent.CONVERTED).size() - 1, 0) * CONVERT_GAP + CONVERT_FLIP
		Beat.REMOVE:
			return REMOVE
		Beat.RESET:
			return RESET
		Beat.DAMAGE:
			return DAMAGE
		Beat.GUARD:
			return GUARD
		Beat.MEND:
			return MEND
		Beat.MANA:
			return MANA
		Beat.STATUS:
			return STATUS
		Beat.SURGE:
			return SURGE
		Beat.EXTRA_TURN:
			return EXTRA_TURN
		Beat.TICK:
			if beat.has(GameEvent.MARK_EXPIRED):
				return THAW
			return TICK if beat.has(GameEvent.MARK_TICK) else 0.0
		Beat.BLAST:
			return BLAST
		Beat.RESHUFFLE:
			return RESHUFFLE
		Beat.TURN:
			return TURN
		Beat.DUEL_OVER:
			return DUEL_OVER
		Beat.PASS:
			return PASS
	return 0.0


## Seconds to fall `px` pixels from rest.
static func fall_time(px: int) -> float:
	return sqrt(2.0 * float(px) / GRAVITY)


## How far above its home a drop still is at beat time `t`, in whole pixels.
static func height_at(d: Drop, t: float) -> int:
	if t <= d.start:
		return d.height
	var dt: float = t - d.start
	return maxi(0, roundi(float(d.height) - 0.5 * GRAVITY * dt * dt))


## The top of a cell's gem and of the next-gem strip's gem, in board-view pixels.
static func gem_top(row: int) -> int:
	return BoardView.FRAME_Y + BoardView.FRAME_X + row * BoardView.CELL + int(BoardView.GEM_PLAIN.y)


static func strip_top() -> int:
	return BoardView.FRAME_X


## Every drop in a `fell`: moved gems start together; spawned gems leave the strip in their column
## lowest-landing first (N4: the shown gem is drawn first and lands lowest), `SPAWN_GAP` apart.
static func drops(fell: GameEvent) -> Array[Drop]:
	var out: Array[Drop] = []
	var moves: Array = fell.data.get("moves", [])
	for m: Variant in moves:
		var pair: Array = m
		var from: Vector2i = pair[0]
		var to: Vector2i = pair[1]
		var d: Drop = Drop.new()
		d.cell = to
		d.height = (to.y - from.y) * BoardView.CELL
		d.land = fall_time(d.height)
		out.append(d)
	var spawned: Array = fell.data.get("spawned", [])
	var by_col: Dictionary = {}
	for s: Variant in spawned:
		var pair: Array = s
		var v: Vector2i = pair[0]
		var list: Array[Vector2i] = []
		if by_col.has(v.x):
			list = by_col[v.x]
		list.append(v)
		by_col[v.x] = list
	for s: Variant in spawned:
		var pair: Array = s
		var v: Vector2i = pair[0]
		var list: Array[Vector2i] = by_col[v.x]
		var d: Drop = Drop.new()
		d.cell = v
		d.spawned = true
		d.order = 0
		for other: Vector2i in list:
			if other.y > v.y:
				d.order += 1
		d.height = gem_top(v.y) - strip_top()
		d.start = d.order * SPAWN_GAP
		d.land = d.start + fall_time(d.height)
		out.append(d)
	return out


static func fall_duration(list: Array[Drop]) -> float:
	var end: float = 0.0
	for d: Drop in list:
		end = maxf(end, d.land)
	return end + LAND if not list.is_empty() else 0.0
