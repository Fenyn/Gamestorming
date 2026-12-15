extends Node
## Scene smoke for the sound layer. Audio does not play headless, so these test the decisions: which
## file, at what pitch, in what order, and which limits drop a request. Hand-built sequences use a
## fixture of audio data written here, so a tuning pass on data/audio.json does not move them; the
## data checks read the real file. Run:
##   godot --headless --path gemellion res://tests/scenes/audio_smoke.tscn
## It prints `N checks, M failures` and `SPIKE RESULT: PASS` or `SPIKE RESULT: FAIL <n>`, then quits.

const Screen = preload("res://scripts/duel/duel_screen.gd")
const Presenter = preload("res://scripts/duel/presenter.gd")
const Beat = preload("res://scripts/duel/anim/beat.gd")
const SoundPlan = preload("res://scripts/audio/sound_plan.gd")
const MusicHub = preload("res://scripts/audio/music_hub.gd")
const DuelAudio = preload("res://scripts/audio/duel_audio.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")
const SCENE: PackedScene = preload("res://scenes/duel/duel.tscn")
const DUEL_AUDIO: PackedScene = preload("res://scenes/audio/duel_audio.tscn")
const UI_AUDIO: PackedScene = preload("res://scenes/audio/ui_audio.tscn")
const TITLE: PackedScene = preload("res://scenes/menu/title.tscn")
const SETUP: PackedScene = preload("res://scenes/menu/setup.tscn")
const SETTINGS: PackedScene = preload("res://scenes/menu/settings.tscn")
const LEFT: int = MOUSE_BUTTON_LEFT

## What the fixture lets each beat kind ask for.
const FIXTURE_BEATS: Dictionary = {
	"swap": ["swap"], "match": ["stone_crack"], "clear": ["match", "match_big", "skull_hit"],
	"fall": ["land"], "cast": ["cast", "cast_heavy", "blocked", "reflected"],
	"place": ["stone_place", "lock_place", "fuse_place"], "convert": ["convert", "convert_skull"],
	"remove": ["harvest", "shatter", "skull_hit"], "reset": ["count_set"],
	"damage": ["strike", "guard_absorb"], "guard": ["guard_gain"], "mend": ["mend"],
	"mana": ["steal", "mana_gain"], "status": ["ward_up", "daze"], "surge": ["surge"],
	"extra_turn": ["extra_turn"], "turn_end": [], "tick": ["count_tick", "stone_thaw"],
	"blast": ["fuse_blast"], "reshuffle": ["reshuffle"], "turn": ["turn_change"],
	"duel_over": [], "pass": ["pass"],
}
const EXTRA_MOMENTS: Array[String] = ["cant", "ui_hover", "ui_press", "ui_back", "win", "lose", "draw"]

var checks: int = 0
var failures: Array[String] = []


func _ready() -> void:
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var names: Array[String] = []
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = str(m["name"])
		if n.begins_with("test_") and (only == "" or n.contains(only)):
			names.append(n)
	for n: String in names:
		await call(n)
	print("%d checks, %d failures" % [checks, failures.size()])
	for f: String in failures:
		print("FAIL ", f)
	if failures.is_empty():
		print("SPIKE RESULT: PASS")
	else:
		print("SPIKE RESULT: FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


# --- helpers -----------------------------------------------------------------------------------

func eq(actual: Variant, expected: Variant, msg: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


func is_true(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func near(actual: float, expected: float, msg: String) -> void:
	checks += 1
	if absf(actual - expected) > 0.001:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


## Audio data with known numbers: one file per moment, except Match (two files, +0.5 pitch a wave,
## up to 2.0) and Match big (+0.25 a wave).
func fixture() -> Dictionary:
	var sounds: Dictionary = {}
	var moments: Array[String] = EXTRA_MOMENTS.duplicate()
	for kind: String in FIXTURE_BEATS.keys():
		for m: String in FIXTURE_BEATS[kind]:
			moments.append(m)
	for m: String in moments:
		sounds[m] = {"files": [m + ".ogg"], "volume_db": -6.0, "pitch": 1.0, "priority": 1}
	sounds["match"] = {"files": ["m1.ogg", "m2.ogg"], "volume_db": -6.0, "pitch": 1.0, "pitch_step": 0.5, "pitch_max": 2.0, "priority": 1}
	sounds["match_big"] = {"files": ["big.ogg"], "volume_db": -6.0, "pitch": 1.0, "pitch_step": 0.25, "pitch_max": 2.0, "priority": 1}
	return {
		"limits": {"voices": 4, "same_sound_gap_ms": 50},
		"rules": {"big_line": 4, "heavy_cast_cost": 12, "back_buttons": ["Leave"]},
		"sounds": sounds,
		"beats": FIXTURE_BEATS,
		"music": {"fade_seconds": 0.1, "tracks": {
			"a": {"files": ["a.ogg"], "volume_db": -6.0},
			"b": {"files": ["b1.ogg", "b2.ogg"], "volume_db": -6.0}}},
	}


## One second of silence, so a voice stays busy for 1000 ms.
func silence() -> AudioStreamWAV:
	var w: AudioStreamWAV = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = 8000
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8000)
	w.data = bytes
	return w


## The sound layer on a bare presenter, loaded with `fix` and a silent stream for each of its files.
func make_layer(fix: Dictionary) -> Array[Node]:
	var host: Node = Node.new()
	add_child(host)
	var presenter: Node = Presenter.new()
	presenter.name = "Presenter"
	host.add_child(presenter)
	var layer: Node = DUEL_AUDIO.instantiate()
	layer.plan = SoundPlan.new(fix)
	host.add_child(layer)
	var sounds: Dictionary = fix["sounds"]
	for m: String in sounds.keys():
		var files: Array = sounds[m]["files"]
		for f: String in files:
			layer.streams[f] = silence()
	return [host, presenter, layer]


func ev(type: StringName, seat: int, wave: int, data: Dictionary) -> GameEvent:
	return GameEvent.make(type, seat, seat, &"swap", wave, data)


func beat(kind: StringName, events: Array[GameEvent], wave: int = 0, size: int = 0) -> Beat:
	var b: Beat = Beat.new()
	b.kind = kind
	b.events = events
	b.wave = wave
	b.size = size
	b.seat = 1
	b.board = 1
	return b


func clear_beat(wave: int, size: int) -> Beat:
	var removed: Array[GameEvent] = [ev(GameEvent.REMOVED, 1, wave, {"cells": [Vector2i(0, 7)] as Array[Vector2i], "reason": GameEvent.REMOVED_MATCH})]
	return beat(Beat.CLEAR, removed, wave, size)


## Plays `beats` through the presenter's signals the way a play does, 1000 ms apart, then `finished`.
func play_beats(layer: Node, presenter: Node, beats: Array[Beat]) -> void:
	presenter.last_beats = beats
	for b: Beat in beats:
		layer.fake_now_ms += 1000
		presenter.beat_started.emit(b.kind, b.signal_data())
	presenter.finished.emit()


## [moment, file, pitch] of each request in `layer.last_requests`.
func asked(layer: Node) -> Array[Array]:
	var out: Array[Array] = []
	for r: Dictionary in layer.last_requests:
		out.append([str(r["moment"]), str(r["file"]), float(r["pitch"])])
	return out


func moments_of(requests: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in requests:
		out.append(str(r["moment"]))
	return out


func req(file: String, priority: int) -> Array[Dictionary]:
	return [{"moment": &"x", "file": file, "volume_db": -6.0, "pitch": 1.0, "priority": priority, "wave": 0}]


func played(layer: Node) -> Array[bool]:
	var out: Array[bool] = []
	for r: Dictionary in layer.last_requests:
		out.append(bool(r["played"]))
	return out


func hub_ready() -> MusicHub:
	var hub: MusicHub = MusicHub.of(get_tree()) as MusicHub
	while not hub.is_inside_tree():
		await get_tree().process_frame
	hub.plan = SoundPlan.new()
	hub.last_requests.clear()
	return hub


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func make_screen(anim: String, speed: float) -> Screen:
	var s: Screen = SCENE.instantiate()
	s.autostart = false
	s.animation = anim
	s.speed_scale = speed
	add_child(s)
	var r: Referee = Referee.new()
	var ids: Array[StringName] = [&"mason", &"fencer"]
	r.setup(ids, 11)
	var who: Array[StringName] = [Session.HUMAN, Session.HUMAN]
	s.start_with(r, who, 11)
	return s


func screen_layer(s: Screen) -> Node:
	return s.get_node("DuelAudio")


## Plays one command picked by `rng` through the screen's own handlers, then waits for the play to end.
func play_one(s: Screen, picker: RandomPlayer) -> void:
	var seat: int = s.referee.active_seat()
	var pick: Dictionary = picker.choose(s.referee, seat)
	if Commands.is_swap(pick):
		s.on_cell(seat, Commands.cell(pick, "a"), LEFT)
		s.on_cell(seat, Commands.cell(pick, "b"), LEFT)
	elif Commands.is_cast(pick):
		var slot: int = Commands.slot_of(pick)
		s.on_skill(slot)
		if Commands.has_anchor(pick):
			var board: int = seat if s.defs[seat].skill(slot).anchor == SkillDef.ANCHOR_OWN_CELL else 1 - seat
			s.on_cell(board, Commands.cell(pick, "anchor"), LEFT)
	else:
		s.on_pass()
	var frames: int = 0
	while s.is_busy() and frames < 3000:
		await get_tree().process_frame
		frames += 1


## An adjacent pair on `seat`'s board that is not among its options.
func illegal_pair(r: Referee, seat: int) -> Array[Vector2i]:
	var legal: Array[Dictionary] = r.options_for(seat)
	for row: int in range(8):
		for col: int in range(7):
			var a: Vector2i = Vector2i(col, row)
			var b: Vector2i = Vector2i(col + 1, row)
			var listed: bool = false
			for o: Dictionary in legal:
				if Commands.same(o, Commands.swap(a, b)):
					listed = true
			if not listed:
				return [a, b]
	return []


# --- the data file -----------------------------------------------------------------------------

## Bug: a typo or a swapped-out file leaves a name in data/audio.json that loads as nothing, and the
## moment plays silence.
func test_every_file_named_in_the_audio_data_exists_and_loads_as_a_stream() -> void:
	var data: Dictionary = SoundPlan.load_data()
	var bad: Array[String] = []
	var sounds: Dictionary = data["sounds"]
	for moment: String in sounds.keys():
		var files: Array = sounds[moment]["files"]
		for f: String in files:
			if not (load(SoundPlan.SFX_DIR + f) is AudioStream):
				bad.append(moment + ":" + f)
	var tracks: Dictionary = data["music"]["tracks"]
	for track: String in tracks.keys():
		var files: Array = tracks[track]["files"]
		for f: String in files:
			if not (load(SoundPlan.MUSIC_DIR + f) is AudioStream):
				bad.append(track + ":" + f)
	eq(bad, [] as Array[String], "every sound and track file loads as an AudioStream")


## Bug: a new beat kind is added to the presenter and nobody decides what it sounds like.
func test_every_beat_kind_is_mapped_or_listed_silent_in_the_audio_data() -> void:
	var beats: Dictionary = SoundPlan.load_data()["beats"]
	var missing: Array[String] = []
	var constants: Dictionary = Beat.new().get_script().get_script_constant_map()
	for k: String in constants.keys():
		if typeof(constants[k]) == TYPE_STRING_NAME and not beats.has(String(constants[k])):
			missing.append(String(constants[k]))
	eq(missing, [] as Array[String], "every Beat kind has an entry in data/audio.json beats, empty when silent on purpose")


## Bug: a beat lists a moment that has no sound entry, so the beat asks for it and nothing plays.
func test_every_moment_a_beat_lists_has_a_sound_with_files() -> void:
	var data: Dictionary = SoundPlan.load_data()
	var sounds: Dictionary = data["sounds"]
	var beats: Dictionary = data["beats"]
	var empty: Array[String] = []
	for kind: String in beats.keys():
		for m: String in beats[kind]:
			var entry: Dictionary = sounds.get(m, {})
			var files: Array = entry.get("files", [])
			if files.is_empty():
				empty.append(kind + ":" + m)
	eq(empty, [] as Array[String], "each listed moment has at least one file")


# --- what a beat asks for ----------------------------------------------------------------------

## Bug: the cascade pitch does not rise, rises from the wrong wave, or the files do not rotate; a line
## of 4 gets the plain match sound; a hit or a cast or a blast is not heard.
func test_a_hand_built_update_asks_for_the_expected_files_in_order_with_the_wave_pitch() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	var swapped: Array[GameEvent] = [ev(GameEvent.SWAPPED, 1, 0, {"a": Vector2i(0, 0), "b": Vector2i(1, 0)})]
	var hit: Array[GameEvent] = [ev(GameEvent.DAMAGE, 0, 0, {"amount": 4, "absorbed": 0, "hp": 56, "guard": 0, "source": GameEvent.DAMAGE_STRIKE})]
	var cast: Array[GameEvent] = [ev(GameEvent.CAST, 1, 0, {"skill": &"lunge", "slot": 1, "paid": PackedInt32Array([6, 0, 0, 6])})]
	var blast: Array[GameEvent] = [ev(GameEvent.FUSE_BLAST, 1, 0, {"cell": Vector2i(2, 2)})]
	var beats: Array[Beat] = [
		beat(Beat.SWAP, swapped),
		clear_beat(1, 3), clear_beat(2, 3), clear_beat(3, 3),
		clear_beat(1, 4),
		beat(Beat.DAMAGE, hit),
		beat(Beat.CAST, cast),
		beat(Beat.BLAST, blast),
	]
	play_beats(layer, parts[1], beats)
	var want: Array[Array] = [
		["swap", "swap.ogg", 1.0],
		["match", "m1.ogg", 1.0], ["match", "m2.ogg", 1.5], ["match", "m1.ogg", 2.0],
		["match_big", "big.ogg", 1.0],
		["strike", "strike.ogg", 1.0],
		["cast_heavy", "cast_heavy.ogg", 1.0],
		["fuse_blast", "fuse_blast.ogg", 1.0],
	]
	eq(asked(layer), want, "swap, three waves rising 1.0 to 2.0 with the files alternating, a line of 4, a Strike, a 12-cost cast, a blast")
	parts[0].free()


## Bug: the pitch keeps climbing past the cap and the sound turns shrill in a long cascade.
func test_cascade_pitch_stops_at_the_moments_pitch_max() -> void:
	var plan: SoundPlan = SoundPlan.new(fixture())
	eq(plan.request(&"match", 2)["pitch"], 1.5, "wave 2 is one step up")
	eq(plan.request(&"match", 3)["pitch"], 2.0, "wave 3 reaches the cap exactly")
	eq(plan.request(&"match", 4)["pitch"], 2.0, "wave 4 would be 2.5 and stays at 2.0")


## Bug: the table of what each beat asks for drifts: a rule is applied at the wrong edge or to the
## wrong beat. Each row is one beat and what it must ask for, in order.
func test_each_beat_kind_asks_for_its_own_moments() -> void:
	var plan: SoundPlan = SoundPlan.new(fixture())
	var rows: Array[Array] = [
		[Beat.SWAP, {}, ["swap"]],
		[Beat.MATCH, {"cracked": 0}, []],
		[Beat.MATCH, {"cracked": 2}, ["stone_crack"]],
		[Beat.CLEAR, {"size": 3}, ["match"]],
		[Beat.CLEAR, {"size": 4}, ["match_big"]],
		[Beat.CLEAR, {"size": 4, "skull": 2}, ["match_big", "skull_hit"]],
		[Beat.FALL, {}, ["land"]],
		[Beat.CAST, {"paid": PackedInt32Array([6, 5, 0, 0])}, ["cast"]],
		[Beat.CAST, {"paid": PackedInt32Array([6, 6, 0, 0])}, ["cast_heavy"]],
		[Beat.CAST, {"paid": PackedInt32Array([2, 0, 0, 0]), "blocked": true}, ["cast", "blocked"]],
		[Beat.CAST, {"paid": PackedInt32Array([2, 0, 0, 0]), "reflected": true}, ["cast", "reflected"]],
		[Beat.PLACE, {"mark": Mark.STONE}, ["stone_place"]],
		[Beat.PLACE, {"mark": Mark.LOCK}, ["lock_place"]],
		[Beat.PLACE, {"mark": Mark.FUSE}, ["fuse_place"]],
		[Beat.PLACE, {"mark": Mark.FOG}, []],
		[Beat.CONVERT, {"gem": Gem.SKULL}, ["convert_skull"]],
		[Beat.CONVERT, {"gem": Gem.RED}, ["convert"]],
		[Beat.REMOVE, {"reason": GameEvent.REMOVED_HARVEST}, ["harvest"]],
		[Beat.REMOVE, {"reason": GameEvent.REMOVED_SHATTER}, ["shatter"]],
		[Beat.RESET, {}, ["count_set"]],
		[Beat.DAMAGE, {"amount": 5, "absorbed": 0}, ["strike"]],
		[Beat.DAMAGE, {"amount": 5, "absorbed": 2}, ["strike", "guard_absorb"]],
		[Beat.DAMAGE, {"amount": 3, "absorbed": 3}, ["guard_absorb"]],
		[Beat.GUARD, {}, ["guard_gain"]],
		[Beat.MEND, {}, ["mend"]],
		[Beat.MANA, {"from": GameEvent.MANA_STEAL}, ["steal"]],
		[Beat.MANA, {"from": GameEvent.MANA_GAIN}, ["mana_gain"]],
		[Beat.STATUS, {"name": GameEvent.STATUS_WARD, "on": true}, ["ward_up"]],
		[Beat.STATUS, {"name": GameEvent.STATUS_RIPOSTE, "on": true}, ["ward_up"]],
		[Beat.STATUS, {"name": GameEvent.STATUS_DAZE, "on": true}, ["daze"]],
		[Beat.STATUS, {"name": GameEvent.STATUS_WARD, "on": false}, []],
		[Beat.SURGE, {}, ["surge"]],
		[Beat.EXTRA_TURN, {}, ["extra_turn"]],
		[Beat.TURN_END, {}, []],
		[Beat.TICK, {"thawed": 0}, ["count_tick"]],
		[Beat.TICK, {"thawed": 1}, ["count_tick", "stone_thaw"]],
		[Beat.BLAST, {}, ["fuse_blast"]],
		[Beat.RESHUFFLE, {}, ["reshuffle"]],
		[Beat.TURN, {}, ["turn_change"]],
		[Beat.DUEL_OVER, {}, []],
		[Beat.PASS, {}, ["pass"]],
	]
	var wrong: Array[String] = []
	for row: Array in rows:
		var info: Dictionary = row[1]
		var got: Array[String] = moments_of(plan.requests_for(row[0], info))
		var expected: Array[String] = []
		for m: String in row[2]:
			expected.append(m)
		if got != expected:
			wrong.append("%s %s asked %s, wanted %s" % [row[0], str(info), str(got), str(expected)])
	eq(wrong, [] as Array[String], "every row asks for what its beat should")


## Bug: emptying a beat's list in the data does not silence it.
func test_a_moment_missing_from_a_beats_list_is_not_asked_for() -> void:
	var fix: Dictionary = fixture()
	var beats: Dictionary = fix["beats"].duplicate()
	beats["swap"] = []
	fix["beats"] = beats
	var plan: SoundPlan = SoundPlan.new(fix)
	eq(plan.requests_for(Beat.SWAP, {}).size(), 0, "swap is listed as silent, so it asks for nothing")
	eq(plan.requests_for(Beat.FALL, {}).size(), 1, "a beat that is still listed still asks")


## Bug: the skull damage a clear scored lives in the beat's events, not in the beat's lead event, so
## it is never heard; or a Stone cracked in a match wave is silent.
func test_skull_damage_and_cracked_stones_inside_a_beat_are_heard() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	var removed: GameEvent = ev(GameEvent.REMOVED, 1, 1, {"cells": [Vector2i(0, 7)] as Array[Vector2i], "reason": GameEvent.REMOVED_MATCH})
	var skull: GameEvent = ev(GameEvent.DAMAGE, 0, 1, {"amount": 3, "absorbed": 0, "hp": 57, "guard": 0, "source": GameEvent.DAMAGE_SKULL})
	var matched: GameEvent = ev(GameEvent.MATCHED, 1, 1, {"cells": [Vector2i(0, 7)] as Array[Vector2i], "colour": Gem.RED, "size": 3})
	var cracked: GameEvent = ev(GameEvent.CRACKED, 1, 1, {"cell": Vector2i(1, 7), "gem": Gem.RED})
	var scoring: Array[GameEvent] = [removed, skull]
	var matching: Array[GameEvent] = [matched, cracked]
	var plain: Array[GameEvent] = [matched]
	play_beats(layer, parts[1], [beat(Beat.CLEAR, scoring, 1, 3), beat(Beat.MATCH, matching, 1, 3), beat(Beat.MATCH, plain, 1, 3)])
	eq(moments_of(layer.last_requests), ["match", "skull_hit", "stone_crack"] as Array[String], "the clear asks for the match sound then the skull hit; the wave that cracked a Stone asks for the crack; the one that did not asks for nothing")
	parts[0].free()


## Bug: the layer does not forget the last update's beats, so the next update's beat is matched with
## a stale one and a line of 5 plays the plain match sound.
func test_the_second_update_reads_its_own_beats_not_the_first_ones() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	play_beats(layer, parts[1], [clear_beat(1, 3)])
	layer.last_requests.clear()
	play_beats(layer, parts[1], [clear_beat(1, 5)])
	eq(moments_of(layer.last_requests), ["match_big"] as Array[String], "the second update's line of 5 is a big match")
	parts[0].free()


# --- limits ------------------------------------------------------------------------------------

## Bug: a big cascade starts every sound and stacks dozens of voices.
func test_a_burst_of_ten_different_sounds_starts_only_four() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	layer.fake_now_ms = 5000
	for i: int in range(10):
		layer.streams["s%d.ogg" % i] = silence()
		layer.play_requests(req("s%d.ogg" % i, 1))
	eq(played(layer), [true, true, true, true, false, false, false, false, false, false] as Array[bool], "four voices start, the other six are dropped")
	eq(layer.last_requests.size(), 10, "all ten were still asked for, so the log shows what was dropped")
	parts[0].free()


## Bug: the same file starts twice inside 50 ms and doubles in loudness; or the gap is too long.
func test_the_same_sound_is_dropped_inside_50_ms_and_starts_again_at_50() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	layer.streams["pop.ogg"] = silence()
	layer.fake_now_ms = 1000
	layer.play_requests(req("pop.ogg", 1))
	layer.fake_now_ms = 1049
	layer.play_requests(req("pop.ogg", 1))
	layer.fake_now_ms = 1050
	layer.play_requests(req("pop.ogg", 1))
	eq(played(layer), [true, false, true] as Array[bool], "0 ms starts, 49 ms is dropped, 50 ms starts")
	parts[0].free()


## Bug: with all voices busy a louder sound (a blast) waits behind quiet ones, or an equal one steals.
func test_a_full_pool_gives_way_only_to_a_higher_priority() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	layer.fake_now_ms = 2000
	for i: int in range(4):
		layer.streams["f%d.ogg" % i] = silence()
		layer.play_requests(req("f%d.ogg" % i, 1))
	layer.streams["equal.ogg"] = silence()
	layer.streams["low.ogg"] = silence()
	layer.streams["high.ogg"] = silence()
	layer.fake_now_ms = 2100
	layer.play_requests(req("equal.ogg", 1))
	layer.play_requests(req("low.ogg", 0))
	layer.play_requests(req("high.ogg", 3))
	eq(played(layer), [true, true, true, true, false, false, true] as Array[bool], "equal and lower priority are dropped; the higher one takes a voice")


## Bug: a voice never frees, so after the first burst nothing plays; or it frees a moment early.
func test_a_voice_frees_when_its_sound_has_ended() -> void:
	var parts: Array[Node] = make_layer(fixture())
	var layer: Node = parts[2]
	layer.fake_now_ms = 3000
	for i: int in range(4):
		layer.streams["g%d.ogg" % i] = silence()
		layer.play_requests(req("g%d.ogg" % i, 1))
	layer.streams["late.ogg"] = silence()
	layer.fake_now_ms = 3999
	layer.play_requests(req("late.ogg", 1))
	layer.fake_now_ms = 4000
	layer.play_requests(req("late.ogg", 1))
	eq(played(layer), [true, true, true, true, false, true] as Array[bool], "one ms before the 1 s sounds end the new one is dropped; at 1000 ms it plays")
	parts[0].free()


# --- the real data through a real duel ---------------------------------------------------------

## Bug: a command that plays as motion makes no sound, or a sound request raises an error in a real
## duel (a missing file, a bad pitch, a stale beat).
func test_every_command_of_a_seeded_duel_asks_for_a_sound_with_animation_on() -> void:
	var s: Screen = make_screen("normal", 40.0)
	var layer: Node = screen_layer(s)
	var picker: RandomPlayer = RandomPlayer.new(7)
	var silent: Array[int] = []
	var commands: int = 0
	for i: int in range(14):
		if s.referee.is_over():
			break
		layer.last_requests.clear()
		await play_one(s, picker)
		commands += 1
		if layer.last_requests.is_empty():
			silent.append(i)
	is_true(commands >= 10, "the duel ran at least 10 commands (%d)" % commands)
	eq(silent, [] as Array[int], "no command was silent")
	s.free()


## Bug: with Animation off the presenter sends no beats, and a burst of sounds for the whole update
## is asked for anyway.
func test_animation_off_asks_for_no_game_sound() -> void:
	var s: Screen = make_screen("off", 1.0)
	var layer: Node = screen_layer(s)
	var picker: RandomPlayer = RandomPlayer.new(7)
	for i: int in range(6):
		await play_one(s, picker)
	eq(layer.last_requests.size(), 0, "six commands with Animation off asked for no sound")
	s.free()


## Bug: a skipped play keeps asking for the sounds of the beats it jumped over.
func test_skipping_a_play_stops_its_sound_requests() -> void:
	var s: Screen = make_screen("normal", 1.0)
	var layer: Node = screen_layer(s)
	var picker: RandomPlayer = RandomPlayer.new(7)
	var seat: int = s.referee.active_seat()
	var pick: Dictionary = picker.choose(s.referee, seat)
	layer.last_requests.clear()
	if Commands.is_swap(pick):
		s.on_cell(seat, Commands.cell(pick, "a"), LEFT)
		s.on_cell(seat, Commands.cell(pick, "b"), LEFT)
	await get_tree().process_frame
	s.skip_play()
	var at_skip: int = layer.last_requests.size()
	var frames: int = 0
	while s.is_busy() and frames < 600:
		await get_tree().process_frame
		frames += 1
	eq(s.is_busy(), false, "the skipped play ended")
	is_true(layer.last_requests.size() <= at_skip + 1, "after the skip at most the beat in flight asked for a sound (%d at skip, %d after)" % [at_skip, layer.last_requests.size()])
	s.free()


# --- music -------------------------------------------------------------------------------------

func music_fixture(hub: MusicHub) -> void:
	hub.plan = SoundPlan.new(fixture())
	hub.streams = {"music:a.ogg": silence(), "music:b1.ogg": silence(), "music:b2.ogg": silence()}
	hub.wanted = &""
	hub.starts = 0
	hub.current_file = ""


## Bug: a screen that shares the track restarts it from the top on every scene change.
func test_asking_for_the_track_already_playing_does_not_restart_it() -> void:
	var hub: MusicHub = await hub_ready()
	music_fixture(hub)
	hub.play_track(&"a")
	await wait(0.4)
	eq(hub.starts, 1, "the first request started the track")
	hub.play_track(&"a")
	hub.play_track(&"a")
	await wait(0.4)
	eq(hub.starts, 1, "two more requests for the same track started nothing")
	eq(hub.current_file, "a.ogg", "the same file plays")
	hub.plan = SoundPlan.new()
	hub.streams = {}


## Bug: a different track never replaces the playing one, or a track with two files always starts with
## the first.
func test_asking_for_another_track_switches_and_a_two_file_track_rotates() -> void:
	var hub: MusicHub = await hub_ready()
	music_fixture(hub)
	hub.play_track(&"b")
	await wait(0.4)
	eq(hub.current_file, "b1.ogg", "the first start of b plays its first file")
	hub.play_track(&"a")
	await wait(0.4)
	eq(hub.current_file, "a.ogg", "asking for a switches to its file")
	hub.play_track(&"b")
	await wait(0.4)
	eq(hub.current_file, "b2.ogg", "the next start of b plays its second file")
	eq(hub.starts, 3, "three starts in all")
	hub.plan = SoundPlan.new()
	hub.streams = {}


## Bug: a screen forgets to ask for its track, so the music stays on the last one.
func test_the_duel_and_the_menus_ask_for_their_tracks() -> void:
	var hub: MusicHub = await hub_ready()
	hub.wanted = &""
	var title: Control = TITLE.instantiate()
	add_child(title)
	eq(hub.wanted, &"menu", "the title asks for the menu track")
	title.free()
	hub.wanted = &""
	var setup: Control = SETUP.instantiate()
	add_child(setup)
	eq(hub.wanted, &"menu", "the setup screen asks for the menu track")
	setup.free()
	hub.wanted = &""
	var settings: Control = SETTINGS.instantiate()
	settings.dev = true
	add_child(settings)
	eq(hub.wanted, &"menu", "the settings screen asks for the menu track")
	settings.free()
	hub.wanted = &""
	var s: Screen = make_screen("off", 1.0)
	eq(hub.wanted, &"duel", "the duel screen asks for the duel track")
	s.free()


# --- button sounds -----------------------------------------------------------------------------

func click(button: Button) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = LEFT
	e.pressed = true
	button.gui_input.emit(e)


## Bug: a button makes the wrong sound, a shut button is silent when clicked, or an open one plays the
## can't-do sound.
func test_buttons_play_press_back_hover_and_cant_through_the_hub() -> void:
	var hub: MusicHub = await hub_ready()
	hub.plan = SoundPlan.new(fixture())
	var root: Control = Control.new()
	add_child(root)
	var go: Button = Button.new()
	go.name = "Go"
	root.add_child(go)
	var leave: Button = Button.new()
	leave.name = "Leave"
	root.add_child(leave)
	var shut: Button = Button.new()
	shut.name = "Shut"
	shut.disabled = true
	root.add_child(shut)
	var ui: Node = UI_AUDIO.instantiate()
	ui.track = &""
	root.add_child(ui)
	go.pressed.emit()
	leave.pressed.emit()
	go.mouse_entered.emit()
	click(shut)
	eq(moments_of(hub.last_requests), ["ui_press", "ui_back", "ui_hover", "cant"] as Array[String], "press, back (a button named in rules.back_buttons), hover, and a click on a shut button")
	hub.last_requests.clear()
	click(go)
	eq(hub.last_requests.size(), 0, "a click on an open button asks for no can't-do sound")
	root.free()
	hub.plan = SoundPlan.new()


## Bug: a skill button also clicks when pressed, so a cast sounds like a menu button.
func test_a_skill_button_press_plays_no_menu_click() -> void:
	var hub: MusicHub = await hub_ready()
	var s: Screen = make_screen("off", 1.0)
	hub.last_requests.clear()
	var b: Button = s.get_node("Kit/Left0")
	b.pressed.emit()
	eq(moments_of(hub.last_requests), ["cant"] as Array[String], "pressing a shut skill button asks only for the can't-do sound, not a menu click")
	s.free()


## Bug: an illegal swap is silent, or a legal one plays the can't-do sound.
func test_a_refused_click_asks_for_cant_and_a_legal_swap_does_not() -> void:
	var hub: MusicHub = await hub_ready()
	var s: Screen = make_screen("off", 1.0)
	var pair: Array[Vector2i] = illegal_pair(s.referee, 0)
	hub.last_requests.clear()
	s.on_cell(0, pair[0], LEFT)
	s.on_cell(0, pair[1], LEFT)
	eq(moments_of(hub.last_requests), ["cant"] as Array[String], "the illegal pair asked for the can't-do sound")
	hub.last_requests.clear()
	var legal: Dictionary = {}
	for o: Dictionary in s.referee.options_for(0):
		if Commands.is_swap(o):
			legal = o
			break
	s.on_cell(0, Commands.cell(legal, "a"), LEFT)
	s.on_cell(0, Commands.cell(legal, "b"), LEFT)
	eq(moments_of(hub.last_requests).has("cant"), false, "a legal swap asked for no can't-do sound")
	s.free()


## Bug: the win and lose jingles are swapped, a computer win plays the lose jingle, or a draw is a win.
func test_the_end_jingle_follows_who_won_and_who_is_a_person() -> void:
	var one: Array[int] = [0]
	var both: Array[int] = [0, 1]
	var none: Array[int] = []
	eq(DuelAudio.jingle_for(0, one), &"win", "the person's seat won")
	eq(DuelAudio.jingle_for(1, one), &"lose", "the computer's seat won")
	eq(DuelAudio.jingle_for(1, both), &"win", "two people: the winner is a person")
	eq(DuelAudio.jingle_for(0, none), &"win", "two computers: someone won")
	eq(DuelAudio.jingle_for(-1, one), &"draw", "no winner is a draw")


# --- volume ------------------------------------------------------------------------------------

## Bug: 0 does not mute (or a later raise leaves the mute on), or the steps are not even in level.
func test_volume_steps_reach_the_bus_levels_and_zero_mutes() -> void:
	var music: int = AudioServer.get_bus_index("Music")
	var sfx: int = AudioServer.get_bus_index("SFX")
	is_true(music >= 0 and sfx >= 0, "the bus layout has Music and SFX (%d, %d)" % [music, sfx])
	SettingsStore.apply_audio({"music": 0, "sound": 10})
	eq(AudioServer.is_bus_mute(music), true, "Music at 0 is muted")
	eq(AudioServer.is_bus_mute(sfx), false, "Sound at 10 is not muted")
	near(AudioServer.get_bus_volume_db(sfx), 0.0, "Sound at 10 is full volume")
	SettingsStore.apply_audio({"music": 5, "sound": 1})
	eq(AudioServer.is_bus_mute(music), false, "Music raised from 0 to 5 is no longer muted")
	near(AudioServer.get_bus_volume_db(music), -6.0206, "Music at 5 is half amplitude, -6.02 dB")
	near(AudioServer.get_bus_volume_db(sfx), -20.0, "Sound at 1 is a tenth of the amplitude, -20 dB")
	SettingsStore.apply_audio(SettingsStore.defaults())
