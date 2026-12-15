extends "res://tests/support/test_case.gd"
## Sun and moon paths, the atmosphere's lights and quality switches, the Blue sky moment and
## the globals store. Run by atmo_tests.gd, which sets `tree`.

const Atmo = preload("res://scripts/world/atmosphere.gd")
const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
const ATMOSPHERE_SCENE: String = "res://scenes/world/atmosphere.tscn"
const BLUE_SKY_SCENE: String = "res://scenes/fx/stages/blue_sky.tscn"
const PLANET_JSON: String = "res://data/planet.json"

## Light 480 s of a 720 s day, from planet.json "day".
const LIGHT: float = 2.0 / 3.0
const NOON: float = 1.0 / 3.0
const MIDNIGHT: float = 5.0 / 6.0
## A frame step that sums exactly in binary, so 240 steps are 15.0 s.
const DT: float = 0.0625

var tree: SceneTree = null


func _spawn_atmosphere() -> Node3D:
	var atmo: Node3D = (load(ATMOSPHERE_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(atmo)
	return atmo


func _set_sky(t: float, sky: float, sun_factor: float) -> void:
	AtmoGlobals.set_value(&"day_time", t)
	AtmoGlobals.set_value(&"sun_factor", sun_factor)
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"stage_clouds", 0.0)
	AtmoGlobals.set_value(&"stage_rain", 0.0)
	AtmoGlobals.set_value(&"planet_pressure", 0.6 if sky < 0.5 else 2.0)


func _vec_near(got: Vector3, want: Vector3, tol: float, msg: String) -> void:
	check(got.distance_to(want) <= tol, "%s (got %s, want %s)" % [msg, str(got), str(want)])


# --- sun and moon paths ---------------------------------------------------------------

## Bug: the sun rises or sets at the wrong time or place, so light and sim disagree.
func test_sun_rises_east_and_sets_west_on_the_light_fraction() -> void:
	near(Atmo.sun_angle(0.0, LIGHT), 0.0, 1e-6, "angle at dawn")
	near(Atmo.sun_angle(LIGHT, LIGHT), PI, 1e-6, "angle at sunset")
	_vec_near(Atmo.path_direction(Atmo.sun_angle(0.0, LIGHT), 48.0, 0.0, false), Vector3(1.0, 0.0, 0.0), 1e-5, "sunrise due east on the horizon")
	_vec_near(Atmo.path_direction(Atmo.sun_angle(LIGHT, LIGHT), 48.0, 0.0, false), Vector3(-1.0, 0.0, 0.0), 1e-5, "sunset due west on the horizon")


## Bug: noon elevation or the south lean is wrong, so noon shadows point the wrong way.
func test_sun_peaks_south_at_48_degrees_at_midday() -> void:
	var d: Vector3 = Atmo.path_direction(Atmo.sun_angle(NOON, LIGHT), 48.0, 0.0, false)
	# (0, cos 42, sin 42): +z is south
	_vec_near(d, Vector3(0.0, 0.7431448, 0.6691306), 1e-5, "noon direction")


## Bug: the sun sits lowest somewhere other than midnight, or the night half jumps.
func test_sun_is_lowest_at_midnight() -> void:
	var d: Vector3 = Atmo.path_direction(Atmo.sun_angle(MIDNIGHT, LIGHT), 48.0, 0.0, false)
	_vec_near(d, Vector3(0.0, -0.7431448, -0.6691306), 1e-5, "midnight direction")


## Bug: the night half runs at a different speed at dusk, so twilight is cut short or drags.
func test_sun_speed_matches_across_dusk_and_dawn() -> void:
	var h: float = 1e-4
	var day_speed: float = PI / LIGHT
	var after_dusk: float = (Atmo.sun_angle(LIGHT + h, LIGHT) - Atmo.sun_angle(LIGHT, LIGHT)) / h
	var before_dawn: float = (TAU - Atmo.sun_angle(1.0 - h, LIGHT)) / h
	near(day_speed, 4.712389, 1e-5, "day speed is 1.5 pi per day")
	near(after_dusk, day_speed, 0.01, "speed just after dusk")
	near(before_dawn, day_speed, 0.01, "speed just before dawn")


## Bug: for some light fraction the sun runs backwards at night, or shows above the horizon
## at night or below it by day.
func test_sun_path_holds_for_any_light_fraction() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6061
	var bad: Array[String] = []
	for i: int in range(40):
		var frac: float = rng.randf_range(0.25, 0.85)
		var prev: float = -1.0
		for j: int in range(400):
			var u: float = float(j) / 400.0
			var a: float = Atmo.sun_angle(u, frac)
			var y: float = Atmo.path_direction(a, 48.0, 0.0, false).y
			if a <= prev:
				bad.append("fraction %.3f: angle not rising at u %.4f" % [frac, u])
			if u > 0.0 and u < frac and y < -1e-6:
				bad.append("fraction %.3f: sun below horizon by day at u %.4f" % [frac, u])
			if u > frac and y > 1e-6:
				bad.append("fraction %.3f: sun above horizon at night at u %.4f" % [frac, u])
			prev = a
		near(Atmo.sun_angle(frac, frac), PI, 1e-6, "fraction %.3f sets at its fraction" % frac)
	check(bad.is_empty(), "sun path breaks: " + ("" if bad.is_empty() else bad[0]))


## Bug: the moons share a path or a speed, or are up by day and down at night.
func test_moons_are_up_at_midnight_and_down_at_noon() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var a_mid: Vector3 = atmo.call(&"moon_a_direction", MIDNIGHT)
	var b_mid: Vector3 = atmo.call(&"moon_b_direction", MIDNIGHT)
	var a_noon: Vector3 = atmo.call(&"moon_a_direction", NOON)
	var b_noon: Vector3 = atmo.call(&"moon_b_direction", NOON)
	_vec_near(atmo.call(&"moon_a_direction", 0.60), Vector3(1.0, 0.0, 0.0), 1e-5, "big moon rises due east at 0.60")
	_vec_near(atmo.call(&"moon_b_direction", 0.75), Vector3(-1.0, 0.0, 0.0), 1e-5, "small moon rises due west at 0.75")
	# small moon: three turns a day, a quarter turn after rising at midnight, so at its 70 degree peak
	_vec_near(b_mid, Vector3(0.0, 0.9396926, 0.3420201), 1e-4, "small moon at its peak at midnight")
	check(a_mid.y > 0.8, "big moon high at midnight (y %.3f)" % a_mid.y)
	check(a_noon.y < 0.0, "big moon down at noon (y %.3f)" % a_noon.y)
	check(b_noon.y < 0.0, "small moon down at noon (y %.3f)" % b_noon.y)
	atmo.free()
	AtmoGlobals.reset()


# --- atmosphere lights ---------------------------------------------------------------

## Bug: the light shines from below the ground or from the opposite side of the sky.
func test_sun_light_shines_from_the_sun() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	for t: float in [0.05, NOON, 0.6]:
		_set_sky(t, 0.0, 1.0)
		atmo.call(&"update_now")
		var sun: DirectionalLight3D = atmo.get_node("Sun") as DirectionalLight3D
		var want: Vector3 = atmo.call(&"sun_direction", t)
		_vec_near(sun.global_transform.basis.z.normalized(), want, 1e-4, "sun light at t %.3f points back at the sun" % t)
	atmo.free()
	AtmoGlobals.reset()


## Bug: the sun lights the ground at night or while the sim's sun_factor says dark.
func test_sun_light_follows_sun_factor_and_night() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var sun: DirectionalLight3D = atmo.get_node("Sun") as DirectionalLight3D
	var moon: DirectionalLight3D = atmo.get_node("MoonLight") as DirectionalLight3D
	_set_sky(NOON, 0.0, 1.0)
	atmo.call(&"update_now")
	var full: float = sun.light_energy
	check(sun.visible and full > 0.0, "sun on at noon")
	check(not moon.visible, "moon light off at noon")
	_set_sky(NOON, 0.0, 0.5)
	atmo.call(&"update_now")
	near(sun.light_energy / full, 0.5, 1e-5, "half sun_factor gives half the light")
	_set_sky(NOON, 0.0, 0.0)
	atmo.call(&"update_now")
	check(not sun.visible, "sun off when sun_factor is 0")
	_set_sky(MIDNIGHT, 0.0, 0.0)
	atmo.call(&"update_now")
	check(not sun.visible, "sun off at midnight")
	check(moon.visible and moon.light_energy > 0.0, "big moon lights the ground at midnight")
	check(not bool(atmo.call(&"is_daylight")), "midnight is not daylight")
	atmo.free()
	AtmoGlobals.reset()


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Linear luminance of the flat ambient the Environment holds now, with the sky's share taken out.
func _flat_light(atmo: Node3D) -> float:
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	return _luma(env.ambient_light_color.srgb_to_linear()) * env.ambient_light_energy * (1.0 - env.ambient_light_sky_contribution)


## Linear luminance the sun, the big moon and the flat ambient give flat open ground, as the
## lights and Environment hold them now: x before exposure, y after it.
func _ground_light(atmo: Node3D) -> Vector2:
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	var l: float = _flat_light(atmo)
	for path: String in ["Sun", "MoonLight"]:
		var light: DirectionalLight3D = atmo.get_node(path) as DirectionalLight3D
		if light.visible:
			var up: float = maxf(light.global_transform.basis.z.normalized().y, 0.0)
			l += light.light_energy * _luma(light.light_color.srgb_to_linear()) * up
	return Vector2(l, l * env.tonemap_exposure)


## The sim's sun_factor at a day tick (core/planet.gd): up the dawn ramp, 1 in full light, down
## the dusk ramp, 0 at night. 720 s days, 480 s of light, 30 s ramps, 20 ticks a second.
func _sun_factor_at(tick: int) -> float:
	var ramp: int = 600
	var light: int = 9600
	if tick >= light:
		return 0.0
	if tick < ramp:
		return float(tick) / float(ramp)
	if tick > light - ramp:
		return float(light - tick) / float(ramp)
	return 1.0


func _set_air(t: float, sun_factor: float, pressure: float, sky: float, clouds: float, rain: float) -> void:
	AtmoGlobals.set_value(&"day_time", t)
	AtmoGlobals.set_value(&"sun_factor", sun_factor)
	AtmoGlobals.set_value(&"planet_pressure", pressure)
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"stage_clouds", clouds)
	AtmoGlobals.set_value(&"stage_rain", rain)


## Bug: ground in the rim's shadow goes black at a low sun before Blue sky, when the dark
## sky lights almost nothing.
func test_low_sun_shade_gets_flat_fill_before_blue_sky() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	# skylight 0.2 by the rise from sun height -0.25 to 0.3: 0.144 at t 0.03 (height 0.105),
	# 0.185 at 0.06 (0.207), 0.169 at 0.62 (0.162)
	for t: float in [0.03, 0.06, 0.62]:
		_set_sky(t, 0.0, 1.0)
		atmo.call(&"update_now")
		var flat: float = _flat_light(atmo)
		check(flat > 0.1, "flat fill at t %.2f before Blue sky (%.3f)" % [t, flat])
	atmo.free()
	AtmoGlobals.reset()


## Bug: night goes pitch black, or noon shade in thin air goes black (a cast shadow read as a
## black line on the ground), or the noon skylight runs at full strength and washes shade out.
func test_flat_ambient_at_noon_and_at_night() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	_set_sky(NOON, 0.0, 1.0)
	atmo.call(&"update_now")
	# thin skylight 0.2, 0.55 of it kept with the sun 48 degrees up
	near(_flat_light(atmo), 0.11, 1e-4, "thin air keeps some skylight at noon")
	_set_sky(NOON, 1.0, 1.0)
	atmo.call(&"update_now")
	# plus the air skylight 0.15 at 2.0 kPa, 0.4 of it kept
	near(_flat_light(atmo), 0.17, 1e-4, "thin and air skylight at noon after Blue sky")
	for sky: float in [0.0, 1.0]:
		_set_sky(MIDNIGHT, sky, 0.0)
		atmo.call(&"update_now")
		check(env.ambient_light_energy > 0.0, "flat ambient on at midnight, stage_sky %d" % int(sky))
	atmo.free()
	AtmoGlobals.reset()


## Walks `states` ([pressure, stage_sky, stage_clouds] in the order the planet reaches them) at
## each of `times` and returns the first place the ground light, the seen ground light or the
## sky's ambient share falls, or "".
func _first_fall(atmo: Node3D, times: Array[float], states: Array, rain: float) -> String:
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	for t: float in times:
		var tick: int = int(round(t * 14400.0)) % 14400
		var sf: float = _sun_factor_at(tick)
		var prev: Vector3 = Vector3(-1.0, -1.0, -1.0)
		var prev_state: String = ""
		for s: Array in states:
			_set_air(t, sf, float(s[0]), float(s[1]), float(s[2]), rain)
			atmo.call(&"update_now")
			var g: Vector2 = _ground_light(atmo)
			var now: Vector3 = Vector3(g.x, g.y, env.ambient_light_sky_contribution)
			var state: String = "%.2f kPa sky %.2f clouds %.2f" % [float(s[0]), float(s[1]), float(s[2])]
			for i: int in range(3):
				if now[i] < prev[i] * (1.0 - 1e-5) - 1e-7:
					var what: String = ["ground light", "seen ground light", "sky share"][i]
					return "%s falls at t %.4f (sun %.2f, rain %.2f) from %s to %s: %.5f to %.5f" % [what, t, sf, rain, prev_state, state, prev[i], now[i]]
			prev = now
			prev_state = state
	return ""


## Bug: a stage or more air darkens the ground at some sun height, as the low-sun fill that faded
## with Blue sky did at dawn and dusk. Blue sky comes at 2 kPa; Clouds at 240 K, which the
## pressure alone gives at 0.6 * 2^(30 / 11) = 3.98 kPa, or earlier with heat from machines.
func test_ground_light_never_falls_as_the_air_thickens() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var times: Array[float] = []
	for i: int in range(240):
		times.append(float(i) / 240.0)
	var by_pressure: Array = [[0.6, 0.0, 0.0], [1.0, 0.0, 0.0], [1.99, 0.0, 0.0], [2.0, 0.0, 0.0],
		[2.0, 0.5, 0.0], [2.0, 1.0, 0.0], [3.0, 1.0, 0.0], [3.98, 1.0, 0.0], [3.98, 1.0, 0.5],
		[3.98, 1.0, 1.0], [6.3, 1.0, 1.0], [20.0, 1.0, 1.0], [60.0, 1.0, 1.0]]
	var clouds_first: Array = [[0.6, 0.0, 0.0], [0.6, 0.0, 1.0], [2.0, 0.0, 1.0], [2.0, 0.5, 1.0],
		[2.0, 1.0, 1.0], [20.0, 1.0, 1.0]]
	var fall: String = _first_fall(atmo, times, by_pressure, 0.0)
	check(fall == "", "pressure order: " + fall)
	fall = _first_fall(atmo, times, clouds_first, 0.0)
	check(fall == "", "Clouds before Blue sky: " + fall)
	atmo.free()
	AtmoGlobals.reset()


## Bug: the rule holds on the planned path but breaks for some mix of pressure, stages and rain,
## such as a storm with the big moon up.
func test_ground_light_never_falls_for_any_path_of_stages() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8128
	var bad: String = ""
	for run: int in range(24):
		var times: Array[float] = []
		for i: int in range(40):
			times.append(rng.randf())
		var states: Array = []
		var p: float = 0.6
		var sky: float = 0.0
		var clouds: float = 0.0
		for step: int in range(8):
			states.append([p, sky, clouds])
			p *= rng.randf_range(1.0, 2.5)
			sky = minf(sky + rng.randf_range(0.0, 0.6), 1.0) if p >= 2.0 else sky
			clouds = minf(clouds + rng.randf_range(0.0, 0.6), 1.0) if rng.randf() < 0.5 else clouds
		var fall: String = _first_fall(atmo, times, states, rng.randf())
		if fall != "" and bad == "":
			bad = "run %d: %s" % [run, fall]
	check(bad == "", "random paths: " + bad)
	atmo.free()
	AtmoGlobals.reset()


## Bug: the light jumps between two ticks somewhere from the end of the day into night or from
## night into morning, such as a fill that switches on at sunrise or a moon that pops in.
func test_light_has_no_step_between_ticks_across_dusk_and_dawn() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var worst: float = 0.0
	var where: String = ""
	for s: Array in [[0.6, 0.0, 0.0], [2.0, 1.0, 0.0], [6.3, 1.0, 1.0]]:
		var prev: float = -1.0
		# from the start of the dusk ramp through night to a minute after dawn
		for tick: int in range(9000, 14400 + 1200):
			var day_tick: int = tick % 14400
			_set_air(float(day_tick) / 14400.0, _sun_factor_at(day_tick), float(s[0]), float(s[1]), float(s[2]), 0.0)
			atmo.call(&"update_now")
			var seen: float = _ground_light(atmo).y
			if prev > 0.0:
				var step: float = absf(seen - prev) / maxf(seen, prev)
				if step > worst:
					worst = step
					where = "tick %d at %.1f kPa: %.5f to %.5f" % [day_tick, float(s[0]), prev, seen]
			prev = seen
	check(worst <= 0.03, "largest step between ticks %.2f%% at %s" % [worst * 100.0, where])
	atmo.free()
	AtmoGlobals.reset()


## Bug: shadows stay crisp after Blue sky, or rain fails to soften them further.
func test_low_sun_shadows_soften_after_blue_sky_and_in_rain() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var sun: DirectionalLight3D = atmo.get_node("Sun") as DirectionalLight3D
	_set_sky(0.05, 0.0, 1.0)
	atmo.call(&"update_now")
	var thin: float = sun.shadow_blur
	_set_sky(0.05, 1.0, 1.0)
	atmo.call(&"update_now")
	var air: float = sun.shadow_blur
	AtmoGlobals.set_value(&"stage_rain", 1.0)
	atmo.call(&"update_now")
	var rain: float = sun.shadow_blur
	check(thin < air, "thin-air shadows sharper than after Blue sky (%.2f, %.2f)" % [thin, air])
	check(air < rain, "rain softens shadows further (%.2f, %.2f)" % [air, rain])
	atmo.free()
	AtmoGlobals.reset()


## Bug: the sun gets an angular size again, and soft shadows stipple the crater floor and
## outline lit strips at a low sun.
func test_sun_has_no_angular_size_at_any_hour_or_stage() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var sun: DirectionalLight3D = atmo.get_node("Sun") as DirectionalLight3D
	var worst: float = 0.0
	for sky: float in [0.0, 1.0]:
		for rain: float in [0.0, 1.0]:
			for i: int in range(40):
				_set_sky(float(i) / 60.0, sky, 1.0)
				AtmoGlobals.set_value(&"stage_rain", rain)
				atmo.call(&"update_now")
				worst = maxf(worst, sun.light_angular_distance)
	eq(worst, 0.0, "light_angular_distance through the day")
	atmo.free()
	AtmoGlobals.reset()


## Bug: exposure_lift is applied in linear units or not at all, so the moment's lift is off.
func test_exposure_lift_is_in_stops() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	_set_sky(NOON, 1.0, 1.0)
	atmo.call(&"update_now")
	var base: float = env.tonemap_exposure
	atmo.set(&"exposure_lift", 1.0)
	atmo.call(&"update_now")
	near(env.tonemap_exposure / base, 2.0, 1e-5, "one stop doubles exposure")
	atmo.set(&"exposure_lift", 0.0)
	atmo.free()
	AtmoGlobals.reset()


## Bug: quality 0 still runs volumetric fog and SSAO, or loses the distance haze with them.
func test_quality_switches_fog_and_ssao() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	_set_sky(NOON, 0.0, 1.0)
	atmo.call(&"set_quality", 2, 2)
	atmo.call(&"update_now")
	check(env.volumetric_fog_enabled and env.ssao_enabled, "quality 2 has volumetric fog and SSAO")
	var high_fog: float = env.fog_density
	atmo.call(&"set_quality", 0, 0)
	atmo.call(&"update_now")
	check(not env.volumetric_fog_enabled, "quality 0 turns volumetric fog off")
	check(not env.ssao_enabled, "quality 0 turns SSAO off")
	check(env.fog_density > high_fog, "quality 0 thickens depth fog to stand in for volumetric")
	atmo.call(&"set_quality", 7, -3)
	check(env.volumetric_fog_enabled and not env.ssao_enabled, "out-of-range levels clamp to 2 and 0")
	atmo.free()
	AtmoGlobals.reset()


## Bug: changing Settings does nothing until the scene reloads.
func test_settings_change_reaches_the_environment() -> void:
	var settings: Node = tree.root.get_node_or_null(^"Settings")
	if settings == null:
		pending("Settings autoload not loaded in this run")
		return
	var atmo: Node3D = _spawn_atmosphere()
	var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	var fog_was: int = int(settings.get(&"fog_quality"))
	var ssao_was: int = int(settings.get(&"ssao_quality"))
	settings.set(&"fog_quality", 0)
	settings.set(&"ssao_quality", 0)
	settings.emit_signal(&"changed")
	check(not env.volumetric_fog_enabled and not env.ssao_enabled, "Settings at 0 turns both off")
	settings.set(&"fog_quality", fog_was)
	settings.set(&"ssao_quality", ssao_was)
	settings.emit_signal(&"changed")
	atmo.free()
	AtmoGlobals.reset()


## Bug: the sun sets at a different time from the one the sim uses for sun_factor.
func test_light_fraction_matches_planet_data() -> void:
	var atmo: Node3D = _spawn_atmosphere()
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	var day: Dictionary = planet["day"]
	var from_data: float = float(day["light_seconds"]) / float(day["seconds"])
	var fraction: float = atmo.get(&"light_fraction")
	near(fraction, LIGHT, 1e-4, "light_fraction is 480 of 720")
	near(fraction, from_data, 1e-4, "light_fraction matches planet.json")
	atmo.free()
	AtmoGlobals.reset()


# --- Blue sky moment -----------------------------------------------------------------

class Counter:
	var n: int = 0
	func hit() -> void:
		n += 1


func _spawn_moment() -> Node:
	var moment: Node = (load(BLUE_SKY_SCENE) as PackedScene).instantiate()
	tree.root.add_child(moment)
	return moment


## Bug: the scene's timing drifts outside the 10 to 20 s the design asks for, or it plays at night.
func test_blue_sky_scene_settings() -> void:
	var moment: Node = _spawn_moment()
	var duration: float = moment.get(&"duration")
	check(duration >= 10.0 and duration <= 20.0, "duration %.1f s within 10 to 20" % duration)
	eq(moment.get(&"needs_daylight"), true, "Blue sky waits for daylight")
	moment.free()
	AtmoGlobals.reset()


## Bug: the moment finishes twice, never, early or late, or leaves the sky short of 1 or the
## exposure lifted.
func test_blue_sky_plays_once_and_ends_clean() -> void:
	AtmoGlobals.reset()
	var atmo: Node3D = _spawn_atmosphere()
	var moment: Node = _spawn_moment()
	var done: Counter = Counter.new()
	var sting: Counter = Counter.new()
	moment.connect(&"finished", done.hit)
	moment.connect(&"sting_cue", sting.hit)
	moment.call(&"play")
	eq(AtmoGlobals.get_value(&"stage_sky"), 0.0, "sky starts at 0, no pop")
	var finished_at: int = -1
	var sting_at: int = -1
	var prev_sky: float = 0.0
	var rising: bool = true
	for step: int in range(1, 300):
		moment.call(&"_process", DT)
		var sky: float = AtmoGlobals.get_value(&"stage_sky")
		if sky < prev_sky:
			rising = false
		prev_sky = sky
		if sting.n == 1 and sting_at < 0:
			sting_at = step
		if done.n == 1 and finished_at < 0:
			finished_at = step
	eq(finished_at, 240, "finished after 15.0 s of 1/16 s frames")
	eq(done.n, 1, "finished emitted once")
	eq(sting.n, 1, "sting emitted once")
	eq(sting_at, 8, "sting at 0.5 s")
	check(rising, "the front never falls back")
	eq(AtmoGlobals.get_value(&"stage_sky"), 1.0, "stage_sky ends at exactly 1")
	eq(atmo.get(&"exposure_lift"), 0.0, "exposure lift back to 0")
	check(bool(moment.call(&"is_done")), "moment is done")
	moment.free()
	atmo.free()
	AtmoGlobals.reset()


## Bug: exposure lifts before the sweep closes overhead, or stays up far longer than a beat.
func test_blue_sky_lift_comes_after_the_sweep() -> void:
	AtmoGlobals.reset()
	var atmo: Node3D = _spawn_atmosphere()
	var moment: Node = _spawn_moment()
	moment.call(&"play")
	var peak: float = 0.0
	var early_lift: bool = false
	var above_half_steps: int = 0
	var lifts: Array[float] = []
	for step: int in range(240):
		moment.call(&"_process", DT)
		var lift: float = atmo.get(&"exposure_lift")
		lifts.append(lift)
		if lift > 0.0 and AtmoGlobals.get_value(&"stage_sky") < 1.0:
			early_lift = true
		peak = maxf(peak, lift)
	for lift: float in lifts:
		if lift > 0.5 * peak:
			above_half_steps += 1
	check(peak > 0.0, "exposure lifts")
	check(not early_lift, "no lift before stage_sky reaches 1")
	var secs: float = float(above_half_steps) * DT
	check(secs >= 0.5 and secs <= 2.5, "lift above half its peak for %.2f s, want 0.5 to 2.5" % secs)
	moment.free()
	atmo.free()
	AtmoGlobals.reset()


## Bug: a loaded save replays the moment or fires its signals.
func test_blue_sky_set_reached_jumps_without_signals() -> void:
	AtmoGlobals.reset()
	var atmo: Node3D = _spawn_atmosphere()
	var moment: Node = _spawn_moment()
	var done: Counter = Counter.new()
	var sting: Counter = Counter.new()
	moment.connect(&"finished", done.hit)
	moment.connect(&"sting_cue", sting.hit)
	moment.call(&"set_reached")
	eq(AtmoGlobals.get_value(&"stage_sky"), 1.0, "stage_sky at 1")
	eq(atmo.get(&"exposure_lift"), 0.0, "no lift")
	near(float(moment.call(&"progress")), 1.0, 0.0, "progress 1")
	moment.call(&"play")
	check(not bool(moment.call(&"is_playing")), "play after reached does nothing")
	for step: int in range(300):
		moment.call(&"_process", DT)
	eq(done.n, 0, "no finished")
	eq(sting.n, 0, "no sting")
	eq(AtmoGlobals.get_value(&"stage_sky"), 1.0, "stage_sky still 1")
	moment.free()
	atmo.free()
	AtmoGlobals.reset()


## Bug: a second play() restarts the moment, or cutting it short leaves it half blue.
func test_blue_sky_replay_and_cut_short() -> void:
	AtmoGlobals.reset()
	var atmo: Node3D = _spawn_atmosphere()
	var moment: Node = _spawn_moment()
	var done: Counter = Counter.new()
	moment.connect(&"finished", done.hit)
	moment.call(&"play")
	for step: int in range(80):
		moment.call(&"_process", DT)
	moment.call(&"play")
	near(float(moment.call(&"progress")), 5.0 / 15.0, 1e-6, "second play keeps the clock at 5 s")
	moment.call(&"set_reached")
	eq(AtmoGlobals.get_value(&"stage_sky"), 1.0, "cut short: stage_sky 1")
	eq(atmo.get(&"exposure_lift"), 0.0, "cut short: no lift")
	for step: int in range(300):
		moment.call(&"_process", DT)
	eq(done.n, 0, "cut short: finished never fires")
	moment.free()
	atmo.free()
	AtmoGlobals.reset()


## Bug: an uneven frame rate skips the last step, leaving the sky short or the lift stuck.
func test_blue_sky_holds_for_any_frame_times() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var bad: Array[String] = []
	for run: int in range(30):
		AtmoGlobals.reset()
		var atmo: Node3D = _spawn_atmosphere()
		var moment: Node = _spawn_moment()
		var done: Counter = Counter.new()
		moment.connect(&"finished", done.hit)
		moment.call(&"play")
		var prev: float = 0.0
		var elapsed: float = 0.0
		while elapsed < 25.0:
			var dt: float = rng.randf_range(1.0 / 240.0, 0.25)
			elapsed += dt
			moment.call(&"_process", dt)
			var sky: float = AtmoGlobals.get_value(&"stage_sky")
			if sky < prev:
				bad.append("run %d: sky fell from %.4f to %.4f" % [run, prev, sky])
			prev = sky
		if done.n != 1:
			bad.append("run %d: finished %d times" % [run, done.n])
		if AtmoGlobals.get_value(&"stage_sky") != 1.0:
			bad.append("run %d: sky ended at %.6f" % [run, AtmoGlobals.get_value(&"stage_sky")])
		if float(atmo.get(&"exposure_lift")) != 0.0:
			bad.append("run %d: lift stuck at %.4f" % [run, float(atmo.get(&"exposure_lift"))])
		moment.free()
		atmo.free()
	check(bad.is_empty(), "uneven frames: " + ("" if bad.is_empty() else bad[0]))
	AtmoGlobals.reset()


# --- globals store -------------------------------------------------------------------

## Bug: an unwritten global reads 0 instead of its project default, so the sky starts wrong.
func test_globals_read_project_defaults_and_reset() -> void:
	AtmoGlobals.reset()
	near(AtmoGlobals.get_value(&"planet_pressure"), 0.6, 1e-6, "pressure starts at 0.6 kPa")
	near(AtmoGlobals.get_value(&"planet_heat"), 210.0, 1e-6, "heat starts at 210 K")
	near(AtmoGlobals.get_value(&"sun_factor"), 1.0, 1e-6, "sun_factor default 1")
	AtmoGlobals.set_value(&"planet_pressure", 2.0)
	near(AtmoGlobals.get_value(&"planet_pressure"), 2.0, 1e-6, "reads back what was written")
	AtmoGlobals.reset()
	near(AtmoGlobals.get_value(&"planet_pressure"), 0.6, 1e-6, "reset restores the default")
