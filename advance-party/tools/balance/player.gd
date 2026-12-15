extends RefCounted
## The scripted player for balance runs. It plays a route (tools/balance/route.json) on a Sim built
## from data with no options, through sim.apply(Cmd...) and sim.step() only. README.md in this
## folder explains the route format and the report.
##
## The body is a point on the ground. It walks in straight lines at rules.walk_speed, reaches
## body.use_reach metres to mine or use a machine and body.place_reach to place one, and does one
## thing at a time while hand crafts run in the background. Before each trip it checks that its air
## covers the way there, the work and the way back to the lander, and refills first when it does
## not. A player's walk_factor and action_factor stretch every walk and every action; it skips route
## steps whose tag is in its skip list.

const DONE: int = 0
const WAIT: int = 1
const TPS: int = GameData.TICKS_PER_SECOND
const DEPOSIT_ITEMS: Array[StringName] = [&"iron_ore", &"copper_ore", &"carbonate", &"basalt", &"fluorite", &"ice"]

var sim: Sim
var data: GameData
var who: String = ""
var steps: Array = []
var body: Dictionary = {}
var walk_factor: float = 1.0
var act_factor: float = 1.0
var skip_tags: Array = []

var pos: Vector2 = Vector2.ZERO
## Route name to entity id.
var names: Dictionary = {}
## Entity ids the player never takes from (crates it stocks for machines).
var keep: Dictionary = {}
var dumps: Array[int] = []
## Smelters the player feeds by hand: id to the plate it makes there.
var hand_smelters: Dictionary = {}
var research_order: Array[StringName] = []
var chores: Array[Dictionary] = []
## Crafts waiting for their inputs, in the order they will be queued: {recipe, count}.
var plan: Array[Dictionary] = []
## Items a chore has ordered and not yet delivered, and trip parts kept by prepare, item to count.
var reserved: Dictionary = {}
## Trip parts kept by a prepare step and not yet placed, item to count.
var prep: Dictionary = {}
## On a trip: chores wait unless the current step is a wait.
var away: bool = false
var lost_packs: Array[Dictionary] = []
var fainted: bool = false
var step_at: int = 0
var step_since: int = 0
var step_why: String = ""

## Report.
var marks: Array[Dictionary] = []
var errors: Array[String] = []
var log_lines: Array[String] = []
var blackouts: int = 0
var stalls: Array[String] = []
var time_in: Dictionary = {"walk": 0, "mine": 0, "act": 0, "stand": 0, "idle": 0}
## Per stage period (0 before the first stage): {day: [supply, demand, sat, n], night: [...]}.
var power: Array[Dictionary] = []
## The lander's oxygen, water and rations when each stage fires.
var lander_at: Array[Dictionary] = []
var lab_idle_ticks: int = 0
## While the lab waits: "<tech> <pack>" to ticks that pack was missing.
var lab_short: Dictionary = {}
## Recipe id to hand craft ticks queued.
var hand_ticks: Dictionary = {}
## Every two minutes: [minute, pressure, heat, forcing, humidity, sun factor, lander oxygen, lander water].
var readings: Array[Array] = []
var craft_idle_ticks: int = 0
## One row per finished step: {step, label, from, to} in ticks.
var step_log: Array[Dictionary] = []
## The first tick at which every machine in the route's life_set had been seen working, or -1.
var set_tick: int = -1
## Over the full day that follows set_tick, "day" and "night" to [ticks, oxygen into the lander,
## water into the lander, rations grown, satisfaction of the set's power network summed per sample,
## samples].
var life_bins: Dictionary = {"day": [0, 0.0, 0.0, 0.0, 0.0, 0], "night": [0, 0.0, 0.0, 0.0, 0.0, 0]}
## Fluid id to the first tick the lander held less than 1 of it.
var dry_at: Dictionary = {}
## Goal id to the tick its goal_done event came.
var goal_done_at: Dictionary = {}
## Goal id to the first sample at which every step of that goal had held at least once while an
## earlier goal was current.
var goal_ready_at: Dictionary = {}
## "<goal>/<step>" to true once that step held at a sample.
var _step_seen: Dictionary = {}

var _rank: Array[StringName] = []
var _maker: Dictionary = {}
var _cells: Dictionary = {}
var _walk_from: Vector2 = Vector2.ZERO
var _walk_to: Vector2 = Vector2.ZERO
var _walk_left: int = 0
var _walk_total: int = 0
var _in_chore: bool = false
var _lab_ids: Array[int] = []
var _deadline: int = 1 << 40
var _until_goals: bool = false
var _told_empty: bool = false
var debug: bool = false
var _life_defs: Array[StringName] = []
var _life_seen: Dictionary = {}
var _life_ids: Array[int] = []
## [lander oxygen, lander water, rations grown] at the last life sample.
var _life_last: Array[float] = [0.0, 0.0, 0.0]
## Oxygen and water the refills took since the last life sample.
var _refill_took: Array[float] = [0.0, 0.0]
var _rations_made: int = 0


func setup(route: Dictionary, player_name: String, game_data: GameData) -> bool:
	data = game_data
	who = player_name
	var players: Dictionary = route.get("players", {})
	if not players.has(who):
		errors.append("the route has no player '%s'" % who)
		return false
	var p: Dictionary = players[who]
	walk_factor = float(p.get("walk_factor", 1.0))
	act_factor = float(p.get("action_factor", 1.0))
	skip_tags = p.get("skip", [])
	body = route.get("body", {})
	steps = route.get("steps", [])
	for d: Variant in route.get("life_set", []):
		_life_defs.append(StringName(str(d)))
	sim = Sim.new_game(data)
	if sim == null:
		errors.append("Sim.new_game refused the data")
		return false
	pos = _lander_rect().get_center()
	_index_recipes()
	_index_deposits()
	power.append(_new_bin())
	return true


## Plays until `until_stage` fires or the sim reaches `max_tick`.
func run(max_tick: int, until_stage: StringName) -> void:
	_deadline = max_tick
	while sim.tick < max_tick:
		if until_stage != &"" and sim.planet.has_stage(until_stage):
			return
		if _until_goals and goal_done_at.size() >= data.goals.size():
			return
		fainted = false
		_pick_research()
		if _recover_packs():
			continue
		_care()
		if _run_chores(true):
			continue
		if step_at < steps.size():
			var s: Dictionary = steps[step_at]
			if _skipped(s):
				_next_step()
				continue
			var r: int = _do_step(s)
			if r == DONE:
				_next_step()
				continue
			_check_stall(s)
		if _run_chores(false):
			continue
		if _air_s() < _home_s(pos) + _f("air_margin_seconds", 15.0) + 2.0:
			_go_refill()
			continue
		_spend(TPS, "idle")


## Plays until every goal is done or the sim reaches `max_tick`. The action under way when the last
## goal finishes runs to its end.
func run_goals(max_tick: int) -> void:
	_until_goals = true
	run(max_tick, &"")
	_until_goals = false


# --- steps ------------------------------------------------------------------------------------

func _next_step() -> void:
	if step_at < steps.size():
		step_log.append({"step": step_at, "label": _step_label(steps[step_at]), "from": step_since, "to": sim.tick})
	step_at += 1
	step_since = sim.tick
	step_why = ""


func _skipped(s: Dictionary) -> bool:
	var tag: String = str(s.get("tag", ""))
	return tag != "" and skip_tags.has(tag)


func _check_stall(s: Dictionary) -> void:
	var limit: int = int(float(body.get("stall_minutes", 6)) * GameData.TICKS_PER_MINUTE)
	if sim.tick - step_since < limit:
		return
	var text: String = "%.1f min: step %d (%s) waited %.1f min: %s" % [_min(), step_at, _step_label(s),
		float(sim.tick - step_since) / GameData.TICKS_PER_MINUTE, step_why]
	stalls.append(text)
	_note("STALL " + text)
	step_since = sim.tick


func _step_label(s: Dictionary) -> String:
	var d: String = str(s.get("do", "?"))
	for key: String in ["name", "def", "tech", "stage", "chore", "item"]:
		if s.has(key):
			return "%s %s" % [d, s[key]]
	return d


func _do_step(s: Dictionary) -> int:
	match str(s.get("do", "")):
		"take_kit":
			return _step_take_kit()
		"place":
			return _step_place(s)
		"line":
			return _step_line(s)
		"research":
			for t: Variant in s.get("techs", []):
				research_order.append(StringName(str(t)))
			return DONE
		"wait":
			return _step_wait(s)
		"chore":
			var c: Dictionary = s.duplicate(true)
			c["ordered"] = {}
			chores.append(c)
			return DONE
		"stop":
			for i: int in range(chores.size() - 1, -1, -1):
				if str(chores[i].get("name", "")) == str(s.get("chore", "")):
					_release(chores[i])
					chores.remove_at(i)
			return DONE
		"recipe":
			return _step_recipe(s)
		"fill":
			return _step_fill(s)
		"carry":
			return _step_carry(s)
		"hand":
			var id: int = int(names.get(str(s.get("name", "")), 0))
			if s.has("plate") and id != 0:
				hand_smelters[id] = StringName(str(s["plate"]))
			else:
				hand_smelters.erase(id)
			return DONE
		"remove":
			return _step_remove(s)
		"prepare":
			return _step_prepare(s)
		"away":
			away = bool(s.get("on", true))
			return DONE
		"note":
			_note(str(s.get("text", "")))
			return DONE
	errors.append("step %d: unknown step '%s'" % [step_at, s.get("do", "")])
	return DONE


func _step_take_kit() -> int:
	var lander: int = sim.lander_id()
	if not _use_rect(_lander_rect()):
		return WAIT
	for item: Variant in data.rules.start_kit:
		var n: int = int(sim.machines.takeable(lander, true).get(StringName(item), 0))
		if n > 0:
			_cmd(Cmd.take(lander, StringName(item), n))
	_act(_f("use_seconds", 1.0))
	return DONE


func _step_place(s: Dictionary) -> int:
	var key: String = str(s.get("name", ""))
	if key != "" and names.has(key):
		return DONE
	var def_id: StringName = StringName(str(s["def"]))
	var at: Vector2i = _cell(s["at"])
	var rot: int = int(s.get("rot", 0))
	var id: int = _place(def_id, at, rot)
	if id < 0:
		return DONE
	if id == 0:
		return WAIT
	_register(s, id)
	return DONE


func _register(s: Dictionary, id: int) -> void:
	var key: String = str(s.get("name", ""))
	if key != "":
		names[key] = id
	if bool(s.get("keep", false)):
		keep[id] = true
	if bool(s.get("dump", false)):
		dumps.append(id)
	if s.has("hand"):
		hand_smelters[id] = StringName(str(s["hand"]))
	if sim.def_of(id).kind == &"lab":
		_lab_ids.append(id)
	if s.has("recipe"):
		var r: Dictionary = _cmd(Cmd.set_recipe(id, StringName(str(s["recipe"]))))
		if not r["ok"]:
			errors.append("%.1f min: set_recipe %s on %s: %s" % [_min(), s["recipe"], key, r["error"]])
	var def: GameData.MachineDef = sim.def_of(id)
	if (def.power_kw > 0.0 or def.kind == &"generator" or def.kind == &"battery") and sim.network_of(id) == 0:
		errors.append("%.1f min: %s (%s) is on no power network" % [_min(), key, def.id])


## Places one machine: orders its parts, walks within reach, waits for crafts, places. Returns the
## new id, 0 to wait (parts not obtainable yet), -1 when the place command is refused.
func _place(def_id: StringName, at: Vector2i, rot: int) -> int:
	var def: GameData.MachineDef = data.machine(def_id)
	if def == null:
		errors.append("unknown machine %s" % def_id)
		return -1
	var why: StringName = sim.check_place(def_id, at, rot)
	if why == Cmd.LOCKED or why == Cmd.NEEDS_STAGE:
		step_why = "%s is %s" % [def_id, why]
		return 0
	if why != Cmd.NO_ERROR:
		errors.append("%.1f min: place %s at %s rot %d: %s" % [_min(), def_id, at, rot, why])
		return -1
	var packed: bool = data.is_packed_machine(def_id) and sim.backpack.count(def_id) > 0
	var cost: Dictionary = {} if packed else def.cost
	_use_prep(cost)
	if not cost.is_empty() and not _order(cost):
		step_why = "parts for %s: %s" % [def_id, _short_text(cost)]
		return 0
	var r: Rect2 = Rect2(Vector2(at), Vector2(Grid.rotated_size(def.size, rot)))
	if not _go_rect(r, _f("place_reach", 8.0), _f("place_seconds", 2.0)):
		return 0
	if not cost.is_empty() and not _await(cost, 3 * GameData.TICKS_PER_MINUTE):
		step_why = "crafts for %s did not finish" % def_id
		return 0
	var res: Dictionary = _cmd(Cmd.place(def_id, at, rot))
	if not res["ok"]:
		errors.append("%.1f min: place %s at %s rot %d: %s" % [_min(), def_id, at, rot, res["error"]])
		return -1
	var small: bool = def.size == Vector2i.ONE
	_act(_f("small_place_seconds", 0.5) if small else _f("place_seconds", 2.0))
	var id: int = int(res["id"])
	if not sim.is_built(id):
		errors.append("%.1f min: %s at %s is a blueprint still missing %s" % [_min(), def_id, at, sim.blueprints.missing(id)])
	return id


func _step_line(s: Dictionary) -> int:
	var def_id: StringName = StringName(str(s.get("def", "belt")))
	var a: Vector2i = _cell(s["from"])
	var b: Vector2i = _cell(s["to"])
	var dir: Vector2i = Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	if dir.x != 0 and dir.y != 0:
		errors.append("step %d: a line must be straight" % step_at)
		return DONE
	var rot: int = int(s.get("rot", Grid.DIRS.find(dir) if dir != Vector2i.ZERO else 0))
	var cells: Array[Vector2i] = []
	var c: Vector2i = a
	while true:
		if sim.entity_at(c) == 0:
			cells.append(c)
		if c == b:
			break
		c += dir
	if cells.is_empty():
		return DONE
	var def: GameData.MachineDef = data.machine(def_id)
	var cost: Dictionary = {}
	for k: Variant in def.cost:
		cost[k] = int(def.cost[k]) * cells.size()
	var why: StringName = sim.check_place(def_id, cells[0], rot)
	if why == Cmd.LOCKED:
		step_why = "%s is locked" % def_id
		return WAIT
	_use_prep(cost)
	if not _order(cost):
		step_why = "parts for %d %s: %s" % [cells.size(), def_id, _short_text(cost)]
		return WAIT
	for cell: Vector2i in cells:
		var r: Rect2 = Rect2(Vector2(cell), Vector2.ONE)
		if not _go_rect(r, _f("place_reach", 8.0), _f("small_place_seconds", 0.5)):
			return WAIT
		if not _await(def.cost, 2 * GameData.TICKS_PER_MINUTE):
			step_why = "crafts for %s" % def_id
			return WAIT
		var res: Dictionary = _cmd(Cmd.place(def_id, cell, rot))
		if not res["ok"]:
			errors.append("%.1f min: %s at %s rot %d: %s" % [_min(), def_id, cell, rot, res["error"]])
			continue
		_act(_f("small_place_seconds", 0.5))
	return DONE


func _step_wait(s: Dictionary) -> int:
	if s.has("tech"):
		step_why = "research %s" % s["tech"]
		return DONE if sim.research.is_done(StringName(str(s["tech"]))) else WAIT
	if s.has("stage"):
		step_why = "stage %s" % s["stage"]
		return DONE if sim.planet.has_stage(StringName(str(s["stage"]))) else WAIT
	if s.has("minute"):
		step_why = "minute %s" % s["minute"]
		return DONE if _min() >= float(s["minute"]) else WAIT
	return DONE


func _step_recipe(s: Dictionary) -> int:
	var id: int = int(names.get(str(s["name"]), 0))
	if id == 0:
		errors.append("step %d: no entity named %s" % [step_at, s["name"]])
		return DONE
	var recipe: StringName = StringName(str(s["recipe"]))
	if not sim.is_recipe_unlocked(recipe):
		step_why = "recipe %s is locked" % recipe
		return WAIT
	if not _use(id):
		return WAIT
	var r: Dictionary = _cmd(Cmd.set_recipe(id, recipe))
	if not r["ok"]:
		errors.append("%.1f min: set_recipe %s on %s: %s" % [_min(), recipe, s["name"], r["error"]])
	_act(_f("use_seconds", 1.0))
	return DONE


func _step_fill(s: Dictionary) -> int:
	var id: int = int(names.get(str(s["name"]), 0))
	if id == 0:
		errors.append("step %d: no entity named %s" % [step_at, s["name"]])
		return DONE
	var items: Dictionary = s.get("items", {})
	if not _order(items):
		step_why = "items for %s: %s" % [s["name"], _short_text(items)]
		return WAIT
	if not _use(id):
		return WAIT
	if not _await(items, 3 * GameData.TICKS_PER_MINUTE):
		step_why = "crafts for %s" % s["name"]
		return WAIT
	for k: Variant in items:
		_cmd(Cmd.put(id, StringName(k), int(items[k])))
	_act(_f("use_seconds", 1.0))
	return DONE


func _step_carry(s: Dictionary) -> int:
	var item: StringName = StringName(str(s["item"]))
	var n: int = int(s["count"])
	var short: int = n - _spare(item)
	if short > 0 and _fetch(item, short) < short:
		step_why = "carry %d %s" % [n, item]
		return WAIT
	return DONE


## Gathers the parts for a list of machines {def: count} before a trip, and keeps them for the
## placements that follow (skipped steps included: the parts stay kept until used).
func _step_prepare(s: Dictionary) -> int:
	var total: Dictionary = {}
	var machines: Dictionary = s.get("machines", {})
	for k: Variant in machines:
		var def: GameData.MachineDef = data.machine(StringName(k))
		if def == null:
			errors.append("step %d: unknown machine %s" % [step_at, k])
			continue
		if data.is_packed_machine(def.id) and sim.backpack.count(def.id) > 0:
			continue
		for item: Variant in def.cost:
			total[StringName(item)] = int(total.get(StringName(item), 0)) + int(def.cost[item]) * int(machines[k])
	if total.is_empty():
		return DONE
	if not _order(total):
		step_why = "parts to prepare: %s" % _short_text(total)
		return WAIT
	if not _await(total, 4 * GameData.TICKS_PER_MINUTE):
		step_why = "crafts to prepare: %s" % _short_text(total)
		return WAIT
	for item: Variant in total:
		prep[item] = int(prep.get(item, 0)) + int(total[item])
		reserved[item] = int(reserved.get(item, 0)) + int(total[item])
	return DONE


## Hands kept trip parts back to a placement that needs them.
func _use_prep(cost: Dictionary) -> void:
	for k: Variant in cost:
		var item: StringName = StringName(k)
		var n: int = mini(int(cost[k]), int(prep.get(item, 0)))
		if n > 0:
			prep[item] = int(prep[item]) - n
			reserved[item] = int(reserved.get(item, 0)) - n


func _step_remove(s: Dictionary) -> int:
	var key: String = str(s["name"])
	var id: int = int(names.get(key, 0))
	if id == 0:
		return DONE
	if not _go_rect(_rect_of(id), _f("place_reach", 8.0), _f("place_seconds", 2.0)):
		return WAIT
	var r: Dictionary = _cmd(Cmd.remove(id))
	if not r["ok"]:
		errors.append("%.1f min: remove %s: %s" % [_min(), key, r["error"]])
	names.erase(key)
	hand_smelters.erase(id)
	_act(_f("place_seconds", 2.0))
	return DONE


# --- chores -----------------------------------------------------------------------------------

## Runs the most urgent chore that is due (urgent) or due within the lookahead (not urgent).
## Returns true when one ran.
func _run_chores(urgent: bool) -> bool:
	if _in_chore:
		return false
	if away and step_at < steps.size() and str((steps[step_at] as Dictionary).get("do", "")) != "wait":
		return false
	var best: int = -1
	var best_due: int = 0
	var horizon: int = 0 if urgent else int(_f("chore_lookahead_seconds", 60.0) * TPS)
	for i: int in range(chores.size()):
		var due: int = _chore_due(chores[i])
		if due <= horizon and (best < 0 or due < best_due):
			best = i
			best_due = due
	if best < 0:
		return false
	_in_chore = true
	var t0: int = sim.tick
	_debug("chore %s" % chores[best].get("name", ""))
	_do_chore(chores[best])
	_in_chore = false
	return sim.tick > t0


## Ticks until chore `c` needs doing; 0 or less means now, a large number means not soon.
func _chore_due(c: Dictionary) -> int:
	var id: int = int(names.get(str(c.get("target", "")), 0))
	if id == 0 or not sim.is_built(id):
		return 1 << 30
	match str(c.get("kind", "")):
		"feed":
			var item: StringName = StringName(str(c["item"]))
			var level: int = _level(id, item)
			var below: int = int(c.get("below", 10))
			if level >= below:
				return (level - below) * _unit_ticks(id, item)
			if _own_spare(c, item) <= 0 and _supply_count(item) <= 0 and not _can_mine(item):
				return 1 << 30
			return 0
		"stock":
			var items: Dictionary = c.get("items", {})
			var below: int = int(c.get("below", 10))
			var due: int = 1 << 30
			for k: Variant in items:
				var item: StringName = StringName(k)
				if _deliverable(c, item, id) > 0 and _level(id, item) < int(items[k]):
					return 0
				if _level(id, item) < below and int((c["ordered"] as Dictionary).get(item, 0)) <= 0:
					due = 0
			return due
		"lab":
			return _lab_due(c, id)
	return 1 << 30


func _do_chore(c: Dictionary) -> void:
	var id: int = int(names.get(str(c.get("target", "")), 0))
	match str(c.get("kind", "")):
		"feed":
			_chore_feed(c, id)
		"stock":
			_chore_stock(c, id)
		"lab":
			_chore_lab(c, id)


func _chore_feed(c: Dictionary, id: int) -> void:
	var item: StringName = StringName(str(c["item"]))
	var fill: int = int(c.get("fill", 50))
	var room: int = sim.machines.accepts(sim, id, item, true)
	var want: int = mini(fill - _level(id, item), room)
	if want <= 0:
		return
	var have: int = _spare(item)
	if have < want:
		_fetch(item, want - have)
	have = mini(_spare(item), want)
	if have <= 0:
		return
	if not _use(id):
		return
	_cmd(Cmd.put(id, item, have))
	_act(_f("use_seconds", 1.0))


func _chore_stock(c: Dictionary, id: int) -> void:
	var items: Dictionary = c.get("items", {})
	var ordered: Dictionary = c["ordered"]
	var deliver: Dictionary = {}
	for k: Variant in items:
		var item: StringName = StringName(k)
		var n: int = mini(_deliverable(c, item, id), int(items[k]) - _level(id, item))
		if n > 0:
			deliver[item] = n
	if not deliver.is_empty():
		if not _use(id):
			return
		for item: Variant in deliver:
			var moved: Dictionary = _cmd(Cmd.put(id, StringName(item), int(deliver[item])))
			if moved["ok"]:
				_unreserve(c, StringName(item), int(moved["moved"]))
		_act(_f("use_seconds", 1.0))
		return
	var want: Dictionary = {}
	for k: Variant in items:
		var item: StringName = StringName(k)
		var n: int = int(items[k]) - _level(id, item) - int(ordered.get(item, 0))
		if n > 0:
			want[item] = n
	if want.is_empty():
		return
	_order(want)
	for item: Variant in want:
		_reserve(c, StringName(item), int(want[item]))


func _lab_due(c: Dictionary, lab: int) -> int:
	var need: Dictionary = _lab_need(lab)
	if need.is_empty():
		return 1 << 30
	var inv: Inventory = sim.machines.input_inventory(lab)
	for k: Variant in need:
		var pack: StringName = StringName(k)
		if _deliverable(c, pack, lab) > 0:
			return 0
	var low: int = int(c.get("low", 4))
	var hand: Array = c.get("hand", [])
	var ordered: Dictionary = c["ordered"]
	var due: int = 1 << 30
	for k: Variant in need:
		var pack: StringName = StringName(k)
		if not hand.has(String(pack)) or int(ordered.get(pack, 0)) > 0:
			continue
		var held: int = inv.count(pack)
		due = mini(due, maxi(held - low, 0) * sim.def_of(lab).ticks)
	return due


## Packs the lab should get for the current tech and the next one in the order: pack to count
## still to put in, after what it holds.
func _lab_need(lab: int) -> Dictionary:
	var out: Dictionary = {}
	var techs: Array[StringName] = []
	var cur: StringName = sim.research.current()
	if cur != &"":
		techs.append(cur)
	for t: StringName in research_order:
		if techs.size() >= 2:
			break
		if not sim.research.is_done(t) and not techs.has(t):
			techs.append(t)
	var inv: Inventory = sim.machines.input_inventory(lab)
	var labs: int = maxi(_lab_ids.size(), 1)
	for t: StringName in techs:
		var def: GameData.TechDef = data.tech(t)
		var paid: Dictionary = sim.research.paid(t)
		for k: Variant in def.cost:
			var pack: StringName = StringName(k)
			out[pack] = int(out.get(pack, 0)) + int(def.cost[k]) - int(paid.get(pack, 0))
	for k: Variant in out.keys():
		var pack: StringName = StringName(k)
		var share: int = ceili(float(out[pack]) / float(labs))
		var n: int = mini(share, sim.def_of(lab).input_limit) - inv.count(pack)
		if n > 0:
			out[pack] = n
		else:
			out.erase(pack)
	return out


func _chore_lab(c: Dictionary, lab: int) -> void:
	var need: Dictionary = _lab_need(lab)
	var deliver: Dictionary = {}
	for k: Variant in need:
		var pack: StringName = StringName(k)
		var n: int = mini(_deliverable(c, pack, lab), int(need[k]))
		if n > 0:
			deliver[pack] = n
	if not deliver.is_empty():
		if not _use(lab):
			return
		for pack: Variant in deliver:
			var moved: Dictionary = _cmd(Cmd.put(lab, StringName(pack), int(deliver[pack])))
			if moved["ok"]:
				_unreserve(c, StringName(pack), int(moved["moved"]))
		_act(_f("use_seconds", 1.0))
		return
	var hand: Array = c.get("hand", [])
	var batch: int = int(c.get("batch", 10))
	var ordered: Dictionary = c["ordered"]
	var want: Dictionary = {}
	for k: Variant in need:
		var pack: StringName = StringName(k)
		if not hand.has(String(pack)) or int(ordered.get(pack, 0)) > 0:
			continue
		var n: int = mini(int(need[k]), batch)
		if pack == &"atmosphere_pack":
			n = mini(n, _supply_count(&"air_sample") + _spare(&"air_sample"))
		if n > 0:
			want[pack] = n
	if want.is_empty():
		return
	_order(want)
	for pack: Variant in want:
		_reserve(c, StringName(pack), int(want[pack]))


## How many of `item` the chore may hand over now: the backpack's spare plus what it reserved.
func _deliverable(c: Dictionary, item: StringName, target: int) -> int:
	var n: int = mini(_own_spare(c, item), sim.backpack.count(item))
	if n <= 0:
		return 0
	return mini(n, sim.machines.accepts(sim, target, item, true))


func _own_spare(c: Dictionary, item: StringName) -> int:
	return _spare(item) + int((c["ordered"] as Dictionary).get(item, 0))


func _reserve(c: Dictionary, item: StringName, n: int) -> void:
	var ordered: Dictionary = c["ordered"]
	ordered[item] = int(ordered.get(item, 0)) + n
	reserved[item] = int(reserved.get(item, 0)) + n


func _unreserve(c: Dictionary, item: StringName, n: int) -> void:
	var ordered: Dictionary = c["ordered"]
	var k: int = mini(n, int(ordered.get(item, 0)))
	if k <= 0:
		return
	ordered[item] = int(ordered[item]) - k
	reserved[item] = int(reserved.get(item, 0)) - k


func _release(c: Dictionary) -> void:
	var ordered: Dictionary = c["ordered"]
	for item: Variant in ordered.keys():
		_unreserve(c, StringName(item), int(ordered[item]))


# --- getting items ----------------------------------------------------------------------------

## Makes sure `want` will be in the backpack: fetches the raw items it lacks (walking, taking,
## mining, smelting by hand) and plans the hand crafts. False when a raw item cannot be had now.
func _order(want: Dictionary) -> bool:
	var need: Dictionary = {}
	for k: Variant in want:
		need[StringName(k)] = int(want[k])
	var crafts: Array[Dictionary] = []
	var crafted: Dictionary = {}
	for item: StringName in _rank:
		var n: int = int(need.get(item, 0))
		if n <= 0:
			continue
		var r: GameData.RecipeDef = _maker[item]
		if not sim.is_recipe_unlocked(r.id):
			continue
		crafted[item] = true
		var short: int = n - _avail(item)
		if short <= 0:
			continue
		var count: int = ceili(float(short) / float(int(r.outputs[item])))
		crafts.append({"recipe": r.id, "count": count})
		for inp: Variant in r.inputs:
			var key: StringName = StringName(inp)
			need[key] = int(need.get(key, 0)) + int(r.inputs[inp]) * count
	var shorts: Dictionary = {}
	for k: Variant in need:
		var item: StringName = StringName(k)
		if crafted.has(item):
			continue
		var short: int = int(need[k]) - _avail(item)
		if short > 0:
			shorts[item] = short
	var ok: bool = true
	for k: Variant in shorts:
		var short: int = int(shorts[k])
		if _fetch(StringName(k), short) < short:
			ok = false
	for i: int in range(crafts.size() - 1, -1, -1):
		plan.append(crafts[i])
	return ok


## Waits, standing, until the backpack holds `want` over what the plan and the chores keep.
func _await(want: Dictionary, limit: int) -> bool:
	var t0: int = sim.tick
	while not _has_spare(want):
		if _stop() or sim.tick - t0 > limit:
			return false
		if sim.craft_queue().is_empty():
			if plan.is_empty() or not _unstick():
				return false
		_stand(10)
	return true


func _has_spare(want: Dictionary) -> bool:
	for k: Variant in want:
		if _spare(StringName(k)) < int(want[k]):
			return false
	return true


## The plan's first craft cannot start: fetch its inputs.
func _unstick() -> bool:
	var head: Dictionary = plan[0]
	var r: GameData.RecipeDef = data.recipe(head["recipe"])
	for k: Variant in r.inputs:
		var item: StringName = StringName(k)
		var have: int = sim.backpack.count(item) - int(reserved.get(item, 0))
		var short: int = int(r.inputs[k]) - have
		if short > 0:
			if _maker.has(item) and sim.is_recipe_unlocked((_maker[item] as GameData.RecipeDef).id):
				if not _order({item: short}):
					return false
			elif _fetch(item, short) < short:
				return false
	return true


## Gets `n` of a raw item into the backpack: from machines and crates that hold it, then by hand
## mining or hand smelting. Returns how many it got.
func _fetch(item: StringName, n: int) -> int:
	var got: int = 0
	var tries: int = 0
	while got < n and tries < 12 and not _stop():
		tries += 1
		_tidy()
		var src: int = _nearest_store(item)
		if src != 0:
			var grab: Dictionary = body.get("grab", {})
			var k: int = _take(src, item, maxi(n - got, int(grab.get(String(item), 0)) - sim.backpack.count(item)))
			_debug("fetch %s: took %d from %s" % [item, k, sim.def_of(src).id])
			got += k
			if k > 0:
				continue
		if DEPOSIT_ITEMS.has(item):
			var mined: int = _mine(item, n - got)
			_debug("fetch %s: mined %d" % [item, mined])
			got += mined
			if mined > 0:
				continue
			break
		if _smelt_ore(item) != &"" and _hand_smelter_for(item) != 0:
			var batch: int = int((body.get("smelt_batch", {}) as Dictionary).get(String(item), 0)) - sim.backpack.count(item)
			var made: int = _hand_smelt(item, maxi(n - got, batch))
			_debug("fetch %s: smelted %d" % [item, made])
			got += made
			if made > 0:
				continue
		break
	if got < n:
		_debug("fetch %s: short %d of %d" % [item, n - got, n])
	return got


func _nearest_store(item: StringName) -> int:
	var best: int = 0
	var best_d: float = INF
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		if not bool(e["built"]) or keep.has(id) or not sim.machines.has(id):
			continue
		if int(sim.machines.takeable(id, false).get(item, 0)) <= 0:
			continue
		var d: float = _dist_rect(pos, _rect_of(id))
		if d < best_d:
			best = id
			best_d = d
	return best


## Items of `item` in machines and crates the player may take from.
func _supply_count(item: StringName) -> int:
	var n: int = 0
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		if not bool(e["built"]) or keep.has(id) or not sim.machines.has(id):
			continue
		n += int(sim.machines.takeable(id, false).get(item, 0))
	return n


func _take(id: int, item: StringName, n: int) -> int:
	if not _use(id):
		return 0
	var have: int = int(sim.machines.takeable(id, false).get(item, 0))
	var k: int = mini(mini(have, n), sim.backpack.room_for(item))
	if k <= 0:
		return 0
	var r: Dictionary = _cmd(Cmd.take(id, item, k))
	_act(_f("use_seconds", 1.0))
	return int(r.get("moved", 0)) if r["ok"] else 0


func _can_mine(item: StringName) -> bool:
	return DEPOSIT_ITEMS.has(item) and _cells.has(item)


## Hand mines up to `n` of a deposit item at the deposit cell nearest the player. Stops when air
## must turn back, when the backpack is full, or on a blackout.
func _mine(item: StringName, n: int) -> int:
	if not _cells.has(item) or n <= 0:
		return 0
	var cell: Vector2i = _nearest_cell(item, pos)
	var work: float = minf(float(n) * float(data.rules.hand_mine_ticks) / TPS, 30.0)
	if not _ensure_air(_rect_point(Rect2(Vector2(cell), Vector2.ONE), _f("use_reach", 4.0)), work):
		return 0
	cell = _nearest_cell(item, pos)
	var r: Rect2 = Rect2(Vector2(cell), Vector2.ONE)
	_go_rect(r, _f("use_reach", 4.0), 0.0)
	if fainted:
		return 0
	var before: int = sim.backpack.count(item)
	var res: Dictionary = _cmd(Cmd.mine(cell))
	if not res["ok"]:
		return 0
	var margin: float = _f("air_margin_seconds", 15.0)
	while sim.backpack.count(item) - before < n:
		if _stop() or sim.mining().is_empty():
			break
		if _air_s() < _home_s(pos) + margin:
			break
		_eat_if_hungry()
		_spend(TPS, "mine")
	if not fainted:
		_cmd(Cmd.mine_stop())
	return maxi(sim.backpack.count(item) - before, 0)


func _smelt_ore(plate: StringName) -> StringName:
	var r: GameData.RecipeDef = data.recipe(plate)
	if r == null or r.category != &"smelting":
		return &""
	for k: Variant in r.inputs:
		return StringName(k)
	return &""


func _hand_smelter_for(plate: StringName) -> int:
	var best: int = 0
	var best_d: float = INF
	for k: Variant in hand_smelters:
		var id: int = int(k)
		if hand_smelters[k] != plate or not sim.is_built(id):
			continue
		var d: float = _dist_rect(pos, _rect_of(id))
		if d < best_d:
			best = id
			best_d = d
	return best


## Smelts `n` plates in a hand smelter: carries ore to it, stands by it topping it up, mines ore
## within reach while it waits, and takes the plates.
func _hand_smelt(plate: StringName, n: int) -> int:
	var sm: int = _hand_smelter_for(plate)
	if sm == 0:
		return 0
	var ore: StringName = _smelt_ore(plate)
	var reach: float = _f("use_reach", 4.0)
	var cell: Vector2i = _nearest_cell(ore, _rect_of(sm).get_center()) if _cells.has(ore) else Vector2i.ZERO
	var spot: Vector2 = Vector2.INF
	if _cells.has(ore):
		var a: Vector2 = _closest(Vector2(cell) + Vector2(0.5, 0.5), _rect_of(sm))
		var b: Vector2 = _closest(a, Rect2(Vector2(cell), Vector2.ONE))
		if a.distance_to(b) <= 2.0 * reach - 0.5:
			spot = (a + b) / 2.0
	var got: int = 0
	var got_before: int = 0
	var idle_rounds: int = 0
	while got < n and not _stop() and idle_rounds < 6:
		var inside: int = sim.machines.input_inventory(sm).count(ore)
		var ore_need: int = n - got - inside - _spare(ore)
		if ore_need > 0 and _spare(ore) < 10 and spot == Vector2.INF:
			var src: int = _nearest_store(ore)
			if src != 0:
				_take(src, ore, mini(ore_need, sim.backpack.room_for(ore)))
			else:
				_mine(ore, mini(ore_need, 40))
		if spot != Vector2.INF:
			if not _ensure_air(spot, 10.0 * act_factor):
				break
			_walk(spot)
		elif not _use(sm):
			break
		if fainted:
			break
		var moved: int = 0
		var outs: Dictionary = sim.machines.takeable(sm, false)
		for item: Variant in outs:
			var t: Dictionary = _cmd(Cmd.take(sm, StringName(item), mini(int(outs[item]), sim.backpack.room_for(StringName(item)))))
			if t["ok"]:
				moved += int(t["moved"])
				if StringName(item) == plate:
					got += int(t["moved"])
		var room: int = sim.machines.accepts(sim, sm, ore, true)
		var put_n: int = mini(room, _spare(ore))
		if put_n > 0:
			_cmd(Cmd.put(sm, ore, put_n))
			moved += put_n
		_act(_f("use_seconds", 1.0))
		if got >= n:
			break
		var rec: StringName = sim.machines.recipe_of(sm)
		var empty: bool = sim.machines.input_inventory(sm).count(ore) == 0
		_debug("smelt %s: got %d, moved %d, inside %d, ore in pack %d, recipe %s, sat %.2f" % [plate, got, moved,
			sim.machines.input_inventory(sm).count(ore), sim.backpack.count(ore), rec, sim.satisfaction(sm)])
		if rec != &"" and rec != plate and empty:
			idle_rounds += 1
		elif moved == 0 and empty and spot == Vector2.INF:
			idle_rounds += 1
		elif got == got_before:
			idle_rounds += 1
		else:
			idle_rounds = 0
		got_before = got
		var ore_cap: int = n - got - sim.machines.input_inventory(sm).count(ore)
		_wait_at_smelter(sm, ore, plate, cell if spot != Vector2.INF else Vector2i(1 << 20, 0), ore_cap)
	return got


## Stands by a hand smelter for one batch, mining `cell` (unless it is the far sentinel) until the
## backpack holds `ore_cap` ore.
func _wait_at_smelter(sm: int, ore: StringName, plate: StringName, cell: Vector2i, ore_cap: int) -> void:
	var mining: bool = cell.x != 1 << 20 and sim.backpack.count(ore) < ore_cap
	if mining and not _cmd(Cmd.mine(cell))["ok"]:
		mining = false
	var r: GameData.RecipeDef = data.recipe(plate)
	var inside: int = sim.machines.input_inventory(sm).count(ore)
	var wait: int = r.ticks * clampi(inside, 1, 5) if inside > 0 else 5 * TPS
	var margin: float = _f("air_margin_seconds", 15.0)
	var t0: int = sim.tick
	while sim.tick - t0 < wait and not _stop():
		if _air_s() < _home_s(pos) + margin:
			break
		if mining and sim.backpack.count(ore) >= ore_cap:
			_cmd(Cmd.mine_stop())
			mining = false
		_eat_if_hungry()
		_spend(TPS, "mine" if mining else "stand")
	if mining and not fainted:
		_cmd(Cmd.mine_stop())


## Puts raw leftovers into a dump crate when the backpack is nearly full.
func _tidy() -> void:
	if dumps.is_empty() or _free_slots() >= int(_f("keep_free_slots", 3.0)):
		return
	var dump: int = dumps[0]
	var items: Dictionary = {}
	for item: StringName in DEPOSIT_ITEMS:
		var n: int = _spare(item)
		if n > 0:
			items[item] = n
	if items.is_empty():
		return
	if not _use(dump):
		return
	for k: Variant in items:
		_cmd(Cmd.put(dump, StringName(k), int(items[k])))
	_act(_f("use_seconds", 1.0))


func _free_slots() -> int:
	var n: int = 0
	for s: Dictionary in sim.backpack_slots():
		if s["item"] == &"":
			n += 1
	return n


## Backpack count of `item` less what planned crafts will use and what chores keep.
func _spare(item: StringName) -> int:
	var n: int = sim.backpack.count(item) - int(reserved.get(item, 0))
	for p: Dictionary in plan:
		var r: GameData.RecipeDef = data.recipe(p["recipe"])
		n -= int(r.inputs.get(item, 0)) * int(p["count"])
	return n


## _spare plus what the craft queue and the plan will make.
func _avail(item: StringName) -> int:
	var n: int = _spare(item)
	for j: Dictionary in sim.craft_queue():
		var r: GameData.RecipeDef = data.recipe(j["recipe"])
		n += int(r.outputs.get(item, 0)) * int(j["count"])
	for p: Dictionary in plan:
		var r: GameData.RecipeDef = data.recipe(p["recipe"])
		n += int(r.outputs.get(item, 0)) * int(p["count"])
	return n


## Queues planned crafts whose inputs are in the backpack, in plan order.
func _feed_plan() -> void:
	var i: int = 0
	while i < plan.size():
		var p: Dictionary = plan[i]
		var r: GameData.RecipeDef = data.recipe(p["recipe"])
		var k: int = int(p["count"])
		for inp: Variant in r.inputs:
			var have: int = sim.backpack.count(StringName(inp)) - int(reserved.get(StringName(inp), 0))
			for q: int in range(i):
				var rq: GameData.RecipeDef = data.recipe((plan[q] as Dictionary)["recipe"])
				have -= int(rq.inputs.get(StringName(inp), 0)) * int((plan[q] as Dictionary)["count"])
			k = mini(k, have / int(r.inputs[inp]))
		if k > 0:
			var res: Dictionary = sim.apply(Cmd.craft(r.id, k))
			if res["ok"]:
				p["count"] = int(p["count"]) - k
				hand_ticks[String(r.id)] = int(hand_ticks.get(String(r.id), 0)) + r.ticks * k
		if int(p["count"]) <= 0:
			plan.remove_at(i)
		else:
			i += 1


# --- body -------------------------------------------------------------------------------------

## Walks within `reach` of `r` and makes sure air covers `work_s` there and the way home.
func _go_rect(r: Rect2, reach: float, work_s: float) -> bool:
	var target: Vector2 = _rect_point(r, reach)
	if not _ensure_air(target, work_s):
		return false
	target = _rect_point(r, reach)
	_walk(target)
	return not fainted


func _use(id: int) -> bool:
	return _go_rect(_rect_of(id), _f("use_reach", 4.0), _f("use_seconds", 1.0) * act_factor)


func _use_rect(r: Rect2) -> bool:
	return _go_rect(r, _f("use_reach", 4.0), _f("use_seconds", 1.0) * act_factor)


## The point nearest the player from which `r` is within `reach`.
func _rect_point(r: Rect2, reach: float) -> Vector2:
	var q: Vector2 = _closest(pos, r)
	var d: float = pos.distance_to(q)
	if d <= reach:
		return pos
	return q + (pos - q) / d * (reach - 0.25)


## Refills first when the air left does not cover the walk to `target`, `work_s` there and the
## walk back to the lander with the margin. False when even a full tank does not cover it.
func _ensure_air(target: Vector2, work_s: float) -> bool:
	if fainted:
		return false
	var need: float = _walk_s(pos, target) + work_s + _home_s(target) + _f("air_margin_seconds", 15.0)
	if _air_s() >= need:
		return true
	_go_refill()
	need = _walk_s(pos, target) + work_s + _home_s(target) + _f("air_margin_seconds", 15.0)
	return _air_s() >= need or _air_full_s() < need


func _go_refill() -> void:
	var r: Rect2 = _lander_rect()
	_walk(_rect_point(r, _f("use_reach", 4.0)))
	if fainted:
		return
	var res: Dictionary = sim.apply(Cmd.refill())
	if not res["ok"] and res["error"] == Cmd.LANDER_EMPTY and not _told_empty:
		_note("the lander is out of oxygen or water")
		_told_empty = true
	_act(_f("use_seconds", 1.0))


## Eats when food runs low, refills air and water when at the lander and down.
func _care() -> void:
	var m: Dictionary = sim.meters()
	var food: Dictionary = m["food"]
	var ration: StringName = data.rules.ration
	if bool(food["on"]) and float(food["seconds"]) < _f("fetch_ration_below_seconds", 300.0) and sim.backpack.count(ration) <= 0:
		_fetch(ration, 1)
	if bool(food["on"]) and float(food["seconds"]) < _f("eat_below_seconds", 60.0):
		if sim.backpack.count(ration) > 0:
			_cmd(Cmd.eat())
			_act(_f("use_seconds", 1.0))
	if _dist_rect(pos, _lander_rect()) <= _f("use_reach", 4.0):
		var air: Dictionary = m["air"]
		var water: Dictionary = m["water"]
		if float(air["seconds"]) < float(air["full_seconds"]) - 10.0 or float(water["seconds"]) < float(water["full_seconds"]) - 60.0:
			var res: Dictionary = sim.apply(Cmd.refill())
			if res["ok"]:
				_act(_f("use_seconds", 1.0))


func _recover_packs() -> bool:
	if lost_packs.is_empty():
		return false
	var p: Dictionary = lost_packs[0]
	var at: Vector2 = p["pos"]
	var r: Rect2 = Rect2(at - Vector2(0.5, 0.5), Vector2.ONE)
	if not _go_rect(r, _f("use_reach", 4.0), _f("use_seconds", 1.0)):
		return true
	var res: Dictionary = _cmd(Cmd.recover_pack(int(p["id"])))
	_act(_f("use_seconds", 1.0))
	if not res["ok"] or bool(res["emptied"]):
		lost_packs.remove_at(0)
		_note("recovered pack %d" % int(p["id"]))
	return true


func _walk(to: Vector2) -> void:
	var d: float = pos.distance_to(to)
	if d < 0.01 or fainted:
		return
	var ticks: int = ceili(d / (data.rules.walk_speed * sim.move_factor()) * TPS * walk_factor)
	_walk_from = pos
	_walk_to = to
	_walk_total = ticks
	_walk_left = ticks
	_spend(ticks, "walk")
	_walk_total = 0
	if not fainted:
		pos = to


func _act(seconds: float) -> void:
	_spend(ceili(seconds * act_factor * TPS), "act")


func _stand(ticks: int) -> void:
	if _air_s() < _home_s(pos) + _f("air_margin_seconds", 15.0):
		_go_refill()
		return
	_eat_if_hungry()
	_spend(ticks, "stand")


func _eat_if_hungry() -> void:
	var food: Dictionary = sim.meters()["food"]
	if not bool(food["on"]) or float(food["seconds"]) >= _f("eat_below_seconds", 60.0):
		return
	if sim.backpack.count(data.rules.ration) > 0:
		_cmd(Cmd.eat())
		_act(_f("use_seconds", 1.0))


func _debug(text: String) -> void:
	if debug:
		_note(text)


func _stop() -> bool:
	return fainted or sim.tick >= _deadline


func _spend(ticks: int, kind: String) -> void:
	for _i: int in range(ticks):
		if _stop():
			return
		_step_sim()
		time_in[kind] = int(time_in[kind]) + 1
		if _walk_total > 0:
			_walk_left -= 1


func _walk_s(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / (data.rules.walk_speed * sim.move_factor()) * walk_factor


func _home_s(from: Vector2) -> float:
	return maxf(_dist_rect(from, _lander_rect()) - _f("use_reach", 4.0), 0.0) / (data.rules.walk_speed * sim.move_factor()) * walk_factor


func _air_s() -> float:
	var air: Dictionary = sim.meters()["air"]
	return float(air["seconds"]) if bool(air["on"]) else 1e9


func _air_full_s() -> float:
	var air: Dictionary = sim.meters()["air"]
	return float(air["full_seconds"]) if bool(air["on"]) else 1e9


# --- the sim ----------------------------------------------------------------------------------

func _step_sim() -> void:
	sim.step()
	for e: Dictionary in sim.drain_events():
		_event(e)
	if not plan.is_empty():
		_feed_plan()
	if sim.craft_queue().is_empty():
		craft_idle_ticks += 1
	if sim.tick % 20 == 0:
		_sample()
		_sample_life()
		_sample_goals()
		var food: Dictionary = sim.meters()["food"]
		if bool(food["on"]) and float(food["seconds"]) < _f("eat_below_seconds", 60.0) and sim.backpack.count(data.rules.ration) > 0:
			sim.apply(Cmd.eat())
	if sim.tick % 100 == 0:
		_sample_loads()
	if sim.tick % (2 * GameData.TICKS_PER_MINUTE) == 0:
		var pl: Planet = sim.planet
		var lander: int = sim.lander_id()
		readings.append([_min(), pl.pressure(), pl.heat(), pl.forcing(), pl.humidity(), pl.sun_factor(),
			sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")])


func _event(e: Dictionary) -> void:
	match e["type"]:
		Events.RESEARCH_DONE:
			_mark("tech", String(e["tech"]), "")
		Events.STAGE:
			_mark("stage", String(e["id"]), "day" if bool(e["is_day"]) else "night")
			lander_at.append(_lander_stock(String(e["id"])))
			power.append(_new_bin())
		Events.BLACKOUT:
			blackouts += 1
			var at: Vector2 = pos
			if _walk_total > 0:
				at = _walk_from.lerp(_walk_to, 1.0 - float(_walk_left) / float(_walk_total))
			var pack: int = int(e["pack"])
			_mark("blackout", str(pack), "at (%.0f, %.0f)" % [at.x, at.y])
			if pack != 0:
				sim.apply(Cmd.set_pack_position(pack, [at.x, at.y]))
				lost_packs.append({"id": pack, "pos": at})
			sim.apply(Cmd.mine_stop())
			pos = _lander_rect().get_center()
			plan.clear()
			for c: Dictionary in chores:
				_release(c)
			fainted = true
		Events.METER_EMPTY:
			_mark("meter_empty", String(e["meter"]), "")
		Events.REFILLED:
			var rules: GameData.RulesDef = data.rules
			_refill_took[0] += float(e["air_s"]) * rules.oxygen_per_air_second
			_refill_took[1] += float(e["water_s"]) * rules.water_per_full_meter * TPS / float(rules.water_ticks)
		Events.MACHINE_DONE:
			var items: Dictionary = e["items"]
			for k: Variant in items:
				if StringName(k) == data.rules.ration:
					_rations_made += int(items[k])
		Events.GOAL_DONE:
			goal_done_at[String(e["goal"])] = sim.tick
			_mark("goal", String(e["goal"]), "")
		Events.DUSK:
			_mark("dusk", str(e["day"]), "")
		Events.DAWN:
			_mark("dawn", str(e["day"]), "")


func _sample() -> void:
	var bin: Dictionary = power[power.size() - 1]
	var row: Array = bin["day" if sim.planet.is_day() else "night"]
	var supply: float = 0.0
	var demand: float = 0.0
	var stored: float = 0.0
	var sat: float = 1.0
	var main: int = sim.network_of(sim.lander_id())
	for n: Dictionary in sim.power_networks():
		supply += float(n["supply_kw"])
		demand += float(n["demand_kw"])
		stored += float(n["stored_kj"])
		if int(n["id"]) == main:
			sat = float(n["satisfaction"])
	row[0] = float(row[0]) + supply
	row[1] = float(row[1]) + demand
	row[2] = float(row[2]) + sat
	row[3] = int(row[3]) + 1
	row[4] = maxf(float(row[4]), stored)
	var cur: StringName = sim.research.current()
	for lab: int in _lab_ids:
		if cur != &"" and not sim.research.lab_working(lab):
			lab_idle_ticks += 20
			var inv: Inventory = sim.machines.input_inventory(lab)
			for k: Variant in data.tech(cur).cost:
				if inv.count(StringName(k)) <= 0:
					var key: String = "%s %s" % [cur, k]
					lab_short[key] = int(lab_short.get(key, 0)) + 20


## Adds each powered machine's draw (full while working, the idle share otherwise) to the current
## period's loads, by machine def: def id to [kW sum, working samples, samples].
func _sample_loads() -> void:
	var loads: Dictionary = power[power.size() - 1]["loads"]
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		if not bool(e["built"]):
			continue
		var def: GameData.MachineDef = sim.def_of(id)
		if def.power_kw <= 0.0:
			continue
		var working: bool = bool(sim.machine_view(id).get("working", false)) if sim.machines.has(id) else true
		var key: String = String(def.id)
		if not loads.has(key):
			loads[key] = [0.0, 0, 0]
		var row: Array = loads[key]
		row[0] = float(row[0]) + (def.power_kw if working else def.power_kw * data.rules.idle_power_share)
		row[1] = int(row[1]) + (1 if working else 0)
		row[2] = int(row[2]) + 1
	power[power.size() - 1]["load_samples"] = int(power[power.size() - 1]["load_samples"]) + 1


## Marks the lander's oxygen and water running out, finds the tick the life support set first runs,
## and for one full day from then adds what reaches the lander to life_bins.
func _sample_life() -> void:
	var lander: int = sim.lander_id()
	var o2: float = sim.machines.fluid_amount(lander, &"oxygen")
	var water: float = sim.machines.fluid_amount(lander, &"water")
	for f: StringName in [&"oxygen", &"water"]:
		if not dry_at.has(f) and sim.machines.fluid_amount(lander, f) < 1.0:
			dry_at[f] = sim.tick
			_mark("dry", String(f), "the lander has none left")
	if _life_defs.is_empty():
		return
	if set_tick < 0:
		var ids: Array[int] = []
		for e: Dictionary in sim.entities():
			var id: int = int(e["id"])
			var def: GameData.MachineDef = sim.def_of(id)
			if not bool(e["built"]) or not _life_defs.has(def.id):
				continue
			ids.append(id)
			if not _life_seen.has(def.id) and bool(sim.machine_view(id).get("working", false)):
				_life_seen[def.id] = true
				_debug("%s works" % def.id)
		if _life_seen.size() < _life_defs.size():
			return
		set_tick = sim.tick
		_life_ids = ids
		_life_last = [o2, water, _grown()]
		_refill_took = [0.0, 0.0]
		_mark("set", "life_support", "every machine of the set has worked")
		return
	if sim.tick > set_tick + data.planet.day_ticks:
		return
	var grown: float = _grown()
	var row: Array = life_bins["day" if sim.planet.is_day() else "night"]
	row[0] = int(row[0]) + 20
	row[1] = float(row[1]) + o2 - _life_last[0] + _refill_took[0]
	row[2] = float(row[2]) + water - _life_last[1] + _refill_took[1]
	row[3] = float(row[3]) + grown - _life_last[2]
	var net: int = sim.network_of(_life_ids[0])
	for n: Dictionary in sim.power_networks():
		if int(n["id"]) == net:
			row[4] = float(row[4]) + float(n["satisfaction"])
	row[5] = int(row[5]) + 1
	_life_last = [o2, water, grown]
	_refill_took = [0.0, 0.0]


## Notes, for every goal after the current one, which steps hold now, and the first sample at which
## each of its steps has held at least once.
func _sample_goals() -> void:
	var at: int = int(sim.goals_view()["index"])
	for i: int in range(at + 1, data.goals.size()):
		var g: GameData.GoalDef = data.goals[i]
		if goal_ready_at.has(String(g.id)):
			continue
		var all: bool = true
		for st: GameData.StepDef in g.steps:
			var key: String = "%s/%s" % [g.id, st.id]
			if not _step_seen.has(key) and sim.goals.holds(sim, st):
				_step_seen[key] = true
			all = all and _step_seen.has(key)
		if all:
			goal_ready_at[String(g.id)] = sim.tick


## One row per goal in chain order: {goal, done (tick or -1), current (ticks it was the current goal,
## to its done tick or the end of the run), ready (the tick its steps had all held while an earlier
## goal was current, or -1)}.
func goal_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var since: int = 0
	for g: GameData.GoalDef in data.goals:
		var id: String = String(g.id)
		var done: int = int(goal_done_at.get(id, -1))
		var cur: int = 0
		if since >= 0:
			cur = (done if done >= 0 else sim.tick) - since
		out.append({"goal": id, "done": done, "current": cur, "ready": int(goal_ready_at.get(id, -1))})
		since = done
	return out


## Goals that stayed current for more than `limit` ticks after a later goal's steps had all held:
## "<goal> waited <min> after <later goal> was ready".
func goals_waiting(limit: int) -> Array[String]:
	var out: Array[String] = []
	var rows: Array[Dictionary] = goal_rows()
	var start: int = 0
	for i: int in range(rows.size()):
		var done: int = int(rows[i]["done"])
		var end: int = done if done >= 0 else sim.tick
		var first: int = -1
		var first_id: String = ""
		for j: int in range(i + 1, rows.size()):
			var r: int = int(rows[j]["ready"])
			if r >= 0 and r < end and (first < 0 or r < first):
				first = r
				first_id = String(rows[j]["goal"])
		if first >= 0 and end - maxi(first, start) > limit:
			out.append("%s waited %.1f min after %s was ready" % [rows[i]["goal"], float(end - maxi(first, start)) / GameData.TICKS_PER_MINUTE, first_id])
		if done < 0:
			break
		start = done
	return out


## Rations made so far plus the progress of the set's crafters that make rations.
func _grown() -> float:
	var out: float = float(_rations_made)
	for id: int in _life_ids:
		var def: GameData.MachineDef = sim.def_of(id)
		if def == null or def.kind != &"crafter" or def.recipe == &"":
			continue
		if data.recipe(def.recipe).outputs.has(data.rules.ration):
			out += float(sim.machine_view(id).get("progress", 0.0))
	return out


func _new_bin() -> Dictionary:
	return {"day": [0.0, 0.0, 0.0, 0, 0.0], "night": [0.0, 0.0, 0.0, 0, 0.0], "loads": {}, "load_samples": 0}


func _lander_stock(stage: String) -> Dictionary:
	var lander: int = sim.lander_id()
	return {"stage": stage, "tick": sim.tick, "oxygen": sim.machines.fluid_amount(lander, &"oxygen"),
		"water": sim.machines.fluid_amount(lander, &"water"),
		"rations": int(sim.machines.takeable(lander, false).get(data.rules.ration, 0)) + sim.backpack.count(data.rules.ration)}


func _pick_research() -> void:
	if sim.research.current() != &"":
		return
	for t: StringName in research_order:
		if sim.research.is_done(t):
			continue
		var def: GameData.TechDef = data.tech(t)
		var ready: bool = true
		for n: StringName in def.needs:
			ready = ready and sim.research.is_done(n)
		if ready:
			_cmd(Cmd.research(t))
			return


func _cmd(c: Dictionary) -> Dictionary:
	var r: Dictionary = sim.apply(c)
	if not r["ok"] and r["error"] != Cmd.NOTHING_TO_REFILL:
		_note("refused %s %s: %s" % [c["type"], c.get("def", c.get("item", c.get("recipe", ""))), r["error"]])
	return r


# --- geometry and data ------------------------------------------------------------------------

func _lander_rect() -> Rect2:
	return _rect_of(sim.lander_id())


func _rect_of(id: int) -> Rect2:
	var def: GameData.MachineDef = sim.def_of(id)
	return Rect2(Vector2(sim.origin_of(id)), Vector2(Grid.rotated_size(def.size, sim.rotation_of(id))))


static func _closest(p: Vector2, r: Rect2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


static func _dist_rect(p: Vector2, r: Rect2) -> float:
	return p.distance_to(_closest(p, r))


func _nearest_cell(item: StringName, near: Vector2) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var best_d: float = INF
	for c: Vector2i in _cells[item]:
		var d: float = near.distance_squared_to(Vector2(c) + Vector2(0.5, 0.5))
		if d < best_d:
			best = c
			best_d = d
	return best


## The count of `item` a machine holds as input, or a crate holds.
func _level(id: int, item: StringName) -> int:
	var inv: Inventory = sim.machines.input_inventory(id)
	if inv != null:
		return inv.count(item)
	var out: Inventory = sim.machines.output_inventory(id)
	return out.count(item) if out != null else 0


## Ticks a machine takes to use one `item` at full power.
func _unit_ticks(id: int, item: StringName) -> int:
	var def: GameData.MachineDef = sim.def_of(id)
	match def.kind:
		&"terraformer", &"lab":
			return maxi(def.ticks, 1)
		&"crafter":
			var rec: StringName = sim.machines.recipe_of(id)
			if rec != &"":
				var r: GameData.RecipeDef = data.recipe(rec)
				return maxi(r.ticks / maxi(int(r.inputs.get(item, 1)), 1), 1)
	return TPS


func _index_recipes() -> void:
	for r: GameData.RecipeDef in data.hand_recipes():
		for out: Variant in r.outputs:
			if not _maker.has(StringName(out)):
				_maker[StringName(out)] = r
	var depth: Dictionary = {}
	for item: Variant in _maker:
		_depth(StringName(item), depth)
	var items: Array[StringName] = []
	for item: Variant in _maker:
		items.append(StringName(item))
	items.sort_custom(func(a: StringName, b: StringName) -> bool:
		if int(depth[a]) != int(depth[b]):
			return int(depth[a]) > int(depth[b])
		return String(a) < String(b))
	_rank = items


func _depth(item: StringName, memo: Dictionary) -> int:
	if memo.has(item):
		return int(memo[item])
	if not _maker.has(item):
		return 0
	memo[item] = 0
	var r: GameData.RecipeDef = _maker[item]
	var d: int = 0
	for inp: Variant in r.inputs:
		d = maxi(d, _depth(StringName(inp), memo) + 1)
	memo[item] = d
	return d


func _index_deposits() -> void:
	for dep: Dictionary in data.map.deposits:
		var item: StringName = dep["item"]
		var cells: Array[Vector2i] = Grid.block(dep["centre"], dep["size"])
		if not _cells.has(item):
			_cells[item] = cells
		else:
			(_cells[item] as Array[Vector2i]).append_array(cells)


func _f(key: String, fallback: float) -> float:
	return float(body.get(key, fallback))


func _cell(v: Variant) -> Vector2i:
	var a: Array = v
	return Vector2i(int(a[0]), int(a[1]))


func _short_text(want: Dictionary) -> String:
	var parts: Array[String] = []
	for k: Variant in want:
		parts.append("%s %d" % [k, int(want[k])])
	return ", ".join(parts)


func _min() -> float:
	return float(sim.tick) / GameData.TICKS_PER_MINUTE


func _mark(kind: String, id: String, note: String) -> void:
	marks.append({"tick": sim.tick, "kind": kind, "id": id, "note": note})
	if kind != "dusk" and kind != "dawn":
		_note("%s %s %s" % [kind, id, note])


func _note(text: String) -> void:
	log_lines.append("%6.2f  %s" % [_min(), text])


# --- report -----------------------------------------------------------------------------------

## The tick each stage fired, stage id to tick, for the stages that did.
func stage_ticks() -> Dictionary:
	var out: Dictionary = {}
	for m: Dictionary in marks:
		if m["kind"] == "stage":
			out[m["id"]] = int(m["tick"])
	return out


func tech_ticks() -> Dictionary:
	var out: Dictionary = {}
	for m: Dictionary in marks:
		if m["kind"] == "tech":
			out[m["id"]] = int(m["tick"])
	return out


func meters_empty() -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in marks:
		if m["kind"] == "meter_empty":
			out.append("%s at %.1f min" % [m["id"], float(m["tick"]) / GameData.TICKS_PER_MINUTE])
	return out
