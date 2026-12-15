extends Node
## Plays every sound in the game. It listens to EventBus and reads Game.sim and AtmoGlobals; it
## writes nothing back. Put one in the world scene and point `player_path` at the player.
##
## Two families. Suit sounds (breath, alarms, UI, hands, steps, stage stings) play on the Suit bus
## and stay clear. World sounds (machines, wind, rain, one-shots at a machine) play on the World
## bus, whose low-pass cutoff and volume follow the Pressure reading from its start value to the
## Soft suit threshold. Every sound and its level is a row in sound_table.gd.
##
## advance(delta) does the per-frame work. _process calls it; a test sets auto_process false and
## calls it with fixed steps, which makes the clock and every gap deterministic.

const SoundTable = preload("res://scripts/audio/sound_table.gd")
const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const BUS_WORLD: StringName = &"World"
const METERS: Array[StringName] = [&"air", &"water", &"food"]
## Below this a bed or machine voice counts as silent and its player stops.
const SILENT_GAIN: float = 0.001
## Voices kept beyond the machine cap so a fading voice does not block a new one.
const FADE_SLACK: int = 4

@export var player_path: NodePath
@export var auto_process: bool = true

@export_group("Air response")
## The stage whose Pressure condition ends the curve.
@export var threshold_stage: StringName = &"soft_suit"
@export var world_closed_cutoff_hz: float = 350.0
@export var world_open_cutoff_hz: float = 20500.0
@export var world_closed_db: float = -18.0
@export var world_open_db: float = 0.0
@export var air_smoothing_s: float = 1.5

@export_group("Ambience")
@export var bed_smoothing_s: float = 1.0
## Wind level at night against day.
@export var night_wind_gain: float = 0.5
@export var breath_period_s: float = 4.0
@export var breath_pitch_low: float = 1.5

@export_group("Survival")
## A meter under this share of full sounds one warning; low Air also speeds the breath.
@export var low_meter_fraction: float = 0.25
@export var alarm_air_fraction: float = 0.1
@export var alarm_interval_s: float = 1.5

@export_group("Hands and feet")
@export var mine_interval_s: float = 0.5
@export var step_distance_m: float = 1.4
@export var step_min_speed: float = 0.5
@export var land_min_speed: float = 2.0

@export_group("Voices")
@export_range(1, 8) var max_machine_voices: int = 8
@export_range(1, 16) var one_shot_cap: int = 16
@export var machine_refresh_s: float = 0.25
@export var machine_fade_s: float = 0.4
@export var world_max_distance_m: float = 60.0
@export var rng_seed: int = 7

var _now: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _player: Node3D = null

var _streams: Dictionary = {}
var _counts: Dictionary = {}
var _last: Dictionary = {}
var _last_time: Dictionary = {}

var _slots: Array[Dictionary] = []

var _bed_nodes: Dictionary = {}
var _bed_gain: Dictionary = {}

var _air_snapped: bool = false
var _openness: float = 0.0
var _threshold_data: GameData = null
var _threshold_value: float = -1.0
var _warned_missing_threshold: bool = false

var _warned: Dictionary = {}
## Ticks of goal_step_done events heard since the last frame. The step tick waits for the frame so
## a goal_done on the same tick can replace it.
var _pending_step_ticks: Array[int] = []
var _alarm_left: float = 0.0
var _breath_left: float = 0.0
var _mine_left: float = 0.0

var _stride: float = 0.0
var _was_on_floor: bool = true
var _air_fall: float = 0.0

var _held_def: StringName = &""
var _held_rotation: int = 0

var _centres: Dictionary = {}
var _voice_nodes: Array[AudioStreamPlayer3D] = []
var _voice_slot_used: Array[bool] = []
var _voices: Dictionary = {}
var _machine_left: float = 0.0


func _ready() -> void:
	_rng.seed = rng_seed
	_build_one_shot_slots()
	_build_beds()
	_build_machine_voices()
	_resolve_player()
	EventBus.sim_event.connect(_on_sim_event)
	EventBus.stage_sting.connect(_on_stage_sting)
	EventBus.stage_moment_started.connect(_on_stage_moment_started)
	EventBus.modal_changed.connect(_on_modal_changed)
	EventBus.build_selection_changed.connect(_on_build_selection_changed)
	EventBus.command_refused.connect(_on_command_refused)
	Game.sim_replaced.connect(_on_sim_replaced)
	_prime_centres()


func _exit_tree() -> void:
	if EventBus.sim_event.is_connected(_on_sim_event):
		EventBus.sim_event.disconnect(_on_sim_event)
		EventBus.stage_sting.disconnect(_on_stage_sting)
		EventBus.stage_moment_started.disconnect(_on_stage_moment_started)
		EventBus.modal_changed.disconnect(_on_modal_changed)
		EventBus.build_selection_changed.disconnect(_on_build_selection_changed)
		EventBus.command_refused.disconnect(_on_command_refused)
	if Game.sim_replaced.is_connected(_on_sim_replaced):
		Game.sim_replaced.disconnect(_on_sim_replaced)


func _process(delta: float) -> void:
	if auto_process:
		advance(delta)


## One frame of work, `delta` seconds long.
func advance(delta: float) -> void:
	_now += delta
	if not _pending_step_ticks.is_empty():
		_pending_step_ticks.clear()
		if Settings.goals_enabled:
			play_cue(&"goal_step")
	_resolve_player()
	_update_air(delta)
	_update_beds(delta)
	_update_survival(delta)
	_update_mining(delta)
	var body: CharacterBody3D = _player as CharacterBody3D
	if body != null:
		step_player(body.is_on_floor(), body.velocity, delta)
	_machine_left -= delta
	if _machine_left <= 0.0:
		_machine_left = machine_refresh_s
		refresh_machines()
	_update_voices(delta)


# --- queries for tests and tuning ---------------------------------------------------------------

## Times `cue_id` has played since the last reset_stats(). The breath counts as `breath`.
func play_count(cue_id: StringName) -> int:
	return int(_counts.get(cue_id, 0))


## `{time, pos, bus, pitch, stream (resource path), until (when its voice frees), slot}` of the cue's latest play, or {}.
func last_play(cue_id: StringName) -> Dictionary:
	var row: Variant = _last.get(cue_id)
	if row == null:
		return {}
	var d: Dictionary = row
	return d


func reset_stats() -> void:
	_counts.clear()
	_last.clear()
	_last_time.clear()


## How many one-shots are sounding now.
func active_one_shots() -> int:
	var n: int = 0
	for s: Dictionary in _slots:
		if float(s["until"]) > _now:
			n += 1
	return n


## Pressure reading as 0 (at its start value) to 1 (at the threshold stage), after smoothing.
func air_openness() -> float:
	return _openness


## Gain 0 to 1 of a bed: wind_thin, wind_full, rain, rain_helmet or suit_hum.
func bed_gain(bed_id: StringName) -> float:
	return float(_bed_gain.get(bed_id, 0.0))


func listener_position() -> Vector3:
	if is_instance_valid(_player) and _player.is_inside_tree():
		return _player.global_position
	if is_inside_tree():
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			return cam.global_position
	return Vector3.ZERO


## The middle of a machine's footprint on the ground plane, 0.5 m up, or null for an unknown def.
func footprint_centre(def_id: StringName, origin: Vector2i, rotation: int) -> Variant:
	if Game.data == null:
		return null
	var def: GameData.MachineDef = Game.data.machine(def_id)
	if def == null:
		return null
	var size: Vector2i = Grid.rotated_size(def.size, rotation)
	return Vector3(float(origin.x) + float(size.x) * 0.5, 0.5, float(origin.y) + float(size.y) * 0.5)


# --- one-shots ----------------------------------------------------------------------------------

## Plays cue `cue_id` unless its gap has not passed or the pool is full. A positional cue given a
## world position plays there; otherwise it plays flat on its bus. True when it started.
func play_cue(cue_id: StringName, world_pos: Variant = null) -> bool:
	var row: Dictionary = SoundTable.cue(cue_id)
	if row.is_empty():
		return false
	var gap: float = row["gap"]
	if _last_time.has(cue_id) and _now - float(_last_time[cue_id]) < gap - 0.000001:
		return false
	var stream: AudioStream = _stream(SoundTable.cue_path(cue_id), false)
	if stream == null:
		return false
	var slot: int = _free_slot(bool(row.get("priority", false)))
	if slot < 0:
		return false
	var pitch: float = _rng.randf_range(float(row["pitch_min"]), float(row["pitch_max"]))
	var bus: StringName = row["bus"]
	var spatial: bool = bool(row.get("positional", false)) and world_pos is Vector3
	var s: Dictionary = _slots[slot]
	var flat: AudioStreamPlayer = s["flat"]
	var placed: AudioStreamPlayer3D = s["placed"]
	flat.stop()
	placed.stop()
	if spatial:
		placed.stream = stream
		placed.bus = bus
		placed.volume_db = row["volume_db"]
		placed.pitch_scale = pitch
		placed.global_position = world_pos
		placed.play()
	else:
		flat.stream = stream
		flat.bus = bus
		flat.volume_db = row["volume_db"]
		flat.pitch_scale = pitch
		flat.play()
	s["until"] = _now + maxf(stream.get_length() / pitch, 0.05)
	_last_time[cue_id] = _now
	_counts[cue_id] = play_count(cue_id) + 1
	_last[cue_id] = {"time": _now, "pos": world_pos if spatial else null, "bus": bus, "pitch": pitch,
		"stream": stream.resource_path, "until": s["until"], "slot": slot}
	return true


func _free_slot(priority: bool) -> int:
	var oldest: int = -1
	var busy: int = 0
	var free: int = -1
	for i: int in range(_slots.size()):
		var until: float = _slots[i]["until"]
		if until > _now:
			busy += 1
			if oldest < 0 or until < float(_slots[oldest]["until"]):
				oldest = i
		elif free < 0:
			free = i
	if busy < one_shot_cap and free >= 0:
		return free
	if priority:
		return oldest
	return -1


# --- air response and beds ----------------------------------------------------------------------

func _update_air(delta: float) -> void:
	var target: float = _air_target()
	if not _air_snapped:
		_openness = target
		_air_snapped = true
	else:
		var k: float = 1.0 - exp(-delta / maxf(air_smoothing_s, 0.0001))
		_openness += (target - _openness) * k
	var idx: int = AudioServer.get_bus_index(BUS_WORLD)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, lerpf(world_closed_db, world_open_db, _openness))
	if AudioServer.get_bus_effect_count(idx) == 0:
		return
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
	if lp == null:
		return
	if _openness >= 1.0:
		lp.cutoff_hz = world_open_cutoff_hz
	elif _openness <= 0.0:
		lp.cutoff_hz = world_closed_cutoff_hz
	else:
		lp.cutoff_hz = exp(lerpf(log(world_closed_cutoff_hz), log(world_open_cutoff_hz), _openness))


func _air_target() -> float:
	if Game.data == null:
		return 0.0
	var top: float = _threshold()
	if top < 0.0:
		return 0.0
	var start: float = Game.data.planet.start_pressure
	var pressure: float = AtmoGlobals.get_value(&"planet_pressure")
	var span: float = top - start
	if span <= 0.0:
		return 1.0 if pressure >= top else 0.0
	return clampf((pressure - start) / span, 0.0, 1.0)


## The Pressure value the threshold stage asks for, or -1 when the data has no such stage.
func _threshold() -> float:
	if _threshold_data == Game.data:
		return _threshold_value
	_threshold_data = Game.data
	_threshold_value = -1.0
	for s: GameData.StageDef in Game.data.planet.stages:
		if s.id != threshold_stage:
			continue
		for c: Dictionary in s.when:
			if c["reading"] == &"pressure":
				_threshold_value = c["value"]
	if _threshold_value < 0.0 and not _warned_missing_threshold:
		_warned_missing_threshold = true
		push_warning("SoundDirector: no pressure condition on stage '%s'; the world stays muffled." % threshold_stage)
	return _threshold_value


func _update_beds(delta: float) -> void:
	var t: float = _openness
	var sun: float = AtmoGlobals.get_value(&"sun_factor")
	var wind_level: float = lerpf(night_wind_gain, 1.0, clampf(sun, 0.0, 1.0))
	var rain: float = clampf(AtmoGlobals.get_value(&"stage_rain"), 0.0, 1.0)
	var targets: Dictionary = {
		&"wind_thin": cos(t * PI * 0.5) * wind_level,
		&"wind_full": sin(t * PI * 0.5) * wind_level,
		&"rain": rain,
		&"rain_helmet": rain,
		&"suit_hum": 1.0,
	}
	var k: float = 1.0 - exp(-delta / maxf(bed_smoothing_s, 0.0001))
	for key: Variant in targets:
		var bed_id: StringName = key
		var target: float = targets[bed_id]
		var now: float = float(_bed_gain.get(bed_id, 0.0))
		now = target if delta <= 0.0 else now + (target - now) * k
		_bed_gain[bed_id] = now
		_apply_bed(bed_id, now)


func _apply_bed(bed_id: StringName, gain: float) -> void:
	var node: AudioStreamPlayer = _bed_nodes.get(bed_id)
	if node == null:
		return
	if gain < SILENT_GAIN:
		if node.playing:
			node.stop()
		return
	node.volume_db = float(SoundTable.loop(bed_id)["volume_db"]) + linear_to_db(gain)
	if not node.playing:
		node.play()


# --- meters: breath, alarm, warning, refill, eat ------------------------------------------------

func _update_survival(delta: float) -> void:
	var meters: Dictionary = {}
	if Game.sim != null:
		meters = Game.sim.meters()
	var air_fraction: float = 1.0
	var air_on: bool = false
	for key: StringName in METERS:
		var row: Variant = meters.get(String(key))
		if not row is Dictionary:
			continue
		var m: Dictionary = row
		var on: bool = m["on"]
		var seconds: float = m["seconds"]
		var full: float = m["full_seconds"]
		var fraction: float = seconds / full if full > 0.0 else 1.0
		if on and fraction < low_meter_fraction:
			if not bool(_warned.get(key, false)):
				_warned[key] = true
				play_cue(&"meter_warn")
		else:
			_warned[key] = false
		if key == &"air":
			air_fraction = fraction
			air_on = on

	if air_on and air_fraction < alarm_air_fraction:
		_alarm_left -= delta
		if _alarm_left <= 0.0:
			_alarm_left = alarm_interval_s
			play_cue(&"alarm_low_air")
	else:
		_alarm_left = 0.0

	var pitch: float = breath_pitch_low if air_on and air_fraction < low_meter_fraction else 1.0
	_breath_left -= delta
	if _breath_left <= 0.0:
		_breath_left = breath_period_s / pitch
		_play_breath(pitch)


func _play_breath(pitch: float) -> void:
	var node: AudioStreamPlayer = _bed_nodes.get(&"breath")
	if node == null:
		return
	node.pitch_scale = pitch
	node.volume_db = SoundTable.loop(&"breath")["volume_db"]
	node.play()
	_counts[&"breath"] = play_count(&"breath") + 1


func _update_mining(delta: float) -> void:
	var mining: bool = Game.sim != null and not Game.sim.mining().is_empty()
	if not mining:
		_mine_left = 0.0
		return
	_mine_left -= delta
	if _mine_left <= 0.0:
		_mine_left = mine_interval_s
		play_cue(&"mine_hit")


# --- the player ---------------------------------------------------------------------------------

## Footsteps by distance walked while on the floor, and a thud when a fall ends. The player's
## state comes in as arguments so a test can drive it.
func step_player(on_floor: bool, velocity: Vector3, delta: float) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	if on_floor and speed > step_min_speed:
		_stride += speed * delta
		if _stride >= step_distance_m:
			_stride -= step_distance_m
			play_cue(&"footstep")
	else:
		_stride = 0.0
	if on_floor:
		if not _was_on_floor and _air_fall < -land_min_speed:
			play_cue(&"land")
		_air_fall = 0.0
	else:
		_air_fall = minf(_air_fall, velocity.y)
	_was_on_floor = on_floor


func _resolve_player() -> void:
	if is_instance_valid(_player) or player_path.is_empty() or not is_inside_tree():
		return
	_player = get_node_or_null(player_path) as Node3D


# --- machines -----------------------------------------------------------------------------------

## Built machines whose machine_view says working: `{id, def, pos}`. Empty without a sim.
func working_machines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Game.sim == null:
		return out
	for e: Dictionary in Game.sim.entities():
		if not bool(e["built"]):
			continue
		var id: int = e["id"]
		var view: Dictionary = Game.sim.machine_view(id)
		if view.is_empty() or not bool(view["working"]):
			continue
		var def: StringName = e["def"]
		var pos: Variant = footprint_centre(def, e["origin"], e["rotation"])
		if pos == null:
			continue
		out.append({"id": id, "def": def, "pos": pos})
	return out


func refresh_machines() -> void:
	refresh_machines_from(working_machines())


## Gives the nearest `max_machine_voices` rows (`{id, def, pos}`) a voice, nearest first and the
## lower id on a tie, and fades out every voice that is not among them.
func refresh_machines_from(rows: Array[Dictionary]) -> void:
	var here: Vector3 = listener_position()
	var ranked: Array[Dictionary] = []
	for r: Dictionary in rows:
		var p: Vector3 = r["pos"]
		var dx: float = p.x - here.x
		var dz: float = p.z - here.z
		ranked.append({"id": r["id"], "def": r["def"], "pos": p, "d2": dx * dx + dz * dz})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["d2"] != b["d2"]:
			return a["d2"] < b["d2"]
		return a["id"] < b["id"])
	var chosen: Dictionary = {}
	for i: int in range(mini(max_machine_voices, ranked.size())):
		chosen[ranked[i]["id"]] = ranked[i]
	for key: Variant in _voices:
		if not chosen.has(key):
			(_voices[key] as Dictionary)["target"] = 0.0
	for i: int in range(mini(max_machine_voices, ranked.size())):
		var r: Dictionary = ranked[i]
		var id: int = r["id"]
		if _voices.has(id):
			(_voices[id] as Dictionary)["target"] = 1.0
			continue
		var slot: int = _voice_slot_used.find(false)
		if slot < 0:
			continue
		_voice_slot_used[slot] = true
		var node: AudioStreamPlayer3D = _voice_nodes[slot]
		var kind: Dictionary = SoundTable.machine_voice(r["def"])
		var loop_id: StringName = kind.get("loop", &"machine_hum")
		node.stream = _stream(SoundTable.loop_path(loop_id), true)
		node.global_position = r["pos"]
		node.pitch_scale = kind["pitch"]
		node.volume_db = -80.0
		node.play()
		_voices[id] = {"slot": slot, "target": 1.0, "gain": 0.0,
			"offset_db": float(kind["volume_db"]) + float(SoundTable.loop(loop_id)["volume_db"])}


## Ids of the machines that hold a voice they are fading in or holding, ascending.
func machine_voice_ids() -> Array[int]:
	var out: Array[int] = []
	for key: Variant in _voices:
		if float((_voices[key] as Dictionary)["target"]) > 0.0:
			out.append(int(key))
	out.sort()
	return out


## Voices in use, counting those still fading out.
func machine_voice_total() -> int:
	return _voices.size()


## 0 to 1, or -1 for a machine with no voice.
func machine_voice_gain(id: int) -> float:
	if not _voices.has(id):
		return -1.0
	return float((_voices[id] as Dictionary)["gain"])


## The pitch scale of a machine's voice, or -1 for a machine with no voice.
func machine_voice_pitch(id: int) -> float:
	if not _voices.has(id):
		return -1.0
	return _voice_nodes[int((_voices[id] as Dictionary)["slot"])].pitch_scale


func _update_voices(delta: float) -> void:
	var step: float = delta / maxf(machine_fade_s, 0.001)
	for key: Variant in _voices.keys():
		var v: Dictionary = _voices[key]
		var node: AudioStreamPlayer3D = _voice_nodes[int(v["slot"])]
		var gain: float = move_toward(float(v["gain"]), float(v["target"]), step)
		v["gain"] = gain
		if gain <= 0.0 and float(v["target"]) <= 0.0:
			node.stop()
			_voice_slot_used[int(v["slot"])] = false
			_voices.erase(key)
			continue
		node.volume_db = float(v["offset_db"]) + linear_to_db(maxf(gain, 0.0001))


# --- signals ------------------------------------------------------------------------------------

func _on_sim_event(e: Dictionary) -> void:
	var type: StringName = e.get("type", &"")
	if type == &"blackout" and int(e.get("pack", 0)) > 0:
		play_cue(&"pack_dropped")
	if (type == &"goal_step_done" or type == &"goal_done") and not Settings.goals_enabled:
		_pending_step_ticks.clear()
		return
	if type == &"goal_step_done":
		_pending_step_ticks.append(int(e.get("tick", 0)))
		return
	if type == &"goal_done":
		var done_tick: int = int(e.get("tick", 0))
		while _pending_step_ticks.has(done_tick):
			_pending_step_ticks.erase(done_tick)
	if not SoundTable.EVENT_CUES.has(type):
		return
	var cue_id: StringName = SoundTable.EVENT_CUES[type]
	var pos: Variant = null
	if bool(SoundTable.cue(cue_id).get("positional", false)):
		pos = _event_position(e)
	play_cue(cue_id, pos)
	if type == &"removed":
		_centres.erase(int(e.get("id", 0)))


func _event_position(e: Dictionary) -> Variant:
	var id: int = int(e.get("id", 0))
	if e.has("def") and e.has("origin"):
		var cell: Variant = Grid.cell_from(e["origin"])
		if cell is Vector2i:
			var here: Variant = footprint_centre(e["def"], cell, int(e.get("rotation", 0)))
			if here != null:
				_centres[id] = here
				return here
	if _centres.has(id):
		return _centres[id]
	if Game.sim != null and id > 0:
		var ent: Dictionary = Game.sim.entity(id)
		if not ent.is_empty():
			var there: Variant = footprint_centre(ent["def"], ent["origin"], ent["rotation"])
			if there != null:
				_centres[id] = there
			return there
	return null


func _prime_centres() -> void:
	_centres.clear()
	if Game.sim == null:
		return
	for ent: Dictionary in Game.sim.entities():
		var pos: Variant = footprint_centre(ent["def"], ent["origin"], ent["rotation"])
		if pos != null:
			_centres[int(ent["id"])] = pos


func _on_sim_replaced() -> void:
	_warned.clear()
	_pending_step_ticks.clear()
	_prime_centres()


func _on_stage_sting(stage_id: StringName) -> void:
	_counts[&"sting_request"] = play_count(&"sting_request") + 1
	var cue_id: StringName = SoundTable.STING_CUES.get(stage_id, &"")
	if cue_id != &"":
		play_cue(cue_id)


func _on_stage_moment_started(_stage_id: StringName) -> void:
	play_cue(&"stage_riser")


func _on_modal_changed(open: bool) -> void:
	play_cue(&"ui_open" if open else &"ui_close")


func _on_build_selection_changed(def_id: StringName, rotation: int) -> void:
	if def_id != &"":
		if def_id != _held_def:
			play_cue(&"build_select")
		elif rotation != _held_rotation:
			play_cue(&"rotate")
	_held_def = def_id
	_held_rotation = rotation


func _on_command_refused(_error: StringName, _detail: Dictionary = {}) -> void:
	play_cue(&"command_refused")


# --- setup --------------------------------------------------------------------------------------

func _stream(path: String, looped: bool) -> AudioStream:
	var key: String = path + ("#loop" if looped else "")
	if _streams.has(key):
		return _streams[key]
	if not ResourceLoader.exists(path):
		push_warning("SoundDirector: missing %s" % path)
		return null
	var loaded: AudioStream = load(path) as AudioStream
	if loaded is AudioStreamWAV and looped:
		var wav: AudioStreamWAV = (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * float(wav.mix_rate))
		loaded = wav
	_streams[key] = loaded
	return loaded


func _build_one_shot_slots() -> void:
	for i: int in range(16):
		var flat: AudioStreamPlayer = AudioStreamPlayer.new()
		flat.name = "Flat%d" % i
		add_child(flat)
		var placed: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		placed.name = "Placed%d" % i
		placed.max_distance = world_max_distance_m
		add_child(placed)
		_slots.append({"flat": flat, "placed": placed, "until": -1.0})


func _build_beds() -> void:
	var nodes: Dictionary = {
		&"wind_thin": get_node_or_null("Beds/WindThin"),
		&"wind_full": get_node_or_null("Beds/WindFull"),
		&"rain": get_node_or_null("Beds/Rain"),
		&"rain_helmet": get_node_or_null("Beds/RainHelmet"),
		&"suit_hum": get_node_or_null("Beds/SuitHum"),
		&"breath": get_node_or_null("Beds/Breath"),
	}
	for key: Variant in nodes:
		var bed_id: StringName = key
		var node: AudioStreamPlayer = nodes[bed_id] as AudioStreamPlayer
		if node == null:
			push_warning("SoundDirector: scene has no player for bed %s" % bed_id)
			continue
		var row: Dictionary = SoundTable.loop(bed_id)
		node.stream = _stream(SoundTable.loop_path(bed_id), bool(row.get("looped", true)))
		node.bus = row["bus"]
		node.volume_db = row["volume_db"]
		_bed_nodes[bed_id] = node
		_bed_gain[bed_id] = 0.0


func _build_machine_voices() -> void:
	var stream: AudioStream = _stream(SoundTable.loop_path(&"machine_hum"), true)
	var bus: StringName = SoundTable.loop(&"machine_hum")["bus"]
	for i: int in range(max_machine_voices + FADE_SLACK):
		var node: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		node.name = "Machine%d" % i
		node.stream = stream
		node.bus = bus
		node.max_distance = world_max_distance_m
		add_child(node)
		_voice_nodes.append(node)
		_voice_slot_used.append(false)
