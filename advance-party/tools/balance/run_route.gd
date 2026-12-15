extends SceneTree
## Plays a route with the scripted player and prints the timeline. See README.md in this folder.
##
## godot --headless --path advance-party -s tools/balance/run_route.gd -- [flags]
##   --player=steady|slow      which player in the route plays (default steady)
##   --route=<res path>        default res://tools/balance/route.json
##   --data=<dir>              the data folder (default res://data/); a copy with numbers not yet
##                             in data/ (absolute paths work)
##   --minutes=<n>             stop after n minutes of game time (default 125)
##   --until=<stage id>        stop when this stage fires (default first_rain; "none" plays on;
##                             "goals" plays until every goal is done)
##   --what-if=<res path>      a JSON file deep-merged over the data folder for this run only
##   --check                   only place every machine of the route with free build and report
##                             refusals and machines left off the power networks
##   --log                     also print the player's log (refusals, stalls, chores)
##   --debug                   the log with every fetch, smelt and chore the player makes
##   --steps                   list every step with its start and end (default: steps of a minute or more)
##   --strict                  exit 1 when a stage the run reached is outside its route window, a
##                             stage before --until never fired, or the player blacked out

const Player = preload("res://tools/balance/player.gd")

var data_dir: String = "res://data/"


func _init() -> void:
	var who: String = "steady"
	var route_path: String = "res://tools/balance/route.json"
	var minutes: float = 125.0
	var until: String = "first_rain"
	var what_if: String = ""
	var check: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--player="):
			who = arg.trim_prefix("--player=")
		elif arg.begins_with("--route="):
			route_path = arg.trim_prefix("--route=")
		elif arg.begins_with("--data="):
			data_dir = arg.trim_prefix("--data=")
		elif arg.begins_with("--minutes="):
			minutes = float(arg.trim_prefix("--minutes="))
		elif arg.begins_with("--until="):
			until = arg.trim_prefix("--until=")
		elif arg.begins_with("--what-if="):
			what_if = arg.trim_prefix("--what-if=")
		elif arg == "--check":
			check = true
		elif arg == "--log" or arg == "--debug" or arg == "--strict" or arg == "--steps":
			pass
		else:
			printerr("unknown flag: " + arg)
			quit(1)
			return
	var route: Dictionary = _json(route_path)
	if route.is_empty():
		printerr("cannot read the route " + route_path)
		quit(1)
		return
	var files: Dictionary = GameData.read_dir(data_dir)
	if what_if != "":
		files = _merge(files, _json(what_if))
	var data: GameData = GameData.from_dicts(files)
	if not data.is_valid():
		printerr("data errors: " + "; ".join(data.errors))
		quit(1)
		return
	if check:
		quit(_check(route, data))
		return
	var p: Variant = Player.new()
	if not p.setup(route, who, data):
		printerr("; ".join(p.errors))
		quit(1)
		return
	p.debug = OS.get_cmdline_user_args().has("--debug")
	var max_tick: int = roundi(minutes * GameData.TICKS_PER_MINUTE)
	var t0: int = Time.get_ticks_usec()
	var last_stage: StringName = StringName(until) if until != "none" and until != "goals" else &""
	if until == "goals":
		p.run_goals(max_tick)
		last_stage = p.sim.data.planet.stages[p.sim.data.planet.stages.size() - 1].id
	else:
		p.run(max_tick, last_stage)
	var us: int = Time.get_ticks_usec() - t0
	_report(p, route, who, route_path, what_if, us)
	if OS.get_cmdline_user_args().has("--strict"):
		var misses: Array[String] = _misses(p, route, last_stage)
		if until == "goals" and not bool(p.sim.goals_view()["done"]):
			misses.append("goal %s never done" % p.sim.goals_view()["id"])
		print("")
		print("strict: " + ("pass" if misses.is_empty() else "FAIL " + "; ".join(misses)))
		quit(0 if misses.is_empty() else 1)
		return
	quit(0)


## What --strict fails on: stages outside their windows, stages up to `until` that never fired, and
## blackouts.
func _misses(p: Variant, route: Dictionary, until: StringName) -> Array[String]:
	var out: Array[String] = []
	var windows: Dictionary = route.get("windows", {})
	var fired: Dictionary = p.stage_ticks()
	for s: GameData.StageDef in p.sim.data.planet.stages:
		var id: String = String(s.id)
		var w: Array = windows.get(id, [])
		if fired.has(id):
			var m: float = int(fired[id]) / float(GameData.TICKS_PER_MINUTE)
			if w.size() == 2 and (m < float(w[0]) or m > float(w[1])):
				out.append("%s at %.1f outside %s" % [id, m, w])
		elif until != &"":
			out.append("%s never fired" % id)
		if s.id == until:
			break
	if p.blackouts > 0:
		out.append("%d blackouts" % p.blackouts)
	return out


func _report(p: Variant, route: Dictionary, who: String, route_path: String, what_if: String, us: int) -> void:
	var sim: Sim = p.sim
	print("player %s, route %s, data %s%s" % [who, route_path, data_dir, (" + " + what_if) if what_if != "" else ""])
	print("played %.1f min (%d ticks) in %.1f s, %d us a tick" % [sim.tick / 1200.0, sim.tick, us / 1e6, us / maxi(sim.tick, 1)])
	print("")
	print("timeline (minutes)")
	for m: Dictionary in p.marks:
		if m["kind"] == "dusk" or m["kind"] == "dawn":
			continue
		print("  %6.2f  %-12s %-16s %s" % [int(m["tick"]) / 1200.0, m["kind"], m["id"], m["note"]])
	print("")
	print("stages against the windows")
	var windows: Dictionary = route.get("windows", {})
	var fired: Dictionary = p.stage_ticks()
	for s: GameData.StageDef in sim.data.planet.stages:
		var id: String = String(s.id)
		var w: Array = windows.get(id, [])
		var at: String = "%.1f" % (int(fired[id]) / 1200.0) if fired.has(id) else "-"
		var verdict: String = ""
		if fired.has(id) and w.size() == 2:
			var m: float = int(fired[id]) / 1200.0
			verdict = "early" if m < float(w[0]) else ("late" if m > float(w[1]) else "in")
		print("  %-11s %6s   window %s  %s" % [id, at, w, verdict])
	print("")
	print("goals: minute done, seconds as the current goal, minute every step had held while an earlier goal was current")
	for row: Dictionary in p.goal_rows():
		var done: int = int(row["done"])
		var ready: int = int(row["ready"])
		print("  %-13s %6s  %5.0f s  %s" % [row["goal"], "%.2f" % (done / 1200.0) if done >= 0 else "-", int(row["current"]) / 20.0,
			"%.2f" % (ready / 1200.0) if ready >= 0 else ""])
	for w: String in p.goals_waiting(3 * GameData.TICKS_PER_MINUTE):
		print("  waited: " + w)
	print("")
	print("power, all networks (average kW over the period; sat = the lander network's satisfaction)")
	print("  %-24s %-28s %-28s %s" % ["period", "day supply/demand  sat", "night supply/demand  sat", "battery kJ max"])
	var labels: Array[String] = ["start to " + _stage_name(sim, 0)]
	for i: int in range(sim.data.planet.stages.size()):
		labels.append(_stage_name(sim, i) + " to " + (_stage_name(sim, i + 1) if i + 1 < sim.data.planet.stages.size() else "end"))
	for i: int in range(p.power.size()):
		var bin: Dictionary = p.power[i]
		print("  %-24s %-28s %-28s %.0f" % [labels[i] if i < labels.size() else str(i), _row(bin["day"]), _row(bin["night"]),
			maxf(float(bin["day"][4]), float(bin["night"][4]))])
	print("")
	print("loads by machine (average kW over the period, share of samples working)")
	for i: int in range(p.power.size()):
		var bin: Dictionary = p.power[i]
		var n: int = int(bin["load_samples"])
		if n == 0:
			continue
		var parts: Array[String] = []
		var loads: Dictionary = bin["loads"]
		var keys: Array = loads.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(loads[a][0]) > float(loads[b][0]))
		for k: Variant in keys:
			var row: Array = loads[k]
			parts.append("%s %.1f (%d%%)" % [k, float(row[0]) / n, roundi(100.0 * int(row[1]) / maxi(int(row[2]), 1))])
		print("  %-24s %s" % [labels[i] if i < labels.size() else str(i), ", ".join(parts)])
	print("")
	print("every 2 minutes: minute, pressure kPa, heat K, forcing K, humidity, sun, lander oxygen, lander water")
	var cols: Array[String] = []
	for row: Array in p.readings:
		cols.append("%4.0f %5.2f %5.1f %5.1f %5.1f %4.2f %5.0f %5.0f" % [row[0], row[1], row[2], row[3], row[4], row[5], row[6], row[7]])
	for i: int in range(0, cols.size(), 3):
		print("  " + "  |".join(cols.slice(i, i + 3)))
	print("")
	print("lander stock when each stage fires")
	for l: Dictionary in p.lander_at:
		print("  %-11s %6.1f min  oxygen %6.0f  water %5.0f  rations %d" % [l["stage"], int(l["tick"]) / 1200.0, l["oxygen"], l["water"], l["rations"]])
	var lander: int = sim.lander_id()
	print("  %-11s %6.1f min  oxygen %6.0f  water %5.0f" % ["end", sim.tick / 1200.0, sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")])
	for f: Variant in p.dry_at:
		print("  the lander ran out of %s at %.1f min" % [f, int(p.dry_at[f]) / 1200.0])
	_report_life(p)
	print("")
	print("blackouts %d; meters that ran empty: %s" % [p.blackouts, ", ".join(p.meters_empty()) if not p.meters_empty().is_empty() else "none"])
	var m: Dictionary = sim.meters()
	print("meters at the end: air %.0f s, water %.0f s, food %.0f s" % [m["air"]["seconds"], m["water"]["seconds"], m["food"]["seconds"]])
	var t: Dictionary = p.time_in
	print("time: walk %.1f, mine %.1f, act %.1f, stand %.1f, idle %.1f min; craft queue empty %.1f min; lab waiting for packs %.1f min" % [
		int(t["walk"]) / 1200.0, int(t["mine"]) / 1200.0, int(t["act"]) / 1200.0, int(t["stand"]) / 1200.0, int(t["idle"]) / 1200.0,
		p.craft_idle_ticks / 1200.0, p.lab_idle_ticks / 1200.0])
	var shorts: Array[String] = []
	for k: Variant in p.lab_short:
		if int(p.lab_short[k]) >= 600:
			shorts.append("%s %.1f" % [k, int(p.lab_short[k]) / 1200.0])
	if not shorts.is_empty():
		print("lab out of a pack (tech pack minutes, 0.5 or more): " + ", ".join(shorts))
	var crafts: Array[String] = []
	var craft_total: int = 0
	for k: Variant in p.hand_ticks:
		craft_total += int(p.hand_ticks[k])
		crafts.append("%s %.1f" % [k, int(p.hand_ticks[k]) / 1200.0])
	print("hand crafting queued %.1f min: %s" % [craft_total / 1200.0, ", ".join(crafts)])
	print("route: step %d of %d reached" % [p.step_at, p.steps.size()])
	print("")
	var all_steps: bool = OS.get_cmdline_user_args().has("--steps")
	print("every step" if all_steps else "steps that took a minute or more")
	for row: Dictionary in p.step_log:
		var took: float = (int(row["to"]) - int(row["from"])) / 1200.0
		if took >= 1.0 or all_steps:
			print("  %6.2f to %6.2f  %5.1f min  step %d %s" % [int(row["from"]) / 1200.0, int(row["to"]) / 1200.0, took, row["step"], row["label"]])
	print("")
	if not p.stalls.is_empty():
		print("stalls")
		for s: String in p.stalls:
			print("  " + s)
	if not p.errors.is_empty():
		print("route errors")
		for e: String in p.errors:
			print("  " + e)
	if OS.get_cmdline_user_args().has("--log") or OS.get_cmdline_user_args().has("--debug"):
		print("")
		print("log")
		for l: String in p.log_lines:
			print("  " + l)


## What the life support set put into the lander over its first full day, against one player's
## need: oxygen and water a second, rations per food meter.
func _report_life(p: Variant) -> void:
	if p.set_tick < 0:
		return
	var rules: GameData.RulesDef = p.data.rules
	var tps: float = GameData.TICKS_PER_SECOND
	var need: Array[float] = [rules.oxygen_per_air_second, rules.water_per_full_meter * tps / float(rules.water_ticks),
		tps / float(rules.food_per_ration_ticks)]
	print("")
	print("life support set running at %.1f min; over the next full day, what reached the lander against one player's need" % (p.set_tick / 1200.0))
	print("  need: oxygen %.2f/s, water %.3f/s, rations %.5f/s (one a food meter)" % need)
	var total: Array = [0, 0.0, 0.0, 0.0, 0.0, 0]
	for key: String in ["day", "night"]:
		var row: Array = p.life_bins[key]
		for i: int in range(6):
			total[i] = total[i] + row[i]
		print("  " + _life_row(key, row, need))
	print("  " + _life_row("both", total, need))


func _life_row(label: String, row: Array, need: Array[float]) -> String:
	var s: float = int(row[0]) / float(GameData.TICKS_PER_SECOND)
	if s <= 0.0:
		return "%-5s -" % label
	var o2: float = float(row[1]) / s
	var water: float = float(row[2]) / s
	var food: float = float(row[3]) / s
	return "%-5s %4.0f s  oxygen %.2f/s (%.1fx)  water %.2f/s (%.1fx)  rations %.5f/s (%.1fx)  set power %.2f" % [label, s,
		o2, o2 / need[0], water, water / need[1], food, food / need[2], float(row[4]) / maxi(int(row[5]), 1)]


func _row(r: Array) -> String:
	var n: int = int(r[3])
	if n == 0:
		return "-"
	return "%5.1f / %5.1f  %.2f" % [float(r[0]) / n, float(r[1]) / n, float(r[2]) / n]


func _stage_name(sim: Sim, i: int) -> String:
	return String(sim.data.planet.stages[i].id)


## Places every machine the route places, in order, with free build, power and unlocks, and lists
## refused placements and powered machines that no pole reaches. Returns the exit code.
func _check(route: Dictionary, data: GameData) -> int:
	var sim: Sim = Sim.new_game(data, {"free_build": true, "free_power": true, "all_unlocked": true})
	var bad: int = 0
	var names: Dictionary = {}
	var steps: Array = route.get("steps", [])
	for i: int in range(steps.size()):
		var s: Dictionary = steps[i]
		var d: String = str(s.get("do", ""))
		if d == "place":
			var key: String = str(s.get("name", ""))
			if key != "" and names.has(key):
				continue
			var def_id: StringName = StringName(str(s["def"]))
			var r: Dictionary = sim.apply(Cmd.place(def_id, _cell(s["at"]), int(s.get("rot", 0))))
			if not r["ok"] and r["error"] == Cmd.NEEDS_STAGE:
				var why: StringName = sim.world.check_place(data.machine(def_id), _cell(s["at"]), int(s.get("rot", 0)))
				if why == Cmd.NO_ERROR:
					print("note: step %d: %s waits for a stage, so only its cells were checked" % [i, def_id])
					continue
				r = {"ok": false, "error": why}
			if not r["ok"]:
				print("step %d: place %s %s at %s rot %s: %s" % [i, s.get("name", ""), s["def"], s["at"], s.get("rot", 0), r["error"]])
				bad += 1
			else:
				names[str(s.get("name", "#%d" % i))] = int(r["id"])
		elif d == "line":
			var a: Vector2i = _cell(s["from"])
			var b: Vector2i = _cell(s["to"])
			var dir: Vector2i = Vector2i(signi(b.x - a.x), signi(b.y - a.y))
			var rot: int = int(s.get("rot", Grid.DIRS.find(dir) if dir != Vector2i.ZERO else 0))
			var c: Vector2i = a
			while true:
				var r: Dictionary = sim.apply(Cmd.place(StringName(str(s.get("def", "belt"))), c, rot))
				if not r["ok"]:
					print("step %d: %s at %s: %s" % [i, s.get("def", "belt"), c, r["error"]])
					bad += 1
				if c == b:
					break
				c += dir
		elif d == "remove":
			var id: int = int(names.get(str(s["name"]), 0))
			if id != 0:
				sim.apply(Cmd.remove(id))
	sim.step()
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		var def: GameData.MachineDef = sim.def_of(id)
		if def.kind == &"inserter":
			var here: Vector2i = e["origin"]
			var step: Vector2i = Grid.dir_vec(int(e["rotation"]))
			if sim.entity_at(here - step) == 0 or sim.entity_at(here + step) == 0:
				print("inserter at %s has nothing behind or in front" % here)
				bad += 1
		for port: Dictionary in Grid.place_ports(def.fluid_ports, def.size, e["origin"], int(e["rotation"])):
			var out: Vector2i = port["outside"]
			var there: int = sim.entity_at(out)
			if there == 0 or sim.def_of(there).kind != &"pipe":
				print("note: %s at %s has an open %s fluid port at %s" % [def.id, e["origin"], port.get("dir", ""), out])
		if def.kind == &"belt":
			var at: Vector2i = e["origin"]
			var front: Vector2i = at + Grid.dir_vec(int(e["rotation"]))
			var into: int = sim.entity_at(front)
			if into != 0 and sim.machines.has(into) and not _any_port(sim, into, at):
				print("belt at %s faces %s at %s but no input port takes from it" % [at, sim.def_of(into).id, sim.origin_of(into)])
				bad += 1
		if (def.power_kw > 0.0 or def.kind == &"generator" or def.kind == &"battery") and sim.network_of(id) == 0:
			print("unpowered: %s at %s" % [def.id, e["origin"]])
			bad += 1
	var nets: Array[Dictionary] = sim.power_networks()
	print("%d entities, %d power networks, %d problems" % [sim.entities().size(), nets.size(), bad])
	return 0 if bad == 0 else 1


func _any_port(sim: Sim, id: int, from_cell: Vector2i) -> bool:
	for item: StringName in sim.data.item_ids:
		if not sim.data.is_fluid(item) and sim.machines.port_accepts(sim, id, from_cell, item):
			return true
	return false


func _cell(v: Variant) -> Vector2i:
	var a: Array = v
	return Vector2i(int(a[0]), int(a[1]))


func _json(path: String) -> Dictionary:
	var j: JSON = JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary:
		return {}
	return j.data


static func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key: Variant in over:
		var v: Variant = over[key]
		if v == null:
			out.erase(key)
		elif v is Dictionary and out.get(key) is Dictionary:
			out[key] = _merge(out[key], v)
		else:
			out[key] = v
	return out
