extends "res://tests/support/test_case.gd"
## Golden scenarios for core/planet.gd (wave 1, engineer B). Fixture planet (design 4.2, 4.3):
## Heat = 210 + forcing + 2 * log2(Pressure / 0.6); dry ice 1.5 kPa thaws at 0.5 kPa a minute from
## 240 K; leak 1% a minute of Pressure above 0.6; stages Blue sky (P >= 2), Clouds (heat >= 240,
## solar x0.8), Soft suit (P >= 6.3, air 360 s), Thaw (heat >= 273 and P > 0.61, humidity x2 and
## +2 a minute), First rain (heat >= 273, humidity >= 100, P > 0.61). Day 720 s, light 480 s, ramps
## 30 s. Most tests switch the leak and dry ice off so one rule acts at a time.

const Fx = preload("res://tests/support/fixtures.gd")


func _sim(start: Dictionary, extra: Dictionary = {}) -> Sim:
	var calm: Dictionary = {"planet": {"start": {"dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}}
	return Fx.sim({}, Fx.merge(Fx.merge(calm, {"planet": {"start": start}}), extra))


func test_heat_follows_the_formula_at_two_pressures() -> void:
	if needs([Planet]):
		return
	near(_sim({"pressure_kpa": 2.0}).planet.heat(), 213.47393118833241, 1e-9, "210 + 2 * log2(2 / 0.6)")
	near(_sim({"pressure_kpa": 6.3, "forcing_k": 1.5}).planet.heat(), 218.28463484555752, 1e-9, "210 + 1.5 + 2 * log2(6.3 / 0.6)")


func test_blue_sky_fires_on_the_tick_pressure_reaches_2() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.998})
	Fx.steps(sim, 79)
	eq(sim.planet.has_stage(&"blue_sky"), false, "1.998 kPa is short of 2")
	sim.planet.add_terraform(&"pressure", 0.005)
	sim.step()
	var st: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.STAGE)
	eq([sim.planet.fired_stages(), st.size(), st[0]["tick"] if st.size() > 0 else -1, st[0]["index"] if st.size() > 0 else -1], [[&"blue_sky"], 1, 80, 1],
		"2.003 kPa fires Blue sky, stage 1, on tick 80")


func test_clouds_fire_at_240_k_and_cut_solar() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"forcing_k": 29.99})
	sim.step()
	eq([sim.planet.has_stage(&"clouds"), sim.planet.modifier(&"solar_factor", 1.0)], [false, 1.0], "239.99 K: no Clouds, full sun")
	sim.planet.add_terraform(&"forcing", 0.02)
	sim.step()
	eq(sim.planet.has_stage(&"clouds"), true, "240.01 K fires Clouds")
	near(sim.planet.modifier(&"solar_factor", 1.0), 0.8, 1e-12, "and solar drops to 0.8")


func test_soft_suit_doubles_air_at_6_3_kpa() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 6.298})
	sim.step()
	eq([sim.planet.fired_stages(), sim.planet.modifier(&"air_seconds", 180.0)], [[&"blue_sky"], 180.0], "6.298 kPa: Blue sky only, air 180 s")
	sim.planet.add_terraform(&"pressure", 0.005)
	sim.step()
	eq([sim.planet.fired_stages(), sim.planet.modifier(&"air_seconds", 180.0)], [[&"blue_sky", &"soft_suit"], 360.0], "6.303 kPa: Soft suit, air 360 s")


func test_thaw_needs_273_k_and_pressure_above_0_61() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.2, "forcing_k": 60.99})
	sim.step()
	eq([sim.planet.fired_stages(), sim.planet.liquid_water()], [[&"clouds"], false], "272.99 K: Clouds but no Thaw")
	sim.planet.add_terraform(&"forcing", 0.02)
	sim.step()
	eq([sim.planet.fired_stages(), sim.planet.liquid_water()], [[&"clouds", &"thaw"], true], "273.01 K at 1.2 kPa: Thaw, and water can be liquid")
	var thin: Sim = _sim({"forcing_k": 63.5})
	Fx.steps(thin, 10)
	eq([thin.planet.fired_stages(), thin.planet.liquid_water()], [[&"clouds"], false], "273.5 K at 0.6 kPa: too thin for Thaw")


func test_first_rain_and_the_humidity_factor_read_when_added() -> void:
	if needs([Planet]):
		return
	var after: Sim = _sim({"pressure_kpa": 1.2, "forcing_k": 61.5, "humidity": 99.6})
	after.step()
	after.planet.add_terraform(&"humidity", 0.25)
	after.step()
	eq(after.planet.fired_stages(), [&"clouds", &"thaw", &"first_rain"], "0.25 added after Thaw counts 0.5: 99.6 + 0.5 reaches 100 on tick 2")
	near(after.planet.humidity(), 100.0, 1e-12, "humidity stops at 100")
	var before: Sim = _sim({"pressure_kpa": 1.2, "forcing_k": 61.5, "humidity": 99.6})
	before.planet.add_terraform(&"humidity", 0.25)
	Fx.steps(before, 2)
	eq(before.planet.fired_stages(), [&"clouds", &"thaw"], "0.25 added before Thaw counts 0.25: no First rain")
	near(before.planet.humidity(), 99.85 + 2.0 / 1200.0, 1e-9, "99.85 plus one tick of ground melt")


func test_humidity_before_and_after_thaw() -> void:
	if needs([Planet]):
		return
	var cold: Sim = _sim({"pressure_kpa": 1.2})
	for _i: int in range(4):
		cold.planet.add_terraform(&"humidity", 0.25)
	Fx.steps(cold, 1201)
	near(cold.planet.humidity(), 1.0, 1e-12, "four ice before Thaw: +1, and no melt")
	var warm: Sim = _sim({"pressure_kpa": 1.2, "forcing_k": 61.5})
	warm.step()
	for _i: int in range(4):
		warm.planet.add_terraform(&"humidity", 0.25)
	warm.step()
	near(warm.planet.humidity(), 2.0 + 2.0 / 1200.0, 1e-9, "four ice after Thaw: +2, plus one tick of melt")
	Fx.steps(warm, 1200)
	near(warm.planet.humidity(), 4.0 + 2.0 / 1200.0, 1e-9, "and the ground melts 2 a minute")


func test_dry_ice_thaws_from_240_k() -> void:
	if needs([Planet]):
		return
	var warm: Sim = _sim({"forcing_k": 30, "dry_ice_kpa": 1.5})
	Fx.steps(warm, 1200)
	near(warm.planet.pressure(), 1.1, 1e-9, "240 K releases 0.5 kPa a minute")
	near(warm.planet.dry_ice_left(), 1.0, 1e-9, "leaving 1.0 kPa frozen")
	Fx.steps(warm, 2800)
	near(warm.planet.pressure(), 2.1, 1e-9, "all 1.5 kPa is out after 3 minutes")
	check(warm.planet.dry_ice_left() >= 0.0 and warm.planet.dry_ice_left() < 1e-9, "and none is left, never below 0 (got %s)" % warm.planet.dry_ice_left())
	var cold: Sim = _sim({"forcing_k": 29.98, "dry_ice_kpa": 1.5})
	Fx.steps(cold, 1200)
	eq([cold.planet.pressure(), cold.planet.dry_ice_left()], [0.6, 1.5], "239.98 K releases nothing")


func test_the_leak_takes_one_percent_a_minute_above_the_floor() -> void:
	if needs([Planet]):
		return
	var sim: Sim = Fx.sim({}, {"planet": {"start": {"pressure_kpa": 10.6, "dry_ice_kpa": 0}}})
	Fx.steps(sim, 1200)
	near(sim.planet.pressure(), 10.500497924968627, 1e-9, "10 kPa above the floor loses 1% over a minute, compounded each tick")
	var floor_sim: Sim = Fx.sim({}, {"planet": {"start": {"dry_ice_kpa": 0}}})
	Fx.steps(floor_sim, 1200)
	eq(floor_sim.planet.pressure(), 0.6, "at the 0.6 floor nothing leaks")


func test_sun_factor_ramps_at_dawn_and_dusk() -> void:
	if needs([Planet]):
		return
	var rows: Array = [[0, 0.0], [15, 0.5], [30, 1.0], [240, 1.0], [450, 1.0], [465, 0.5], [480, 0.0], [700, 0.0]]
	var got: Array = rows.map(func(r: Array) -> float: return _sim({"day_seconds": r[0]}).planet.sun_factor())
	eq(got, rows.map(func(r: Array) -> float: return r[1]), "dark at 0, half at 15 s, full from 30 s to 450 s, half at 465 s, dark from 480 s")


func test_dusk_and_dawn_events_and_the_day_count() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 479})
	Fx.steps(sim, 20)
	var dusk: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.DUSK)
	eq([dusk.size(), dusk[0]["tick"] if dusk.size() > 0 else -1, sim.planet.day_tick(), sim.planet.is_day()], [1, 20, 9600, false], "dusk on the tick the clock reaches 480 s")
	var dawn_sim: Sim = _sim({"day_seconds": 719})
	eq(dawn_sim.planet.day_number(), 1, "day 1")
	Fx.steps(dawn_sim, 20)
	var dawn: Array[Dictionary] = Fx.of_type(dawn_sim.drain_events(), Events.DAWN)
	eq([dawn.size(), dawn[0]["day"] if dawn.size() > 0 else -1, dawn_sim.planet.day_number(), dawn_sim.planet.day_tick()], [1, 2, 2, 0], "dawn starts day 2 at clock 0")


func test_a_stage_event_says_when_in_the_day_it_fired() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.998, "day_seconds": 600})
	sim.planet.add_terraform(&"pressure", 0.005)
	sim.step()
	var st: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.STAGE)
	eq(st, [{"type": Events.STAGE, "tick": 1, "id": &"blue_sky", "name": "Blue sky", "index": 1, "daylight_moment": true, "day_tick": 12001, "is_day": false}],
		"Blue sky at night: the event carries the clock so the sky change can wait for dawn")


func test_a_stage_never_fires_twice() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 2.5})
	sim.step()
	sim.planet.add_terraform(&"pressure", -1.0)
	Fx.steps(sim, 5)
	sim.planet.add_terraform(&"pressure", 1.0)
	Fx.steps(sim, 5)
	eq([Fx.of_type(sim.drain_events(), Events.STAGE).size(), sim.planet.has_stage(&"blue_sky")], [1, true], "dropping below 2 kPa and back gives no second event")


func test_views_list_readings_stages_and_the_next_goal() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({})
	sim.planet.add_terraform(&"pressure", 0.7)
	sim.step()
	var nx: Dictionary = sim.next_stage()
	eq([nx["id"], nx["name"]], [&"blue_sky", "Blue sky"], "the next stage is Blue sky")
	near(float(nx["progress"]), 0.5, 1e-9, "1.3 kPa is halfway from 0.6 to 2")
	var rows: Array[Dictionary] = sim.readings()
	eq([rows.size(), rows[1]["id"], rows[3]["locked"], rows[3]["value"]], [7, &"pressure", true, 0.0], "seven reading rows in file order; Shield is locked at 0")
	near(float(rows[1]["value"]), 1.3, 1e-12, "the pressure row shows 1.3")
	eq(sim.stages().map(func(r: Dictionary) -> bool: return r["fired"]), [false, false, false, false, false], "no stage has fired")


func test_a_queued_terraform_survives_save_and_load() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.998})
	Fx.steps(sim, 30)
	sim.planet.add_terraform(&"pressure", 0.005)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	sim.step()
	back.step()
	eq([back.planet.fired_stages(), back.planet.day_tick()], [[&"blue_sky"], 31], "the queued 0.005 kPa and the clock come back")
	eq(JSON.stringify(back.to_dict(), "", true, true), JSON.stringify(sim.to_dict(), "", true, true), "and the planet state matches")


# --- engineer B: rules the goldens above do not cover ---------------------------------------------

const SEEDS: Array[int] = [3, 7, 11, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89]
const RUN_TICKS: int = 600
const PLANET_EVENTS: Array[StringName] = [Events.STAGE, Events.DAWN, Events.DUSK]


## Bug: modifier applies effects in the order the stages fired, or keeps one effect per key.
func test_modifier_applies_fired_stages_in_file_order() -> void:
	if needs([Planet]):
		return
	var stages: Array = _stages_with({
		"blue_sky": [{"key": "pressure_factor", "op": "add", "value": 2}],
		"clouds": [{"key": "pressure_factor", "op": "set", "value": 5}],
		"soft_suit": [{"key": "pressure_factor", "op": "mul", "value": 0.5}]})
	var sim: Sim = _sim({"pressure_kpa": 6.3}, {"planet": {"stages": stages}})
	sim.step()
	near(sim.planet.modifier(&"pressure_factor", 1.0), 1.5, 1e-12, "Blue sky and Soft suit fire at 6.3 kPa: (1 + 2) x 0.5")
	sim.planet.add_terraform(&"forcing", 30.0)
	sim.step()
	near(sim.planet.modifier(&"pressure_factor", 1.0), 2.5, 1e-12, "Clouds fired last but is stage 2: (1 + 2), set 5, x 0.5")


## Bug: add_terraform applies a factor only to humidity, or reads one factor key for every effect.
func test_each_effect_reads_its_own_factor() -> void:
	if needs([Planet]):
		return
	var stages: Array = _stages_with({"blue_sky": [{"key": "pressure_factor", "op": "mul", "value": 3}, {"key": "forcing_factor", "op": "mul", "value": 4}]})
	var sim: Sim = _sim({"pressure_kpa": 2.0}, {"planet": {"stages": stages}})
	sim.step()
	sim.planet.add_terraform(&"pressure", 0.01)
	sim.planet.add_terraform(&"forcing", 0.01)
	sim.planet.add_terraform(&"humidity", 0.01)
	sim.step()
	near(sim.planet.pressure(), 2.03, 1e-12, "0.01 kPa x 3 on 2.0")
	near(sim.planet.forcing(), 0.04, 1e-12, "0.01 K x 4")
	near(sim.planet.humidity(), 0.01, 1e-12, "humidity has no factor before Thaw")


## Bug: next_stage measures Heat progress from base_k or from 0 instead of the Heat at game start.
func test_next_stage_heat_progress_starts_from_the_start_heat() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 2.4, "forcing_k": 18})
	sim.planet.add_terraform(&"forcing", 4.0)
	sim.step()
	var nx: Dictionary = sim.next_stage()
	eq(nx["id"], &"clouds", "Blue sky fired at 2.4 kPa, so Clouds is next")
	near(float(nx["progress"]), 0.5, 1e-9, "Heat started at 210 + 18 + 2 x log2(4) = 232 and is now 236, halfway to 240")


## Bug: next_stage takes progress from the first condition, or averages the conditions.
func test_next_stage_progress_follows_the_least_met_condition() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 9.6, "forcing_k": 56})
	sim.planet.add_terraform(&"humidity", 50.0)
	sim.step()
	var nx: Dictionary = sim.next_stage()
	eq(nx["id"], &"first_rain", "the first four stages fire on tick 1 at 9.6 kPa and 210 + 56 + 2 x log2(16) = 274 K")
	near(float(nx["progress"]), 0.5, 1e-9, "Heat and Pressure are met; humidity 50 of 100 is the least met")


## Bug: stages_view gives the current tick, or -1, instead of the tick the stage fired.
func test_stages_view_gives_the_tick_each_stage_fired() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.998})
	Fx.steps(sim, 9)
	sim.planet.add_terraform(&"pressure", 0.005)
	Fx.steps(sim, 6)
	var rows: Array[Dictionary] = sim.stages()
	eq([rows[0]["fired"], rows[0]["tick"], rows[1]["fired"], rows[1]["tick"]], [true, 10, false, -1], "Blue sky fired on tick 10 and it is now tick 15; Clouds has not fired")


## Bug: load_state forgets which stages fired, so a loaded game fires them again.
func test_a_fired_stage_stays_fired_after_save_and_load() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"pressure_kpa": 1.998})
	Fx.steps(sim, 9)
	sim.planet.add_terraform(&"pressure", 0.005)
	Fx.steps(sim, 6)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	Fx.steps(back, 5)
	eq([back.planet.fired_stages(), back.stages()[0]["tick"], Fx.of_type(back.drain_events(), Events.STAGE).size()], [[&"blue_sky"], 10, 0],
		"Blue sky comes back fired on tick 10 and does not fire again")


## Bug: the leak ignores leak_factor, or stages fire before the leak within a tick.
func test_leak_factor_holds_from_the_tick_after_its_stage_fires() -> void:
	if needs([Planet]):
		return
	var stages: Array = _stages_with({"blue_sky": [{"key": "leak_factor", "op": "set", "value": 0}]})
	var sim: Sim = Fx.sim({}, {"planet": {"start": {"pressure_kpa": 10.6, "dry_ice_kpa": 0}, "stages": stages}})
	Fx.steps(sim, 1200)
	near(sim.planet.pressure(), 10.6 - 10.0 * 0.01 / 1200.0, 1e-12, "tick 1 leaks 1% / 1200 of 10 kPa before Blue sky fires; leak factor 0 stops it after")


## Bug: dry ice thaws once Clouds has fired instead of while live Heat is 240 K or more (ruling 13).
func test_dry_ice_stops_when_heat_falls_below_240_after_clouds() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"forcing_k": 30, "dry_ice_kpa": 1.5})
	sim.step()
	sim.planet.add_terraform(&"forcing", -0.5)
	Fx.steps(sim, 100)
	eq(sim.planet.has_stage(&"clouds"), true, "Clouds fired on tick 1 at 240 K")
	near(sim.planet.dry_ice_left(), 1.5 - 0.5 / 1200.0, 1e-12, "one tick of thaw, then about 239.5 K stops it")


## Bug caught: Sim.dry_ice_left() giving the start amount or a figure that keeps falling while Heat
## is under 240 K (the Clouds moment's old estimate from the tick Clouds fired), a `>` where the rule
## says at or above, or a last release that leaves a sliver or goes below 0. The release is set to
## 0.5859375 kPa a minute, exactly 1/2048 kPa a tick, and the start to 1.5 + 1/4096 kPa, so every
## level is exact and the last tick releases only the 1/4096 left.
func test_dry_ice_left_falls_only_at_release_heat_and_reaches_zero_when_spent() -> void:
	if needs([Planet]):
		return
	var start: float = 1.5 + 1.0 / 4096.0
	var sim: Sim = _sim({"forcing_k": 30, "dry_ice_kpa": start}, {"planet": {"dry_ice": {"kpa_per_minute": 0.5859375}}})
	eq(sim.dry_ice_left(), {"left": start, "start": start}, "nothing released before tick 1")
	var per_tick: float = 1.0 / 2048.0
	var wrong: Array[String] = []
	var released: int = 0
	var empty_at: int = -1
	for t: int in range(4000):
		if t == 1000:
			sim.planet.add_terraform(&"forcing", -10.0)
		if t == 1500:
			sim.planet.add_terraform(&"forcing", 10.0)
		var before: float = float(sim.dry_ice_left()["left"])
		sim.step()
		var left: float = float(sim.dry_ice_left()["left"])
		var hot: bool = sim.planet.heat() >= 240.0
		var want: float = before
		if before > 0.0 and hot:
			want = before - minf(per_tick, before)
			released += 1
		if left != want:
			wrong.append("tick %d at %.4f K: %s kPa left, expected %s" % [sim.tick, sim.planet.heat(), left, want])
			break
		if left == 0.0 and empty_at < 0:
			empty_at = sim.tick
	eq(wrong, [], "each tick the level drops 1/2048 kPa when Heat is at or above 240 K and holds below it (forcing 30 gives exactly 240 K at 0.6 kPa)")
	eq([released, empty_at], [3073, 3573], "3072 full ticks and one of 1/4096 kPa; ticks 1001 to 1500 at forcing 20 release nothing, so it runs out on tick 3573")
	eq(sim.dry_ice_left(), {"left": 0.0, "start": start}, "none left, not below 0, and the start amount unchanged")


## Bug: the dial view gives light_ticks as the day length, misses the day count, or does not wrap.
func test_the_clock_view_after_dawn() -> void:
	if needs([Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 719.5})
	Fx.steps(sim, 15)
	var c: Dictionary = sim.time_of_day()
	eq([c["day_tick"], c["day_ticks"], c["day"], c["is_day"]], [5, 14400, 2, true], "14,390 + 15 wraps to tick 5 of 14,400 on day 2")
	near(float(c["sun"]), 5.0 / 600.0, 1e-12, "5 ticks into the 600-tick dawn ramp")


## Bug: the save writes planet floats as plain JSON numbers. Godot 4.6's JSON parser reads each of
## these fractions back one unit in the last place off (found by a scan; GDScript float literals
## go through the same parser, so the values are built by division).
func test_a_save_keeps_every_planet_float_bit_for_bit() -> void:
	if needs([Planet]):
		return
	var sim: Sim = Fx.sim({}, {"planet": {"start": {"pressure_kpa": 13.0 / 11.0, "forcing_k": 10.0 / 11.0,
		"humidity": 6.0 / 13.0, "dry_ice_kpa": 1.0 / 11.0}}})
	sim.planet.add_terraform(&"forcing", 2.0 / 17.0)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.planet.pressure(), back.planet.forcing(), back.planet.humidity(), back.planet.dry_ice_left()],
		[13.0 / 11.0, 10.0 / 11.0, 6.0 / 13.0, 1.0 / 11.0], "pressure, forcing, humidity and dry ice come back exactly")
	back.step()
	eq(back.planet.forcing(), 10.0 / 11.0 + 2.0 / 17.0, "and so does the queued forcing")


## Bug: a value the next tick reads (a reading, the dry ice, the clock, a queued amount, a fired
## stage) is left out of the save or comes back changed, so a loaded game drifts.
func test_a_game_saved_at_any_tick_ends_like_one_that_never_stopped() -> void:
	if needs([Planet]):
		return
	var drift: Array[String] = []
	var fired_after_save: int = 0
	for s: int in SEEDS:
		var run: Dictionary = _random_run(s)
		var whole: Array = _play(Fx.sim({}, run["overrides"]), run, -1, Callable())
		var saved: Array = _play(Fx.sim({}, run["overrides"]), run, int(run["save_at"]), Callable())
		var a: Sim = whole[0]
		var b: Sim = saved[0]
		var a_text: String = JSON.stringify(a.to_dict()["planet"], "", true, true)
		var b_text: String = JSON.stringify(b.to_dict()["planet"], "", true, true)
		if whole[1] != saved[1] or a_text != b_text:
			drift.append("seed %d saved at tick %d" % [s, run["save_at"]])
		for e: Dictionary in whole[1]:
			if e["type"] == Events.STAGE and int(e["tick"]) > int(run["save_at"]):
				fired_after_save += 1
	eq(drift, [], "planet state and planet events after %d ticks match a run that never stopped" % RUN_TICKS)
	check(fired_after_save >= 8, "the seeds fire at least 8 stages after their save tick (got %d)" % fired_after_save)


## Bug: for some start and some run of terraform amounts, a stage fires twice, fired_stages is in
## file order instead of firing order, stages on one tick fire out of file order, the leak takes
## Pressure under the floor, or dry ice or humidity leaves its range.
func test_planet_invariants_hold_for_random_runs() -> void:
	if needs([Planet]):
		return
	var broken: Array[String] = []
	for s: int in SEEDS:
		var run: Dictionary = _random_run(s)
		var start: Dictionary = run["overrides"]["planet"]["start"]
		var ice: float = start["dry_ice_kpa"]
		var watch: Callable = func(now: Sim) -> void:
			var p: Planet = now.planet
			if p.pressure() < 0.6 or p.dry_ice_left() < 0.0 or p.dry_ice_left() > ice or p.humidity() < 0.0 or p.humidity() > 100.0:
				broken.append("seed %d tick %d: P %s, dry ice %s, humidity %s" % [s, now.tick, p.pressure(), p.dry_ice_left(), p.humidity()])
		var played: Array = _play(Fx.sim({}, run["overrides"]), run, -1, watch)
		var sim: Sim = played[0]
		var ids: Array[StringName] = []
		var last: Dictionary = {}
		for e: Dictionary in played[1]:
			if e["type"] != Events.STAGE:
				continue
			if ids.has(e["id"]):
				broken.append("seed %d: %s fired twice" % [s, e["id"]])
			if not last.is_empty() and int(last["tick"]) == int(e["tick"]) and int(last["index"]) > int(e["index"]):
				broken.append("seed %d tick %d: stage %d fired before stage %d" % [s, e["tick"], last["index"], e["index"]])
			ids.append(e["id"])
			last = e
		if sim.planet.fired_stages() != ids:
			broken.append("seed %d: fired_stages %s, events %s" % [s, sim.planet.fired_stages(), ids])
	eq(broken, [], "a stage fires once, in file order within a tick; P >= 0.6, dry ice in 0..start, humidity in 0..100")


## The fixture stages with the effects of the named stages replaced.
func _stages_with(effects: Dictionary) -> Array:
	var planet: Dictionary = Fx.raw()["planet"]
	var stages: Array = planet["stages"]
	for st: Variant in stages:
		var sd: Dictionary = st
		if effects.has(sd["id"]):
			sd["effects"] = effects[sd["id"]]
	return stages


## A random start and terraform schedule for `run_seed`: {overrides, schedule, save_at}. A schedule
## row is [tick, effect, amount], queued when the sim reaches that tick. One row falls on save_at,
## so the save holds a queued amount. Amounts are never negative.
func _random_run(run_seed: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed
	var start: Dictionary = {"pressure_kpa": _double(rng, 0.6, 7.0), "forcing_k": _double(rng, 0.0, 70.0),
		"humidity": _double(rng, 0.0, 100.0), "dry_ice_kpa": _double(rng, 0.0, 1.5), "day_seconds": rng.randi_range(0, 719)}
	var overrides: Dictionary = {"planet": {"start": start, "leak": {"fraction_per_minute": _double(rng, 0.0, 0.5)}}}
	var effects: Array[StringName] = [&"pressure", &"forcing", &"humidity"]
	var most: Array[float] = [0.05, 0.5, 0.5]
	var save_at: int = rng.randi_range(1, RUN_TICKS / 3)
	var schedule: Array = []
	for t: int in range(RUN_TICKS):
		if rng.randf() < 0.2 or t == save_at:
			var k: int = rng.randi_range(0, 2)
			schedule.append([t, effects[k], _double(rng, 0.0, most[k])])
	return {"overrides": overrides, "schedule": schedule, "save_at": save_at}


## A value in lo..hi that uses every bit of a double, as values do after a few minutes of play.
## randf_range gives single precision, which JSON always reads back exactly.
static func _double(rng: RandomNumberGenerator, lo: float, hi: float) -> float:
	return lo + (hi - lo) * (float(rng.randi()) / 4294967296.0)


## Runs `sim` to RUN_TICKS, queueing each schedule row when sim.tick reaches it. With save_at >= 0
## the game goes through a JSON save and load at that tick, after that tick's row is queued.
## `each_tick`, when valid, gets the sim after every step. Returns [the sim at the end, its stage,
## dawn and dusk events].
func _play(sim: Sim, run: Dictionary, save_at: int, each_tick: Callable) -> Array:
	var schedule: Array = run["schedule"]
	var events: Array[Dictionary] = []
	var i: int = 0
	while sim.tick < RUN_TICKS:
		while i < schedule.size() and int(schedule[i][0]) == sim.tick:
			var row: Array = schedule[i]
			sim.planet.add_terraform(row[1], row[2])
			i += 1
		if sim.tick == save_at:
			sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
		sim.step()
		for e: Dictionary in sim.drain_events():
			if PLANET_EVENTS.has(e["type"]):
				events.append(e)
		if each_tick.is_valid():
			each_tick.call(sim)
	return [sim, events]
