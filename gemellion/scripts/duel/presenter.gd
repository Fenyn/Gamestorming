extends Node
## Turns referee updates into motion on the two board views. It keeps its own copy of what is on
## screen (`display`, a `DisplayState`) and advances it one event at a time; it never reads the
## engine. Its inputs are a `SeatView` (`reset`) and each update from `take_updates` (`play`).
##
## Use:
##   presenter.bind_boards([left_view, right_view])     # board index order
##   presenter.bind_overlay(fx_overlay)                 # optional: motes and flying skulls
##   presenter.on_hp = func(seat, hp, guard): ...       # and on_mana, on_float, on_seat
##   presenter.reset(referee.view_for(seat))            # after draining the setup events
##   referee.submit(seat, command)
##   await presenter.play(referee.take_updates(seat), referee.view_for(seat))
##
## Each update becomes beats (`beats.gd`); each beat draws for `Beat.duration / speed` seconds,
## stepping on frames. A beat may open with a hit-stop: everything, the clock included, holds for a
## few frames. Effects that outlive a beat (shards, motes, flying skulls) run on the presenter's own
## clock, and `play` waits for them after the last beat (`Timing.TAIL_MAX` at most). `skip()` jumps
## to the end of the update at once and clears every effect on that frame.
##
## The seat panels belong to the caller, so seat changes go out through callables:
## - `on_mana(seat: int, colour: int, total: int)`: a mana bar steps to `total` (gem id colour).
## - `on_hp(seat: int, hp: int, guard: int)`: HP and Guard step to these.
## - `on_float(seat: int, text: String, kind: StringName)`: a number to float up from the seat's
##   bar: `-3` with kind `damage` (HP lost), `guard` (Guard lost), `+8` with `guard_up`, `+5` with `heal`.
## - `on_seat(seat: int, data: SeatData)`: the seat's whole copy after a beat that changed it
##   (statuses, cooldowns), and for both seats when an update ends.
## Optional, for the effects that fly to a seat (all three, and `bind_overlay`, are needed for them;
## without them mana and damage land at the cells, as before):
## - `anchor_for(seat: int, what: StringName, colour: int) -> Vector2`: a point in screen pixels:
##   `mana` (that colour's row, where its fill ends), `hp`, `guard`, `portrait`.
## - `on_mana_gain(seat: int, colour: int, total: int, gained: int)`: mana arriving; called instead of
##   `on_mana` for a gain that flies. Without it `on_mana` is called at the arrival.
## - `on_hit(seat: int, hp: int, guard: int, hp_lost: int, guard_lost: int)`: a hit landing; called
##   instead of `on_hp` for damage. Guard's share and HP's share come as two calls.
## - `on_status(seat: int, key: StringName, count: int)`: a mark arriving on a seat, for the caller to
##   pop it: &"guard" when Guard rises (`count` the new Guard), &"ward", &"riposte", &"daze" or &"hex"
##   when a skill puts that status on (`count` its turns). A status one seat puts on the other flies
##   from the caster's portrait to the target's first (with the overlay and `anchor_for`) and arrives
##   when it lands.
## `beat_started(kind, data)` fires as each beat starts (kinds are the `Beat` constants); the caller
## shows its own banner for `surge`, `extra_turn`, `turn` and `duel_over`. A beat with damage names
## the hurt seat in `data.hurt`.

signal beat_started(kind: StringName, data: Dictionary)
signal beat_finished(kind: StringName)
## `play` has returned: the boards and the callables show the final state.
signal finished

const Beat = preload("res://scripts/duel/anim/beat.gd")
const Beats = preload("res://scripts/duel/anim/beats.gd")
const DisplayState = preload("res://scripts/duel/anim/display_state.gd")
const Timing = preload("res://scripts/duel/anim/timing.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const BoardFx = preload("res://scripts/duel/fx/board_fx.gd")
const FxOverlay = preload("res://scripts/duel/fx/fx_overlay.gd")
const FxPalette = preload("res://scripts/duel/fx/fx_palette.gd")
const Pal = preload("res://scripts/ui/pal.gd")

## Float kinds for `on_float`.
const FLOAT_DAMAGE: StringName = &"damage"
const FLOAT_GUARD: StringName = &"guard"
const FLOAT_GUARD_UP: StringName = &"guard_up"
const FLOAT_HEAL: StringName = &"heal"
## `anchor_for` targets.
const AT_MANA: StringName = &"mana"
const AT_HP: StringName = &"hp"
const AT_GUARD: StringName = &"guard"
const AT_PORTRAIT: StringName = &"portrait"
## `on_status` keys.
const STATUS_GUARD: StringName = &"guard"
## The icon a status flies as, from one seat's portrait to the other's.
const STATUS_ICONS: Dictionary = {
	&"daze": preload("res://assets/icons/ui/daze.png"),
	&"hex": preload("res://assets/marks/hex.png"),
	&"riposte": preload("res://assets/icons/skills/riposte.png"),
	&"ward": preload("res://assets/icons/ui/ward.png"),
}

## Motes: one per gem of a colour up to this many (more gems share them), and at most this many in
## one wave, all colours together.
const MOTES_PER_GROUP: int = 6
const MOTES_PER_WAVE: int = 16
const FLYERS_PER_HIT: int = 8
## Shards per popped gem: a line of 3 in wave 1 throws `SHARDS`, a line of 4 `SHARDS_4`, a line of 5
## `SHARDS_5`; each wave past the first adds one, up to `SHARDS_WAVE_MAX` more.
const SHARDS: int = 5
const SHARDS_4: int = 7
const SHARDS_5: int = 9
const SHARDS_WAVE_MAX: int = 3
const SHARD_GRAVITY: float = 320.0
## A shard lives this long plus up to `SHARD_LIFE_SPREAD` more.
const SHARD_LIFE: float = 0.26
const SHARD_LIFE_SPREAD: float = 0.16
## The Surge burst after its white step, one row per step: [grow px, colour, width].
const SURGE_BURST: Array[Array] = [[3, Pal.BRIGHT, 2], [6, Pal.BRIGHT, 2], [9, Pal.RULE_LIT, 1], [12, Pal.RULE, 1]]
## A fall this long (pixels) throws a dust pixel on landing.
const LONG_FALL: int = 72
const SKULL_TEX: Texture2D = preload("res://assets/gems/skull.png")

## Playback rate: 2 plays twice as fast. 0 or less plays nothing and jumps to the end.
var speed: float = 1.0
## False: `play` jumps to the end with no beats drawn, no `beat_started` and no effect at all.
var animate: bool = true:
	set(v):
		animate = v
		_apply_idle()
## Board shake scale; 0 turns shaking off.
var shake_scale: float = 1.0
## Above 0, each frame advances this many seconds instead of the frame's real time (captures).
var fixed_step: float = 0.0
var on_mana: Callable = Callable()
var on_hp: Callable = Callable()
var on_float: Callable = Callable()
var on_seat: Callable = Callable()
var anchor_for: Callable = Callable()
var on_mana_gain: Callable = Callable()
var on_hit: Callable = Callable()
var on_status: Callable = Callable()

## What is on screen after the last `reset` or `play`.
var display: DisplayState = null
## Field name -> how many times `play` copied it from `view_after` because no event carried it
## (`DisplayState.resync_from`).
var resyncs: Dictionary = {}
## The beats of the last `play`, for inspection.
var last_beats: Array[Beat] = []
## The most particles alive on one board at once in the last `play`.
var peak_particles: int = 0

var _views: Array[BoardView] = []
var _fx: Array[BoardFx] = []
var _overlay: FxOverlay = null
var _playing: bool = false
var _skip: bool = false
## Counts `reset` calls. A play started before a reset no longer writes to the boards or `display`.
var _epoch: int = 0
## Seconds of play since the update started, frozen during hit-stops.
var _clock: float = 0.0
## How far the last beat's final frame ran past its end.
var _carry: float = 0.0
## Calls due at a clock time: [time, order, Callable].
var _late: Array[Array] = []
var _order: int = 0
## Per board: the wave counter shown (0 for none) and when it last changed.
var _counter: Array[int] = [0, 0]
var _counter_at: Array[float] = [0.0, 0.0]
## The board and wave whose match set off this update's Surge, or (-1, -1).
var _surge_at: Vector2i = Vector2i(-1, -1)
## Motes spawned in the wave being cleared.
var _wave_motes: int = 0
## The seat that cast the skill whose beats are playing, -1 outside a cast.
var _caster: int = -1
var _rules: GameRules = null


## The board views by board index (seat 0's board first). Either may be null.
func bind_boards(views: Array[BoardView]) -> void:
	_views = views.duplicate()
	_fx = []
	for view: BoardView in _views:
		var fx: BoardFx = BoardFx.new()
		_fx.append(fx)
		if view != null:
			view.painter = fx.draw
	_apply_idle()


## The screen-wide layer for motes, flying skulls and slashes. Null turns them off.
func bind_overlay(overlay: FxOverlay) -> void:
	_overlay = overlay


## Shows `view` at once with no animation, and makes it the display copy. An update still playing
## stops at its next frame and changes nothing more; every effect goes.
func reset(view: SeatView) -> void:
	_epoch += 1
	if _playing:
		skip()
	_clear_effects()
	display = DisplayState.from_view(view)
	_show(display)
	_set_turn_looks(view.active, view.over)


## The beats `play` would draw for `update` from the current display copy. Changes nothing.
func beats_for(update: Array[GameEvent]) -> Array[Beat]:
	return Beats.build(display, update)


## Plays `update` on the boards and returns when it has finished or was skipped. With `view_after`
## (the view the referee gives after this update) the fields no event carries are copied from it.
## A call while another update plays skips that one first, so updates always land in order.
func play(update: Array[GameEvent], view_after: SeatView = null) -> void:
	if display == null:
		push_error("presenter.play: call reset(view) first")
		return
	while _playing:
		skip()
		await finished
	_playing = true
	_skip = false
	var epoch: int = _epoch
	var final: DisplayState = null
	peak_particles = 0
	if animate and speed > 0.0 and is_inside_tree():
		var beats: Array[Beat] = Beats.build(display, update)
		last_beats = beats
		final = beats[beats.size() - 1].after if not beats.is_empty() else display.clone()
		_clock = 0.0
		_carry = 0.0
		_caster = -1
		_late.clear()
		_surge_at = _find_surge(beats)
		for beat: Beat in beats:
			if _skip:
				break
			if beat.kind == Beat.TURN_END or beat.kind == Beat.EXTRA_TURN or beat.kind == Beat.DUEL_OVER:
				await _settle(epoch, false)
			await _play_beat(beat, epoch)
		if epoch == _epoch:
			await _settle(epoch, true)
	else:
		last_beats = []
		final = display.clone()
		for e: GameEvent in update:
			final.apply(e)
	if epoch == _epoch:
		for fx: BoardFx in _fx:
			peak_particles = maxi(peak_particles, fx.peak)
		_clear_effects()
		if view_after != null:
			for field: String in final.resync_from(view_after):
				resyncs[field] = int(resyncs.get(field, 0)) + 1
		display = final
		_show(final)
		_set_turn_looks(final.active, final.over)
	_playing = false
	finished.emit()


## Jumps the update that is playing to its end at once.
func skip() -> void:
	if _playing:
		_skip = true


func is_playing() -> bool:
	return _playing


## True when no particle, mote, flyer or shape is left on any board or the overlay.
func effects_idle() -> bool:
	for fx: BoardFx in _fx:
		if not fx.is_idle():
			return false
	return _overlay == null or _overlay.is_idle()


# --- one beat ------------------------------------------------------------------------------------

func _play_beat(beat: Beat, epoch: int) -> void:
	beat_started.emit(beat.kind, beat.signal_data())
	if beat.kind != Beat.MATCH and beat.kind != Beat.CLEAR and beat.kind != Beat.FALL:
		_counter = [0, 0]
	if beat.board >= 0 and beat.kind != Beat.TURN:
		_wake(beat.board)
	if beat.kind == Beat.CAST:
		_caster = beat.lead().seat
	elif beat.kind == Beat.TURN_END:
		_caster = -1
	var hit: float = Timing.hit_stop(beat)
	var clock0: float = _clock
	var cues: Array[Array] = _cues(beat, clock0)
	var next: int = 0
	# The time the last beat's final frame ran past its end counts toward this one, so an update lasts
	# its planned time and not a frame more per beat; at most half the beat, so every beat with a length
	# still gets a frame even after one long frame (a computer thinking at a high speed).
	var t: float = minf(_carry, beat.duration * 0.5)
	while t < beat.duration and not _skip:
		var m: float = maxf(t - hit, 0.0)
		_clock = clock0 + m
		next = _fire(cues, next, m)
		_fire_late()
		_begin_frame()
		_draw_beat(beat, m, t < hit, t)
		_end_frame()
		await get_tree().process_frame
		t += _frame_step()
	_carry = maxf(t - beat.duration, 0.0)
	if epoch != _epoch:
		return
	if not _skip:
		_fire(cues, next, INF)
		_clock = clock0 + maxf(beat.duration - hit, 0.0)
		_fire_late()
	_end_beat(beat)
	beat_finished.emit(beat.kind)


## The clock runs on, with no beat, until every call due later has been made and every mote and
## flyer has landed; with `shards` also until every particle is gone. Before the turn ends, an Extra
## turn or the end of the duel, so what the action did lands first; and after the last beat.
func _settle(epoch: int, shards: bool) -> void:
	var waited: float = 0.0
	while not _skip and epoch == _epoch and waited < Timing.TAIL_MAX:
		_fire_late()
		if _late.is_empty() and (_overlay == null or _overlay.live() == 0) and (not shards or _all_fx_done()):
			break
		_begin_frame()
		_end_frame()
		await get_tree().process_frame
		var step: float = _frame_step()
		_clock += step
		waited += step
		_carry = 0.0


func _frame_step() -> float:
	return (fixed_step if fixed_step > 0.0 else get_process_delta_time()) * speed


func _fire(cues: Array[Array], from: int, t: float) -> int:
	var i: int = from
	while i < cues.size():
		var at: float = cues[i][0]
		if at > t:
			break
		var call: Callable = cues[i][2]
		call.call()
		i += 1
	return i


## Calls the late cues due by the clock, in time order.
func _fire_late() -> void:
	while not _late.is_empty():
		var first: int = 0
		for i: int in range(1, _late.size()):
			var a: Array = _late[i]
			var b: Array = _late[first]
			if float(a[0]) < float(b[0]) or (float(a[0]) == float(b[0]) and int(a[1]) < int(b[1])):
				first = i
		var due: Array = _late[first]
		if float(due[0]) > _clock:
			return
		_late.remove_at(first)
		var call: Callable = due[2]
		call.call()


func _later(at: float, call: Callable) -> void:
	_late.append([at, _order, call])
	_order += 1


func _begin_frame() -> void:
	for fx: BoardFx in _fx:
		fx.begin_frame(_clock)
	if _overlay != null:
		_overlay.begin_frame(_clock)


func _end_frame() -> void:
	_draw_counters()
	for view: BoardView in _views:
		if view != null:
			view.refresh_fx()


func _all_fx_done() -> bool:
	for fx: BoardFx in _fx:
		if fx.live() > 0:
			return false
	return _overlay == null or _overlay.live() == 0


func _clear_effects() -> void:
	_late.clear()
	_counter = [0, 0]
	_clock = 0.0
	for fx: BoardFx in _fx:
		fx.clear()
	if _overlay != null:
		_overlay.clear()
	for view: BoardView in _views:
		if view != null:
			view.clear_fx()


func _end_beat(beat: Beat) -> void:
	for b: int in range(_views.size()):
		var view: BoardView = _views[b]
		if view == null:
			continue
		view.clear_fx()
		_set_board(view, beat.after.boards[b])
	for s: int in range(beat.after.seats.size()):
		if beat.before.seats[s].to_dict() != beat.after.seats[s].to_dict():
			_call(on_seat, [s, beat.after.seats[s].clone()])


func _show(state: DisplayState) -> void:
	for b: int in range(_views.size()):
		var view: BoardView = _views[b]
		if view == null:
			continue
		view.clear_fx()
		_set_board(view, state.boards[b])
	for s: int in range(state.seats.size()):
		var d: SeatData = state.seats[s]
		_call(on_hp, [s, d.hp, d.guard])
		for colour: int in Gem.MANA_COLOURS:
			_call(on_mana, [s, colour, d.mana_of(colour)])
		_call(on_seat, [s, d.clone()])


func _call(c: Callable, args: Array) -> void:
	if c.is_valid():
		c.callv(args)


func _set_board(view: BoardView, b: BoardData) -> void:
	if view.data != b:
		view.set_board(b)


func _view(b: int) -> BoardView:
	if b < 0 or b >= _views.size():
		return null
	return _views[b]


func _fx_of(b: int) -> BoardFx:
	if b < 0 or b >= _fx.size():
		return null
	return _fx[b]


## Every view shows `state`'s board, with no effect.
func _show_boards(state: DisplayState) -> void:
	for b: int in range(_views.size()):
		var view: BoardView = _views[b]
		if view == null:
			continue
		view.clear_fx()
		_set_board(view, state.boards[b])


func _shake(view: BoardView, px: Vector2i) -> void:
	view.set_shake(Vector2i((Vector2(px) * shake_scale).round()))


func _apply_idle() -> void:
	for view: BoardView in _views:
		if view != null:
			view.idle_motion = animate


## The seat to move gets the lit frame, the other a dimmed board; none when the duel is over, there
## is no seat, or animation is off.
func _set_turn_looks(active: int, over: bool) -> void:
	for b: int in range(_views.size()):
		var view: BoardView = _views[b]
		if view == null:
			continue
		if over or active < 0 or not animate:
			view.turn_look = BoardView.LOOK_NONE
		else:
			view.turn_look = BoardView.LOOK_ACTIVE if b == active else BoardView.LOOK_WAITING


## A waiting board that a beat changes (a cast aimed at it, its cascade) loses its dim until the turn
## changes, so its effects read.
func _wake(board: int) -> void:
	var view: BoardView = _view(board)
	if view != null and view.turn_look == BoardView.LOOK_WAITING:
		view.turn_look = BoardView.LOOK_NONE


static func _step_of(t: float, step: float) -> int:
	return int(floor(t / step))


## True when mana and damage can fly to the seats.
func _can_fly() -> bool:
	return _overlay != null and anchor_for.is_valid()


## A deterministic share in 0..1 from the turn, a key and an index.
func _rnd(beat: Beat, key: int, index: int) -> float:
	return float(SeedMix.derive(SeedMix.derive(beat.before.turn, key), index)) / 4294967296.0


## A cell's gem centre in this board view's pixels.
func _gem_centre(view: BoardView, v: Vector2i) -> Vector2:
	return Vector2(view.gem_origin(v)) + Vector2(8, 8)


## A board-view point in the overlay's pixels.
func _to_overlay(view: BoardView, p: Vector2) -> Vector2:
	return _overlay.local_of(view.get_global_transform() * p)


func _anchor(seat: int, what: StringName, colour: int) -> Vector2:
	var p: Vector2 = anchor_for.call(seat, what, colour)
	return _overlay.local_of(p)


## The board and wave of the match that set off this update's Surge: the first wave, of the cascades
## before the surge beat that scored for the acting seat, with a line as long as the Surge line or as
## many waves as the Surge needs.
func _find_surge(beats: Array[Beat]) -> Vector2i:
	var surge: int = -1
	for i: int in range(beats.size()):
		if beats[i].kind == Beat.SURGE:
			surge = i
			break
	if surge < 0:
		return Vector2i(-1, -1)
	if _rules == null:
		_rules = GameRules.load_default()
	for i: int in range(surge):
		var b: Beat = beats[i]
		if b.kind != Beat.MATCH or b.events.is_empty() or b.events[0].seat < 0:
			continue
		if b.size >= _rules.surge_line or b.wave >= _rules.surge_waves:
			return Vector2i(b.board, b.wave)
	return Vector2i(-1, -1)


# --- cues: what happens at a moment in a beat ----------------------------------------------------

## [motion time, order, Callable] for the beat, sorted by time then order. `clock0` is the clock at the
## beat's start, so an emission is born at its exact time whatever the frame.
func _cues(beat: Beat, clock0: float) -> Array[Array]:
	var out: Array[Array] = []
	var fly: bool = _can_fly() and animate
	match beat.kind:
		Beat.MATCH:
			if beat.wave >= 2:
				out.append([Timing.WAVE_GAP, 0, _set_counter.bind(beat.board, beat.wave)])
		Beat.CLEAR:
			out.append([0.0, 0, _pop_clear.bind(beat, clock0, fly)])
		Beat.REMOVE:
			out.append([Timing.REMOVE_SHAKE, 0, _crumble.bind(beat, clock0 + Timing.REMOVE_SHAKE, fly)])
		Beat.DAMAGE:
			var at: float = Timing.SLASH if fly else 0.0
			for e: GameEvent in beat.of_type(GameEvent.DAMAGE):
				for c: Array in _hit_calls(e):
					out.append([at + float(c[0]), 0, c[1]])
		Beat.BLAST:
			out.append([0.0, 0, _blast.bind(beat, clock0)])
			for e: GameEvent in beat.of_type(GameEvent.DAMAGE):
				for c: Array in _hit_calls(e):
					out.append([float(c[0]), 0, c[1]])
		Beat.MANA:
			for e: GameEvent in beat.of_type(GameEvent.MANA):
				var amount: int = int(e.data["amount"])
				if amount > 0:
					out.append([0.0, 0, _gain.bind(e.seat, int(e.data["colour"]), int(e.data["total"]), amount)])
				else:
					out.append([0.0, 0, _call.bind(on_mana, [e.seat, int(e.data["colour"]), int(e.data["total"])])])
		Beat.CAST:
			for e: GameEvent in beat.of_type(GameEvent.CAST):
				var paid: PackedInt32Array = e.data.get("paid", PackedInt32Array())
				for i: int in range(paid.size()):
					if paid[i] > 0:
						var colour: int = Gem.from_mana_index(i)
						out.append([0.0, 0, _call.bind(on_mana, [e.seat, colour, beat.after.seats[e.seat].mana_of(colour)])])
		Beat.GUARD:
			for e: GameEvent in beat.of_type(GameEvent.GUARD):
				var was: int = beat.before.seats[e.seat].guard
				var total: int = int(e.data["total"])
				out.append([0.0, 0, _call.bind(on_hp, [e.seat, beat.after.seats[e.seat].hp, total])])
				if total > was:
					out.append([0.0, 0, _call.bind(on_status, [e.seat, STATUS_GUARD, total])])
					out.append([0.0, 0, _call.bind(on_float, [e.seat, "+%d" % (total - was), FLOAT_GUARD_UP])])
		Beat.STATUS:
			for e: GameEvent in beat.of_type(GameEvent.STATUS):
				if bool(e.data.get("on", false)):
					_status_cues(e, clock0, fly, out)
		Beat.MEND:
			for e: GameEvent in beat.of_type(GameEvent.MEND):
				out.append([0.0, 0, _call.bind(on_hp, [e.seat, int(e.data["total"]), beat.after.seats[e.seat].guard])])
				if int(e.data["amount"]) > 0:
					out.append([0.0, 0, _call.bind(on_float, [e.seat, "+%d" % int(e.data["amount"]), FLOAT_HEAL])])
		Beat.PLACE:
			_place_cues(beat, clock0, out)
		Beat.CONVERT:
			_convert_cues(beat, clock0, out)
		Beat.TICK:
			for v: Vector2i in beat.cells_of(GameEvent.MARK_EXPIRED):
				out.append([Timing.THAW_SHAKE, 0, _debris.bind(beat, v, 6, clock0 + Timing.THAW_SHAKE)])
		Beat.FALL:
			_fall_cues(beat, clock0, out)
		Beat.TURN:
			out.append([0.0, 0, _set_turn_looks.bind(beat.seat, false)])
		Beat.DUEL_OVER:
			out.append([0.0, 0, _set_turn_looks.bind(-1, true)])
	for i: int in range(out.size()):
		out[i][1] = i
	out.sort_custom(func(x: Array, y: Array) -> bool:
		return float(x[0]) < float(y[0]) or (float(x[0]) == float(y[0]) and int(x[1]) < int(y[1])))
	return out


## [offset, Callable] for one damage event: E3, Guard takes its share first and shows it, then HP drops
## `GUARD_FIRST` later.
func _hit_calls(e: GameEvent) -> Array[Array]:
	var out: Array[Array] = []
	var amount: int = int(e.data["amount"])
	var absorbed: int = int(e.data["absorbed"])
	var hp: int = int(e.data["hp"])
	var guard: int = int(e.data["guard"])
	var rest: int = amount - absorbed
	var hp_at: float = 0.0
	if absorbed > 0:
		out.append([0.0, _hit.bind(e.seat, hp + rest, guard, 0, absorbed)])
		out.append([0.0, _call.bind(on_float, [e.seat, "-%d" % absorbed, FLOAT_GUARD])])
		hp_at = Timing.GUARD_FIRST
	if rest > 0:
		out.append([hp_at, _hit.bind(e.seat, hp, guard, rest, 0)])
		out.append([hp_at, _call.bind(on_float, [e.seat, "-%d" % rest, FLOAT_DAMAGE])])
	return out


## A status a skill puts on: on the caster's own seat (or with nothing to fly) it pops at once; on the
## other seat its icon flies from the caster's portrait to the target's and pops as it lands.
func _status_cues(e: GameEvent, clock0: float, fly: bool, out: Array[Array]) -> void:
	var key: StringName = StringName(str(e.data.get("name", "")))
	var arrive: Callable = _call.bind(on_status, [e.seat, key, int(e.data.get("turns", 0))])
	if not fly or _caster < 0 or _caster == e.seat or not STATUS_ICONS.has(key):
		out.append([0.0, 0, arrive])
		return
	var tex: Texture2D = STATUS_ICONS[key]
	out.append([0.0, 0, _send_status.bind(tex, _caster, e.seat, clock0, arrive)])


func _send_status(tex: Texture2D, from_seat: int, to_seat: int, born: float, arrive: Callable) -> void:
	_overlay.add_flyer(tex, _anchor(from_seat, AT_PORTRAIT, 0), _anchor(to_seat, AT_PORTRAIT, 0), born, Timing.STATUS_FLIGHT, true)
	_later(born + Timing.STATUS_FLIGHT, arrive)


func _hit(seat: int, hp: int, guard: int, hp_lost: int, guard_lost: int) -> void:
	if on_hit.is_valid():
		on_hit.call(seat, hp, guard, hp_lost, guard_lost)
	else:
		_call(on_hp, [seat, hp, guard])


func _gain(seat: int, colour: int, total: int, gained: int) -> void:
	if on_mana_gain.is_valid():
		on_mana_gain.call(seat, colour, total, gained)
	else:
		_call(on_mana, [seat, colour, total])


func _set_counter(board: int, wave: int) -> void:
	if board < 0 or board > 1:
		return
	_counter[board] = wave
	_counter_at[board] = _clock


# --- emissions -----------------------------------------------------------------------------------

## The pop of a wave: shards from each cleared gem, debris from each cracked Stone, and what it scored:
## motes to the gainer's rows and skulls to the hurt seat's portrait when they can fly, else the
## callables at once.
func _pop_clear(beat: Beat, born: float, fly: bool) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	var board: BoardData = beat.before.boards[maxi(beat.board, 0)]
	var skulls: Array[Vector2i] = []
	var hits: Array[GameEvent] = beat.of_type(GameEvent.DAMAGE)
	if fly and not hits.is_empty():
		for r: GameEvent in beat.records:
			if int(r.data["colour"]) == Gem.SKULL:
				var cells: Array[Vector2i] = r.data["cells"]
				skulls.append_array(cells)
	var power: int = _power(beat)
	if view != null and fx != null:
		for v: Vector2i in beat.cells_of(GameEvent.REMOVED):
			if skulls.has(v):
				continue
			_shards(beat, fx, view, v, FxPalette.gem_tones(board.at(v).gem), _shard_count(beat), power, born)
		for v: Vector2i in beat.cracked:
			_debris(beat, v, 5, born)
	_wave_motes = 0
	for e: GameEvent in beat.events:
		if e.type == GameEvent.MANA:
			if fly and view != null:
				_send_motes(beat, view, e, _cells_of_colour(beat, int(e.data["colour"])), born)
			else:
				_call(on_mana, [e.seat, int(e.data["colour"]), int(e.data["total"])])
		elif e.type == GameEvent.DAMAGE:
			if fly and view != null and not skulls.is_empty():
				_send_skulls(view, e, skulls, born)
			else:
				for c: Array in _hit_calls(e):
					_later(born + float(c[0]), c[1])


## Harvest and Shatter: the cells crumble into shards (Shatter in dull tones, Stones as debris); a
## Harvest's mana flies to the caster and its skulls to the enemy.
func _crumble(beat: Beat, born: float, fly: bool) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null or fx == null:
		return
	var board: BoardData = beat.before.boards[beat.board]
	var removed: Array[Vector2i] = beat.cells_of(GameEvent.REMOVED)
	var harvest: bool = false
	for e: GameEvent in beat.of_type(GameEvent.REMOVED):
		if StringName(str(e.data.get("reason", ""))) == GameEvent.REMOVED_HARVEST:
			harvest = true
	var skulls: Array[Vector2i] = []
	var hits: Array[GameEvent] = beat.of_type(GameEvent.DAMAGE)
	for v: Vector2i in removed:
		var cell: Cell = board.at(v)
		if cell.mark == Mark.STONE:
			_debris(beat, v, 6, born)
			continue
		if fly and harvest and cell.gem == Gem.SKULL and not hits.is_empty():
			skulls.append(v)
			continue
		var tones: Array[Color] = FxPalette.gem_tones(cell.gem) if harvest else FxPalette.dull_tones(cell.gem)
		_shards(beat, fx, view, v, tones, SHARDS, 1, born, harvest)
	_wave_motes = 0
	for e: GameEvent in beat.events:
		if e.type == GameEvent.MANA:
			var colour: int = int(e.data["colour"])
			var cells: Array[Vector2i] = []
			for v: Vector2i in removed:
				if board.at(v).gem == colour and board.at(v).mark != Mark.STONE:
					cells.append(v)
			if fly:
				_send_motes(beat, view, e, cells, born)
			else:
				_later(born, _call.bind(on_mana, [e.seat, colour, int(e.data["total"])]))
		elif e.type == GameEvent.DAMAGE:
			if fly and not skulls.is_empty():
				_send_skulls(view, e, skulls, born)
			else:
				for c: Array in _hit_calls(e):
					_later(born + float(c[0]), c[1])


## A Fuse blast: shards from the cells it empties and debris from the Fuse's own cell.
func _blast(beat: Beat, born: float) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null or fx == null:
		return
	var board: BoardData = beat.before.boards[beat.board]
	var centre: Vector2i = Vector2i(-1, -1)
	var blasts: Array[GameEvent] = beat.of_type(GameEvent.FUSE_BLAST)
	if not blasts.is_empty():
		centre = blasts[0].data["cell"]
	for v: Vector2i in beat.cells_of(GameEvent.REMOVED):
		var cell: Cell = board.at(v)
		if v == centre or cell.mark == Mark.STONE:
			_debris(beat, v, 8, born)
		else:
			_shards(beat, fx, view, v, FxPalette.gem_tones(cell.gem), SHARDS_4, 2, born)


func _place_cues(beat: Beat, clock0: float, out: Array[Array]) -> void:
	var cells: Array[Vector2i] = beat.from_anchor(beat.cells_of(GameEvent.MARK_PLACED))
	var board: BoardData = beat.after.boards[maxi(beat.board, 0)]
	for k: int in range(cells.size()):
		if board.at(cells[k]).mark != Mark.STONE:
			continue
		var land: float = k * Timing.PLACE_GAP + 2.0 * Timing.STEP
		out.append([land, 0, _dust.bind(beat, cells[k], 3, clock0 + land)])


func _convert_cues(beat: Beat, clock0: float, out: Array[Array]) -> void:
	var cells: Array[Vector2i] = beat.from_anchor(beat.cells_of(GameEvent.CONVERTED))
	var flip: float = Timing.CONVERT_FLIP / 5.0
	var board: BoardData = beat.after.boards[maxi(beat.board, 0)]
	for k: int in range(cells.size()):
		var at: float = k * Timing.CONVERT_GAP + 2.0 * flip
		var tones: Array[Color] = FxPalette.gem_tones(board.at(cells[k]).gem)
		out.append([at, 0, _sparkle.bind(beat, cells[k], tones, clock0 + at)])


func _fall_cues(beat: Beat, clock0: float, out: Array[Array]) -> void:
	var fell: Array[GameEvent] = beat.of_type(GameEvent.FELL)
	if fell.is_empty():
		return
	for d: Timing.Drop in Timing.drops(fell[0]):
		if d.height >= LONG_FALL:
			out.append([d.land, 0, _dust.bind(beat, d.cell, 1, clock0 + d.land)])


## How hard a wave pops: 1 for a line of 3 in wave 1, up to 3 for a line of 5 or a deep wave.
func _power(beat: Beat) -> int:
	var p: int = 1
	if beat.size >= 5:
		p = 3
	elif beat.size == 4:
		p = 2
	if beat.wave >= 3:
		p = maxi(p, 3)
	elif beat.wave == 2:
		p = maxi(p, 2)
	return p


func _shard_count(beat: Beat) -> int:
	var n: int = SHARDS
	if beat.size >= 5:
		n = SHARDS_5
	elif beat.size == 4:
		n = SHARDS_4
	return n + mini(maxi(beat.wave - 1, 0), SHARDS_WAVE_MAX)


## `count` shards from a cell's gem, outward and a little up, falling: 2 px in `tones`' middle tone,
## fading to the darkest. With `spark` each is a spark (`BoardFx.emit`) led by the lightest tone; without,
## a dull crumb.
func _shards(beat: Beat, fx: BoardFx, view: BoardView, v: Vector2i, tones: Array[Color], count: int, power: int, born: float, spark: bool = true) -> void:
	var c: Vector2 = _gem_centre(view, v)
	var key: int = beat.board * 4096 + v.y * 64 + v.x
	var fade: Color = tones[tones.size() - 1]
	var body: Color = tones[mini(1, tones.size() - 1)] if spark else tones[0]
	var lead: Color = tones[0] if spark else BoardFx.NO_LEAD
	for k: int in range(count):
		var r1: float = _rnd(beat, key, k * 4)
		var r2: float = _rnd(beat, key, k * 4 + 1)
		var r3: float = _rnd(beat, key, k * 4 + 2)
		var ang: float = TAU * (float(k) + r1 * 0.7) / float(count)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var spd: float = (40.0 + 45.0 * r2) * (0.8 + 0.25 * float(power))
		var side: int = 2 if spark or k % 2 == 0 else 1
		fx.emit(born, c + dir * 4.0, dir * spd + Vector2(0, -40.0), SHARD_GRAVITY, SHARD_LIFE + SHARD_LIFE_SPREAD * r3, side, body, fade, lead)


## Grey debris from a Stone (or a Fuse's shell) breaking.
func _debris(beat: Beat, v: Vector2i, count: int, born: float) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null or fx == null:
		return
	var tones: Array[Color] = FxPalette.debris_tones()
	var c: Vector2 = _gem_centre(view, v)
	var key: int = 8192 + beat.board * 4096 + v.y * 64 + v.x
	for k: int in range(count):
		var r1: float = _rnd(beat, key, k * 3)
		var r2: float = _rnd(beat, key, k * 3 + 1)
		var ang: float = PI + PI * (float(k) + r1) / float(count)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		fx.emit(born, c + dir * 5.0, dir * (35.0 + 35.0 * r2), 400.0, 0.28 + 0.1 * r2, 2 if k % 2 == 0 else 1, tones[k % tones.size()], Pal.MARK)


## Dust from a landing: pixels from the cell's bottom corners, sideways and up a little.
@warning_ignore("integer_division")
func _dust(beat: Beat, v: Vector2i, count: int, born: float) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null or fx == null:
		return
	var r: Rect2 = view.cell_rect(v)
	var tones: Array[Color] = FxPalette.dust_tones()
	for k: int in range(count):
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var at: Vector2 = Vector2(r.position.x + (2.0 if side < 0.0 else r.size.x - 3.0), r.end.y - 3.0 - float(k / 2))
		fx.emit(born, at, Vector2(side * (24.0 + 8.0 * float(k)), -18.0), 120.0, 0.18, 1, tones[0], tones[1])


## A few pixels in the new gem's tones as a converted gem turns.
func _sparkle(beat: Beat, v: Vector2i, tones: Array[Color], born: float) -> void:
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null or fx == null:
		return
	var c: Vector2 = _gem_centre(view, v)
	var dirs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 1)]
	for k: int in range(dirs.size()):
		fx.emit(born, c + dirs[k] * 6.0, dirs[k] * 30.0, 0.0, 0.15, 1, tones[0], tones[tones.size() - 1])


## The cells of `colour` matched in the CLEAR beat's wave, in record order.
func _cells_of_colour(beat: Beat, colour: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: GameEvent in beat.records:
		if int(r.data["colour"]) != colour:
			continue
		var cells: Array[Vector2i] = r.data["cells"]
		for v: Vector2i in cells:
			if not out.has(v):
				out.append(v)
	return out


## Motes for one `mana` event from `cells` to the gainer's row of that colour: one per gem up to
## `MOTES_PER_GROUP`, the share lost to the cap as fizzling motes. The first bright mote's arrival
## is the gain.
@warning_ignore("integer_division")
func _send_motes(beat: Beat, view: BoardView, e: GameEvent, cells: Array[Vector2i], born: float) -> void:
	var colour: int = int(e.data["colour"])
	var amount: int = int(e.data["amount"])
	var lost: int = int(e.data["lost"])
	if amount + lost <= 0:
		return
	var n: int = clampi(cells.size(), 1, MOTES_PER_GROUP)
	var dim: int = 0
	if lost > 0:
		dim = n if amount <= 0 else clampi(roundi(float(n) * float(lost) / float(amount + lost)), 1, maxi(n - 1, 1))
	var target: Vector2 = _anchor(e.seat, AT_MANA, colour)
	var tones: Array[Color] = FxPalette.gem_tones(colour)
	var first_bright: float = -1.0
	for k: int in range(n):
		if _wave_motes >= MOTES_PER_WAVE:
			break
		var from_cell: Vector2 = _gem_centre(view, cells[k * cells.size() / n]) if not cells.is_empty() else Vector2(view.frame_rect().get_center())
		var at: float = born + k * Timing.MOTE_GAP
		var fizzle: bool = k >= n - dim
		_overlay.add_mote(_to_overlay(view, from_cell), target, at, Timing.MOTE_FLIGHT, tones, fizzle)
		_wave_motes += 1
		if not fizzle and first_bright < 0.0:
			first_bright = at + Timing.MOTE_FLIGHT
	if amount > 0:
		_later(first_bright if first_bright >= 0.0 else born + Timing.MOTE_FLIGHT, _gain.bind(e.seat, colour, int(e.data["total"]), amount))
	elif first_bright < 0.0:
		_later(born + Timing.MOTE_FLIGHT, _call.bind(on_mana, [e.seat, colour, int(e.data["total"])]))


## The matched skulls fly to the hurt seat's portrait; the first to arrive is the hit.
func _send_skulls(view: BoardView, e: GameEvent, cells: Array[Vector2i], born: float) -> void:
	var target: Vector2 = _anchor(e.seat, AT_PORTRAIT, 0)
	for k: int in range(mini(cells.size(), FLYERS_PER_HIT)):
		_overlay.add_flyer(SKULL_TEX, _to_overlay(view, _gem_centre(view, cells[k])), target, born + k * Timing.FLYER_GAP, Timing.FLYER_FLIGHT)
	for c: Array in _hit_calls(e):
		_later(born + Timing.FLYER_FLIGHT + float(c[0]), c[1])


# --- drawing a beat at motion time m -------------------------------------------------------------

## `m` is the beat's motion time (it holds during a hit-stop), `holding` true during the hit-stop,
## `t` the beat's own time.
func _draw_beat(beat: Beat, m: float, holding: bool, t: float) -> void:
	match beat.kind:
		Beat.SWAP:
			_draw_swap(beat, m)
		Beat.MATCH:
			_draw_match(beat, m)
		Beat.CLEAR:
			_draw_clear(beat, m, holding, t)
		Beat.FALL:
			_draw_fall(beat, m)
		Beat.PLACE:
			_draw_place(beat, m)
		Beat.CONVERT:
			_draw_convert(beat, m)
		Beat.REMOVE:
			_draw_remove(beat, m)
		Beat.RESET:
			_draw_reset(beat, m)
		Beat.TICK:
			_draw_tick(beat, m)
		Beat.BLAST:
			_draw_blast(beat, m, holding)
		Beat.RESHUFFLE:
			_draw_reshuffle(beat, m)
		Beat.CAST:
			_draw_cast(beat, m)
		Beat.DAMAGE:
			_draw_damage(beat, m)
		Beat.SURGE:
			_draw_surge(beat, m)
		Beat.EXTRA_TURN:
			_draw_extra_turn(beat, m)
		_:
			_show_boards(beat.before)


## The wave counter: `x2`, `x3`... just under the board's outer bottom corner while a cascade runs,
## clear of every gem. It grows a step each wave (9 px, then 18 px from x3), pops up 2 px for its first
## step, and is bright from x3.
func _draw_counters() -> void:
	for b: int in range(mini(_views.size(), 2)):
		var view: BoardView = _views[b]
		var fx: BoardFx = _fx_of(b)
		if view == null or fx == null or _counter[b] < 2:
			continue
		var text: String = "x%d" % _counter[b]
		var font_size: int = 9 if _counter[b] == 2 else 18
		var w: int = BoardFx.text_width(text, font_size)
		var frame: Rect2i = view.frame_rect()
		var x: int = frame.position.x + 2 if b == 0 else frame.end.x - w - 2
		var base: int = frame.end.y + (10 if font_size == 9 else 13)
		var lift: int = 2 if _clock - _counter_at[b] < Timing.STEP else 0
		fx.add_text(text, Vector2i(x, base - lift), font_size, Pal.TEXT if _counter[b] == 2 else Pal.BRIGHT)


## Nothing moves while the caller shows the cast; for a targeted skill the aimed cell glows at the
## end, so the eye is on the target when its effect starts.
func _draw_cast(beat: Beat, t: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.board)
	if view == null or beat.anchor == Beat.NO_ANCHOR or t < beat.duration - 3.0 * Timing.STEP:
		return
	var fx: BoardView.CellFx = BoardView.CellFx.new()
	fx.flash = 0.5
	view.set_cell_fx(beat.anchor, fx)


## A Strike: a bright slash grows across the hurt seat's portrait, then the hit lands.
func _draw_damage(beat: Beat, m: float) -> void:
	_show_boards(beat.before)
	if not _can_fly() or m >= Timing.SLASH + Timing.STEP:
		return
	for e: GameEvent in beat.of_type(GameEvent.DAMAGE):
		if StringName(str(e.data.get("source", ""))) != GameEvent.DAMAGE_STRIKE:
			continue
		_overlay.add_slash(_anchor(e.seat, AT_PORTRAIT, 0), _step_of(m, Timing.STEP))


## A Surge bursts out of the seat's frame: the frame flashes white for a step, then a ring runs outward
## from it, white and 2 px, then lit and 1 px, then gone.
func _draw_surge(beat: Beat, m: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.seat)
	var fx: BoardFx = _fx_of(beat.seat)
	if view == null or fx == null:
		return
	var step: int = _step_of(m, Timing.STEP)
	if step == 0:
		view.set_frame_ring(Pal.BRIGHT)
	elif step <= SURGE_BURST.size():
		var row: Array = SURGE_BURST[step - 1]
		var colour: Color = row[1]
		fx.add_ring(view.frame_rect().grow(int(row[0])), colour, int(row[2]))


## An Extra turn runs a white line once round the seat's frame, clockwise from its top-left corner; the
## whole frame then holds white for a moment before it settles to the lit look.
func _draw_extra_turn(beat: Beat, m: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.seat)
	var fx: BoardFx = _fx_of(beat.seat)
	if view == null or fx == null:
		return
	if m >= Timing.EXTRA_SWEEP:
		if m < Timing.EXTRA_SWEEP + Timing.EXTRA_HOLD:
			view.set_frame_ring(Pal.BRIGHT)
		return
	for r: Rect2i in _frame_run(view.frame_rect(), m / Timing.EXTRA_SWEEP):
		fx.add_rect(r, Pal.BRIGHT)


## The first `share` (0 to 1) of a frame's 2 px rule, clockwise from its top-left corner, as rectangles.
static func _frame_run(frame: Rect2i, share: float) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var w: int = frame.size.x
	var h: int = frame.size.y
	var lit: int = roundi(clampf(share, 0.0, 1.0) * float(2 * (w + h)))
	var x0: int = frame.position.x
	var y0: int = frame.position.y
	var rule: int = BoardView.FRAME_RULE
	if lit > 0:
		out.append(Rect2i(x0, y0, mini(lit, w), rule))
	if lit > w:
		out.append(Rect2i(x0 + w - rule, y0, rule, mini(lit - w, h)))
	if lit > w + h:
		var seg: int = mini(lit - w - h, w)
		out.append(Rect2i(x0 + w - seg, y0 + h - rule, seg, rule))
	if lit > 2 * w + h:
		var seg: int = mini(lit - 2 * w - h, h)
		out.append(Rect2i(x0, y0 + h - seg, rule, seg))
	return out


## The two gems slide past each other, one bowing out to each side.
func _draw_swap(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var e: GameEvent = beat.events[0]
	var a: Vector2i = e.data["a"]
	var b: Vector2i = e.data["b"]
	var p: float = smoothstep(0.0, 1.0, t / Timing.SWAP)
	var d: Vector2i = b - a
	var side: Vector2i = Vector2i(d.y, d.x)
	var bow: int = roundi(2.0 * sin(PI * p))
	var fa: BoardView.CellFx = BoardView.CellFx.new()
	fa.offset = Vector2i((Vector2(d) * BoardView.CELL * (1.0 - p)).round()) + side * bow
	view.set_cell_fx(a, fa)
	var fb: BoardView.CellFx = BoardView.CellFx.new()
	fb.offset = Vector2i((Vector2(-d) * BoardView.CELL * (1.0 - p)).round()) - side * bow
	view.set_cell_fx(b, fb)


## A still moment before wave 2 and later, then the matched gems glow half-bright for a step and turn
## white; a line of 4 or more swells a pixel; Stones beside the match shake. At the wave that sets off
## the Surge the frame's rule flashes.
func _draw_match(beat: Beat, t: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var lt: float = t - (Timing.WAVE_GAP if beat.wave >= 2 else 0.0)
	if lt < 0.0:
		return
	var white: bool = lt >= Timing.STEP
	for e: GameEvent in beat.of_type(GameEvent.MATCHED):
		var cells: Array[Vector2i] = e.data["cells"]
		var big: bool = int(e.data.get("size", 0)) >= 4
		for v: Vector2i in cells:
			var fx: BoardView.CellFx = BoardView.CellFx.new()
			fx.flash = 1.0 if white else 0.5
			if big and white:
				fx.inset = Vector2i(-1, -1)
			view.set_cell_fx(v, fx)
	for v: Vector2i in beat.cells_of(GameEvent.CRACKED):
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		fx.offset = Vector2i(1 if _step_of(lt, 0.025) % 2 == 0 else -1, 0)
		view.set_cell_fx(v, fx)
	if _surge_at == Vector2i(beat.board, beat.wave) and white:
		view.set_frame_ring(Pal.BRIGHT)


## The pop. During the hit-stop the matched gems hold white (a line of 4 or more a pixel larger, with
## a bright bar along it for one frame); then each shows one smaller white step as its shards fly, and
## is gone. Skulls that fly to a portrait leave at once. A line of 5 sends a rectangle outline out from
## the line. Deeper waves and longer lines shake the board.
func _draw_clear(beat: Beat, m: float, holding: bool, t: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null:
		return
	var removed: Array[Vector2i] = beat.cells_of(GameEvent.REMOVED)
	var flying: bool = _can_fly() and beat.has(GameEvent.DAMAGE)
	for v: Vector2i in removed:
		var cfx: BoardView.CellFx = BoardView.CellFx.new()
		var skull: bool = beat.before.boards[beat.board].at(v).gem == Gem.SKULL
		if holding or (m <= 0.0 and flying and skull):
			cfx.flash = 1.0
			if beat.size >= 4:
				cfx.inset = Vector2i(-1, -1)
		elif flying and skull:
			cfx.hidden = true
		elif m < Timing.STEP:
			cfx.flash = 1.0
			cfx.inset = Vector2i(3, 3)
		else:
			cfx.hidden = true
		view.set_cell_fx(v, cfx)
	for v: Vector2i in beat.cracked:
		if removed.has(v) or m >= Timing.STEP:
			continue
		var cfx: BoardView.CellFx = BoardView.CellFx.new()
		cfx.flash = 1.0
		view.set_cell_fx(v, cfx)
	if fx == null:
		return
	if holding and t < Timing.FRAME and beat.size >= 4:
		for r: GameEvent in beat.records:
			if int(r.data.get("size", 0)) >= 4:
				for bar: Rect2i in _bars_of(view, r.data["cells"]):
					fx.add_rect(bar, Pal.BRIGHT)
	if beat.size >= 5 and not holding:
		var grow: int = 3 * (_step_of(m, Timing.FRAME * 1.5) + 1)
		if grow <= 15:
			for r: GameEvent in beat.records:
				if int(r.data.get("size", 0)) >= 5:
					var box: Rect2i = _box_of(view, r.data["cells"]).grow(grow)
					fx.add_ring(box, Pal.BRIGHT if grow <= 6 else Pal.RULE_LIT, 2 if grow <= 6 else 1)
	var amp: int = _power(beat) - 1
	if amp > 0 and not holding:
		var kick: Array[int] = [amp, -amp, int(ceil(amp * 0.5)), 0]
		var k: int = _step_of(m, Timing.FRAME * 2.0)
		if k < kick.size():
			_shake(view, Vector2i(kick[k], 0))


## Bright bars along the straight lines in `cells`: 2 px through the gems' middles, a row or column
## of three or more cells long.
func _bars_of(view: BoardView, cells: Array[Vector2i]) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var rows: Dictionary = {}
	var cols: Dictionary = {}
	for v: Vector2i in cells:
		rows[v.y] = int(rows.get(v.y, 0)) + 1
		cols[v.x] = int(cols.get(v.x, 0)) + 1
	for v: Vector2i in cells:
		if int(rows[v.y]) >= 3:
			var r: Rect2 = view.cell_rect(v)
			out.append(Rect2i(int(r.position.x), int(r.position.y) + 11, BoardView.CELL, 2))
		if int(cols[v.x]) >= 3:
			var r: Rect2 = view.cell_rect(v)
			out.append(Rect2i(int(r.position.x) + 11, int(r.position.y), 2, BoardView.CELL))
	return out


func _box_of(view: BoardView, cells: Array[Vector2i]) -> Rect2i:
	var box: Rect2i = Rect2i()
	for i: int in range(cells.size()):
		var r: Rect2 = view.cell_rect(cells[i])
		var ri: Rect2i = Rect2i(r)
		box = ri if i == 0 else box.merge(ri)
	return box


## Gems drop to their new cells, accelerating, and squash for a step as they land. New gems leave
## the next-gem strip one by one: the shown gem first, and the strip then shows the new next gem.
func _draw_fall(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var fell: Array[GameEvent] = beat.of_type(GameEvent.FELL)
	if fell.is_empty():
		return
	var drops: Array[Timing.Drop] = Timing.drops(fell[0])
	# Per column: the order of the first spawned gem still waiting, and when the last one leaves.
	var waiting: Dictionary = {}
	var last_start: Dictionary = {}
	for d: Timing.Drop in drops:
		if not d.spawned:
			continue
		last_start[d.cell.x] = maxf(float(last_start.get(d.cell.x, 0.0)), d.start)
		if t < d.start:
			waiting[d.cell.x] = mini(int(waiting.get(d.cell.x, d.order)), d.order)
	for d: Timing.Drop in drops:
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		if d.spawned and t < d.start:
			if int(waiting[d.cell.x]) == d.order:
				fx.offset = Vector2i(0, -d.height)
			else:
				fx.hidden = true
		elif t < d.land:
			fx.offset = Vector2i(0, -Timing.height_at(d, t))
		elif t < d.land + Timing.LAND:
			fx.inset = Vector2i(-1, 1)
			fx.offset = Vector2i(0, 1)
		else:
			continue
		view.set_cell_fx(d.cell, fx)
	# The strip's own (new) next gem shows once the last gem to leave has cleared the slot.
	for k: Variant in last_start.keys():
		var col: int = k
		var shown_at: float = float(last_start[col]) + Timing.STRIP_CLEAR
		if waiting.has(col) or t < shown_at:
			view.set_strip_fx(col, Gem.NONE)
		elif t < shown_at + Timing.STEP:
			view.set_strip_fx(col, BoardView.STRIP_OWN, 0.5)


## Each mark arrives on its cell in turn, nearest the anchor first. A Stone drops in from above over
## two steps, squashes as it lands (with dust), then settles a pixel. A Lock snaps on with a one-frame
## flash. Other marks pop in from small and bright.
func _draw_place(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var board: BoardData = beat.after.boards[beat.board]
	var cells: Array[Vector2i] = beat.from_anchor(beat.cells_of(GameEvent.MARK_PLACED))
	for k: int in range(cells.size()):
		var v: Vector2i = cells[k]
		var lt: float = t - k * Timing.PLACE_GAP
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		var step: int = _step_of(lt, Timing.STEP)
		if lt < 0.0:
			fx.show = beat.before.boards[beat.board].at(v)
		else:
			match board.at(v).mark:
				Mark.STONE:
					match step:
						0:
							fx.offset = Vector2i(0, -9)
						1:
							fx.offset = Vector2i(0, -4)
						2:
							fx.inset = Vector2i(-1, 1)
							fx.offset = Vector2i(0, 1)
							fx.flash = 0.5
						3:
							fx.offset = Vector2i(0, 1)
				Mark.LOCK:
					if lt < Timing.FRAME:
						fx.flash = 1.0
				_:
					match step:
						0:
							fx.inset = Vector2i(4, 4)
							fx.flash = 1.0
						1:
							fx.inset = Vector2i(-1, 1)
							fx.offset = Vector2i(0, 1)
							fx.flash = 0.5
		view.set_cell_fx(v, fx)


## Each converted gem narrows to a sliver, turns into its new gem with a flash (and a few pixels of
## its new colour), and widens back, sweeping out from the anchor.
func _draw_convert(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var cells: Array[Vector2i] = beat.from_anchor(beat.cells_of(GameEvent.CONVERTED))
	var flip: float = Timing.CONVERT_FLIP / 5.0
	for k: int in range(cells.size()):
		var v: Vector2i = cells[k]
		var lt: float = t - k * Timing.CONVERT_GAP
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		var old: Cell = beat.before.boards[beat.board].at(v)
		if lt < 0.0:
			fx.show = old
		else:
			match _step_of(lt, flip):
				0:
					fx.show = old
					fx.inset = Vector2i(3, 0)
				1:
					fx.show = old
					fx.inset = Vector2i(6, 0)
				2:
					fx.inset = Vector2i(6, 0)
					fx.flash = 1.0
				3:
					fx.inset = Vector2i(3, 0)
					fx.flash = 0.5
		view.set_cell_fx(v, fx)


## Harvest and Shatter: Stones shake and the area glows half-bright, then the cells crumble to shards.
func _draw_remove(beat: Beat, t: float) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var board: BoardData = beat.before.boards[beat.board]
	for v: Vector2i in beat.cells_of(GameEvent.REMOVED):
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		if t < Timing.REMOVE_SHAKE:
			if board.at(v).mark == Mark.STONE:
				fx.offset = Vector2i(1 if _step_of(t, 0.025) % 2 == 0 else -1, 0)
			fx.flash = 0.5
		else:
			fx.hidden = true
		view.set_cell_fx(v, fx)


## Counts a skill set (Mason's Surge) bump up and flash.
func _draw_reset(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var step: int = _step_of(t, Timing.STEP)
	for v: Vector2i in beat.cells_of(GameEvent.MARK_CHANGED):
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		fx.digit_lift = maxi(2 - step, 0)
		fx.flash = 0.5 if step == 0 else 0.0
		view.set_cell_fx(v, fx)


## End of run: every count bumps as it ticks; a thawing Stone or an expiring Lock shakes at 0, then
## breaks back to its gem with a flash and a spray of grey debris.
func _draw_tick(beat: Beat, t: float) -> void:
	_show_boards(beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var expired: Array[Vector2i] = beat.cells_of(GameEvent.MARK_EXPIRED)
	var step: int = _step_of(t, Timing.STEP)
	for v: Vector2i in beat.cells_of(GameEvent.MARK_TICK):
		if expired.has(v):
			continue
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		fx.digit_lift = maxi(2 - step, 0)
		view.set_cell_fx(v, fx)
	for v: Vector2i in expired:
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		if t < Timing.THAW_SHAKE:
			var at_zero: Cell = beat.before.boards[beat.board].at(v).clone()
			at_zero.turns = 0
			fx.show = at_zero
			fx.offset = Vector2i(1 if _step_of(t, 0.03) % 2 == 0 else -1, 0)
		else:
			var lt: int = _step_of(t - Timing.THAW_SHAKE, Timing.STEP)
			fx.flash = 1.0 if lt == 0 else (0.5 if lt == 1 else 0.0)
		view.set_cell_fx(v, fx)


## A Fuse blast. During the hit-stop the Fuse's cell and its four neighbours glow white; then a
## rectangle outline runs out from the Fuse's cell, the blasted cells are gone in a burst of shards and
## debris, and the board shakes 3 px.
func _draw_blast(beat: Beat, m: float, holding: bool) -> void:
	_show_boards(beat.before)
	var view: BoardView = _view(beat.board)
	var fx: BoardFx = _fx_of(beat.board)
	if view == null:
		return
	var blasts: Array[GameEvent] = beat.of_type(GameEvent.FUSE_BLAST)
	if blasts.is_empty():
		return
	var at: Vector2i = blasts[0].data["cell"]
	var board: BoardData = beat.before.boards[beat.board]
	var area: Array[Vector2i] = [at]
	area.append_array(board.neighbours(at))
	var removed: Array[Vector2i] = beat.cells_of(GameEvent.REMOVED)
	for v: Vector2i in area:
		var cfx: BoardView.CellFx = BoardView.CellFx.new()
		if holding:
			cfx.flash = 1.0
		elif removed.has(v):
			cfx.hidden = true
		elif m < Timing.STEP:
			cfx.flash = 0.6
		view.set_cell_fx(v, cfx)
	if holding:
		return
	if fx != null:
		var grow: int = 4 * (_step_of(m, Timing.FRAME * 1.5) + 1)
		if grow <= 24:
			var r: Rect2 = view.cell_rect(at)
			fx.add_ring(Rect2i(r).grow(grow), Pal.BRIGHT if grow <= 12 else Pal.RULE_LIT, 2 if grow <= 12 else 1)
	var kick: Array[Vector2i] = [Vector2i(3, 1), Vector2i(-3, -1), Vector2i(2, 1), Vector2i(-2, 0), Vector2i(1, -1), Vector2i(-1, 0)]
	var k: int = _step_of(m, Timing.STEP)
	if k < kick.size():
		_shake(view, kick[k])


## The unmarked gems fade out, and fade in again at their new places.
func _draw_reshuffle(beat: Beat, t: float) -> void:
	var out: bool = t < Timing.RESHUFFLE_OUT + Timing.RESHUFFLE_HOLD
	_show_boards(beat.before if out else beat.after)
	var view: BoardView = _view(beat.board)
	if view == null:
		return
	var alpha: float = 0.0
	if t < Timing.RESHUFFLE_OUT:
		alpha = 1.0 - float(_step_of(t, Timing.RESHUFFLE_OUT / 3.0) + 1) / 3.0
	elif not out:
		alpha = float(_step_of(t - Timing.RESHUFFLE_OUT - Timing.RESHUFFLE_HOLD, Timing.RESHUFFLE_OUT / 3.0) + 1) / 3.0
	var board: BoardData = beat.before.boards[beat.board]
	for i: int in range(board.cells.size()):
		if board.cells[i].mark != Mark.NONE:
			continue
		var fx: BoardView.CellFx = BoardView.CellFx.new()
		if alpha <= 0.0:
			fx.hidden = true
		else:
			fx.alpha = minf(alpha, 1.0)
		view.set_cell_fx(board.pos_of(i), fx)
