extends Control
## Scene smoke for the animation presenter and the board view's animation support. Run:
##   godot --headless --path gemellion res://tests/scenes/presenter_smoke.tscn
##   godot --path gemellion --position -4000,-4000 res://tests/scenes/presenter_smoke.tscn -- --pixels
## The pixel checks need a renderer, so the headless run skips them and the windowed run does only them.
## `-- --only=<part of a test name>` runs the matching tests only.
## `-- --write-ref` saves the reference image the pixel checks compare against (only with the board
## view as it was before animation support, or after a deliberate change to how boards look).
## Every duel failure names its seed and turn; the duels replay with `Referee.setup` and players
## seeded `SeedMix.derive(seed, PLAYER_SALT + seat)`.

const Dsl = preload("res://tests/support/board_dsl.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const Presenter = preload("res://scripts/duel/presenter.gd")
const Beat = preload("res://scripts/duel/anim/beat.gd")
const Beats = preload("res://scripts/duel/anim/beats.gd")
const DisplayState = preload("res://scripts/duel/anim/display_state.gd")
const Timing = preload("res://scripts/duel/anim/timing.gd")
const BoardFx = preload("res://scripts/duel/fx/board_fx.gd")
const FxOverlay = preload("res://scripts/duel/fx/fx_overlay.gd")
const ManaBar = preload("res://scripts/ui/mana_bar.gd")
const SeatPanel = preload("res://scripts/ui/seat_panel.gd")
const Pal = preload("res://scripts/ui/pal.gd")
const BOARD_SCENE: PackedScene = preload("res://scenes/ui/board_view.tscn")
const OVERLAY_SCENE: PackedScene = preload("res://scenes/duel/fx/fx_overlay.tscn")
const BAR_SCENE: PackedScene = preload("res://scenes/ui/mana_bar.tscn")
const SEAT_SCENE: PackedScene = preload("res://scenes/ui/seat_panel.tscn")

const REF_PATH: String = "res://tools/shots/presenter_board_ref.png"
const AI_PATH: String = "res://ai/ai_player.gd"
const MASON: int = 0
const FENCER: int = 1
const DUEL_SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const ANIMATED_SEEDS: Array[int] = [1, 2, 3]
const SKIP_SEED: int = 4
const SKIP_COMMANDS: int = 25
const PLAYER_SALT: int = 7300
## The turn limit is 300, so no duel needs more commands than this.
const MAX_COMMANDS: int = 400
const FAST: float = 40.0
## A skipped update must end by the next frame: the beat waiting on that frame sees the skip.
const SKIP_FRAMES: int = 1
const SKIP_FRAME_CAP: int = 1000
## A play waits for motes and flyers before the turn ends, an Extra turn or the end of the duel, and
## after its last beat: at most this many waits of `Timing.TAIL_MAX` each.
const SETTLES: float = 3.0

## Fencer's board in the hand-built positions: no standing match; (1,2)-(2,2) is its legal swap.
const FENCER_BOARD: String = """
	R G B Y R
	G B Y R G
	B Y R G B
	Y R G B Y
	R R B Y G"""

var checks: int = 0
var failures: Array[String] = []


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--write-ref"):
		await _write_ref()
		return
	var prefix: String = "test_"
	if args.has("--pixels"):
		_off_screen()
		prefix = "pixels_"
	else:
		print("pixel checks skipped: they need a renderer (run windowed with -- --pixels)")
	var only: String = ""
	for a: String in args:
		if a.begins_with("--only="):
			only = a.substr(7)
	for n: String in _tests(prefix):
		if only != "" and not n.contains(only):
			continue
		var before: int = failures.size()
		await call(n)
		_clear_children()
		print("%s %s" % ["ok  " if failures.size() == before else "FAIL", n])
	print("%d checks, %d failures" % [checks, failures.size()])
	for f: String in failures:
		print("FAIL ", f)
	print("SPIKE RESULT: PASS" if failures.is_empty() else "SPIKE RESULT: FAIL %d" % failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


func _tests(prefix: String) -> Array[String]:
	var names: Array[String] = []
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = str(m["name"])
		if n.begins_with(prefix):
			names.append(n)
	return names


func _clear_children() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()


func eq(actual: Variant, expected: Variant, msg: String) -> void:
	checks += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


func is_true(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func _off_screen() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


# --- whole duels -----------------------------------------------------------------------------------

## Property, same result by two paths: the display copy, advanced by the update's events alone, equals
## the referee's view after every command. Bug: an event applied wrongly or not at all (a fall that
## overwrites a cell it moves, a tick that sets the wrong count, a cast that does not pay).
func test_display_copy_equals_the_view_after_every_command_in_20_duels() -> void:
	var p: Presenter = _presenter(false)
	var problems: Array[String] = []
	var resynced: Dictionary = {}
	var commands: int = 0
	for s: int in DUEL_SEEDS:
		var ref: Referee = _duel(s)
		var players: Array[DuelPlayer] = [RandomPlayer.new(SeedMix.derive(s, PLAYER_SALT)), RandomPlayer.new(SeedMix.derive(s, PLAYER_SALT + 1))]
		p.resyncs = {}
		p.reset(ref.view_for(0))
		var n: int = 0
		while not ref.is_over() and n < MAX_COMMANDS:
			var turn: int = p.display.turn
			var seat: int = ref.active_seat()
			ref.submit(seat, players[seat].choose(ref, seat))
			var update: Array[GameEvent] = ref.take_updates(0)
			ref.take_updates(1)
			var view: SeatView = ref.view_for(0)
			await p.play(update, view)
			var diff: String = p.display.diff_view(view)
			if diff != "":
				problems.append("seed %d turn %d: %s" % [s, turn, diff])
				break
			n += 1
		commands += n
		for k: Variant in p.resyncs.keys():
			resynced[k] = int(resynced.get(k, 0)) + int(p.resyncs[k])
	print("  20 duels, %d commands; fields copied from the view because no event carries them: %s" % [commands, str(resynced)])
	eq(problems, [] as Array[String], "after every command of 20 random duels the display copy equals the view")


## Property: with animation and every effect on (overlay and anchors bound), every update lands on the
## view, leaves no effect, particle, mote or tween behind, keeps each board under the particle cap, and
## finishes within its planned time plus the settle waits and frame slack. Bug: a beat that never ends,
## a board left showing a beat's `before`, an effect or a shard not cleared, a cap that leaks.
func test_animated_play_lands_on_the_view_and_ends_in_time_in_3_duels() -> void:
	var p: Presenter = _presenter(true)
	p.speed = FAST
	var views: Array[BoardView] = _board_views()
	p.bind_boards(views)
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	var problems: Array[String] = []
	var worst_ms: int = 0
	var updates: int = 0
	var peak: int = 0
	for s: int in ANIMATED_SEEDS:
		var ref: Referee = _duel(s)
		var players: Array[DuelPlayer] = [_ai(SeedMix.derive(s, PLAYER_SALT)), _ai(SeedMix.derive(s, PLAYER_SALT + 1))]
		p.reset(ref.view_for(0))
		var n: int = 0
		while not ref.is_over() and n < MAX_COMMANDS:
			var turn: int = p.display.turn
			var seat: int = ref.active_seat()
			ref.submit(seat, players[seat].choose(ref, seat))
			var update: Array[GameEvent] = ref.take_updates(0)
			ref.take_updates(1)
			var view: SeatView = ref.view_for(0)
			var beats: Array[Beat] = p.beats_for(update)
			var limit_ms: int = int(1000.0 * (Beats.total(beats) + SETTLES * Timing.TAIL_MAX) / FAST) + 20 * beats.size() + 500
			var took: int = await _play_within(p, update, view, limit_ms)
			worst_ms = maxi(worst_ms, took - int(1000.0 * Beats.total(beats) / FAST))
			peak = maxi(peak, p.peak_particles)
			var where: String = "seed %d turn %d" % [s, turn]
			if took > limit_ms:
				problems.append("%s: play took %d ms, limit %d" % [where, took, limit_ms])
			var diff: String = p.display.diff_view(view)
			if diff != "":
				problems.append("%s: %s" % [where, diff])
			for b: int in range(2):
				if not _same_board(views[b].data, view.boards[b]):
					problems.append("%s: board view %d does not show the view's board" % [where, b])
				if views[b].has_fx():
					problems.append("%s: board view %d kept an effect" % [where, b])
			if not p.effects_idle() or overlay.mote_count() > 0:
				problems.append("%s: a particle, mote or shape was left" % where)
			if p.peak_particles > BoardFx.MAX_PARTICLES:
				problems.append("%s: %d particles alive at once on a board, cap %d" % [where, p.peak_particles, BoardFx.MAX_PARTICLES])
			if not get_tree().get_processed_tweens().is_empty():
				problems.append("%s: a tween is still running" % where)
			if not problems.is_empty():
				break
			n += 1
			updates += 1
	print("  %d animated updates at speed %d; worst time past plan %d ms; most particles on a board at once %d (cap %d)" % [updates, int(FAST), worst_ms, peak, BoardFx.MAX_PARTICLES])
	eq(problems, [] as Array[String], "every animated update ends on the view, in time, with clean boards and no effect left")
	is_true(peak > 0, "the duels threw shards at all (else the cap check proves nothing)")


## Bug: `skip()` leaves the boards on a middle beat, keeps an effect, or lets the update run on.
func test_skip_mid_animation_jumps_to_the_view_at_once() -> void:
	var p: Presenter = _presenter(true)
	var views: Array[BoardView] = _board_views()
	p.bind_boards(views)
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	var ref: Referee = _duel(SKIP_SEED)
	var players: Array[DuelPlayer] = [_ai(SeedMix.derive(SKIP_SEED, PLAYER_SALT)), _ai(SeedMix.derive(SKIP_SEED, PLAYER_SALT + 1))]
	p.reset(ref.view_for(0))
	var problems: Array[String] = []
	var falls: Array[int] = [0]
	var skipped_mid_flight: int = 0
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void:
		if kind == Beat.FALL:
			falls[0] += 1)
	var n: int = 0
	while not ref.is_over() and n < SKIP_COMMANDS:
		var turn: int = p.display.turn
		var seat: int = ref.active_seat()
		ref.submit(seat, players[seat].choose(ref, seat))
		var update: Array[GameEvent] = ref.take_updates(0)
		ref.take_updates(1)
		var view: SeatView = ref.view_for(0)
		falls[0] = 0
		p.play(update, view)
		# Into the first fall when there is one (shards and motes are in the air), else two frames in.
		var waited: int = 0
		while p.is_playing() and falls[0] == 0 and waited < SKIP_FRAME_CAP:
			await get_tree().process_frame
			waited += 1
		if falls[0] == 0:
			await get_tree().process_frame
			await get_tree().process_frame
		if overlay.mote_count() > 0:
			skipped_mid_flight += 1
		p.skip()
		var frames: int = 0
		while p.is_playing() and frames < SKIP_FRAME_CAP:
			await get_tree().process_frame
			frames += 1
		var where: String = "seed %d turn %d" % [SKIP_SEED, turn]
		if frames > SKIP_FRAMES:
			problems.append("%s: the update ran %d frames after skip()" % [where, frames])
		var diff: String = p.display.diff_view(view)
		if diff != "":
			problems.append("%s: %s" % [where, diff])
		for b: int in range(2):
			if not _same_board(views[b].data, view.boards[b]) or views[b].has_fx():
				problems.append("%s: board view %d is not on the view's board with no effect" % [where, b])
		if not p.effects_idle() or overlay.mote_count() > 0:
			problems.append("%s: a particle, mote or shape was left after skip()" % where)
		n += 1
	eq(problems, [] as Array[String], "skip() mid-animation lands every update on the view by the next frame, with every effect gone")
	is_true(skipped_mid_flight > 0, "some skips came with motes in the air (else the effect check proves little)")


## Bug: an update still playing when the screen resets (a new duel) finishes onto the new duel's
## boards and display copy.
func test_reset_during_a_play_wins_over_the_update_that_was_playing() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(true)
	var views: Array[BoardView] = _board_views()
	p.bind_boards(views)
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	p.reset(ref.view_for(0))
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	var seen: Array[String] = []
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: seen.append(String(kind)))
	p.play(ref.take_updates(0), ref.view_for(0))
	# Into the first fall, so shards and motes are in the air when the reset lands.
	var frames: int = 0
	while not seen.has("fall") and frames < SKIP_FRAME_CAP:
		await get_tree().process_frame
		frames += 1
	is_true(overlay.mote_count() > 0, "motes were in the air when the reset came (else the last check proves nothing)")
	var fresh: SeatView = _duel(5).view_for(0)
	p.reset(fresh)
	if p.is_playing():
		await p.finished
	await get_tree().process_frame
	eq(p.display.diff_view(fresh), "", "after the reset the display copy is the new view")
	is_true(_same_board(views[0].data, fresh.boards[0]) and _same_board(views[1].data, fresh.boards[1]) and not views[0].has_fx() and not views[1].has_fx(),
		"after the reset both boards show the new view with no effect")
	is_true(p.effects_idle() and overlay.mote_count() == 0, "after the reset no particle, mote or shape is left")


# --- beat lists for hand-built positions ---------------------------------------------------------

## Swap (0,2)-(1,2): blue 3 down column 0 (wave 1); column 0 refills B Y G bottom to top, the old
## (0,1) yellow lands in row 4 beside two yellows, so yellow 3 clears in wave 2 (Mason's affinity,
## 6 yellow); the second refill (B, Y, S) makes nothing. Bug: waves merged, a wave's fall split off.
func test_a_swap_with_two_waves_is_swap_then_match_clear_fall_for_each_wave() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(false)
	p.reset(ref.view_for(0))
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	var beats: Array[Beat] = p.beats_for(ref.take_updates(0))
	eq(_kinds(beats), ["swap", "match", "clear", "fall", "match", "clear", "fall", "turn_end", "turn"],
		"the swap, then match, clear and fall for wave 1 and for wave 2, then the turn change")
	eq(_waves(beats), [0, 1, 1, 1, 2, 2, 2, 0, 0], "each wave's three beats carry its wave number")
	eq(_types(beats[2]), ["removed", "mana"], "wave 1's clear holds its removal and the 3 blue it scored")
	eq(Dsl.dump(beats[6].after.boards[MASON]), _text("""
		B Y S R G
		G G B B R
		Y R G G B
		B G R R G
		R G Y G R"""), "after wave 2's fall: every column moved down one, and B, Y, S came in on top")


## Wall at (4,4) with 6 green and 4 red: the Pattern is (4,2), (4,3), (4,4), and no green is left
## for an extra Stone. Bug: each Stone a beat of its own, or the cast split from its marks.
func test_wall_placing_three_stones_is_a_cast_beat_then_one_place_beat() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 5, 9)
	st.seats[MASON].mana = PackedInt32Array([4, 0, 6, 0])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(false)
	p.reset(ref.view_for(0))
	eq(ref.submit(MASON, Commands.cast(0, Vector2i(4, 4))), "", "Wall at (4,4) is accepted")
	var beats: Array[Beat] = p.beats_for(ref.take_updates(0))
	eq(_kinds(beats), ["cast", "place", "turn_end", "turn"], "the cast, one beat for its three Stones, then the turn change")
	eq([beats[0].board, beats[1].events.size(), beats[1].anchor], [FENCER, 3, Vector2i(4, 4)],
		"the cast aims at Fencer's board, and the place beat holds three marks aimed from (4,4)")
	eq(Dsl.dump(beats[1].after.boards[FENCER]), _text("""
		R G B Y R
		G B Y R G
		B Y R G Bs3@5
		Y R G B Ys3@5
		R R B Y Gs3@5"""), "three Stones with 3 turns, placed in run 5, over the column from (4,2) down to the anchor")


## E17: three skulls deal 3 to a Fencer on 3 HP. Bug: a beat after the duel ends, or the damage put in
## a beat of its own after duel_over.
func test_e17_a_lethal_skull_match_ends_on_the_duel_over_beat() -> void:
	var st: DuelState = _state("""
		S Y B R G
		G S R B Y
		S B Y G R
		Y R G B Y
		B G R Y B""", FENCER_BOARD, 3, 5)
	st.seats[FENCER].hp = 3
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(false)
	p.reset(ref.view_for(0))
	ref.submit(MASON, Commands.swap(Vector2i(0, 1), Vector2i(1, 1)))
	var beats: Array[Beat] = p.beats_for(ref.take_updates(0))
	eq(_kinds(beats), ["swap", "match", "clear", "duel_over"], "swap, match, clear with its damage, then duel over and nothing after")
	eq(_types(beats[2]), ["removed", "damage"], "the skull damage plays with the clear that scored it")
	var last: Beat = beats[beats.size() - 1]
	eq([last.after.over, last.after.winner, last.after.seats[FENCER].hp], [true, MASON, 0], "the display ends over, Mason winning, Fencer on 0 HP")
	eq(Dsl.dump(last.after.boards[MASON]), _text("""
		.. Y B R G
		.. G R B Y
		.. B Y G R
		Y R G B Y
		B G R Y B"""), "E17a: the skulls are gone and nothing fell")


## K7, K7a: Mason's Fuse at (4,0), placed in run 1, ticks to 0 at the end of run 2, blasts itself,
## (3,0) and (4,1), and deals 6 to Mason; the refill (G; G then R) makes no match. Bug: the blast's
## damage or removal put in other beats, the tick after the blast.
func test_k7_a_fuse_blast_at_run_end_is_tick_then_blast_then_fall() -> void:
	var st: DuelState = _state("""
		R G B Y Gf1@1
		G B Y R B
		B Y R G Y
		Y R G B R
		R R B Y G""", FENCER_BOARD, 2, 3)
	Dsl.script_columns(st.boards[MASON], ["", "RSYB", "", "GY", "GRB"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(false)
	p.reset(ref.view_for(0))
	ref.submit(MASON, Commands.swap(Vector2i(1, 2), Vector2i(2, 2)))
	var update: Array[GameEvent] = ref.take_updates(0)
	var beats: Array[Beat] = p.beats_for(update)
	eq(_kinds(beats), ["swap", "match", "clear", "fall", "turn_end", "tick", "blast", "fall", "turn"],
		"the swap's wave, the turn end, the Fuse ticking to 0, the blast, the refill, the turn change")
	eq(_types(beats[6]), ["fuse_blast", "damage", "removed"], "the blast beat holds the blast, its 6 damage and its three cells")
	eq(beats[7].after.seats[MASON].hp, 64, "Mason takes 6 from its own Fuse: 70 to 64")
	eq(Dsl.dump(beats[7].after.boards[MASON]), _text("""
		R Y B G R
		G S Y R G
		B R Y G Y
		Y G G B R
		R B B Y G"""), "after the blast's refill: G into (3,0), G then R into column 4")


## What joins a cast: the cooldown it starts (emitted first), an enemy Ward or Riposte it uses up,
## blocked and reflected. A status the skill puts on is a beat of its own. Bug: a used Ward shown as
## a status beat, or a Daze swallowed by its cast.
func test_a_cooldown_and_a_used_ward_join_their_cast_but_a_status_put_on_does_not() -> void:
	var p: Presenter = _presenter(false)
	p.reset(SeatView.build(_state(TWO_WAVES, FENCER_BOARD, 6, 11), FENCER, []))
	var blocked: Array[GameEvent] = [
		GameEvent.make(GameEvent.COOLDOWN, FENCER, -1, &"feint", 0, {"slot": 3, "turns": 3}),
		GameEvent.make(GameEvent.CAST, FENCER, -1, &"feint", 0, {"skill": &"feint", "slot": 3, "paid": PackedInt32Array([0, 0, 0, 0])}),
		GameEvent.make(GameEvent.STATUS, MASON, -1, &"feint", 0, {"name": GameEvent.STATUS_WARD, "turns": 0, "on": false}),
		GameEvent.make(GameEvent.BLOCKED, FENCER, -1, &"feint", 0, {"skill": &"feint"}),
		GameEvent.make(GameEvent.TURN_END, FENCER, -1, &"", 0, {"turn": 11})]
	var reflected: Array[GameEvent] = [
		GameEvent.make(GameEvent.CAST, FENCER, -1, &"feint", 0, {"skill": &"feint", "slot": 3, "paid": PackedInt32Array([0, 0, 0, 0])}),
		GameEvent.make(GameEvent.STATUS, MASON, -1, &"feint", 0, {"name": GameEvent.STATUS_RIPOSTE, "turns": 0, "on": false}),
		GameEvent.make(GameEvent.REFLECTED, FENCER, -1, &"feint", 0, {"skill": &"feint"}),
		GameEvent.make(GameEvent.STATUS, FENCER, -1, &"feint", 0, {"name": GameEvent.STATUS_DAZE, "turns": 1, "on": true}),
		GameEvent.make(GameEvent.TURN_END, FENCER, -1, &"", 0, {"turn": 11})]
	eq(_kinds(p.beats_for(blocked)), ["cast", "turn_end"], "cooldown, cast, the Ward used and blocked are one cast beat")
	eq(_kinds(p.beats_for(reflected)), ["cast", "status", "turn_end"], "the reflected Daze landing on the caster is its own status beat")


## Events no class emits yet still move the display as their data says. Bug: a Mend, a steal or a
## Lock's tick and expiry ignored, so the screen drifts from the view once those classes land.
func test_mend_steal_hex_and_lock_events_update_the_display_from_their_data() -> void:
	var st: DuelState = _state(TWO_WAVES, """
		R G B Y R
		G B Y R G
		B Y Gl1@2 G B
		Y R G B Y
		R R B Y G""", 4, 7)
	st.seats[MASON].hp = 50
	st.seats[FENCER].mana = PackedInt32Array([6, 0, 0, 0])
	var p: Presenter = _presenter(false)
	p.reset(SeatView.build(st, MASON, []))
	var lock: Vector2i = Vector2i(2, 2)
	var events: Array[GameEvent] = [
		GameEvent.make(GameEvent.MEND, MASON, -1, &"mend_skill", 0, {"amount": 5, "total": 55}),
		GameEvent.make(GameEvent.MANA, FENCER, -1, &"steal_skill", 0, {"colour": Gem.RED, "amount": -4, "total": 2, "lost": 0, "from": GameEvent.MANA_STEAL}),
		GameEvent.make(GameEvent.MANA, MASON, -1, &"steal_skill", 0, {"colour": Gem.RED, "amount": 4, "total": 4, "lost": 0, "from": GameEvent.MANA_STEAL}),
		GameEvent.make(GameEvent.STATUS, FENCER, -1, &"hex_skill", 0, {"name": GameEvent.STATUS_HEX, "turns": 2, "on": true}),
		GameEvent.make(GameEvent.MARK_TICK, FENCER, FENCER, GameEvent.CAUSE_TICK, 0, {"cell": lock, "mark": Mark.LOCK, "turns": 0}),
		GameEvent.make(GameEvent.MARK_EXPIRED, FENCER, FENCER, GameEvent.CAUSE_TICK, 0, {"cell": lock, "mark": Mark.LOCK, "gem": Gem.GREEN})]
	await p.play(events)
	var d: DisplayState = p.display
	eq([d.seats[MASON].hp, d.seats[FENCER].mana[0], d.seats[MASON].mana[0]], [55, 2, 4], "Mend to 55; the steal leaves Fencer 2 red and gives Mason 4")
	eq([d.seats[FENCER].hex_turns, d.seats[FENCER].hex_run], [2, 4], "Hex on Fencer for 2 runs, set in run 4")
	eq(Dsl.token(d.boards[FENCER].at(lock)), "G", "the Lock ticked to 0 and expired, leaving its green gem")


# --- what the screen hears -------------------------------------------------------------------------

## E3 as the screen sees it: Guard drops and shows its share first, then HP drops and shows the rest.
## Bug: HP and Guard set together, or the floats in the wrong order or kind.
func test_e3_guard_takes_its_share_first_then_hp_drops() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	st.seats[FENCER].hp = 20
	st.seats[FENCER].guard = 3
	var p: Presenter = _presenter(true)
	p.speed = FAST
	p.reset(SeatView.build(st, MASON, []))
	var heard: Array[String] = []
	p.on_hp = func(seat: int, hp: int, guard: int) -> void: heard.append("hp %d %d/%d" % [seat, hp, guard])
	p.on_float = func(seat: int, text: String, kind: StringName) -> void: heard.append("float %d %s %s" % [seat, text, kind])
	var strike: Array[GameEvent] = [GameEvent.make(GameEvent.DAMAGE, FENCER, -1, &"lunge", 0,
		{"amount": 5, "absorbed": 3, "hp": 18, "guard": 0, "source": GameEvent.DAMAGE_STRIKE})]
	await p.play(strike)
	eq(heard.slice(0, 4), ["hp 1 20/0", "float 1 -3 guard", "hp 1 18/0", "float 1 -2 damage"],
		"Strike 5 into Guard 3: Guard to 0 with -3, then HP 20 to 18 with -2")


## Mana steps up as its wave clears: each `on_mana` comes after its clear beat starts and before the
## fall. Bug: mana sent at the end of the update, or with the match flash.
func test_mana_steps_up_when_its_wave_clears() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(true)
	p.speed = FAST
	p.reset(ref.view_for(0))
	var heard: Array[String] = []
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: heard.append(String(kind)))
	p.on_mana = func(seat: int, colour: int, total: int) -> void: heard.append("mana %d %s %d" % [seat, Gem.name_of(colour), total])
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	await p.play(ref.take_updates(0))
	eq(heard.slice(0, 11), ["swap", "match", "clear", "mana 0 blue 3", "fall", "match", "clear", "mana 0 yellow 6", "fall", "turn_end", "turn"],
		"3 blue as wave 1 clears and 6 yellow as wave 2 clears, each before its fall")


# --- effects ---------------------------------------------------------------------------------------

## The two-wave swap (wave 1: blue 3, wave 2: yellow 3 for Mason's affinity, 6) with motes: each
## wave's motes head for the point `anchor_for` gives for Mason's row of that colour, and each gain
## lands through `on_mana_gain` with the event's total and amount, when its first mote arrives: during
## its own wave's fall (0.24 s after the pop at 0.187 s; wave 1's fall runs from 0.253 s to 0.463 s),
## and wave 2's before the turn ends. Played at 1/60 s a frame, so the order is the same every run. Bug: motes aimed
## at the wrong seat or row, a gain sent at the clear instead of on arrival, or after the turn ends.
func test_motes_fly_to_the_row_anchor_for_names_and_the_gain_lands_there() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(true)
	p.fixed_step = 1.0 / 60.0
	p.bind_boards(_board_views())
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	p.reset(ref.view_for(0))
	var targets: Array[String] = []
	var gains: Array[String] = []
	p.beat_finished.connect(func(kind: StringName) -> void:
		if kind == Beat.CLEAR:
			for v: Vector2 in overlay.mote_targets():
				if not targets.has(str(v)):
					targets.append(str(v)))
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: gains.append(String(kind)))
	p.on_mana_gain = func(seat: int, colour: int, total: int, gained: int) -> void: gains.append("gain %d %s %d +%d" % [seat, Gem.name_of(colour), total, gained])
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	await p.play(ref.take_updates(0), ref.view_for(0))
	# `_fixed_anchor` puts seat 0's blue row at (120, 20) and its yellow row at (140, 20).
	eq(targets, [str(Vector2(120, 20)), str(Vector2(140, 20))], "wave 1's motes head for Mason's blue row, wave 2's for his yellow row")
	eq(gains, ["swap", "match", "clear", "fall", "gain 0 blue 3 +3", "match", "clear", "fall", "gain 0 yellow 6 +6", "turn_end", "turn"],
		"each gain lands once, with the event's total and amount, during its wave's fall and before the turn ends")


## The fallback: with no `anchor_for` nothing flies and each gain comes through `on_mana` at its
## clear, as before the effects. Bug: motes made with no target, or the gain lost.
func test_without_anchor_for_no_mote_flies_and_mana_lands_at_the_clear() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(true)
	p.speed = FAST
	p.bind_boards(_board_views())
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.reset(ref.view_for(0))
	var motes: Array[int] = []
	var heard: Array[String] = []
	p.beat_finished.connect(func(kind: StringName) -> void: motes.append(overlay.mote_count()))
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void: heard.append(String(kind)))
	p.on_mana = func(seat: int, colour: int, total: int) -> void: heard.append("mana %d %s %d" % [seat, Gem.name_of(colour), total])
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	await p.play(ref.take_updates(0), ref.view_for(0))
	eq(motes.max(), 0, "no mote was made in any beat")
	eq(heard.slice(0, 8), ["swap", "match", "clear", "mana 0 blue 3", "fall", "match", "clear", "mana 0 yellow 6"],
		"each gain comes through on_mana as its wave clears")


## `animate = false`: the update lands with no node added, no particle, mote or shape, no idle motion
## and no turn look. Bug: effects spawned when animation is off, or the active-board look shown.
func test_with_animation_off_no_effect_is_made() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var p: Presenter = _presenter(false)
	var views: Array[BoardView] = _board_views()
	p.bind_boards(views)
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	p.reset(ref.view_for(0))
	var before: int = get_child_count()
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	await p.play(ref.take_updates(0), ref.view_for(0))
	eq([get_child_count(), p.get_child_count(), overlay.get_child_count()], [before, 0, 0], "no node was added")
	eq([p.peak_particles, overlay.mote_count(), p.effects_idle()], [0, 0, true], "no particle, mote or shape was made")
	eq([views[0].idle_motion, views[0].turn_look, views[1].turn_look], [false, BoardView.LOOK_NONE, BoardView.LOOK_NONE], "no idle motion and no turn look")


## Bug: a count that stops one short of its value, or a pulse that changes the value.
func test_mana_bar_pulse_and_count_to_end_on_the_exact_value() -> void:
	var bar: ManaBar = BAR_SCENE.instantiate()
	add_child(bar)
	bar.set_fill(3, 30)
	bar.pulse()
	bar.count_to(17)
	eq(bar.target(), 17, "the count is heading for 17")
	await _until_idle(bar)
	eq([bar.value, bar.max_value, bar.fx_idle()], [17, 30, true], "3 counts up to exactly 17 of 30 and the pulse ends")
	bar.drop_to(9)
	await _until_idle(bar)
	eq([bar.value, bar.fx_idle()], [9, true], "a drop to 9 ends on 9 once its pale band has drained")


## Bug: the row's number or bar stops short of the gain, or a hit leaves HP or Guard one off.
func test_seat_panel_gain_and_hit_end_on_the_exact_values() -> void:
	var panel: SeatPanel = SEAT_SCENE.instantiate()
	add_child(panel)
	var seat: SeatData = SeatData.from_class(ClassLoader.load_class(&"mason"))
	seat.mana = PackedInt32Array([3, 0, 0, 0])
	seat.guard = 5
	panel.show_seat(seat, PackedInt32Array([20, 20, 30, 30]), PackedInt32Array([Gem.GREEN, Gem.YELLOW, Gem.RED, Gem.BLUE]), "Mason", null)
	panel.gain_mana(Gem.RED, 12, 20, 9)
	panel.take_hit(66, 70, 0, 4, 5)
	await _until_panel_idle(panel)
	var red: Control = panel.get_node("Info/Mana2")
	var red_bar: ManaBar = red.get_node("Bar")
	var red_text: Label = red.get_node("Value")
	var hp_bar: ManaBar = panel.get_node("Info/HpRow/Bar")
	var hp_text: Label = panel.get_node("Info/HpRow/Value")
	var guard_row: Control = panel.get_node("Info/GuardRow")
	eq([red_bar.value, red_text.text], [12, "12/20"], "red counts from 3 to exactly 12 of 20")
	eq([hp_bar.value, hp_text.text], [66, "66/70"], "HP ends on 66 of 70")
	eq(guard_row.visible, false, "Guard counted down to 0 and its mark is gone")


## A status one seat puts on the other flies there: Fencer's Daze on Mason sets off from Fencer's
## portrait toward Mason's and arrives through `on_status` as it lands, 0.24 s on (14 to 16 frames at
## 1/60 s). Riposte, which Fencer puts on itself, arrives the frame its beat starts. Bug: a Daze that
## pops before anything flies, flies the wrong way, or a status on the caster that waits on a flight.
func test_a_status_put_on_the_other_seat_flies_from_the_casters_portrait_and_arrives_as_it_lands() -> void:
	var p: Presenter = _presenter(true)
	p.fixed_step = 1.0 / 60.0
	p.bind_boards(_board_views())
	var overlay: FxOverlay = _overlay()
	p.bind_overlay(overlay)
	p.anchor_for = _fixed_anchor
	p.reset(SeatView.build(_state(TWO_WAVES, FENCER_BOARD, 6, 11), FENCER, []))
	var started: Array[int] = [0]
	var arrived: Array[String] = []
	var waited: Array[int] = []
	var routes: Array[Array] = []
	p.beat_started.connect(func(kind: StringName, _d: Dictionary) -> void:
		if kind == Beat.STATUS:
			started[0] = Engine.get_process_frames())
	p.on_status = func(seat: int, key: StringName, count: int) -> void:
		arrived.append("%d %s %d" % [seat, key, count])
		waited.append(Engine.get_process_frames() - started[0])
		routes.append_array(overlay.flyer_routes())
	var feint: Array[GameEvent] = [
		GameEvent.make(GameEvent.CAST, FENCER, -1, &"feint", 0, {"skill": &"feint", "slot": 3, "paid": PackedInt32Array([0, 0, 0, 0])}),
		GameEvent.make(GameEvent.STATUS, MASON, -1, &"feint", 0, {"name": GameEvent.STATUS_DAZE, "turns": 1, "on": true})]
	await p.play(feint)
	var riposte: Array[GameEvent] = [
		GameEvent.make(GameEvent.CAST, FENCER, -1, &"riposte", 0, {"skill": &"riposte", "slot": 2, "paid": PackedInt32Array([0, 0, 0, 0])}),
		GameEvent.make(GameEvent.STATUS, FENCER, -1, &"riposte", 0, {"name": GameEvent.STATUS_RIPOSTE, "turns": 3, "on": true})]
	await p.play(riposte)
	eq(arrived, ["0 daze 1", "1 riposte 3"], "Daze 1 arrives on Mason, Riposte 3 on Fencer")
	# `_fixed_anchor` puts a portrait at (60, 30 + 5 * seat): Fencer's at (60, 35), Mason's at (60, 30).
	eq(routes, [[Vector2(60, 35), Vector2(60, 30)]], "one icon flew, for the Daze, from Fencer's portrait to Mason's; none for Riposte")
	is_true(waited.size() == 2 and waited[0] >= 14 and waited[0] <= 16, "the Daze arrives 14 to 16 frames after its beat starts (waited %s)" % str(waited))
	is_true(waited.size() == 2 and waited[1] == 0, "Riposte arrives the frame its beat starts (waited %s)" % str(waited))


## Guard rising pops the Guard mark: `on_status(seat, &"guard", new total)`, before its `+N` float; Guard
## falling under a hit sends no pop. Mason at Guard 5 gains 8, then a Strike of 3 takes 3 of the 13.
## Bug: the pop missing, sent with the gain instead of the total, or sent for a loss.
func test_guard_rising_arrives_as_a_guard_pop_with_the_new_total_and_a_loss_does_not() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	st.seats[MASON].guard = 5
	var p: Presenter = _presenter(true)
	p.speed = FAST
	p.reset(SeatView.build(st, MASON, []))
	var heard: Array[String] = []
	p.on_status = func(seat: int, key: StringName, count: int) -> void: heard.append("status %d %s %d" % [seat, key, count])
	p.on_float = func(seat: int, text: String, kind: StringName) -> void: heard.append("float %d %s %s" % [seat, text, kind])
	var events: Array[GameEvent] = [
		GameEvent.make(GameEvent.GUARD, MASON, -1, &"bulwark", 0, {"amount": 8, "total": 13}),
		GameEvent.make(GameEvent.DAMAGE, MASON, -1, &"lunge", 0, {"amount": 3, "absorbed": 3, "hp": 70, "guard": 10, "source": GameEvent.DAMAGE_STRIKE})]
	await p.play(events)
	eq(heard, ["status 0 guard 13", "float 0 +8 guard_up", "float 0 -3 guard"], "the pop with Guard 13 and +8, then the hit's -3 with no pop")


## A gain outside a match (a steal's taker) lands through `on_mana_gain` with its amount, so the row
## flashes and shows `+N`; the loser's drop comes through `on_mana`. Bug: the gain sent as a plain set
## with no flash, or the loss sent as a gain.
func test_a_gain_outside_a_match_comes_through_on_mana_gain_and_a_loss_through_on_mana() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	st.seats[FENCER].mana = PackedInt32Array([6, 0, 0, 0])
	var p: Presenter = _presenter(true)
	p.speed = FAST
	p.reset(SeatView.build(st, MASON, []))
	var heard: Array[String] = []
	p.on_mana = func(seat: int, colour: int, total: int) -> void: heard.append("set %d %s %d" % [seat, Gem.name_of(colour), total])
	p.on_mana_gain = func(seat: int, colour: int, total: int, gained: int) -> void: heard.append("gain %d %s %d +%d" % [seat, Gem.name_of(colour), total, gained])
	var steal: Array[GameEvent] = [
		GameEvent.make(GameEvent.MANA, FENCER, -1, &"steal_skill", 0, {"colour": Gem.RED, "amount": -4, "total": 2, "lost": 0, "from": GameEvent.MANA_STEAL}),
		GameEvent.make(GameEvent.MANA, MASON, -1, &"steal_skill", 0, {"colour": Gem.RED, "amount": 4, "total": 4, "lost": 0, "from": GameEvent.MANA_STEAL})]
	await p.play(steal)
	eq(heard.slice(0, 2), ["set 1 red 2", "gain 0 red 4 +4"], "Fencer's red drops to 2 as a set; Mason's rises to 4 as a gain of 4")


## Property over every gem and mark sprite: the waiting board's copy keeps the sprite's shape, draws each
## pixel in a colour of the sprite itself or of the UI palette, never lighter than the pixel it replaces,
## and changes at least one pixel. Bug: a blend or tint that leaves the palette, a step the wrong way, a
## changed outline, or a copy that changes nothing.
func test_the_waiting_look_steps_each_sprite_down_its_own_colours() -> void:
	var textures: Array[Texture2D] = [Pal.GEM_RED, Pal.GEM_BLUE, Pal.GEM_GREEN, Pal.GEM_YELLOW, Pal.GEM_SKULL,
		BoardView.TEX_STONE, BoardView.TEX_LOCK, BoardView.TEX_FUSE, BoardView.TEX_FOG, BoardView.TEX_MARK_CELL]
	var problems: Array[String] = []
	for tex: Texture2D in textures:
		var src: Image = _rgba(tex)
		var dim: Image = _rgba(BoardView.dimmed(tex))
		var allowed: Dictionary = {}
		for c: Color in BoardView.UI_RAMP:
			allowed[c] = true
		for y: int in range(src.get_height()):
			for x: int in range(src.get_width()):
				if src.get_pixel(x, y).a > 0.0:
					allowed[Color(src.get_pixel(x, y), 1.0)] = true
		var changed: int = 0
		for y: int in range(src.get_height()):
			for x: int in range(src.get_width()):
				var a: Color = src.get_pixel(x, y)
				var b: Color = dim.get_pixel(x, y)
				if (a.a > 0.0) != (b.a > 0.0):
					problems.append("%s (%d,%d): the shape changed" % [tex.resource_path, x, y])
				elif a.a > 0.0:
					if not allowed.has(Color(b, 1.0)):
						problems.append("%s (%d,%d): %s is off the palette" % [tex.resource_path, x, y, b.to_html(false)])
					elif b.get_luminance() > a.get_luminance():
						problems.append("%s (%d,%d): %s is lighter than %s" % [tex.resource_path, x, y, b.to_html(false), a.to_html(false)])
					if Color(b, 1.0) != Color(a, 1.0):
						changed += 1
		if changed == 0:
			problems.append("%s: no pixel changed" % tex.resource_path)
	eq(problems.slice(0, 5), [] as Array[String], "every dimmed sprite keeps its shape and its palette and only gets darker")


## The screen redraws the whole panel the moment a play ends, often while a gain is still counting. A
## redraw with the value the count heads for leaves the count alone: red counts 3 to 12, the panel is
## redrawn with 12 a frame in, and from then on the number never goes back and ends on 12. Bug: the redraw
## snaps the text to 12 and the count writes 7, 9, 10 after it.
func test_a_redraw_mid_count_with_the_counts_own_end_never_moves_the_number_back() -> void:
	var panel: SeatPanel = SEAT_SCENE.instantiate()
	add_child(panel)
	var seat: SeatData = SeatData.from_class(ClassLoader.load_class(&"mason"))
	var caps: PackedInt32Array = PackedInt32Array([20, 20, 30, 30])
	var order: PackedInt32Array = PackedInt32Array([Gem.GREEN, Gem.YELLOW, Gem.RED, Gem.BLUE])
	seat.mana = PackedInt32Array([3, 0, 0, 0])
	panel.show_seat(seat, caps, order, "Mason", null)
	var red_text: Label = panel.get_node("Info/Mana2/Value")
	panel.gain_mana(Gem.RED, 12, 20, 9)
	await get_tree().process_frame
	seat.mana = PackedInt32Array([12, 0, 0, 0])
	panel.show_seat(seat, caps, order, "Mason", null)
	var shown: Array[int] = [int(red_text.text.get_slice("/", 0))]
	var started: int = Time.get_ticks_msec()
	while not panel.fx_idle() and Time.get_ticks_msec() - started < 5000:
		await get_tree().process_frame
		shown.append(int(red_text.text.get_slice("/", 0)))
	var backwards: Array[String] = []
	for k: int in range(1, shown.size()):
		if shown[k] < shown[k - 1]:
			backwards.append("%d then %d" % [shown[k - 1], shown[k]])
	eq(backwards, [] as Array[String], "after the redraw the number only counts up (shown %s)" % str(shown))
	eq(red_text.text, "12/20", "and ends on 12 of 20")


## A popped mark shows at once with its count, and once the pop ends the panel draws its icon again.
## Bug: a chip that waits for the end of the beat, shows the old count, or an icon left hidden.
func test_pop_status_shows_the_mark_with_its_count_at_once_and_ends_with_its_icon_shown() -> void:
	var panel: SeatPanel = SEAT_SCENE.instantiate()
	add_child(panel)
	var seat: SeatData = SeatData.from_class(ClassLoader.load_class(&"mason"))
	panel.show_seat(seat, PackedInt32Array([20, 20, 30, 30]), PackedInt32Array([Gem.GREEN, Gem.YELLOW, Gem.RED, Gem.BLUE]), "Mason", null)
	var chip: Control = panel.get_node("Side/Chips/Daze")
	var count: Label = chip.get_node("Count")
	var icon: Control = chip.get_node("Icon")
	panel.pop_status(&"daze", 2)
	eq([chip.visible, count.text, panel.fx_idle()], [true, "2", false], "Daze 2 shows the moment it lands, popping")
	await _until_panel_idle(panel)
	eq([panel.fx_idle(), icon.self_modulate.a], [true, 1.0], "the pop ended and the icon is drawn again")


# --- pixel checks (windowed only) ----------------------------------------------------------------

## Bug: the two-pass draw (backgrounds, then contents) or the effect plumbing changes what a board
## with no effect looks like.
func pixels_board_with_no_effect_matches_the_reference_drawn_before_animation_support() -> void:
	_pixel_fixture()
	var img: Image = await _capture()
	eq(_first_diff(img, _reference()), "", "a board view with no effect draws the same pixels as before animation support")


## Bug: an effect, the strip override, a sprite or the shake survives `clear_fx`.
func pixels_clear_fx_returns_every_pixel_to_the_reference() -> void:
	var views: Array[BoardView] = _pixel_fixture()
	var big: BoardView = views[0]
	var fx: BoardView.CellFx = BoardView.CellFx.new()
	fx.offset = Vector2i(5, -7)
	fx.inset = Vector2i(2, 2)
	fx.flash = 1.0
	fx.alpha = 0.5
	fx.digit_lift = 2
	big.set_cell_fx(Vector2i(1, 1), fx)
	var gone: BoardView.CellFx = BoardView.CellFx.new()
	gone.hidden = true
	big.set_cell_fx(Vector2i(0, 0), gone)
	var other: BoardView.CellFx = BoardView.CellFx.new()
	other.show = Cell.make(Gem.SKULL, Mark.STONE, 3)
	views[2].set_cell_fx(Vector2i(1, 1), other)
	big.set_strip_fx(2, Gem.NONE)
	big.add_sprite(Gem.RED, Vector2i(100, 10), 1.0, 0.5)
	views[1].set_shake(Vector2i(2, -1))
	var with_fx: Image = await _capture()
	is_true(_first_diff(with_fx, _reference()) != "", "the effects change the picture (else the next check proves nothing)")
	for v: BoardView in views:
		v.clear_fx()
	var img: Image = await _capture()
	eq(_first_diff(img, _reference()), "", "after clear_fx every pixel is back to the reference")


## Bug: an effect on one cell redraws its neighbours differently (a background drawn over them, the
## wrong cell offset).
func pixels_a_flash_on_one_cell_changes_only_that_cell() -> void:
	var views: Array[BoardView] = _pixel_fixture()
	var fx: BoardView.CellFx = BoardView.CellFx.new()
	fx.flash = 1.0
	views[0].set_cell_fx(Vector2i(2, 2), fx)
	var flashed: BoardView.CellFx = BoardView.CellFx.new()
	flashed.flash = 1.0
	views[0].set_cell_fx(Vector2i(4, 1), flashed)
	var img: Image = await _capture()
	var box: Rect2i = _diff_box(img, _reference())
	# Board at (8, 8): cell (4, 1), a Lock, spans x 8+4+96 = 108..131, y 8+30+24 = 62..85, and its gem
	# x 112..127, y 66..81. Cell (2, 2) is empty, so it has nothing to flash.
	is_true(box.has_area() and Rect2i(112, 66, 16, 16).encloses(box),
		"only pixels of the Locked gem at (4, 1) change (changed box %s)" % box)


## Bug: an animated play leaves the boards drawn differently from a plain redraw of the same view.
func pixels_a_played_update_ends_on_the_same_pixels_as_a_plain_redraw() -> void:
	var st: DuelState = _state(TWO_WAVES, FENCER_BOARD, 4, 7)
	Dsl.script_columns(st.boards[MASON], ["BYGBR", "YR", "SB", "G", "Y"] as Array[String])
	var ref: Referee = _referee_from(st)
	var views: Array[BoardView] = _board_views()
	var p: Presenter = _presenter(true)
	p.speed = 4.0
	p.bind_boards(views)
	p.reset(ref.view_for(0))
	ref.submit(MASON, Commands.swap(Vector2i(0, 2), Vector2i(1, 2)))
	await p.play(ref.take_updates(0), ref.view_for(0))
	var played: Image = await _capture()
	for b: int in range(2):
		views[b].set_board(ref.view_for(0).boards[b])
	var plain: Image = await _capture()
	eq(_first_diff(played, plain), "", "the boards after play() match a plain redraw of the final view")


# --- fixtures ------------------------------------------------------------------------------------

## Mason's board for the hand-built swaps: no standing match; (0,2)-(1,2) makes blue 3 in column 0.
const TWO_WAVES: String = """
	R G B R G
	Y R G B R
	G B R G B
	B G Y R G
	B Y Y G R"""


func _presenter(animated: bool) -> Presenter:
	var p: Presenter = Presenter.new()
	p.animate = animated
	add_child(p)
	return p


## The effect overlay at the screen's origin, over everything this test adds before it.
func _overlay() -> FxOverlay:
	var o: FxOverlay = OVERLAY_SCENE.instantiate()
	add_child(o)
	return o


## A fixed point per seat and target: a mana row of gem `colour` at (100 + 10 * colour, 20 + 5 * seat),
## anything else at (60, 30 + 5 * seat).
func _fixed_anchor(seat: int, what: StringName, colour: int) -> Vector2:
	if what == Presenter.AT_MANA:
		return Vector2(100 + 10 * colour, 20 + 5 * seat)
	return Vector2(60, 30 + 5 * seat)


func _rgba(tex: Texture2D) -> Image:
	var img: Image = Image.new()
	img.copy_from(tex.get_image())
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Waits frames until the bar's effects end, 5 s at most.
func _until_idle(bar: ManaBar) -> void:
	var started: int = Time.get_ticks_msec()
	while not bar.fx_idle() and Time.get_ticks_msec() - started < 5000:
		await get_tree().process_frame


func _until_panel_idle(panel: SeatPanel) -> void:
	var started: int = Time.get_ticks_msec()
	while not panel.fx_idle() and Time.get_ticks_msec() - started < 5000:
		await get_tree().process_frame


func _board_views() -> Array[BoardView]:
	var out: Array[BoardView] = []
	for b: int in range(2):
		var v: BoardView = BOARD_SCENE.instantiate()
		v.board_index = b
		v.position = Vector2(8 + 216 * b, 8)
		add_child(v)
		out.append(v)
	return out


func _ai(player_seed: int) -> DuelPlayer:
	var script: GDScript = load(AI_PATH)
	var made: Object = script.new(player_seed, {})
	return made as DuelPlayer


## A real duel on the class files and default rules, Mason in seat 0 for even seeds, Fencer for odd.
func _duel(s: int) -> Referee:
	var ids: Array[StringName] = [&"mason", &"fencer"]
	if s % 2 != 0:
		ids.reverse()
	var ref: Referee = Referee.new()
	ref.setup(ids, s)
	ref.take_updates(0)
	ref.take_updates(1)
	return ref


## Mason (seat 0, to move) and Fencer on 5x5 boards from the DSL, in `run` and `turn`.
func _state(mason: String, fencer: String, run: int, turn: int) -> DuelState:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var boards: Array[BoardData] = [Dsl.parse(mason, MASON), Dsl.parse(fencer, FENCER)]
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var st: DuelState = DuelState.make(classes, boards, seats, _rules())
	st.first = MASON
	st.active = MASON
	st.turn = turn
	st.run = run
	return st


func _referee_from(st: DuelState) -> Referee:
	var d: Duel = Duel.new()
	d.setup_state(st)
	var ref: Referee = Referee.new()
	ref.setup_duel(d)
	ref.take_updates(0)
	ref.take_updates(1)
	return ref


## The design numbers, fixed here so tuning `data/rules.json` never moves these tests.
func _rules() -> GameRules:
	return GameRules.from_dict({"board_cols": 5, "board_rows": 5, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": 300, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


## The DSL text as `Dsl.dump` writes it.
func _text(board: String) -> String:
	return Dsl.dump(Dsl.parse(board))


func _kinds(beats: Array[Beat]) -> Array:
	var out: Array = []
	for b: Beat in beats:
		out.append(String(b.kind))
	return out


func _waves(beats: Array[Beat]) -> Array:
	var out: Array = []
	for b: Beat in beats:
		out.append(b.wave)
	return out


func _types(beat: Beat) -> Array:
	var out: Array = []
	for e: GameEvent in beat.events:
		out.append(String(e.type))
	return out


func _same_board(a: BoardData, b: BoardData) -> bool:
	if a == null or b == null or a.cells.size() != b.cells.size():
		return false
	for i: int in range(a.cells.size()):
		if not a.cells[i].equals(b.cells[i]):
			return false
	return a.next_row() == b.next_row()


## Starts `play` and waits on frames until it ends; past `limit_ms` it skips. Returns the milliseconds
## it ran.
func _play_within(p: Presenter, update: Array[GameEvent], view: SeatView, limit_ms: int) -> int:
	var started: int = Time.get_ticks_msec()
	p.play(update, view)
	while p.is_playing():
		if Time.get_ticks_msec() - started > limit_ms:
			p.skip()
			await p.finished
			break
		await get_tree().process_frame
	return Time.get_ticks_msec() - started


# --- the pixel fixture ---------------------------------------------------------------------------

## Three board views covering every cell kind the view draws: plain gems, an empty cell, Stone with
## one and two digits, Lock, Fuse, Fog, a column with no next gem, and the cursor, legal and outline
## overlays.
func _pixel_fixture() -> Array[BoardView]:
	var big: BoardData = Dsl.parse("""
		R B G Y S R B G
		B Rs3 Y G Bl2 S G Y
		G Y .. R Y Gf3 R B
		Y G R Ro2 B Y S R
		S R B G Y R Gs12 B
		R Y G B S Bl1 Y G
		B G Yf1 R G B R S
		G B R Y R G B Y""")
	_set_next(big, [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW, Gem.SKULL, Gem.RED, Gem.BLUE, Gem.GREEN])
	var row: BoardData = Dsl.parse("Rf3 Bf3 Gf3 Yf3 Sf3")
	_set_next(row, [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW, Gem.SKULL])
	var small: BoardData = Dsl.parse("""
		Rl10 .. Bs1
		.. Yo9 ..
		S G Bf10""")
	_set_next(small, [Gem.YELLOW, Gem.NONE, Gem.RED])
	var views: Array[BoardView] = []
	var spots: Array[Vector2] = [Vector2(8, 8), Vector2(220, 8), Vector2(220, 80)]
	var datas: Array[BoardData] = [big, row, small]
	for i: int in range(3):
		var v: BoardView = BOARD_SCENE.instantiate()
		v.position = spots[i]
		add_child(v)
		v.set_board(datas[i])
		views.append(v)
	views[0].selected = Vector2i(3, 4)
	views[0].legal = {Vector2i(1, 7): true, Vector2i(4, 0): true}
	var column: Array[Vector2i] = [Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3)]
	views[0].outline = column
	return views


func _set_next(b: BoardData, gems: Array[int]) -> void:
	for c: int in range(gems.size()):
		b.streams[c].next = gems[c]


func _capture() -> Image:
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _reference() -> Image:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(REF_PATH))
	img.convert(Image.FORMAT_RGBA8)
	return img


## "" when the images match, else the first differing pixel.
func _first_diff(a: Image, b: Image) -> String:
	if a.get_size() != b.get_size():
		return "size %s against %s" % [a.get_size(), b.get_size()]
	for y: int in range(a.get_height()):
		for x: int in range(a.get_width()):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				return "(%d, %d) is %s, reference %s" % [x, y, a.get_pixel(x, y).to_html(), b.get_pixel(x, y).to_html()]
	return ""


## The smallest rectangle holding every differing pixel; empty when none differ.
func _diff_box(a: Image, b: Image) -> Rect2i:
	var lo: Vector2i = Vector2i(a.get_width(), a.get_height())
	var hi: Vector2i = Vector2i(-1, -1)
	for y: int in range(a.get_height()):
		for x: int in range(a.get_width()):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE)


func _write_ref() -> void:
	_off_screen()
	_pixel_fixture()
	var img: Image = await _capture()
	var err: int = img.save_png(ProjectSettings.globalize_path(REF_PATH))
	print("wrote %s (%dx%d): %d" % [REF_PATH, img.get_width(), img.get_height(), err])
	print("SPIKE RESULT: %s" % ("PASS" if err == OK else "FAIL"))
	get_tree().quit(0 if err == OK else 1)
