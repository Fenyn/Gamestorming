extends "res://tests/support/test_case.gd"
## The scripted players (tools/balance/player.gd) play the tuned route (tools/balance/route.json) on
## the real data in data/, through Sim commands only. Guards the demo path of design section 14
## against a tuning pass, a core change or a map change that leaves the demo slower, out of order,
## or unfinishable, and guards the life support set the player builds before Blue sky. The stage
## windows are the section 14 balance windows made half again as wide.
##
## The default suite plays the steady player to minute 15 (about 5 s) and runs a bare sim with
## nothing built (about 1 s). The steady player to its last goal and the slow player to First rain
## take about 75 s together, so they run only when the environment variable AP_FULL_ROUTE is 1:
##   $env:AP_FULL_ROUTE = "1"; & $godot --headless --path advance-party -s tests/run_core.gd -- --only=route

const Player = preload("res://tools/balance/player.gd")
const ROUTE_PATH: String = "res://tools/balance/route.json"
const DATA_DIR: String = "res://data/"


func _data() -> GameData:
	var data: GameData = GameData.from_dicts(GameData.read_dir(DATA_DIR))
	check(data.is_valid(), "data/ loads without errors: %s" % "; ".join(data.errors))
	return data


func _player(who: String) -> Player:
	var route: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_PATH))
	check(route is Dictionary, "tools/balance/route.json parses to an object")
	if not route is Dictionary:
		return null
	var p: Player = Player.new()
	check(p.setup(route, who, _data()), "the route has a %s player and the sim starts: %s" % [who, "; ".join(p.errors)])
	return p


func _stage_order(p: Player) -> Array[String]:
	var order: Array[String] = []
	for m: Dictionary in p.marks:
		if m["kind"] == "stage":
			order.append(String(m["id"]))
	return order


## The set's first full day after every machine of it has worked, against `times` one player's need.
## One player over a 720 s day: 1 oxygen a second of air is 720 oxygen, 100 water per 600 s is 120
## water, one ration per 900 s is 0.8 rations.
func _check_cover(p: Player, times: float, who: String) -> void:
	var day: Array = p.life_bins["day"]
	var night: Array = p.life_bins["night"]
	eq(int(day[0]) + int(night[0]), 14400, "%s: the set's first full day and night is measured before First rain" % who)
	var o2: float = float(day[1]) + float(night[1])
	var water: float = float(day[2]) + float(night[2])
	var rations: float = float(day[3]) + float(night[3])
	check(o2 >= 720.0 * times, "%s: the set puts at least %.0f oxygen into the lander over that day (got %.0f, %.2fx)" % [who, 720.0 * times, o2, o2 / 720.0])
	check(water >= 120.0 * times, "%s: the set puts at least %.0f water into the lander over that day (got %.0f, %.2fx)" % [who, 120.0 * times, water, water / 120.0])
	check(rations >= 0.8 * times, "%s: the set grows at least %.2f rations over that day (got %.2f, %.2fx)" % [who, 0.8 * times, rations, rations / 0.8])


## Catches: a kit, oven, smelting or crafting number that slows the first fifteen minutes; a core
## change that stops belts feeding the ovens or research finishing; a map or footprint change that
## makes the route's early placements refuse; an early blackout; a Life support tech or set parts
## cost that leaves the set unbuilt at minute 15; a pipe or power change that leaves the extractor,
## the electrolyser or the grow box idle.
func test_the_steady_route_reaches_blue_sky_inside_its_window_with_life_support_running() -> void:
	var p: Player = _player("steady")
	if p == null:
		return
	# Blue sky window 11 to 16 minutes, half again as wide: 9.75 to 17.25 minutes, ticks 11700 to 20700.
	p.run(20701, &"blue_sky")
	var fired: Dictionary = p.stage_ticks()
	check(fired.has("blue_sky"), "Blue sky fires by minute 17.25 (tick 20700)")
	var at: int = int(fired.get("blue_sky", -1))
	check(at >= 11700 and at <= 20700, "Blue sky fires between ticks 11700 and 20700 (got tick %d)" % at)
	var techs: Dictionary = p.tech_ticks()
	check(techs.has("automation") and techs.has("logistics") and int(techs.get("logistics", 1 << 30)) < at,
		"Automation and Logistics are researched before Blue sky, as in section 14 minutes 5 to 13")
	# Minute 15 is tick 18000.
	p.run(18001, &"")
	check(p.tech_ticks().has("life_support"), "Life support is researched by minute 15")
	check(p.set_tick >= 0 and p.set_tick <= 18000,
		"the water extractor, electrolyser and grow box have all worked by minute 15 (got tick %d)" % p.set_tick)
	eq(p.errors.size(), 0, "every placement and recipe of the route to minute 15 is accepted: %s" % "; ".join(p.errors))
	eq(p.blackouts, 0, "no blackout by minute 15")


## Catches: a lander_stock, oxygen_per_air_second or air meter change that lets a player who builds
## nothing keep breathing far past the life support build, or that runs the lander dry before the
## set can be built.
func test_with_nothing_built_the_lander_runs_out_of_oxygen_between_minutes_18_and_24() -> void:
	var data: GameData = _data()
	var sim: Sim = Sim.new_game(data)
	check(sim != null, "Sim.new_game accepts data/")
	if sim == null:
		return
	var lander: int = sim.lander_id()
	# The steady player at the lander refills when air is more than 10 s below full (player.gd _care),
	# checked once a second. Air is 180 s and drains 1 s a second, so a refill comes every 11 s and
	# takes 11 oxygen; 1200 oxygen lasts 109 refills plus 1 oxygen, empty at tick 24200 (20.2 min).
	# A stock of 4800 never runs out by minute 24 and one of 700 runs out at minute 11.7.
	var dry_at: int = -1
	while sim.tick < 28801:
		for _i: int in range(GameData.TICKS_PER_SECOND):
			sim.step()
		var air: Dictionary = sim.meters()["air"]
		if float(air["seconds"]) < float(air["full_seconds"]) - 10.0:
			sim.apply(Cmd.refill())
		if sim.machines.fluid_amount(lander, &"oxygen") < 0.05:
			dry_at = sim.tick
			break
	check(dry_at >= 21600 and dry_at <= 28800,
		"with nothing built the lander's oxygen runs out between minutes 18 and 24, ticks 21600 to 28800 (got tick %d)" % dry_at)


## Catches: anything that delays a later stage out of its window (a terraform rate, a tech cost, a
## power or crafting number, the set's power or parts), stages firing out of order, a route the
## player cannot finish without blacking out, and a set that slides toward one player's bare need.
func test_the_steady_route_reaches_first_rain_with_each_stage_inside_its_window() -> void:
	if OS.get_environment("AP_FULL_ROUTE") != "1":
		pending("the whole steady route plays about 54 minutes of game in about 35 s; set AP_FULL_ROUTE=1 to run it")
		return
	var p: Player = _player("steady")
	if p == null:
		return
	# First rain window 46 to 56 minutes, half again as wide: 43.5 to 58.5 minutes, tick 70200.
	p.run(70201, &"first_rain")
	var want: Array[String] = ["blue_sky", "clouds", "soft_suit", "thaw", "first_rain"]
	eq(_stage_order(p), want, "all five stages fire, in the design order")
	var fired: Dictionary = p.stage_ticks()
	# [stage, first tick, last tick]: section 14 windows half again as wide, in minutes times 1200.
	var rows: Array = [
		["blue_sky", 11700, 20700],    # 11 to 16 min -> 9.75 to 17.25
		["clouds", 20700, 33300],      # 19 to 26 min -> 17.25 to 27.75
		["soft_suit", 31200, 45600],   # 28 to 36 min -> 26 to 38
		["thaw", 43200, 57600],        # 38 to 46 min -> 36 to 48
		["first_rain", 52200, 70200],  # 46 to 56 min -> 43.5 to 58.5
	]
	for row: Array in rows:
		var at: int = int(fired.get(row[0], -1))
		check(at >= int(row[1]) and at <= int(row[2]), "%s fires between ticks %d and %d (got tick %d)" % [row[0], row[1], row[2], at])
	eq(p.blackouts, 0, "no blackout on the way to First rain")
	var meters: Dictionary = p.sim.meters()
	for id: String in ["air", "water", "food"]:
		check(float((meters[id] as Dictionary)["seconds"]) > 0.0, "the %s meter is not empty at First rain" % id)
	eq(p.errors.size(), 0, "every placement and recipe of the route is accepted: %s" % "; ".join(p.errors))
	# Measured 1.56x oxygen, 3.7x water, 1.6x rations (2026-12-13).
	_check_cover(p, 1.3, "steady")
	# Past First rain: Hydrology and a water pump on the pond finish the last goal. Ten minutes past
	# the First rain window is tick 82200.
	p.run_goals(82201)
	eq(p.sim.goals_view()["done"], true, "every goal is done by minute 68.5, the water pump last")
	eq(p.errors.size(), 0, "every placement after First rain is accepted: %s" % "; ".join(p.errors))
	_check_goals(p, _last_goal(p), "steady")


## The id of the chain's last goal.
static func _last_goal(p: Player) -> StringName:
	return p.data.goals[p.data.goals.size() - 1].id


## Catches: a goal the route cannot finish (a step on an id the route never builds, a working step
## on a machine that never runs) or a chain order that holds the player back. Prints one line a
## goal: the minute it was done and the seconds it was the current goal.
func _check_goals(p: Player, last: StringName, who: String) -> void:
	var open: Array[String] = []
	for row: Dictionary in p.goal_rows():
		var done: int = int(row["done"])
		print("  %s goal %-13s done %s, current %5.0f s%s" % [who, row["goal"], "%6.2f min" % (done / 1200.0) if done >= 0 else "     -    ",
			int(row["current"]) / 20.0, "" if int(row["ready"]) < 0 else ", steps all met at %.2f min" % (int(row["ready"]) / 1200.0)])
		if done < 0 and open.size() < 1 + p.data.goals.size():
			open.append(String(row["goal"]))
	for w: String in p.goals_waiting(3 * GameData.TICKS_PER_MINUTE):
		print("  %s goal wait: %s" % [who, w])
	var through: Array[String] = []
	for g: GameData.GoalDef in p.data.goals:
		through.append(String(g.id))
		if g.id == last:
			break
	var missing: Array[String] = []
	for id: String in through:
		if open.has(id):
			missing.append(id)
	eq(missing, [], "%s: every goal through %s is done by the end of the run" % [who, last])


## Catches: a set that a slower player cannot get running before the lander's stock runs dry, a set
## whose power share at night leaves the slow player blacking out, stages that a slow player never
## reaches or reaches out of order, and a set that slides toward bare need on the slow route.
func test_the_slow_route_builds_life_support_before_the_stock_runs_dry_and_reaches_first_rain() -> void:
	if OS.get_environment("AP_FULL_ROUTE") != "1":
		pending("the whole slow route plays about 66 minutes of game in about 35 s; set AP_FULL_ROUTE=1 to run it")
		return
	var p: Player = _player("slow")
	if p == null:
		return
	# 72 minutes is tick 86400.
	p.run(86401, &"first_rain")
	var want: Array[String] = ["blue_sky", "clouds", "soft_suit", "thaw", "first_rain"]
	eq(_stage_order(p), want, "all five stages fire by minute 72, in the design order")
	check(p.set_tick >= 0, "the slow player gets the whole set working")
	var dry: int = int(p.dry_at.get("oxygen", 1 << 30))
	check(p.set_tick >= 0 and p.set_tick < dry,
		"the set works before the lander's oxygen runs out (set tick %d, dry tick %d)" % [p.set_tick, int(p.dry_at.get("oxygen", -1))])
	eq(p.blackouts, 0, "no blackout on the slow route")
	eq(p.errors.size(), 0, "every placement and recipe of the slow route is accepted: %s" % "; ".join(p.errors))
	# Measured 1.39x oxygen, 3.4x water, 1.5x rations (2026-12-13).
	_check_cover(p, 1.3, "slow")
	_check_goals(p, &"rain", "slow")
