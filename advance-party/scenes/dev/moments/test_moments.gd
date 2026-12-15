extends "res://tests/support/test_case.gd"
## The Clouds, Thaw and First rain stage moments, the weather after First rain, the dry ice vents
## and PlanetView's handling of the moments. Run by moments_tests.gd, which sets `tree`.

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
const PlanetView = preload("res://scripts/world/planet_view.gd")
const CLOUDS_SCENE: String = "res://scenes/fx/stages/clouds.tscn"
const THAW_SCENE: String = "res://scenes/fx/stages/thaw.tscn"
const RAIN_SCENE: String = "res://scenes/fx/stages/first_rain.tscn"
const VIEW_SCENE: String = "res://scenes/world/planet_view.tscn"
const DRY_ICE_SCENE: String = "res://scenes/world/deposits/dry_ice.tscn"
const TERRAIN_MATERIAL: String = "res://shaders/terrain_material.tres"
const DATA_DIR: String = "res://data/"

## A frame step that sums exactly in binary.
const DT: float = 0.0625

## Timing worked out from each scene: duration and sting_time, and the 1/16 s step that first
## reaches each.
const CASES: Array = [
	{"name": "clouds", "scene": CLOUDS_SCENE, "global": &"stage_clouds", "duration": 16.0, "sting": 0.25,
		"sting_step": 4, "finish_step": 256, "daylight": true},
	{"name": "thaw", "scene": THAW_SCENE, "global": &"stage_thaw", "duration": 18.0, "sting": 0.125,
		"sting_step": 2, "finish_step": 288, "daylight": true},
	{"name": "first_rain", "scene": RAIN_SCENE, "global": &"stage_rain", "duration": 20.0, "sting": 4.0,
		"sting_step": 64, "finish_step": 320, "daylight": true},
]

## planet.json: 720 s days, 20 ticks a second.
const DAY_TICKS: int = 14400
const NOON_S: float = 240.0
const MIDNIGHT_S: float = 600.0
## Every stage holds on the first tick: Heat 210 + 63 + 2 * log2(10 / 0.6) = 281 K.
const ALL_STAGES: Dictionary = {"pressure_kpa": 10.0, "forcing_k": 63.0, "humidity": 100.0, "dry_ice_kpa": 0.0}

var tree: SceneTree = null
var _raw: Dictionary = {}


class Counter:
	var n: int = 0

	func hit() -> void:
		n += 1


class Values:
	var got: Array[float] = []

	func hit(v: float) -> void:
		got.append(v)


class Ids:
	var got: Array[StringName] = []

	func hit(id: StringName) -> void:
		got.append(id)


func _spawn(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(node)
	return node


func _spawn_patches(count: int) -> Node3D:
	var patches: Node3D = Node3D.new()
	patches.name = "DryIcePatches"
	tree.root.add_child(patches)
	for i: int in range(count):
		var patch: Node3D = (load(DRY_ICE_SCENE) as PackedScene).instantiate() as Node3D
		patch.position = Vector3(30.0 * float(i), 0.0, 0.0)
		patches.add_child(patch)
	return patches


func _slabs(patches: Node3D) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for patch: Node in patches.get_children():
		out.append(patch.get_node("Slab") as GeometryInstance3D)
	return out


## Plays `moment` for `seconds` with 1/16 s frames, or frames from `rng` when it is not null.
## Returns the step and the elapsed time before and after the frame that finished and the one
## that stung, the signal counts, whether `global_name` ever fell, and its last value.
func _drive(moment: Node, global_name: StringName, seconds: float, rng: RandomNumberGenerator) -> Dictionary:
	var done: Counter = Counter.new()
	var sting: Counter = Counter.new()
	moment.connect(&"finished", done.hit)
	moment.connect(&"sting_cue", sting.hit)
	moment.call(&"play")
	var out: Dictionary = {"finish_step": -1, "finish_before": -1.0, "finish_at": -1.0,
		"sting_step": -1, "sting_before": -1.0, "sting_at": -1.0, "fell": false}
	var prev: float = AtmoGlobals.get_value(global_name)
	var elapsed: float = 0.0
	var step: int = 0
	while elapsed < seconds:
		var dt: float = DT if rng == null else rng.randf_range(1.0 / 240.0, 0.25)
		var before: float = elapsed
		elapsed += dt
		step += 1
		var d0: int = done.n
		var s0: int = sting.n
		moment.call(&"_process", dt)
		if done.n > d0 and int(out["finish_step"]) < 0:
			out["finish_step"] = step
			out["finish_before"] = before
			out["finish_at"] = elapsed
		if sting.n > s0 and int(out["sting_step"]) < 0:
			out["sting_step"] = step
			out["sting_before"] = before
			out["sting_at"] = elapsed
		var g: float = AtmoGlobals.get_value(global_name)
		if g < prev:
			out["fell"] = true
		prev = g
	out["done_n"] = done.n
	out["sting_n"] = sting.n
	out["end"] = AtmoGlobals.get_value(global_name)
	moment.disconnect(&"finished", done.hit)
	moment.disconnect(&"sting_cue", sting.hit)
	return out


func _step(moment: Node, frames: int) -> void:
	for i: int in range(frames):
		moment.call(&"_process", DT)


# --- every moment -----------------------------------------------------------------------

## Bug: a moment runs outside the 10 to 20 s the design asks for, or waits for (or ignores) the
## sun when it should not. The step counts in the other tests come from these values.
func test_scene_settings() -> void:
	for c: Dictionary in CASES:
		var name: String = c["name"]
		var moment: Node = _spawn(c["scene"])
		eq(float(moment.get(&"duration")), float(c["duration"]), "%s duration" % name)
		eq(float(moment.get(&"sting_time")), float(c["sting"]), "%s sting_time" % name)
		eq(bool(moment.get(&"needs_daylight")), bool(c["daylight"]), "%s needs_daylight" % name)
		moment.free()
	AtmoGlobals.reset()


## Bug: the moment finishes a frame early or late, twice, or not at all; the sting fires late or
## twice; the global steps back or stops short of 1.
func test_even_frames_finish_once_on_time() -> void:
	for c: Dictionary in CASES:
		var name: String = c["name"]
		AtmoGlobals.reset()
		var moment: Node = _spawn(c["scene"])
		var r: Dictionary = _drive(moment, c["global"], float(c["duration"]) + 5.0, null)
		eq(int(r["finish_step"]), int(c["finish_step"]), "%s finishes on the step that reaches its duration" % name)
		eq(int(r["sting_step"]), int(c["sting_step"]), "%s stings on the step that reaches sting_time" % name)
		eq(int(r["done_n"]), 1, "%s finished once" % name)
		eq(int(r["sting_n"]), 1, "%s stung once" % name)
		check(not bool(r["fell"]), "%s global never falls" % name)
		eq(float(r["end"]), 1.0, "%s global ends at exactly 1" % name)
		check(bool(moment.call(&"is_done")), "%s is done" % name)
		moment.free()
	AtmoGlobals.reset()


## Bug: an uneven frame rate skips the end, finishes twice, or leaves the global short of 1.
func test_uneven_frames_finish_once_at_duration() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2612
	var bad: Array[String] = []
	for c: Dictionary in CASES:
		var name: String = c["name"]
		var duration: float = c["duration"]
		var sting_time: float = c["sting"]
		for run: int in range(30):
			AtmoGlobals.reset()
			var moment: Node = _spawn(c["scene"])
			var r: Dictionary = _drive(moment, c["global"], duration + 3.0, rng)
			if int(r["done_n"]) != 1:
				bad.append("%s run %d: finished %d times" % [name, run, int(r["done_n"])])
			elif not (float(r["finish_before"]) < duration and float(r["finish_at"]) >= duration):
				bad.append("%s run %d: finished on the frame %.4f to %.4f s" % [name, run, float(r["finish_before"]), float(r["finish_at"])])
			if int(r["sting_n"]) != 1:
				bad.append("%s run %d: stung %d times" % [name, run, int(r["sting_n"])])
			elif not (float(r["sting_before"]) < sting_time and float(r["sting_at"]) >= sting_time):
				bad.append("%s run %d: stung on the frame %.4f to %.4f s" % [name, run, float(r["sting_before"]), float(r["sting_at"])])
			if bool(r["fell"]):
				bad.append("%s run %d: global fell" % [name, run])
			if float(r["end"]) != 1.0:
				bad.append("%s run %d: global ended at %.6f" % [name, run, float(r["end"])])
			moment.free()
	check(bad.is_empty(), "%d bad runs, first: %s" % [bad.size(), bad[0] if not bad.is_empty() else ""])
	AtmoGlobals.reset()


## Bug: a loaded save lands somewhere other than where the played moment ends, or replays its
## sound and banner hooks.
func test_set_reached_gives_the_played_end_state_silently() -> void:
	var watched: Array[StringName] = [&"stage_clouds", &"stage_thaw", &"stage_rain", &"pond_level"]
	for c: Dictionary in CASES:
		var name: String = c["name"]
		AtmoGlobals.reset()
		var played: Node = _spawn(c["scene"])
		_drive(played, c["global"], float(c["duration"]) + 1.0, null)
		var want: Array[float] = []
		for g: StringName in watched:
			want.append(AtmoGlobals.get_value(g))
		played.free()
		AtmoGlobals.reset()
		var loaded: Node = _spawn(c["scene"])
		var done: Counter = Counter.new()
		var sting: Counter = Counter.new()
		loaded.connect(&"finished", done.hit)
		loaded.connect(&"sting_cue", sting.hit)
		loaded.call(&"set_reached")
		_step(loaded, 400)
		for i: int in range(watched.size()):
			eq(AtmoGlobals.get_value(watched[i]), want[i], "%s %s after set_reached" % [name, watched[i]])
		eq(done.n, 0, "%s set_reached sends no finished" % name)
		eq(sting.n, 0, "%s set_reached sends no sting" % name)
		loaded.call(&"play")
		check(not bool(loaded.call(&"is_playing")), "%s play after set_reached does nothing" % name)
		loaded.free()
	AtmoGlobals.reset()


## Bug: a new game keeps the last game's sky, ground or rain, or a reset moment cannot play again.
func test_reset_returns_to_the_start_and_plays_again() -> void:
	for c: Dictionary in CASES:
		var name: String = c["name"]
		var global_name: StringName = c["global"]
		AtmoGlobals.reset()
		var moment: Node = _spawn(c["scene"])
		moment.call(&"play")
		_step(moment, 100)
		check(AtmoGlobals.get_value(global_name) > 0.0, "%s global moved before the reset" % name)
		moment.call(&"reset")
		eq(AtmoGlobals.get_value(global_name), 0.0, "%s global back to 0 mid-moment" % name)
		check(not bool(moment.call(&"is_playing")) and not bool(moment.call(&"is_done")), "%s idle after reset" % name)
		eq(float(moment.call(&"progress")), 0.0, "%s progress 0 after reset" % name)
		var r: Dictionary = _drive(moment, global_name, float(c["duration"]) + 1.0, null)
		eq(int(r["finish_step"]), int(c["finish_step"]), "%s replays in full after a reset" % name)
		eq(int(r["sting_n"]), 1, "%s stings again after a reset" % name)
		moment.call(&"reset")
		eq(AtmoGlobals.get_value(global_name), 0.0, "%s global back to 0 after it finished" % name)
		moment.call(&"play")
		check(bool(moment.call(&"is_playing")), "%s plays after a reset from done" % name)
		moment.free()
	AtmoGlobals.reset()


## Bug: a second stage event restarts the moment, re-stings, or pushes its end later.
func test_second_play_does_nothing() -> void:
	for c: Dictionary in CASES:
		var name: String = c["name"]
		AtmoGlobals.reset()
		var moment: Node = _spawn(c["scene"])
		var done: Counter = Counter.new()
		var sting: Counter = Counter.new()
		moment.connect(&"finished", done.hit)
		moment.connect(&"sting_cue", sting.hit)
		moment.call(&"play")
		_step(moment, 80)
		var before: float = AtmoGlobals.get_value(c["global"])
		moment.call(&"play")
		near(float(moment.call(&"progress")), 80.0 * DT / float(c["duration"]), 1e-9, "%s clock kept at 5 s" % name)
		eq(AtmoGlobals.get_value(c["global"]), before, "%s global unchanged by the second play" % name)
		_step(moment, int(c["finish_step"]) - 81)
		eq(done.n, 0, "%s not finished one step early" % name)
		_step(moment, 1)
		eq(done.n, 1, "%s finishes on its first schedule" % name)
		eq(sting.n, 1, "%s stung once" % name)
		moment.free()
	AtmoGlobals.reset()


# --- Clouds -----------------------------------------------------------------------------

## Bug: the cloud ramp or the jet envelope is off its curve, so the wisps miss the jets or the
## jets never settle to the plume.
func test_clouds_curves_by_hand() -> void:
	var moment: Node = _spawn(CLOUDS_SCENE)
	eq(float(moment.call(&"clouds_at", 0.15)), 0.0, "no clouds before clouds_start")
	near(float(moment.call(&"clouds_at", 0.575)), 0.4352753, 1e-6, "clouds halfway along: 0.5^1.2")
	eq(float(moment.call(&"clouds_at", 1.0)), 1.0, "clouds 1 at the end")
	eq(float(moment.call(&"jet_force", 0, 0.0)), 0.0, "jets off at the start")
	near(float(moment.call(&"jet_force", 0, 0.95 / 16.0)), 1.0, 1e-6, "patch 0 full 0.7 s after its 0.25 s start")
	eq(float(moment.call(&"jet_force", 1, 1.0 / 16.0)), 0.0, "patch 1 still off at its 1.0 s start")
	near(float(moment.call(&"jet_force", 1, 1.35 / 16.0)), 0.75, 1e-6, "patch 1 halfway up its rise: 1 - 0.5^2")
	near(float(moment.call(&"jet_force", 0, 0.7)), 0.59, 1e-6, "half settled: 0.18 + 0.82 / 2")
	near(float(moment.call(&"jet_force", 0, 0.85)), 0.18, 1e-6, "settled to the plume")
	moment.set(&"dry_ice_left", 0.05)
	near(float(moment.call(&"plume_force")), 0.09, 1e-6, "plume halved at half the taper")
	moment.set(&"dry_ice_left", 0.0)
	eq(float(moment.call(&"plume_force")), 0.0, "no plume once the dry ice is gone")
	moment.free()
	AtmoGlobals.reset()


## Bug: the first wisps form after the jets have died down, so the player cannot link the two.
func test_clouds_first_wisps_while_jets_are_high() -> void:
	AtmoGlobals.reset()
	var patches: Node3D = _spawn_patches(3)
	var moment: Node = _spawn(CLOUDS_SCENE)
	var view: Node = moment.get_node("DryIceView")
	moment.call(&"play")
	var seen: bool = false
	for step: int in range(256):
		moment.call(&"_process", DT)
		if AtmoGlobals.get_value(&"stage_clouds") >= 0.05:
			seen = true
			eq(int(view.call(&"patch_count")), 3, "three patches bound")
			for i: int in range(3):
				check(float(view.call(&"force", i)) >= 0.9, "patch %d at %.2f when cirrus shows" % [i, float(view.call(&"force", i))])
			break
	check(seen, "stage_clouds reaches the cirrus threshold during the moment")
	moment.free()
	patches.free()
	AtmoGlobals.reset()


## Bug: vents keep venting with no dry ice, stop while some is left, or the slabs do not shrink
## with the dry ice; a slab cut fully away still draws.
func test_clouds_vents_and_slabs_follow_the_dry_ice_left() -> void:
	AtmoGlobals.reset()
	var patches: Node3D = _spawn_patches(3)
	var moment: Node = _spawn(CLOUDS_SCENE)
	var view: Node = moment.get_node("DryIceView")
	moment.set(&"dry_ice_left", 0.25)
	moment.call(&"set_reached")
	near(float(view.call(&"sublimate")), 0.75, 1e-6, "sublimate is the share gone")
	for slab: GeometryInstance3D in _slabs(patches):
		near(float(slab.get_instance_shader_parameter(&"sublimate")), 0.75, 1e-6, "slab %s sublimate" % slab.get_parent().name)
		check(slab.visible, "slab %s shows while dry ice is left" % slab.get_parent().name)
	for i: int in range(3):
		near(float(view.call(&"force", i)), 0.18, 1e-6, "patch %d keeps the low plume" % i)
	near(float(moment.call(&"vent_force")), 0.18, 1e-6, "vent_force is the strongest patch")
	moment.set(&"dry_ice_left", 0.05)
	near(float(view.call(&"force", 0)), 0.09, 1e-6, "plume tapers as the dry ice runs out")
	moment.set(&"dry_ice_left", 0.0)
	eq(float(view.call(&"force", 0)), 0.0, "plume stops when the dry ice is gone")
	var emitting: int = 0
	for p: Node in view.find_children("*", "GPUParticles3D", true, false):
		if (p as GPUParticles3D).emitting:
			emitting += 1
	eq(emitting, 0, "no vent layer emits once the dry ice is gone")
	for slab: GeometryInstance3D in _slabs(patches):
		check(not slab.visible, "slab %s hidden once cut fully away" % slab.get_parent().name)
	moment.call(&"reset")
	eq(float(view.call(&"sublimate")), 0.0, "reset makes the slabs whole")
	for slab: GeometryInstance3D in _slabs(patches):
		check(slab.visible, "slab %s shows again after reset" % slab.get_parent().name)
	moment.free()
	patches.free()
	AtmoGlobals.reset()


# --- Thaw -------------------------------------------------------------------------------

## Bug: the pacing ignores the terrain's thaw_reach or thaw_curve, so the line on the ground and
## the mist and timing disagree.
func test_thaw_pacing_reads_the_terrain_material() -> void:
	var mat: ShaderMaterial = (load(TERRAIN_MATERIAL) as ShaderMaterial).duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"thaw_reach", 500.0)
	mat.set_shader_parameter(&"thaw_curve", 2.0)
	var moment: Node = (load(THAW_SCENE) as PackedScene).instantiate()
	moment.set(&"terrain_material", mat)
	tree.root.add_child(moment)
	eq(float(moment.call(&"thaw_at", 0.04)), 0.0, "line waits through the hold")
	near(float(moment.call(&"thaw_at", 0.395)), 0.2973018, 1e-6, "halfway through the crossing: sqrt(125 * 0.5^1.5 / 500)")
	near(float(moment.call(&"thaw_at", 0.75)), 0.5, 1e-6, "125 m out at cross_end: sqrt(125 / 500)")
	near(float(moment.call(&"front_at", 0.75)), 125.0, 1e-4, "front_at gives the crater radius at cross_end")
	near(float(moment.call(&"thaw_at", 0.875)), 0.75, 1e-6, "run-out halfway: 0.5 + 0.5 * smoothstep(0.5)")
	eq(float(moment.call(&"thaw_at", 1.0)), 1.0, "thaw 1 at the end")
	moment.free()
	AtmoGlobals.reset()


## Bug: the line races past the crater floor in a few seconds, or never reaches the player.
## The floor's edge is stage_thaw 0.12 on the terrain; the spawn is 8 m out with up to 30 m of
## warp.
func test_thaw_line_takes_most_of_the_moment_to_cross_the_floor() -> void:
	AtmoGlobals.reset()
	var moment: Node = _spawn(THAW_SCENE)
	moment.call(&"play")
	var at_spawn: int = -1
	var at_edge: int = -1
	for step: int in range(1, 289):
		moment.call(&"_process", DT)
		var t: float = float(step) * DT / 18.0
		if at_spawn < 0 and float(moment.call(&"front_at", t)) >= 38.0:
			at_spawn = step
		if at_edge < 0 and AtmoGlobals.get_value(&"stage_thaw") >= 0.12:
			at_edge = step
	var spawn_share: float = float(at_spawn) / 288.0
	var edge_share: float = float(at_edge) / 288.0
	check(at_spawn > 0 and spawn_share < 0.5, "line passes the spawn in the first half (%.2f)" % spawn_share)
	check(edge_share >= 0.5 and edge_share <= 0.8, "line reaches the floor's edge at %.2f of the moment, want 0.5 to 0.8" % edge_share)
	moment.free()
	AtmoGlobals.reset()


## Bug: the rumble cue is missing, early, repeated, or sent by a loaded save.
func test_thaw_rumble_once_at_its_time() -> void:
	AtmoGlobals.reset()
	var moment: Node = _spawn(THAW_SCENE)
	eq(float(moment.get(&"rumble_time")), 5.0, "rumble_time")
	var rumble: Counter = Counter.new()
	moment.connect(&"rumble_cue", rumble.hit)
	moment.call(&"play")
	_step(moment, 79)
	eq(rumble.n, 0, "no rumble before 5 s")
	_step(moment, 1)
	eq(rumble.n, 1, "rumble on the step that reaches 5 s")
	_step(moment, 300)
	eq(rumble.n, 1, "rumble once")
	moment.call(&"reset")
	moment.call(&"play")
	_step(moment, 300)
	eq(rumble.n, 2, "rumble again after a reset")
	moment.call(&"set_reached")
	moment.call(&"reset")
	moment.call(&"set_reached")
	_step(moment, 300)
	eq(rumble.n, 2, "set_reached sends no rumble")
	moment.free()
	AtmoGlobals.reset()


## Bug: mist rises before the line moves, keeps rising after the line leaves the floor, or the
## particle shader searches for the line in the wrong place.
func test_thaw_mist_rises_only_while_the_line_is_on_the_floor() -> void:
	AtmoGlobals.reset()
	var moment: Node = _spawn(THAW_SCENE)
	var mist: GPUParticles3D = moment.get_node("Mist") as GPUParticles3D
	var proc: ShaderMaterial = mist.process_material as ShaderMaterial
	moment.call(&"play")
	check(not mist.emitting, "no mist at the start")
	_step(moment, 100)
	var t: float = 100.0 * DT / 18.0
	check(mist.emitting and mist.amount_ratio > 0.0, "mist rises with the line on the floor")
	near(float(proc.get_shader_parameter(&"front_metres")), float(moment.call(&"front_at", t)), 1e-3, "mist searches at the line's radius")
	near(float(proc.get_shader_parameter(&"thaw_reach")), 740.0, 1e-6, "mist reads the terrain's reach")
	_step(moment, 130)
	check(float(moment.call(&"front_at", 230.0 * DT / 18.0)) > float(moment.get(&"mist_reach")), "line past mist_reach at 14.4 s")
	check(not mist.emitting, "mist stops once the line is past mist_reach")
	_step(moment, 60)
	check(not mist.emitting, "no mist after the end")
	moment.call(&"reset")
	check(not mist.emitting, "no mist after reset")
	moment.free()
	AtmoGlobals.reset()


# --- First rain -------------------------------------------------------------------------

## Bug: the darkening, the drops or the pond follow the wrong curve.
func test_rain_curves_by_hand() -> void:
	var moment: Node = _spawn(RAIN_SCENE)
	near(float(moment.call(&"rain_at", 0.25)), 0.5, 1e-6, "stage_rain halfway at a quarter")
	eq(float(moment.call(&"rain_at", 0.5)), 1.0, "stage_rain 1 at dim_end")
	eq(float(moment.call(&"pond_at", 0.5)), 0.0, "pond still empty at the midpoint")
	near(float(moment.call(&"pond_at", 0.6)), 0.104, 1e-6, "pond at 0.6: smoothstep(0.2)")
	near(float(moment.call(&"pond_at", 0.75)), 0.5, 1e-6, "pond half full at 0.75")
	eq(float(moment.call(&"pond_at", 1.0)), 1.0, "pond full at the end")
	eq(float(moment.call(&"drops_for", 0.35)), 0.0, "no drops at drops_from")
	near(float(moment.call(&"drops_for", 0.675)), 0.25, 1e-6, "drops at 0.675: 0.5^2")
	eq(float(moment.call(&"drops_for", 1.0)), 1.0, "full drops at stage_rain 1")
	moment.free()
	AtmoGlobals.reset()


## Bug: drops fall before the sky has darkened, or the sting does not mark the first drop.
func test_rain_first_drops_come_with_the_sting_after_the_dark() -> void:
	AtmoGlobals.reset()
	var moment: Node = _spawn(RAIN_SCENE)
	var rain: Node = moment.get_node("Rain")
	var changes: Values = Values.new()
	moment.connect(&"rain_intensity_changed", changes.hit)
	var sting: Counter = Counter.new()
	moment.connect(&"sting_cue", sting.hit)
	moment.call(&"play")
	_step(moment, 63)
	check(AtmoGlobals.get_value(&"stage_rain") > 0.3, "sky well into its darkening at 3.94 s")
	eq(float(moment.get(&"rain_intensity")), 0.0, "no drops before the sting")
	check(not bool(rain.call(&"is_raining")), "rain particles off before the sting")
	eq(sting.n, 0, "no sting yet")
	_step(moment, 1)
	eq(sting.n, 1, "sting at 4 s")
	check(float(moment.get(&"rain_intensity")) > 0.0, "first drops on the sting step")
	check(bool(rain.call(&"is_raining")), "rain particles on with the first drops")
	check(not changes.got.is_empty() and changes.got[0] > 0.0, "the first change sent is the first drops")
	_step(moment, 300)
	eq(float(moment.get(&"rain_intensity")), 1.0, "full rain at the end")
	eq(changes.got[changes.got.size() - 1], 1.0, "last change sent is 1")
	moment.free()
	AtmoGlobals.reset()


## Bug: a drop layer in rain.tscn never starts or ignores the intensity, splashes come from the far
## layer (out past 12 m), or the ground they land on is left hidden.
func test_rain_layers_follow_the_intensity() -> void:
	var rain: Node3D = _spawn(RAIN_SCENE).get_node("Rain") as Node3D
	var far: GPUParticles3D = rain.get_node("Drops") as GPUParticles3D
	var near: GPUParticles3D = rain.get_node("NearDrops") as GPUParticles3D
	var ground: Node3D = rain.get_node("Ground") as Node3D
	check(far.sub_emitter.is_empty(), "far drops do not splash")
	eq(String(near.sub_emitter), "../Splashes", "near drops splash")
	var drop: ShaderMaterial = near.process_material as ShaderMaterial
	check(drop != null and int(drop.get_shader_parameter(&"splash_count")) > 0, "near drops throw droplets when they land")
	check(not ground.visible, "ground hidden while dry")
	rain.set(&"intensity", 0.5)
	for p: GPUParticles3D in [far, near]:
		check(p.emitting and p.amount_ratio == 0.5, "%s emits at half" % p.name)
	check(ground.visible, "ground shown while it rains")
	rain.set(&"intensity", 0.0)
	for p: GPUParticles3D in [far, near]:
		check(not p.emitting, "%s stops" % p.name)
	check(not ground.visible, "ground hidden again")
	rain.get_parent().free()


## Bug: the pond drains while filling, fills in the first half, or stops short of full.
func test_rain_pond_never_falls_and_fills_in_the_back_half() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 74
	var bad: Array[String] = []
	for run: int in range(30):
		AtmoGlobals.reset()
		var moment: Node = _spawn(RAIN_SCENE)
		moment.call(&"play")
		var prev: float = 0.0
		var elapsed: float = 0.0
		while elapsed < 24.0:
			var dt: float = rng.randf_range(1.0 / 240.0, 0.25)
			elapsed += dt
			moment.call(&"_process", dt)
			var pond: float = AtmoGlobals.get_value(&"pond_level")
			if pond < prev:
				bad.append("run %d: pond fell from %.5f to %.5f" % [run, prev, pond])
			if elapsed < 10.0 and pond > 0.0:
				bad.append("run %d: pond %.5f at %.3f s, before the back half" % [run, pond, elapsed])
			prev = pond
		if AtmoGlobals.get_value(&"pond_level") != 1.0:
			bad.append("run %d: pond ended at %.6f" % [run, AtmoGlobals.get_value(&"pond_level")])
		moment.free()
	check(bad.is_empty(), "%d bad, first: %s" % [bad.size(), bad[0] if not bad.is_empty() else ""])
	AtmoGlobals.reset()


# --- weather after First rain -----------------------------------------------------------

## Bug: the storm ends at the wrong time, the shower comes at the wrong hour or ramps wrongly,
## or a shower starts inside the first storm's tail.
func test_weather_by_hand() -> void:
	var m: Node = _spawn(RAIN_SCENE)
	eq(float(m.call(&"weather_at", 1000, 999, 0)), 0.0, "dry before the fire tick")
	eq(float(m.call(&"weather_at", 1000, 1000, 0)), 1.0, "raining on the fire tick")
	eq(float(m.call(&"weather_at", 1000, 4400, 0)), 1.0, "still raining 170 s on: 20 s moment and 150 s hold")
	near(float(m.call(&"weather_at", 1000, 4700, 0)), 0.5, 1e-6, "storm half clear 15 s into its 30 s fade")
	eq(float(m.call(&"weather_at", 1000, 5000, 0)), 0.0, "storm over 200 s on")
	near(float(m.call(&"weather_at", 1000, 16800, 6800)), 0.5, 1e-6, "shower halfway built 10 s after 330 s past dawn")
	eq(float(m.call(&"weather_at", 1000, 17600, 7600)), 1.0, "shower full 50 s in")
	near(float(m.call(&"weather_at", 1000, 18400, 8400)), 0.5, 1e-6, "shower half cleared 90 s in")
	eq(float(m.call(&"weather_at", 1000, 18600, 8600)), 0.0, "shower over 100 s in")
	eq(float(m.call(&"weather_at", 3000, 7400, 7400)), 0.0, "no shower the day the storm ran past 330 s")
	eq(float(m.call(&"weather_at", 3000, 22000, 7600)), 1.0, "the next day's shower comes")
	m.free()
	AtmoGlobals.reset()


## Bug: rain falls before First rain has fired.
func test_weather_is_dry_before_first_rain() -> void:
	var m: Node = _spawn(RAIN_SCENE)
	var wet: int = 0
	for tick: int in range(0, 4 * DAY_TICKS, 37):
		if float(m.call(&"weather_at", -1, tick, tick % DAY_TICKS)) != 0.0:
			wet += 1
		if float(m.call(&"weather_at", tick + 1, tick, tick % DAY_TICKS)) != 0.0:
			wet += 1
	eq(wet, 0, "ticks with rain before First rain fired")
	m.free()
	AtmoGlobals.reset()


## Bug: the weather depends on frame times or on whether the moment played, so a loaded game
## shows different weather from the one that was saved.
func test_weather_is_a_pure_function_of_the_clock() -> void:
	AtmoGlobals.reset()
	var played: Node = _spawn(RAIN_SCENE)
	_drive(played, &"stage_rain", 21.0, null)
	var idle: Node = _spawn(RAIN_SCENE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 909
	var bad: Array[String] = []
	for i: int in range(300):
		var fire: int = rng.randi_range(-1, 60000)
		var tick: int = rng.randi_range(0, 120000)
		var day_tick: int = (tick + rng.randi_range(0, DAY_TICKS - 1)) % DAY_TICKS
		var want: float = idle.call(&"weather_at", fire, tick, day_tick)
		played.call(&"set_clock", fire, tick, day_tick)
		var got: float = AtmoGlobals.get_value(&"stage_rain")
		if got != want or float(played.call(&"weather_at", fire, tick, day_tick)) != want:
			bad.append("fire %d tick %d day_tick %d: %.5f vs %.5f" % [fire, tick, day_tick, got, want])
		if want < 0.0 or want > 1.0:
			bad.append("fire %d tick %d: %.5f out of range" % [fire, tick, want])
	check(bad.is_empty(), "%d bad, first: %s" % [bad.size(), bad[0] if not bad.is_empty() else ""])
	played.free()
	idle.free()
	AtmoGlobals.reset()


## Bug: the rain stops when the moment ends, or the particles and the visor signal do not follow
## the storm as it clears.
func test_weather_drives_rain_and_signal_after_the_moment() -> void:
	AtmoGlobals.reset()
	var m: Node = _spawn(RAIN_SCENE)
	var rain: Node = m.get_node("Rain")
	var changes: Values = Values.new()
	m.connect(&"rain_intensity_changed", changes.hit)
	m.call(&"set_clock", 1000, 1000, 0)
	m.call(&"play")
	for step: int in range(330):
		m.call(&"set_clock", 1000, 1000 + int(float(step) * DT * 20.0), 0)
		m.call(&"_process", DT)
	check(bool(m.call(&"is_done")), "moment over")
	m.call(&"set_clock", 1000, 4400, 0)
	eq(AtmoGlobals.get_value(&"stage_rain"), 1.0, "storm holds after the moment")
	check(bool(rain.call(&"is_raining")), "rain still falls after the moment")
	m.call(&"set_clock", 1000, 4700, 0)
	near(AtmoGlobals.get_value(&"stage_rain"), 0.5, 1e-6, "storm half clear")
	near(float(m.get(&"rain_intensity")), 0.0532544, 1e-6, "drops at stage_rain 0.5: (0.15 / 0.65)^2")
	near(float(rain.get(&"intensity")), 0.0532544, 1e-6, "particles follow")
	near(changes.got[changes.got.size() - 1], 0.0532544, 1e-6, "signal sent the new intensity")
	m.call(&"set_clock", 1000, 5000, 0)
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "storm over")
	check(not bool(rain.call(&"is_raining")), "no new drops once the storm is over")
	eq(changes.got[changes.got.size() - 1], 0.0, "signal sent 0")
	m.free()
	AtmoGlobals.reset()


## Bug: a game loaded on a dry afternoon starts raining for the length of the storm.
func test_weather_set_reached_on_a_dry_afternoon_is_dry() -> void:
	AtmoGlobals.reset()
	var m: Node = _spawn(RAIN_SCENE)
	var rain: Node = m.get_node("Rain")
	var done: Counter = Counter.new()
	m.connect(&"finished", done.hit)
	m.call(&"set_clock", 1, 4300, 6300)
	m.call(&"set_reached")
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "stage_rain 0 between storm and shower")
	eq(AtmoGlobals.get_value(&"pond_level"), 1.0, "the pond keeps what the rain left")
	eq(float(m.get(&"rain_intensity")), 0.0, "no drops")
	check(not bool(rain.call(&"is_raining")), "rain particles off")
	eq(done.n, 0, "no finished")
	m.call(&"reset")
	eq(AtmoGlobals.get_value(&"pond_level"), 0.0, "reset empties the pond")
	m.free()
	AtmoGlobals.reset()


# --- PlanetView ------------------------------------------------------------------------

func _data(start: Dictionary, stage_flags: Dictionary = {}, heat: Dictionary = {}) -> GameData:
	if _raw.is_empty():
		_raw = GameData.read_dir(DATA_DIR)
	var raw: Dictionary = _raw.duplicate(true)
	var planet: Dictionary = raw["planet"]
	var st: Dictionary = planet["start"]
	for key: Variant in start:
		st[key] = start[key]
	var heat_rule: Dictionary = planet["heat"]
	for key: Variant in heat:
		heat_rule[key] = heat[key]
	var stages: Array = planet["stages"]
	for s: Variant in stages:
		var row: Dictionary = s
		if stage_flags.has(row["id"]):
			row["daylight_moment"] = stage_flags[row["id"]]
	return GameData.from_dicts(raw)


## Swaps in a sim on `data` and returns what to put back: [sim, data, paused].
func _install(data: GameData) -> Array:
	var saved: Array = [Game.sim, Game.data, Game.paused]
	Game.paused = true
	Game.data = data
	Game.replace_sim(Sim.new_game(data, {}))
	return saved


func _restore(saved: Array, view: Node) -> void:
	if view != null:
		view.free()
	Game.sim = saved[0]
	Game.data = saved[1]
	Game.paused = saved[2]
	AtmoGlobals.reset()


func _listen() -> Array:
	var started: Ids = Ids.new()
	var finished: Ids = Ids.new()
	var stings: Ids = Ids.new()
	EventBus.stage_moment_started.connect(started.hit)
	EventBus.stage_moment_finished.connect(finished.hit)
	EventBus.stage_sting.connect(stings.hit)
	return [started, finished, stings]


func _unlisten(ears: Array) -> void:
	EventBus.stage_moment_started.disconnect((ears[0] as Ids).hit)
	EventBus.stage_moment_finished.disconnect((ears[1] as Ids).hit)
	EventBus.stage_sting.disconnect((ears[2] as Ids).hit)


func _stings(ears: Array) -> String:
	return ",".join((ears[2] as Ids).got)


func _started(ears: Array) -> String:
	return ",".join((ears[0] as Ids).got)


func _finished(ears: Array) -> String:
	return ",".join((ears[1] as Ids).got)


## Bug: a new game keeps a moment the last game played, so its stage never plays or shows done.
func test_view_new_sim_after_a_played_moment_resets_it() -> void:
	var clouds_noon: GameData = _data({"forcing_k": 30.0, "day_seconds": NOON_S})
	var saved: Array = _install(clouds_noon)
	var view: Node = _spawn(VIEW_SCENE)
	var ears: Array = _listen()
	var clouds: Node = view.get_node("Clouds")
	Game.step(1)
	check(bool(clouds.call(&"is_playing")), "Clouds plays on its stage at noon")
	_step(clouds, 100)
	check(AtmoGlobals.get_value(&"stage_clouds") > 0.0, "clouds part way")
	Game.replace_sim(Sim.new_game(clouds_noon, {}))
	check(not bool(clouds.call(&"is_playing")) and not bool(clouds.call(&"is_done")), "new game: Clouds idle")
	eq(AtmoGlobals.get_value(&"stage_clouds"), 0.0, "new game: stage_clouds 0")
	Game.step(1)
	check(bool(clouds.call(&"is_playing")), "Clouds plays again in the new game")
	eq(_started(ears), "clouds,clouds", "started once in each game")
	_unlisten(ears)
	_restore(saved, view)


## Bug: a daylight moment starts at night, on the dawn tick while the sun factor is still 0, or
## more than once; a stage with no moment node ignores its daylight flag.
func test_view_daylight_stage_waits_for_the_sun() -> void:
	# Clouds fires on tick 1 at day tick 14301; dawn is 99 ticks later with the sun at 0, and the
	# sun factor is 1/600 one tick after that.
	var saved: Array = _install(_data({"forcing_k": 30.0, "day_seconds": 715.0}))
	var view: Node = _spawn(VIEW_SCENE)
	var ears: Array = _listen()
	var clouds: Node = view.get_node("Clouds")
	Game.step(1)
	view.call(&"_process", DT)
	check(not bool(clouds.call(&"is_playing")), "held at night")
	Game.step(99)
	eq(int(Game.sim.time_of_day()["day_tick"]), 0, "dawn tick")
	view.call(&"_process", DT)
	check(not bool(clouds.call(&"is_playing")), "still held on the dawn tick, sun factor 0")
	eq((ears[0] as Ids).got.size(), 0, "nothing started before the sun is up")
	Game.step(1)
	view.call(&"_process", DT)
	check(bool(clouds.call(&"is_playing")), "plays once the sun factor is above 0")
	view.call(&"_process", DT)
	Game.step(5)
	view.call(&"_process", DT)
	eq(_started(ears), "clouds", "started sent once, after the sun is up")
	_unlisten(ears)
	_restore(saved, view)

	# Soft suit has no node under the view. Made a daylight stage here, it waits the same way.
	# Air adds almost no heat here, so 7 kPa stays far below the 240 K of Clouds.
	saved = _install(_data({"pressure_kpa": 7.0, "dry_ice_kpa": 0.0, "day_seconds": 715.0}, {"soft_suit": true}, {"k_per_doubling": 0.5}))
	view = _spawn(VIEW_SCENE)
	ears = _listen()
	Game.step(1)
	view.call(&"_process", DT)
	eq((ears[0] as Ids).got.size(), 0, "no start at night for Blue sky or Soft suit")
	Game.step(100)
	view.call(&"_process", DT)
	eq(_started(ears), "blue_sky,soft_suit", "both start once the sun is up, in fire order")
	_unlisten(ears)
	_restore(saved, view)


## Bug: First rain plays in the dark, a stage with no node is never announced, a start is sent
## twice, or a stage with no node sends finished.
func test_view_sends_each_start_once_and_first_rain_waits_for_daylight() -> void:
	var saved: Array = _install(_data(ALL_STAGES.merged({"day_seconds": MIDNIGHT_S})))
	var view: Node = _spawn(VIEW_SCENE)
	var ears: Array = _listen()
	Game.step(1)
	view.call(&"_process", DT)
	var rain: Node = view.get_node("FirstRain")
	check(not bool(rain.call(&"is_playing")), "First rain waits at midnight")
	check(not bool(view.get_node("BlueSky").call(&"is_playing")), "Blue sky waits for the sun")
	eq(_started(ears), "soft_suit", "at night only Soft suit, which does not wait, starts")
	eq(AtmoGlobals.get_value(&"pond_level"), 0.0, "the view leaves the pond to the moment")
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "no rain before First rain starts")
	# 2400 ticks from day tick 12001 is day tick 1 of the next day, with the sun up.
	Game.step(2400)
	view.call(&"_process", DT)
	for node_name: String in ["BlueSky", "Clouds", "Thaw", "FirstRain"]:
		_step(view.get_node(node_name), 400)
	view.call(&"_process", DT)
	eq(AtmoGlobals.get_value(&"pond_level"), 1.0, "pond full after the moment")
	Game.step(10)
	view.call(&"_process", DT)
	eq(_started(ears), "soft_suit,blue_sky,clouds,thaw,first_rain", "each stage started once")
	eq(_finished(ears), "blue_sky,clouds,thaw,first_rain", "finished once per moment node, none for Soft suit")
	eq(_stings(ears), "blue_sky,clouds,thaw,first_rain", "each moment node's sting forwarded once, none for Soft suit")
	_unlisten(ears)
	_restore(saved, view)


## Bug: the daylight start lands on the dawn tick, a tick late, or on the wrong day.
## planet.json: 14400 ticks a day, light until day tick 9600, a 600 tick dawn ramp.
func test_daylight_start_by_hand() -> void:
	var planet: GameData.PlanetDef = _data({}).planet
	eq(PlanetView.daylight_start(1000, 1000, 5000, planet), 1000, "fired by day: starts at once")
	eq(PlanetView.daylight_start(1000, 1000, 0, planet), 1001, "fired on the dawn tick: one tick later")
	eq(PlanetView.daylight_start(1000, 1000, 9599, planet), 1000, "last lit tick of the dusk ramp")
	eq(PlanetView.daylight_start(1000, 1000, 9600, planet), 5801, "fired at dusk: 4800 dark ticks, then day tick 1")
	eq(PlanetView.daylight_start(1000, 1000, 12000, planet), 3401, "fired at midnight")
	eq(PlanetView.daylight_start(100, 300, 200, planet), 101, "clock read later than the fire tick")


## Bug: the start tick drifts from when the sim's own sun comes up, so a held moment and a loaded
## game disagree. Checked against the real clock on a 72 s day for a spread of start hours.
func test_daylight_start_matches_the_sim_clock() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4401
	var starts: Array[int] = [0, 1439, 958, 959, 960, 1200]
	for i: int in range(6):
		starts.append(rng.randi_range(0, 1439))
	var bad: Array[String] = []
	for t0: int in starts:
		var data: GameData = _short_day(t0)
		var sim: Sim = Sim.new_game(data, {})
		var want: int = PlanetView.daylight_start(1, 0, t0, data.planet)
		var got: int = -1
		for step: int in range(1, 1500):
			sim.step()
			if float(sim.time_of_day()["sun"]) > 0.0:
				got = step
				break
		if got != want:
			bad.append("day tick %d at tick 0: predicted %d, sun up on %d" % [t0, want, got])
	check(bad.is_empty(), "%d bad, first: %s" % [bad.size(), bad[0] if not bad.is_empty() else ""])


## planet.json with a 72 s day (1440 ticks, light to 960, a 60 tick ramp), starting at day tick t0.
func _short_day(t0: int) -> GameData:
	if _raw.is_empty():
		_raw = GameData.read_dir(DATA_DIR)
	var raw: Dictionary = _raw.duplicate(true)
	var planet: Dictionary = raw["planet"]
	planet["day"] = {"seconds": 72, "light_seconds": 48, "ramp_seconds": 3}
	var st: Dictionary = planet["start"]
	st["day_seconds"] = float(t0) / 20.0
	return GameData.from_dicts(raw)


## Bug: a storm that fired at night is counted from the fire tick, so it has cleared before the
## player sees it.
func test_view_storm_counts_from_the_daylight_start() -> void:
	# Fires on tick 1 at day tick 12001; the sun is up on tick 2401. 170 s later (tick 5801) the
	# storm still holds; 185 s later (tick 6101) it is half clear.
	var saved: Array = _install(_data(ALL_STAGES.merged({"day_seconds": MIDNIGHT_S})))
	var view: Node = _spawn(VIEW_SCENE)
	Game.step(2401)
	view.call(&"_process", DT)
	var rain: Node = view.get_node("FirstRain")
	check(bool(rain.call(&"is_playing")), "First rain plays at daylight")
	_step(rain, 330)
	Game.step(3400)
	view.call(&"_process", DT)
	eq(AtmoGlobals.get_value(&"stage_rain"), 1.0, "storm holds 170 s after the daylight start")
	Game.step(300)
	view.call(&"_process", DT)
	near(AtmoGlobals.get_value(&"stage_rain"), 0.5, 1e-6, "storm half clear 185 s after the daylight start")
	_restore(saved, view)


## Bug: a game saved at night between a stage firing and dawn skips the moment on load, or
## replays it at once in the dark.
func test_view_save_between_fire_and_dawn_holds_the_moments() -> void:
	var data: GameData = _data(ALL_STAGES.merged({"day_seconds": MIDNIGHT_S}))
	var saved: Array = _install(data)
	Game.step(101)
	var bytes: PackedByteArray = Game.sim.to_bytes()
	Game.replace_sim(Sim.new_game(data, {}))
	var view: Node = _spawn(VIEW_SCENE)
	var ears: Array = _listen()
	Game.replace_sim(Sim.from_bytes(bytes, data))
	view.call(&"_process", DT)
	for node_name: String in ["Thaw", "FirstRain"]:
		var m: Node = view.get_node(node_name)
		check(not bool(m.call(&"is_done")) and not bool(m.call(&"is_playing")), "%s held, not reached, on a night load" % node_name)
	eq(AtmoGlobals.get_value(&"stage_thaw"), 0.0, "no melt line yet")
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "no rain yet")
	eq(AtmoGlobals.get_value(&"pond_level"), 0.0, "no pond yet")
	eq(_started(ears), "", "nothing started on the night load; Soft suit had already started")
	Game.step(2299)
	view.call(&"_process", DT)
	check(not bool(view.get_node("Thaw").call(&"is_playing")), "still held on the dawn tick")
	Game.step(1)
	view.call(&"_process", DT)
	for node_name: String in ["BlueSky", "Clouds", "Thaw", "FirstRain"]:
		check(bool(view.get_node(node_name).call(&"is_playing")), "%s plays at daylight after the load" % node_name)
	eq(_started(ears), "blue_sky,clouds,thaw,first_rain", "each held stage started once, at daylight")
	_unlisten(ears)
	_restore(saved, view)


## Bug: loading a game replays the moments of stages already reached, or sends their starts.
func test_view_loaded_game_sends_nothing() -> void:
	var data: GameData = _data(ALL_STAGES.merged({"day_seconds": NOON_S}))
	var saved: Array = _install(data)
	Game.step(1)
	var bytes: PackedByteArray = Game.sim.to_bytes()
	Game.replace_sim(Sim.new_game(data, {}))
	var view: Node = _spawn(VIEW_SCENE)
	var ears: Array = _listen()
	Game.replace_sim(Sim.from_bytes(bytes, data))
	view.call(&"_process", DT)
	Game.step(5)
	view.call(&"_process", DT)
	eq((ears[0] as Ids).got.size(), 0, "no starts on load")
	eq((ears[1] as Ids).got.size(), 0, "no finishes on load")
	eq((ears[2] as Ids).got.size(), 0, "no stings on load")
	for node_name: String in ["BlueSky", "Clouds", "Thaw", "FirstRain"]:
		check(bool(view.get_node(node_name).call(&"is_done")), "%s at its end state" % node_name)
	for g: StringName in [&"stage_sky", &"stage_clouds", &"stage_thaw", &"pond_level"]:
		eq(AtmoGlobals.get_value(g), 1.0, "%s 1 on load" % g)
	_unlisten(ears)
	_restore(saved, view)


## Bug: the vents read the wrong share of dry ice, or the fallback estimate drifts from the sim.
func test_view_dry_ice_left_matches_the_sim() -> void:
	# Clouds fires on tick 1 with Heat 240; 1200 ticks of 0.5 / 1200 kPa leave 1.0 of 1.5 kPa.
	var saved: Array = _install(_data({"forcing_k": 30.0, "day_seconds": NOON_S}))
	var view: Node = _spawn(VIEW_SCENE)
	Game.step(1200)
	view.call(&"_process", DT)
	near(float(view.get_node("Clouds").get(&"dry_ice_left")), 2.0 / 3.0, 1e-9, "share left after 1200 ticks")
	near(float(view.call(&"_estimate_dry_ice_left", 1)), 2.0 / 3.0, 1e-9, "fallback estimate agrees")
	if Game.sim.has_method(&"dry_ice_left"):
		var ice: Dictionary = Game.sim.call(&"dry_ice_left")
		near(float(ice["left"]), 1.0, 1e-9, "the sim has 1.0 kPa left")
	_restore(saved, view)


## Bug: frost is gone before the melt line can clear it, or stays after the Thaw on a load.
func test_view_frost_holds_until_the_melt_line_clears_it() -> void:
	# Heat 210 + 46.5 = 256.5 K, halfway from the Clouds heat (240) to the Thaw heat (273).
	var saved: Array = _install(_data({"forcing_k": 46.5, "dry_ice_kpa": 0.0, "day_seconds": NOON_S}))
	var view: Node = _spawn(VIEW_SCENE)
	view.call(&"_process", DT)
	near(AtmoGlobals.get_value(&"planet_frost"), 0.725, 1e-6, "frost halfway from 1 to 0.45")
	AtmoGlobals.set_value(&"stage_thaw", 0.0)
	near(float(view.call(&"_frost_target", 290.0)), 0.45, 1e-6, "frost floor past the Thaw heat")
	AtmoGlobals.set_value(&"stage_thaw", 0.8)
	near(float(view.call(&"_frost_target", 273.0)), 0.45, 1e-6, "floor holds until stage_thaw 0.85")
	AtmoGlobals.set_value(&"stage_thaw", 0.925)
	near(float(view.call(&"_frost_target", 273.0)), 0.225, 1e-6, "half cleared at stage_thaw 0.925")
	_restore(saved, view)

	var data: GameData = _data(ALL_STAGES.merged({"humidity": 0.0, "day_seconds": NOON_S}))
	saved = _install(data)
	Game.step(1)
	var bytes: PackedByteArray = Game.sim.to_bytes()
	view = _spawn(VIEW_SCENE)
	Game.replace_sim(Sim.from_bytes(bytes, data))
	view.call(&"_process", DT)
	eq(AtmoGlobals.get_value(&"planet_frost"), 0.0, "no frost in a game loaded after the Thaw")
	_restore(saved, view)


## Bug: a game loaded mid shower, or on a dry afternoon, shows different weather from the game
## that was saved.
func test_view_loaded_weather_matches_the_saved_game() -> void:
	# First rain fires on tick 1 at day tick 2001, so dawn was tick -2000 and the shower starts on
	# tick 4600. The storm is over on tick 4001.
	var data: GameData = _data(ALL_STAGES.merged({"day_seconds": 100.0}))
	var saved: Array = _install(data)
	var view: Node = _spawn(VIEW_SCENE)
	Game.step(1)
	view.call(&"_process", DT)
	_step(view.get_node("FirstRain"), 330)
	Game.step(4299)
	view.call(&"_process", DT)
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "dry afternoon in the running game")
	Game.replace_sim(Sim.from_bytes(Game.sim.to_bytes(), data))
	eq(AtmoGlobals.get_value(&"stage_rain"), 0.0, "dry afternoon after a load")
	eq(float(view.get_node("FirstRain").get(&"rain_intensity")), 0.0, "no drops after the load")
	Game.step(500)
	view.call(&"_process", DT)
	near(AtmoGlobals.get_value(&"stage_rain"), 0.5, 1e-6, "shower 10 s in, in the running game")
	var running: float = view.get_node("FirstRain").get(&"rain_intensity")
	view.free()
	view = _spawn(VIEW_SCENE)
	Game.replace_sim(Sim.from_bytes(Game.sim.to_bytes(), data))
	near(AtmoGlobals.get_value(&"stage_rain"), 0.5, 1e-6, "same shower after a load")
	eq(float(view.get_node("FirstRain").get(&"rain_intensity")), running, "same drops after a load")
	near(running, 0.0532544, 1e-6, "drops at stage_rain 0.5")
	_restore(saved, view)
