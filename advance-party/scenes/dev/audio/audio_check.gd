## Checks the sound director against the real sim, the real bus layout and the real sound table.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --headless --path advance-party --quit-after 600 res://scenes/dev/audio/audio_check.tscn
## Ends with "SPIKE RESULT: PASS" or "SPIKE RESULT: FAIL (n)". The director's clock is stepped by
## hand (auto_process off), so every gap and timer below is exact. Nothing is heard.
extends Node

const SoundTable = preload("res://scripts/audio/sound_table.gd")
const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const DIRECTOR_SCENE: PackedScene = preload("res://scenes/audio/sound_director.tscn")
const CONTRACTS_PATH: String = "res://docs/contracts.md"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const BUSES: Array[StringName] = [&"Suit", &"World", &"Ambience", &"UI"]

# Worked out by hand from data/planet.json: Pressure starts at 0.6 kPa and Soft suit asks for 6.3.
const START_KPA: float = 0.6
const SOFT_SUIT_KPA: float = 6.3
const MID_KPA: float = 3.45
# Contracts section 7 lists these 25 event types (refilled, ate and the two goal events came after the first pass).
const EVENT_TYPE_COUNT: int = 25


class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()


var _catcher: ErrorCatcher = ErrorCatcher.new()
var _failures: int = 0
var _listener: Node3D = null
var _current: Node = null


func _init() -> void:
	OS.add_logger(_catcher)


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Game.paused = true
	_listener = Node3D.new()
	_listener.name = "Listener"
	add_child(_listener)
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _run() -> void:
	_t_table_files()
	_t_levels()
	_t_machine_rows()
	_t_event_rows()
	_t_event_routing()
	_t_burst_and_pool()
	_t_positions()
	_t_machines()
	_t_machines_from_sim()
	_t_air_curve()
	_t_beds()
	_t_stings()
	_t_goals()
	_t_ui()
	_t_player()
	_t_survival()
	_t_hands()
	_t_buses()
	_t_sim_null()
	_t_no_errors()
	print("SPIKE RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


# --- helpers ------------------------------------------------------------------------------------

func _director() -> Node:
	if _current != null:
		remove_child(_current)
		_current.free()
	AtmoGlobals.set_value(&"planet_pressure", START_KPA)
	AtmoGlobals.set_value(&"stage_rain", 0.0)
	AtmoGlobals.set_value(&"sun_factor", 1.0)
	_listener.position = Vector3.ZERO
	_current = DIRECTOR_SCENE.instantiate()
	_current.set("auto_process", false)
	_current.set("player_path", NodePath("../Listener"))
	add_child(_current)
	return _current


func _fresh_sim(options: Dictionary) -> Sim:
	var sim: Sim = Sim.new_game(Game.data, options)
	Game.replace_sim(sim)
	return sim


func _emit(type: StringName, fields: Dictionary = {}) -> void:
	var e: Dictionary = fields.duplicate()
	e["type"] = type
	e["tick"] = 0
	EventBus.sim_event.emit(e)


func _run_for(d: Node, steps: int, delta: float) -> void:
	for i: int in range(steps):
		d.call(&"advance", delta)


func _count(d: Node, cue_id: StringName) -> int:
	return int(d.call(&"play_count", cue_id))


func _total_plays(d: Node) -> int:
	var n: int = 0
	for id: StringName in SoundTable.CUES:
		n += _count(d, id)
	return n


## Peak of a 16-bit mono WAV source file, read from its bytes (the 44 byte header the builder writes).
func _wav_peak_db(path: String) -> float:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var peak: int = 0
	var i: int = 44
	var end: int = 44 + int(bytes.decode_u32(40))
	while i + 1 < end:
		peak = maxi(peak, absi(bytes.decode_s16(i)))
		i += 2
	return 20.0 * log(float(peak) / 32767.0) / log(10.0)


func _bus_volume(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _world_cutoff() -> float:
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"World"), 0) as AudioEffectLowPassFilter
	return lp.cutoff_hz


func _set_pressure(d: Node, kpa: float) -> void:
	AtmoGlobals.set_value(&"planet_pressure", kpa)
	d.call(&"advance", 60.0)


# --- tables -------------------------------------------------------------------------------------

# Bug caught: a typo or a file that was never copied leaves a cue silent in the game.
func _t_table_files() -> void:
	var bad: Array[String] = []
	for id: StringName in SoundTable.CUES:
		var path: String = SoundTable.cue_path(id)
		var row: Dictionary = SoundTable.cue(id)
		if not ResourceLoader.exists(path) or not (load(path) is AudioStream):
			bad.append("%s -> %s" % [id, path])
		if not BUSES.has(row["bus"]):
			bad.append("%s bus %s" % [id, row["bus"]])
		if float(row["pitch_min"]) > float(row["pitch_max"]) or float(row["gap"]) < 0.0:
			bad.append("%s pitch or gap" % id)
	for id: StringName in SoundTable.LOOPS:
		var path: String = SoundTable.loop_path(id)
		if not ResourceLoader.exists(path) or not (load(path) is AudioStream):
			bad.append("%s -> %s" % [id, path])
	_check("every cue and loop row points at a file that loads", bad.is_empty(), str(bad))

	# Bug caught: an import setting that turns a bed into a one-shot that stops after one pass.
	var thin: AudioStreamWAV = load(SoundTable.loop_path(&"wind_thin")) as AudioStreamWAV
	var full: AudioStreamWAV = load(SoundTable.loop_path(&"wind_full")) as AudioStreamWAV
	var breath: AudioStreamWAV = load(SoundTable.loop_path(&"breath")) as AudioStreamWAV
	_check("imported wind loops run forward over their whole 6 s and 8 s at 44100 Hz (to within 1 sample)",
		thin.loop_mode == AudioStreamWAV.LOOP_FORWARD and absi(thin.loop_end - 264600) <= 1 and full.loop_mode == AudioStreamWAV.LOOP_FORWARD and absi(full.loop_end - 352800) <= 1,
		"%d %d" % [thin.loop_end, full.loop_end])
	_check("the breath imports as a one-shot", breath.loop_mode == AudioStreamWAV.LOOP_DISABLED)

	# Bug caught: two stages sharing a sting, or a stage with none.
	var stage_ids: Array[StringName] = []
	for s: GameData.StageDef in Game.data.planet.stages:
		stage_ids.append(s.id)
	var files: Dictionary = {}
	var missing: Array[StringName] = []
	for sid: StringName in stage_ids:
		var cue_id: StringName = SoundTable.STING_CUES.get(sid, &"")
		if cue_id == &"" or SoundTable.cue(cue_id).is_empty():
			missing.append(sid)
		else:
			files[SoundTable.cue(cue_id)["file"]] = true
	_check("every stage has its own sting", missing.is_empty() and files.size() == stage_ids.size() and stage_ids.size() == 5,
		"stages %s, distinct files %d" % [stage_ids, files.size()])


# Bug caught: a machine added to data/ that hums at the default pitch because nobody gave it a row, or a row for a machine that is gone.
func _t_machine_rows() -> void:
	var unlisted: Array[StringName] = []
	for id: StringName in Game.data.machines:
		if not SoundTable.MACHINE_VOICES.has(id) and not SoundTable.MACHINE_SILENT.has(id):
			unlisted.append(id)
	var stale: Array[StringName] = []
	for id: Variant in SoundTable.MACHINE_VOICES.keys() + SoundTable.MACHINE_SILENT:
		if not Game.data.machines.has(id):
			stale.append(id)
	var both: Array[StringName] = []
	for id: StringName in SoundTable.MACHINE_SILENT:
		if SoundTable.MACHINE_VOICES.has(id):
			both.append(id)
	_check("every machine in data/ has a voice row or is listed silent", unlisted.is_empty() and stale.is_empty() and both.is_empty(),
		"unlisted %s stale %s both %s" % [unlisted, stale, both])
	var worst: float = -100.0
	for id: StringName in SoundTable.MACHINE_VOICES:
		var row: Dictionary = SoundTable.machine_voice(id)
		var loop_id: StringName = row.get("loop", &"machine_hum")
		if not SoundTable.LOOPS.has(loop_id) or not ResourceLoader.exists(SoundTable.loop_path(loop_id)):
			unlisted.append(id)
		worst = maxf(worst, float(row["volume_db"]) + float(SoundTable.loop(loop_id)["volume_db"]))
	_check("every voice loop exists and no voice is above -22 dB", unlisted.is_empty() and worst <= -22.0, "worst %.1f %s" % [worst, unlisted])
	var ex: Dictionary = SoundTable.machine_voice(&"water_extractor")
	var pump: Dictionary = SoundTable.machine_voice(&"water_pump")
	_check("the 2 kW water extractor uses the heater loop, 4 dB under the 6 kW water pump's level",
		ex.get("loop") == &"heater_hum" and is_equal_approx(float(ex["volume_db"]), -4.0) and is_equal_approx(float(pump["volume_db"]), 0.0) and not pump.has("loop"))


# Bug caught: a cue left at full level, which the thin-air mix is meant to avoid.
func _t_levels() -> void:
	var loud: Array[String] = []
	for id: StringName in SoundTable.CUES:
		if float(SoundTable.cue(id)["volume_db"]) > -8.0:
			loud.append("%s %.1f" % [id, float(SoundTable.cue(id)["volume_db"])])
	_check("every one-shot is at or under -8 dB", loud.is_empty(), str(loud))
	var bed_loud: Array[String] = []
	for id: StringName in SoundTable.LOOPS:
		var level: float = _wav_peak_db(SoundTable.loop_path(id)) + float(SoundTable.loop(id)["volume_db"])
		if level > -18.0:
			bed_loud.append("%s %.1f" % [id, level])
	_check("every bed peaks at or under -18 dB with its file peak counted", bed_loud.is_empty(), str(bed_loud))


# Bug caught: a new sim event shipped with no sound row and no reason.
func _t_event_rows() -> void:
	var f: FileAccess = FileAccess.open(CONTRACTS_PATH, FileAccess.READ)
	var lines: PackedStringArray = f.get_as_text().split("\n")
	var in_section: bool = false
	var types: Array[StringName] = []
	var re: RegEx = RegEx.create_from_string("`([a-z_]+)`")
	for line: String in lines:
		if line.begins_with("## 7. Events"):
			in_section = true
			continue
		if in_section and line.begins_with("## "):
			break
		if in_section and line.begins_with("| `"):
			var first_column: String = line.split("|")[1]
			for m: RegExMatch in re.search_all(first_column):
				types.append(StringName(m.get_string(1)))
	_check("contracts section 7 parses to 25 event types", types.size() == EVENT_TYPE_COUNT, "%d: %s" % [types.size(), types])
	var unrowed: Array[StringName] = []
	for t: StringName in types:
		var has_cue: bool = SoundTable.EVENT_CUES.has(t)
		var has_silence: bool = SoundTable.EVENT_SILENT.has(t)
		if has_cue == has_silence:
			unrowed.append(t)
		elif has_silence and String(SoundTable.EVENT_SILENT[t]).is_empty():
			unrowed.append(t)
		elif has_cue and SoundTable.cue(SoundTable.EVENT_CUES[t]).is_empty():
			unrowed.append(t)
	_check("every event type has exactly one row: a defined cue or a silent reason", unrowed.is_empty(), str(unrowed))
	var stale: Array[StringName] = []
	for t: Variant in SoundTable.EVENT_CUES.keys() + SoundTable.EVENT_SILENT.keys():
		if not types.has(t):
			stale.append(t)
	_check("no row names an event the contracts do not list", stale.is_empty(), str(stale))


# Bug caught: a table row that the director never reaches, or a silent row that makes a sound.
func _t_event_routing() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.call(&"advance", 0.0)
	var silent_leak: Array[StringName] = []
	var dead: Array[StringName] = []
	for t: StringName in SoundTable.EVENT_CUES:
		d.call(&"advance", 30.0)
		d.call(&"reset_stats")
		_emit(t, {"id": 1})
		d.call(&"advance", 0.0)
		var cue_id: StringName = SoundTable.EVENT_CUES[t]
		if _count(d, cue_id) != 1:
			dead.append(t)
	for t: StringName in SoundTable.EVENT_SILENT:
		d.call(&"advance", 30.0)
		d.call(&"reset_stats")
		_emit(t, {"id": 1})
		d.call(&"advance", 0.0)
		if _total_plays(d) != 0:
			silent_leak.append(t)
	_check("each cue event plays its row's cue once", dead.is_empty(), str(dead))
	_check("each silent event plays nothing", silent_leak.is_empty(), str(silent_leak))

	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	_emit(&"blackout", {"pack": 3, "items": {}})
	_check("a blackout that dropped a pack also plays pack_dropped", _count(d, &"blackout") == 1 and _count(d, &"pack_dropped") == 1)
	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	_emit(&"blackout", {"pack": 0, "items": {}})
	_check("a blackout with no pack drops no pack sound", _count(d, &"blackout") == 1 and _count(d, &"pack_dropped") == 0)


# Bug caught: a burst of events stacking into noise, and a pool that grows past its cap.
func _t_burst_and_pool() -> void:
	var d: Node = _director()
	d.call(&"advance", 0.0)
	d.call(&"reset_stats")
	for i: int in range(50):
		_emit(&"blueprint_progress", {"id": 1, "item": &"gear", "count": 1, "delivered": {}, "missing": {}})
		d.call(&"advance", 0.02)
	# part_delivered has a 0.2 s gap: plays at 0.00, 0.20, 0.40, 0.60 and 0.80 s.
	_check("50 identical events in one second play the 0.2 s cue 5 times", _count(d, &"part_delivered") == 5,
		"played %d" % _count(d, &"part_delivered"))

	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	for id: StringName in SoundTable.CUES:
		d.call(&"play_cue", id)
	var active: int = int(d.call(&"active_one_shots"))
	_check("one-shots sounding at once never pass the cap of 16", active == 16, "active %d" % active)

	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	var plain: Array[StringName] = [&"blueprint_placed", &"part_delivered", &"machine_built", &"machine_removed", &"machine_rotated",
		&"recipe_set", &"craft_queued", &"craft_done", &"craft_cancelled", &"ore_mined", &"research_started", &"research_done",
		&"dawn", &"dusk", &"pack_dropped", &"pack_recovered"]
	for id: StringName in plain:
		d.call(&"play_cue", id)
	_check("a full pool drops a plain cue", not bool(d.call(&"play_cue", &"eat")) and int(d.call(&"active_one_shots")) == 16)
	_check("a full pool lets a priority cue take the oldest voice", bool(d.call(&"play_cue", &"sting_thaw")) and int(d.call(&"active_one_shots")) == 16)


# Bug caught: sounds at the wrong place (origin corner instead of footprint centre, or no memory of a removed machine).
func _t_positions() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.call(&"advance", 0.0)
	_emit(&"blueprint_placed", {"id": 50, "def": &"assembler", "origin": Vector2i(4, 6), "rotation": 0, "needed": {}})
	var p: Dictionary = d.call(&"last_play", &"blueprint_placed")
	_check("a 3 by 3 blueprint at cell (4, 6) sounds at its centre (5.5, 0.5, 7.5)", p.get("pos") == Vector3(5.5, 0.5, 7.5), str(p))
	_check("a machine sound is on the World bus", p.get("bus") == &"World")
	d.call(&"advance", 1.0)
	_emit(&"built", {"id": 77, "def": &"smelter", "origin": Vector2i(10, 20), "rotation": 1})
	d.call(&"advance", 1.0)
	_emit(&"removed", {"id": 77, "def": &"smelter", "returned": {}})
	var r: Dictionary = d.call(&"last_play", &"machine_removed")
	_check("a removed machine sounds where it stood, (11, 0.5, 21)", r.get("pos") == Vector3(11.0, 0.5, 21.0), str(r))
	_emit(&"dawn", {"day": 1})
	var dawn: Dictionary = d.call(&"last_play", &"dawn")
	_check("an event with no entity plays flat on the Suit bus", dawn.get("pos") == null and dawn.get("bus") == &"Suit", str(dawn))
	d.call(&"advance", 1.0)
	_emit(&"rotated", {"id": 999, "rotation": 1})
	var rot: Dictionary = d.call(&"last_play", &"machine_rotated")
	_check("an entity the sim never heard of plays flat instead of failing", rot.get("pos") == null and _count(d, &"machine_rotated") == 1, str(rot))


# --- machines -----------------------------------------------------------------------------------

func _rows(count: int, def: StringName = &"drill") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(1, count + 1):
		out.append({"id": i, "def": def, "pos": Vector3(10.0 * float(i), 0.5, 0.0)})
	return out


# Bug caught: more than 8 voices, voices that stay on the first machines when the player walks, and clicks when a machine stops.
func _t_machines() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.set("machine_refresh_s", 1000.0)
	d.set("machine_fade_s", 0.4)
	d.call(&"advance", 0.0)
	d.call(&"refresh_machines_from", _rows(20))
	d.call(&"advance", 0.5)
	var ids: Array[int] = d.call(&"machine_voice_ids")
	_check("20 working machines get 8 voices, the 8 nearest", ids == [1, 2, 3, 4, 5, 6, 7, 8], str(ids))

	_listener.position = Vector3(200.0, 0.0, 0.0)
	d.call(&"refresh_machines_from", _rows(12))
	d.call(&"advance", 0.1)
	ids = d.call(&"machine_voice_ids")
	_check("after the listener walks to x 200, the voices are machines 5 to 12", ids == [5, 6, 7, 8, 9, 10, 11, 12], str(ids))
	_check("the voices that were left behind are still fading, never more than 12 in use", int(d.call(&"machine_voice_total")) <= 12 and ids.size() <= 8,
		"total %d" % int(d.call(&"machine_voice_total")))

	var previous: float = d.call(&"machine_voice_gain", 1)
	var max_drop: float = 0.0
	var removed_after: float = -1.0
	for i: int in range(8):
		d.call(&"advance", 0.1)
		var g: float = d.call(&"machine_voice_gain", 1)
		if g < 0.0:
			removed_after = previous
			break
		max_drop = maxf(max_drop, previous - g)
		previous = g
	_check("a machine that leaves the nearest 8 fades out in steps of at most 0.25, with no jump", max_drop <= 0.26, "largest drop %.3f" % max_drop)
	_check("its voice is released only once it has faded to 0.25 or less", removed_after >= 0.0 and removed_after <= 0.26, "gain before release %.3f" % removed_after)
	_check("after the fade only 8 voices remain", int(d.call(&"machine_voice_total")) == 8, "total %d" % int(d.call(&"machine_voice_total")))

	d.call(&"refresh_machines_from", [] as Array[Dictionary])
	var gains: Array[float] = []
	for i: int in range(5):
		d.call(&"advance", 0.1)
		gains.append(d.call(&"machine_voice_gain", 12))
	_check("a machine that stops fades 0.75, 0.5, 0.25, then is released", is_equal_approx(gains[0], 0.75) and is_equal_approx(gains[1], 0.5) and is_equal_approx(gains[2], 0.25) and gains[3] < 0.0,
		str(gains))

	d.call(&"refresh_machines_from", _rows(1))
	var start_gain: float = d.call(&"machine_voice_gain", 1)
	d.call(&"advance", 0.2)
	var half: float = d.call(&"machine_voice_gain", 1)
	d.call(&"advance", 0.2)
	var full: float = d.call(&"machine_voice_gain", 1)
	_check("a new voice fades in from 0 to 0.5 to 1 over 0.4 s", start_gain == 0.0 and is_equal_approx(half, 0.5) and is_equal_approx(full, 1.0),
		"%.2f %.2f %.2f" % [start_gain, half, full])

	_listener.position = Vector3.ZERO
	var tie: Array[Dictionary] = []
	for i: int in range(1, 11):
		tie.append({"id": i, "def": &"drill", "pos": Vector3(5.0, 0.5, 0.0)})
	var d2: Node = _director()
	d2.set("machine_refresh_s", 1000.0)
	d2.call(&"advance", 0.0)
	d2.call(&"refresh_machines_from", tie)
	var tie_ids: Array[int] = d2.call(&"machine_voice_ids")
	_check("ten machines at one distance: the 8 lowest ids win", tie_ids == [1, 2, 3, 4, 5, 6, 7, 8], str(tie_ids))

	var kinds: Array[Dictionary] = [
		{"id": 1, "def": &"drill", "pos": Vector3(1.0, 0.5, 0.0)},
		{"id": 2, "def": &"lab", "pos": Vector3(2.0, 0.5, 0.0)},
		{"id": 3, "def": &"crate", "pos": Vector3(3.0, 0.5, 0.0)},
	]
	var d3: Node = _director()
	d3.set("machine_refresh_s", 1000.0)
	d3.call(&"advance", 0.0)
	d3.call(&"refresh_machines_from", kinds)
	_check("a drill hums at 0.7, a lab at 1.5, an unlisted kind at 1.0",
		is_equal_approx(d3.call(&"machine_voice_pitch", 1), 0.7) and is_equal_approx(d3.call(&"machine_voice_pitch", 2), 1.5) and is_equal_approx(d3.call(&"machine_voice_pitch", 3), 1.0))


# Bug caught: the director reading the wrong field of the sim, so working machines never get a voice.
func _t_machines_from_sim() -> void:
	_fresh_sim(FREE)
	var placed: int = 0
	for x: int in [-44, -40, -36]:
		var r: Dictionary = Game.send(Cmd.place(&"drill", Vector2i(x, -22), 0))
		if bool(r["ok"]):
			placed += 1
	Game.step(10)
	var d: Node = _director()
	var rows: Array[Dictionary] = d.call(&"working_machines")
	_check("three drills on the iron deposit are working machines", placed == 3 and rows.size() == 3, "placed %d, rows %d" % [placed, rows.size()])
	if rows.size() == 3:
		var first: Dictionary = rows[0]
		_check("the first drill at (-44, -22) is centred on (-43, 0.5, -21)", first["def"] == &"drill" and first["pos"] == Vector3(-43.0, 0.5, -21.0), str(first))
	d.set("machine_refresh_s", 0.25)
	_listener.position = Vector3(-40.0, 0.0, -20.0)
	_run_for(d, 4, 0.25)
	_check("advance() hands those drills a voice by itself", (d.call(&"machine_voice_ids") as Array[int]).size() == 3)


# --- air ----------------------------------------------------------------------------------------

# Bug caught: the world opening up unevenly, a wrong end of the curve, or numbers fixed in code instead of the exports.
func _t_air_curve() -> void:
	_fresh_sim({})
	var d: Node = _director()
	_set_pressure(d, START_KPA)
	_check("at the start pressure the cutoff is the closed export, 350 Hz", is_equal_approx(_world_cutoff(), 350.0), "%.2f" % _world_cutoff())
	_check("at the start pressure the World bus is at the closed export, -18 dB", is_equal_approx(_bus_volume(&"World"), -18.0), "%.2f" % _bus_volume(&"World"))
	var loudest: float = -100.0
	for id: StringName in SoundTable.CUES:
		if SoundTable.cue(id)["bus"] == &"World":
			loudest = maxf(loudest, float(SoundTable.cue(id)["volume_db"]))
	loudest = maxf(loudest, float(SoundTable.loop(&"machine_hum")["volume_db"]))
	_check("at the start pressure no World sound reaches -30 dB", loudest + _bus_volume(&"World") <= -30.0, "loudest %.1f dB" % (loudest + _bus_volume(&"World")))

	var cut: Array[float] = []
	var vol: Array[float] = []
	for i: int in range(21):
		_set_pressure(d, START_KPA + (SOFT_SUIT_KPA - START_KPA) * float(i) / 20.0)
		cut.append(_world_cutoff())
		vol.append(_bus_volume(&"World"))
	var rising: bool = true
	for i: int in range(1, cut.size()):
		if cut[i] <= cut[i - 1] or vol[i] <= vol[i - 1]:
			rising = false
	_check("cutoff and World volume rise at every one of 20 pressure steps", rising, "cutoff %s" % str(cut.slice(0, 4)))
	_check("at the Soft suit threshold the cutoff is the open export, 20500 Hz", is_equal_approx(cut[20], 20500.0), "%.2f" % cut[20])
	_check("at the Soft suit threshold the World bus is at 0 dB", is_equal_approx(vol[20], 0.0), "%.4f" % vol[20])
	_check("at half way the cutoff is 2678.6 Hz and the volume -9 dB", absf(cut[10] - 2678.6) < 27.0 and absf(vol[10] + 9.0) < 0.01, "%.1f Hz, %.3f dB" % [cut[10], vol[10]])
	_set_pressure(d, 10.0)
	_check("above the threshold nothing changes", is_equal_approx(_world_cutoff(), 20500.0) and is_equal_approx(_bus_volume(&"World"), 0.0))

	_set_pressure(d, START_KPA)
	AtmoGlobals.set_value(&"planet_pressure", SOFT_SUIT_KPA)
	d.call(&"advance", 0.1)
	var o: float = d.call(&"air_openness")
	_check("a jump in pressure is smoothed: 0.1 s later the world is 0.0645 open", absf(o - 0.0645) < 0.002, "%.4f" % o)

	d.set("world_closed_cutoff_hz", 500.0)
	d.set("world_open_cutoff_hz", 10000.0)
	d.set("world_closed_db", -24.0)
	d.set("world_open_db", -3.0)
	_set_pressure(d, START_KPA)
	var closed_ok: bool = is_equal_approx(_world_cutoff(), 500.0) and is_equal_approx(_bus_volume(&"World"), -24.0)
	_set_pressure(d, SOFT_SUIT_KPA)
	var open_ok: bool = is_equal_approx(_world_cutoff(), 10000.0) and is_equal_approx(_bus_volume(&"World"), -3.0)
	_check("the four export values are the curve's ends", closed_ok and open_ok)


# Bug caught: wind that does not follow the air, rain that ignores the weather, patter on the wrong bus.
func _t_beds() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.set("night_wind_gain", 0.5)
	_set_pressure(d, START_KPA)
	_check("thin air: all thin wind, no full wind", is_equal_approx(d.call(&"bed_gain", &"wind_thin"), 1.0) and is_equal_approx(d.call(&"bed_gain", &"wind_full"), 0.0))
	_set_pressure(d, MID_KPA)
	_check("half way the two winds each sit at 0.7071", is_equal_approx(d.call(&"bed_gain", &"wind_thin"), 0.7071) and is_equal_approx(d.call(&"bed_gain", &"wind_full"), 0.7071),
		"%.4f %.4f" % [d.call(&"bed_gain", &"wind_thin"), d.call(&"bed_gain", &"wind_full")])
	_set_pressure(d, SOFT_SUIT_KPA)
	_check("full air: all full wind", is_equal_approx(d.call(&"bed_gain", &"wind_full"), 1.0) and absf(float(d.call(&"bed_gain", &"wind_thin"))) < 0.0001)
	AtmoGlobals.set_value(&"sun_factor", 0.0)
	d.call(&"advance", 60.0)
	_check("at night the wind is half as strong", is_equal_approx(d.call(&"bed_gain", &"wind_full"), 0.5), "%.4f" % d.call(&"bed_gain", &"wind_full"))

	AtmoGlobals.set_value(&"stage_rain", 1.0)
	d.call(&"advance", 60.0)
	_check("rain and helmet patter follow stage_rain up", is_equal_approx(d.call(&"bed_gain", &"rain"), 1.0) and is_equal_approx(d.call(&"bed_gain", &"rain_helmet"), 1.0))
	AtmoGlobals.set_value(&"stage_rain", 0.0)
	d.call(&"advance", 60.0)
	_check("and fall back to silence", float(d.call(&"bed_gain", &"rain")) < 0.001 and float(d.call(&"bed_gain", &"rain_helmet")) < 0.001)
	_check("the suit hum is always on", is_equal_approx(d.call(&"bed_gain", &"suit_hum"), 1.0))

	var helmet: AudioStreamPlayer = d.get_node("Beds/RainHelmet")
	var rain: AudioStreamPlayer = d.get_node("Beds/Rain")
	var hum: AudioStreamPlayer = d.get_node("Beds/SuitHum")
	var wind: AudioStreamPlayer = d.get_node("Beds/WindFull")
	var breath: AudioStreamPlayer = d.get_node("Beds/Breath")
	_check("helmet patter, suit hum and breath are on Suit; rain and wind on Ambience",
		helmet.bus == &"Suit" and hum.bus == &"Suit" and breath.bus == &"Suit" and rain.bus == &"Ambience" and wind.bus == &"Ambience")
	var wind_loop: AudioStreamWAV = wind.stream as AudioStreamWAV
	var breath_loop: AudioStreamWAV = breath.stream as AudioStreamWAV
	_check("the beds loop forward and the breath does not", wind_loop != null and wind_loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and breath_loop != null and breath_loop.loop_mode == AudioStreamWAV.LOOP_DISABLED)


# --- stage moments ------------------------------------------------------------------------------

# Bug caught: a sting that fires twice, the same sting for two stages, a sting on the muffled bus, a riser that never starts.
func _t_stings() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.call(&"advance", 0.0)
	var ids: Array[StringName] = [&"blue_sky", &"clouds", &"soft_suit", &"thaw", &"first_rain"]
	var all_once: bool = true
	var detail: Array[String] = []
	for sid: StringName in ids:
		d.call(&"advance", 30.0)
		d.call(&"reset_stats")
		EventBus.stage_sting.emit(sid)
		var cue_id: StringName = SoundTable.STING_CUES[sid]
		var requests: int = _count(d, &"sting_request")
		var bus: StringName = d.call(&"last_play", cue_id).get("bus", &"")
		if _count(d, cue_id) != 1 or requests != 1 or _total_plays(d) != 1 or bus != &"Suit":
			all_once = false
			detail.append("%s plays %d requests %d total %d bus %s" % [sid, _count(d, cue_id), requests, _total_plays(d), bus])
	_check("each stage_sting plays its own sting once, on the Suit bus, and nothing else", all_once, str(detail))
	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	EventBus.stage_sting.emit(&"no_such_stage")
	_check("a stage with no sting row plays nothing", _total_plays(d) == 0)
	EventBus.stage_moment_started.emit(&"thaw")
	_check("a moment starting plays the riser once", _count(d, &"stage_riser") == 1 and _total_plays(d) == 1)
	d.call(&"advance", 30.0)
	d.call(&"reset_stats")
	EventBus.stage_moment_finished.emit(&"thaw")
	_check("a moment finishing is silent", _total_plays(d) == 0)


# --- goals --------------------------------------------------------------------------------------

func _goal_step(tick: int) -> void:
	EventBus.sim_event.emit({"type": &"goal_step_done", "tick": tick, "goal": &"g", "step": &"s", "step_index": 0})


func _goal_done(tick: int) -> void:
	EventBus.sim_event.emit({"type": &"goal_done", "tick": tick, "goal": &"g", "index": 0, "total": 18})


func _quiet(d: Node) -> void:
	d.call(&"advance", 30.0)
	d.call(&"reset_stats")


# Bug caught: a goal sound on the wrong file, as loud as a stage sting, or a step tick louder than research done.
func _t_goals() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.call(&"advance", 0.0)
	_goal_step(1)
	d.call(&"advance", 0.0)
	var step: Dictionary = d.call(&"last_play", &"goal_step")
	d.call(&"advance", 5.0)
	_goal_done(2)
	var done: Dictionary = d.call(&"last_play", &"goal_done")
	_check("goal_step_done plays tick_004.ogg once on the UI bus", step.get("stream") == "res://audio/sfx/tick_004.ogg" and step.get("bus") == &"UI" and _count(d, &"goal_step") == 1, str(step))
	_check("goal_done plays confirmation_004.ogg once on the UI bus", done.get("stream") == "res://audio/sfx/confirmation_004.ogg" and done.get("bus") == &"UI" and _count(d, &"goal_done") == 1, str(done))
	var tick_db: float = SoundTable.cue(&"goal_step")["volume_db"]
	var goal_db: float = SoundTable.cue(&"goal_done")["volume_db"]
	_check("levels: step tick -20 < research done -12, goal sting -16 < stage sting -10 and research done -12",
		tick_db == -20.0 and goal_db == -16.0 and tick_db < float(SoundTable.cue(&"research_done")["volume_db"]) and goal_db < float(SoundTable.cue(&"research_done")["volume_db"])
		and goal_db < float(SoundTable.cue(&"sting_blue_sky")["volume_db"]))
	var distinct: bool = SoundTable.cue(&"goal_done")["file"] != SoundTable.cue(&"research_done")["file"] and SoundTable.cue(&"goal_done")["file"] != SoundTable.cue(&"sting_blue_sky")["file"]
	var length: float = (load(SoundTable.cue_path(&"goal_done")) as AudioStream).get_length()
	_check("the goal sting is a different file from research done and the stage sting, under 1 s long", distinct and length < 1.0, "%.2f s" % length)

	_quiet(d)
	for i: int in range(18):
		_goal_step(100 + i)
		_goal_done(100 + i)
		d.call(&"advance", 0.05)
	_check("18 goals finished in 18 ticks play one sting and no step tick", _count(d, &"goal_done") == 1 and _count(d, &"goal_step") == 0,
		"goal %d step %d" % [_count(d, &"goal_done"), _count(d, &"goal_step")])

	_quiet(d)
	for i: int in range(18):
		_goal_step(200 + i)
		d.call(&"advance", 0.05)
	# Flushed at 0.05 s, then every 0.15 s: 0.05, 0.20, 0.35, 0.50, 0.65, 0.80.
	_check("18 steps in 0.9 s play the 0.15 s tick 6 times", _count(d, &"goal_step") == 6, "played %d" % _count(d, &"goal_step"))

	_quiet(d)
	_goal_step(300)
	_goal_done(300)
	d.call(&"advance", 0.05)
	_check("a step and its goal on one tick play only the sting", _count(d, &"goal_done") == 1 and _count(d, &"goal_step") == 0 and _total_plays(d) == 1)
	_quiet(d)
	_goal_step(310)
	_goal_done(311)
	d.call(&"advance", 0.05)
	_check("a step and a goal on different ticks play both", _count(d, &"goal_done") == 1 and _count(d, &"goal_step") == 1)

	_quiet(d)
	_goal_step(400)
	Game.new_game()
	d.call(&"advance", 1.0)
	_check("a step heard just before Game.new_game() is not played", _total_plays(d) == 0)
	var stale: Sim = Sim.new_game(Game.data, {})
	stale.events.add(&"goal_done", {"goal": &"g", "index": 0, "total": 18})
	stale.events.add(&"goal_step_done", {"goal": &"g", "step": &"s", "step_index": 0})
	Game.replace_sim(stale)
	d.call(&"advance", 1.0)
	_check("goal events already in a replaced sim are dropped silently", _total_plays(d) == 0)
	var old_path: String = Game.save_path
	Game.save_path = "user://audio_check_save.bin"
	var saved: bool = Game.save_game()
	_goal_step(401)
	var loaded: bool = Game.load_game()
	d.call(&"advance", 1.0)
	_check("a step heard just before Game.load_game() is not played", saved and loaded and _total_plays(d) == 0, "saved %s loaded %s" % [saved, loaded])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.save_path = old_path

	# Bug caught: a tick or sting for a goal list the player has switched off.
	_quiet(d)
	Settings.goals_enabled = false
	_goal_step(450)
	_goal_done(451)
	d.call(&"advance", 0.05)
	_goal_step(452)
	d.call(&"advance", 0.05)
	_check("with Goals off, goal_step_done and goal_done play nothing", _total_plays(d) == 0, "plays %d" % _total_plays(d))
	_quiet(d)
	Settings.goals_enabled = true
	_goal_step(460)
	Settings.goals_enabled = false
	d.call(&"advance", 0.05)
	Settings.goals_enabled = true
	d.call(&"advance", 1.0)
	_check("a step held for the next frame is dropped when Goals turns off", _total_plays(d) == 0)
	_quiet(d)
	Settings.goals_enabled = false
	_goal_step(470)
	_goal_done(470)
	d.call(&"advance", 0.05)
	Settings.goals_enabled = true
	d.call(&"advance", 5.0)
	_check("turning Goals back on plays nothing for goals finished while it was off", _total_plays(d) == 0)
	_goal_step(480)
	d.call(&"advance", 0.05)
	_check("with Goals on again the next step ticks", _count(d, &"goal_step") == 1)

	_quiet(d)
	_goal_done(500)
	EventBus.stage_sting.emit(&"blue_sky")
	var sting: Dictionary = d.call(&"last_play", &"sting_blue_sky")
	_check("a stage sting on the tick a goal finishes plays whole beside it",
		_count(d, &"sting_blue_sky") == 1 and _count(d, &"goal_done") == 1 and int(d.call(&"active_one_shots")) == 2 and float(sting["until"]) - float(sting["time"]) > 1.3,
		"%.2f s" % (float(sting["until"]) - float(sting["time"])))
	_quiet(d)
	EventBus.stage_sting.emit(&"blue_sky")
	var before: Dictionary = d.call(&"last_play", &"sting_blue_sky")
	for id: StringName in [&"blueprint_placed", &"part_delivered", &"machine_built", &"machine_removed", &"machine_rotated", &"recipe_set", &"craft_queued",
			&"craft_done", &"craft_cancelled", &"ore_mined", &"research_started", &"research_done", &"dawn", &"dusk", &"pack_dropped"]:
		d.call(&"play_cue", id)
	_goal_done(501)
	var after: Dictionary = d.call(&"last_play", &"sting_blue_sky")
	_check("with the pool full the goal sting is dropped and does not take the stage sting's voice",
		_count(d, &"goal_done") == 0 and int(d.call(&"active_one_shots")) == 16 and before["slot"] == after["slot"] and before["until"] == after["until"])


# --- ui -----------------------------------------------------------------------------------------

# Bug caught: ghost rotation sounding like a new selection, or screens opening without a sound.
func _t_ui() -> void:
	var d: Node = _director()
	d.call(&"advance", 0.0)
	EventBus.modal_changed.emit(true)
	d.call(&"advance", 1.0)
	EventBus.modal_changed.emit(false)
	_check("opening and closing a screen play one sound each", _count(d, &"ui_open") == 1 and _count(d, &"ui_close") == 1)
	d.call(&"reset_stats")
	EventBus.build_selection_changed.emit(&"drill", 0)
	d.call(&"advance", 1.0)
	EventBus.build_selection_changed.emit(&"drill", 1)
	d.call(&"advance", 1.0)
	_check("a new machine in hand is a selection, a turn of the same machine is a rotate", _count(d, &"build_select") == 1 and _count(d, &"rotate") == 1)
	EventBus.build_selection_changed.emit(&"smelter", 1)
	d.call(&"advance", 1.0)
	_check("a different machine at the same rotation is a selection", _count(d, &"build_select") == 2 and _count(d, &"rotate") == 1)
	d.call(&"reset_stats")
	EventBus.build_selection_changed.emit(&"", 0)
	_check("clearing the hand is silent", _total_plays(d) == 0)
	EventBus.command_refused.emit(&"blocked")
	_check("a refused command plays the refusal on the UI bus", _count(d, &"command_refused") == 1 and d.call(&"last_play", &"command_refused").get("bus") == &"UI")


# --- player -------------------------------------------------------------------------------------

# Bug caught: footsteps that never repeat or play while standing, still or airborne, and a thud for a hop.
func _t_player() -> void:
	var d: Node = _director()
	d.set("step_distance_m", 2.0)
	d.call(&"advance", 0.0)
	d.call(&"reset_stats")
	for i: int in range(10):
		d.call(&"advance", 0.1)
		d.call(&"step_player", true, Vector3(5.0, 0.0, 0.0), 0.1)
	# 5 m walked at one step per 2 m: steps land at 2 m and 4 m.
	_check("walking 5 m at 5 m/s with a 2 m stride gives 2 footsteps", _count(d, &"footstep") == 2, "steps %d" % _count(d, &"footstep"))
	d.call(&"reset_stats")
	for i: int in range(10):
		d.call(&"advance", 0.1)
		d.call(&"step_player", true, Vector3(0.0, 0.0, 0.2), 0.1)
	_check("standing nearly still makes no step", _count(d, &"footstep") == 0)
	for i: int in range(10):
		d.call(&"advance", 0.1)
		d.call(&"step_player", false, Vector3(5.0, -1.0, 0.0), 0.1)
	_check("steps are silent in the air", _count(d, &"footstep") == 0)
	_check("a fall at 1 m/s lands without a thud", _count(d, &"land") == 0)
	d.call(&"step_player", false, Vector3(0.0, -6.0, 0.0), 0.1)
	d.call(&"step_player", true, Vector3.ZERO, 0.1)
	_check("a fall at 6 m/s ends with one thud", _count(d, &"land") == 1)
	d.call(&"advance", 1.0)
	d.call(&"step_player", true, Vector3.ZERO, 0.1)
	_check("standing afterwards makes no second thud", _count(d, &"land") == 1)
	d.call(&"step_player", false, Vector3(0.0, -1.0, 0.0), 0.1)
	d.call(&"advance", 1.0)
	d.call(&"step_player", true, Vector3.ZERO, 0.1)
	_check("a hop with a 1 m/s fall makes no thud", _count(d, &"land") == 1)


# --- survival -----------------------------------------------------------------------------------

# Bug caught: breath that never quickens, a warning that repeats or never comes, an alarm that does not repeat or starts too early, refill and eat that go unheard.
func _t_survival() -> void:
	var sim: Sim = _fresh_sim({})
	var full: Node = _director()
	_run_for(full, 20, 0.5)
	# Breath starts at 0.5 s, then every 4 s: 0.5, 4.5, 8.5.
	_check("with full Air there are 3 breaths in 10 s, one warning-free", _count(full, &"breath") == 3 and _count(full, &"meter_warn") == 0 and _count(full, &"alarm_low_air") == 0,
		"breaths %d" % _count(full, &"breath"))

	Game.step(2701)
	var low: Node = _director()
	_run_for(low, 20, 0.5)
	var air: Dictionary = sim.meters()["air"]
	# Air has 899 of 3600 ticks left, 0.2497 of full. Breath every 4 / 1.5 s: 0.5, 3.5, 6.5, 9.5.
	_check("with Air just under a quarter (%.4f) breaths come every 2.67 s: 4 in 10 s" % (float(air["seconds"]) / float(air["full_seconds"])), _count(low, &"breath") == 4,
		"breaths %d" % _count(low, &"breath"))
	_check("Air under a quarter sounds one warning, not one per frame", _count(low, &"meter_warn") == 1, "warnings %d" % _count(low, &"meter_warn"))
	_check("no alarm until Air is under a tenth", _count(low, &"alarm_low_air") == 0)

	Game.step(549)
	var tenth: Node = _director()
	tenth.set("alarm_interval_s", 2.0)
	_run_for(tenth, 20, 0.5)
	_check("with Air under a tenth the alarm repeats every 2 s: 5 in 10 s", _count(tenth, &"alarm_low_air") == 5, "alarms %d" % _count(tenth, &"alarm_low_air"))

	var heard: Node = _director()
	heard.call(&"advance", 0.01)
	heard.call(&"reset_stats")
	Game.step(20)
	heard.call(&"advance", 0.01)
	_check("meters draining normally make no refill or eat sound", _count(heard, &"refill") == 0 and _count(heard, &"eat") == 0)
	heard.call(&"advance", 5.0)
	heard.call(&"reset_stats")
	var r: Dictionary = Game.send(Cmd.refill())
	heard.call(&"advance", 0.01)
	_check("a refill from the lander plays the refill cue once", bool(r["ok"]) and _count(heard, &"refill") == 1 and _count(heard, &"eat") == 0, str(r))
	heard.call(&"advance", 5.0)
	Game.step(200)
	heard.call(&"advance", 0.01)
	Game.send(Cmd.take(sim.lander_id(), &"ration", 1))
	heard.call(&"reset_stats")
	var e: Dictionary = Game.send(Cmd.eat())
	heard.call(&"advance", 0.01)
	_check("eating a ration plays the eat cue once", bool(e["ok"]) and _count(heard, &"eat") == 1 and _count(heard, &"refill") == 0, str(e))


# --- hands --------------------------------------------------------------------------------------

# Bug caught: mining that never sounds, sounds after it stops, or hammers every frame.
func _t_hands() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.set("mine_interval_s", 0.5)
	d.call(&"advance", 0.0)
	var quiet_before: int = _count(d, &"mine_hit")
	_run_for(d, 5, 0.25)
	_check("no mining sound before mining starts", quiet_before == 0 and _count(d, &"mine_hit") == 0)
	var r: Dictionary = Game.send(Cmd.mine(Vector2i(-40, -20)))
	_check("the mine command is accepted at the iron deposit", bool(r["ok"]), str(r))
	d.call(&"reset_stats")
	_run_for(d, 5, 0.25)
	# Hits at 0.25, 0.75 and 1.25 s.
	_check("1.25 s of mining at a 0.5 s interval strikes 3 times", _count(d, &"mine_hit") == 3, "hits %d" % _count(d, &"mine_hit"))
	Game.send(Cmd.mine_stop())
	_run_for(d, 5, 0.25)
	_check("no more strikes after mine_stop", _count(d, &"mine_hit") == 3)


# --- buses --------------------------------------------------------------------------------------

# Bug caught: a bus missing or routed wrong, so suit sounds get muffled or the filter is not on World.
func _t_buses() -> void:
	var missing: Array[StringName] = []
	for b: StringName in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			missing.append(b)
	_check("the buses Suit, World, Ambience and UI exist", missing.is_empty(), str(missing))
	if not missing.is_empty():
		return
	_check("Suit and World send to Master", AudioServer.get_bus_send(AudioServer.get_bus_index(&"Suit")) == &"Master" and AudioServer.get_bus_send(AudioServer.get_bus_index(&"World")) == &"Master")
	_check("Ambience sends into World and UI into Suit", AudioServer.get_bus_send(AudioServer.get_bus_index(&"Ambience")) == &"World" and AudioServer.get_bus_send(AudioServer.get_bus_index(&"UI")) == &"Suit")
	var world: int = AudioServer.get_bus_index(&"World")
	_check("World carries a low-pass filter first, Suit carries none", AudioServer.get_bus_effect(world, 0) is AudioEffectLowPassFilter and AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"Suit")) == 0)


# --- no sim -------------------------------------------------------------------------------------

# Bug caught: a crash when the game has no sim yet, or keeping the old game's meters and voices after a new game.
func _t_sim_null() -> void:
	_fresh_sim({})
	var d: Node = _director()
	d.call(&"advance", 0.1)
	var before: int = _catcher.errors.size()
	Game.sim = null
	_emit(&"built", {"id": 1, "def": &"drill", "origin": Vector2i(0, 0), "rotation": 0})
	_emit(&"removed", {"id": 40, "def": &"drill", "returned": {}})
	_emit(&"blueprint_progress", {"id": 2})
	_emit(&"blackout", {"pack": 2, "items": {}})
	_run_for(d, 10, 0.25)
	var rows: Array[Dictionary] = d.call(&"working_machines")
	d.call(&"refresh_machines")
	_check("with no sim: events and 10 frames raise no error and no machine is working", _catcher.errors.size() == before and rows.is_empty(),
		str(_catcher.errors.slice(before)))
	var sim: Sim = _fresh_sim({})
	_run_for(d, 4, 0.25)
	Game.step(5)
	_emit(&"blueprint_progress", {"id": sim.lander_id()})
	var swapped: Sim = _fresh_sim(FREE)
	_run_for(d, 4, 0.25)
	d.call(&"reset_stats")
	d.call(&"advance", 5.0)
	_emit(&"blueprint_progress", {"id": swapped.lander_id()})
	var pos: Variant = d.call(&"last_play", &"part_delivered").get("pos")
	_check("after the sim is replaced twice the director still plays at the new lander (0.5, 0.5, 0.5)", _catcher.errors.size() == before and pos == Vector3(0.5, 0.5, 0.5),
		"pos %s, errors %s" % [pos, _catcher.errors.slice(before)])
	d.call(&"advance", 1.0)
	_check("a meter refill reading from the new sim's start does not sound", _count(d, &"refill") == 0 and _count(d, &"eat") == 0)


func _t_no_errors() -> void:
	_check("the run raised no script or engine error", _catcher.errors.is_empty(), str(_catcher.errors.slice(0, 5)))
