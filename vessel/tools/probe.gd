extends SceneTree
## Windowed smoke run of main.tscn, off-screen and unfocused. Drives game code directly (no input
## events, no mouse capture), prints checks and saves screenshots.
## Run: Godot.exe --path vessel --position -4000,-4000 -s res://tools/probe.gd -- --no-capture --out=<dir>

const STAND_INS: Array[StringName] = [&"herb_basket", &"wood_pile", &"water_barrel", &"salt_sack"]

var _out: String = ""
var _main: Node = null
var _fails: int = 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _run() -> void:
	await create_timer(1.0).timeout
	var sim: Object = _main.get("sim")
	var player: Node3D = _main.get_node("%Player") as Node3D
	var build: Object = player.get("build_tool")
	var interactor: Object = player.get("interactor")
	# The milestone 1-2 run below uses the old supply stand-ins, as tests/test_case.gd new_sim does.
	var data: Object = sim.get("data")
	for i: int in STAND_INS.size():
		sim.call("_add", (data.get("machines") as Dictionary)[STAND_INS[i]], Vector3i(1 + i * 2, 0, 1), 1)
	# The first tutorial step: pick 4 herbs in the garden.
	for x: int in [0, 2]:
		var bed: Object = sim.call("at", Vector3i(x, 0, 17))
		for i: int in 2:
			sim.call("harvest", bed, 0)
	(sim.get("hands") as Object).call("take", 0, 4)
	_shot("01_start")
	var goals: Object = sim.get("goals")
	var hud: Node = _main.get_node("%Hud")
	_check(goals != null and ((goals.get("open") as Array)[0] as Object).get("id") == &"t1_mortar", "first goal open")

	# The first goal's build step shows its tip above the build panel.
	build.set("active", true)
	_select(build, &"mortar_bench")
	await create_timer(0.2).timeout
	_check((hud.get_node("%Tip") as Label).visible, "build tip shown in build mode")
	_shot("00_goal_build_tip")

	# Firebox on the floor through the build tool's aim.
	build.set("rot", 2)
	player.global_position = Vector3(7.0, 0.05, 9.5)
	await _look(player, Vector3(6.5, 0.0, 5.5))
	_check(build.get("cell") == Vector3i(6, 0, 5), "floor aim -> cell (6,0,5), got %s" % str(build.get("cell")))
	_check(int(build.get("fit")) == 0, "floor cell fits")
	_select(build, &"firebox_2x2")
	await create_timer(0.1).timeout
	_shot("02_ghost_floor")
	_check(sim.call("place", &"firebox_2x2", Vector3i(6, 0, 5), 2) != null, "firebox placed")

	# 2x2x2 calcinator on the matching 2x2 firebox.
	await _look(player, Vector3(6.5, 1.0, 5.5))
	_check(build.get("cell") == Vector3i(6, 1, 5), "firebox top aim -> cell (6,1,5), got %s" % str(build.get("cell")))
	_select(build, &"calcinator")
	await create_timer(0.1).timeout
	_shot("03_ghost_calcinator")
	# Machines split into groups: the calcinator is a vessel, and every card shown is in its group.
	_check(int(build.call("group")) == 1, "calcinator sits in the Vessels group")
	var r: Vector2i = build.call("group_range", 0)
	var heat_ids: Array = (build.call("choices") as Array).slice(r.x, r.y)
	_check(heat_ids.has(&"firebox_2x2") and not heat_ids.has(&"calcinator"), "Heat group holds fireboxes only, got %s" % str(heat_ids))
	# Free mouse: the aim follows the cursor, not the view's centre, and Tab turns it back off.
	var ray: RayCast3D = player.get("ray") as RayCast3D
	player.call("set_free_mouse", true)
	# The probe never moves the OS cursor; wherever it is, it is not the exact screen centre.
	await create_timer(0.1).timeout
	_check(not ray.target_position.is_equal_approx(Vector3(0, 0, -6.5)), "free mouse aims at the cursor, got %s" % str(ray.target_position))
	_shot("03b_free_mouse")
	player.call("set_free_mouse", false)
	await create_timer(0.1).timeout
	_check(ray.target_position.is_equal_approx(Vector3(0, 0, -6.5)), "aim back at the centre after free mouse")
	_select(build, &"calcinator")
	await create_timer(0.1).timeout
	_check(sim.call("place", &"calcinator", Vector3i(6, 1, 5), 2) != null, "calcinator placed")
	_check(sim.call("place", &"mortar_bench", Vector3i(9, 0, 4), 2) != null, "mortar bench placed")
	build.set("active", false)
	player.global_position = Vector3(7.0, 0.05, 9.5)
	await _look(player, Vector3(6.0, 0.6, 2.5))
	_shot("03a_guide_diamonds")

	var wood_pile: Object = sim.call("at", Vector3i(3, 0, 1))
	var basket: Object = sim.call("at", Vector3i(1, 0, 1))
	var firebox: Object = sim.call("at", Vector3i(6, 0, 5))
	var calc: Object = sim.call("at", Vector3i(6, 1, 5))
	sim.call("interact", wood_pile, 0)
	sim.call("interact", firebox, 0)
	sim.call("interact", basket, 1)
	sim.call("interact", calc, 1)
	sim.call("set_damper", firebox, 100)
	for i: int in 300:
		sim.call("tick")
	print("after 30 s: calcinator %.1f C, state %d" % [float(calc.get("temp")), int(calc.get("state"))])
	_check(float(calc.get("temp")) > 400.0, "calcinator above 400 after 30 s")

	await _look(player, Vector3(7.0, 1.6, 7.0))
	_check(interactor.get("target") == calc, "interactor targets the calcinator")
	_check(int(interactor.get("target_port")) == 0, "crucible aim -> body")
	_shot("04_inspect_calcinator")
	player.global_position = Vector3(6.65, 0.05, 7.9)
	await _look(player, Vector3(6.65, 1.6, 7.0))
	_shot("05_dial_close")
	player.global_position = Vector3(7.0, 0.05, 9.5)
	await _look(player, Vector3(7.0, 0.3, 7.0))
	_check(interactor.get("target") == firebox, "interactor targets the firebox")
	_shot("06_inspect_firebox")

	for i: int in 80:
		sim.call("tick")
	_check(int((calc.get("outputs") as Dictionary).get(&"plant_ash", 0)) >= 1, "plant ash made")
	var hands: Object = sim.get("hands")

	# Firebox door: right hand empty opens it, the left hand's wood goes in one log a click.
	sim.call("interact", wood_pile, 0)
	player.global_position = Vector3(7.0, 0.05, 9.0)
	await _look(player, Vector3(7.0, 0.32, 6.98))
	_check(interactor.get("target") == firebox, "door aim targets the firebox")
	var stoke: Object = interactor.get("target_work")
	_check(stoke != null and stoke.get("verb") == "Stoke", "door aim -> stoke work")
	var fuel_before: int = int(firebox.get("fuel_count"))
	await _begin(interactor, stoke, sim, firebox, player, 1)
	stoke.call("primary", true)
	stoke.call("primary", false)
	_check(int(firebox.get("fuel_count")) == fuel_before, "closed door throws nothing")
	for i: int in 10:
		stoke.call("motion", Vector2(0.0, 20.0))
		await process_frame
	stoke.call("primary", true)
	stoke.call("primary", false)
	await create_timer(0.12).timeout
	_shot("06a_stoke_throw")
	_check(int(firebox.get("fuel_count")) == fuel_before + 1, "one log thrown")
	await create_timer(0.4).timeout
	_shot("06b_stoke_open")
	await _end(interactor, stoke)
	hands.call("take", 0, int((hands.get("counts") as Array)[0]))

	# Ash drawer: pull it out, scoop the ash.
	await _look(player, Vector3(7.2, 1.25, 7.0))
	_check(interactor.get("target") == calc, "drawer aim targets the calcinator")
	var ash: Object = interactor.get("target_work")
	_check(ash != null and ash.get("verb") == "Ash drawer", "drawer aim -> ash work")
	await _begin(interactor, ash, sim, calc, player, 1)
	for i: int in 10:
		ash.call("motion", Vector2(0.0, 20.0))
		await process_frame
	await create_timer(0.2).timeout
	_shot("06c_ash_drawer_out")
	ash.call("primary", true)
	ash.call("primary", false)
	_check((hands.get("ids") as Array)[1] == &"plant_ash", "plant ash scooped into the right hand")
	await _end(interactor, ash)

	# Crucible: the upper body loads one herb a click from the other hand.
	hands.call("take", 1, int((hands.get("counts") as Array)[1]))
	sim.call("interact", basket, 1)
	await _look(player, Vector3(7.0, 2.5, 7.0))
	var load: Object = interactor.get("target_work")
	_check(load != null and load.get("verb") == "Load", "upper body aim -> load work")
	var herb_before: int = int((calc.get("inputs") as Dictionary).get(&"herb", 0))
	await _begin(interactor, load, sim, calc, player, 0)
	load.call("primary", true)
	await create_timer(0.1).timeout
	_shot("06e_load_crucible")
	load.call("primary", false)
	_check(int((calc.get("inputs") as Dictionary).get(&"herb", 0)) == herb_before + 1, "one herb loaded")
	await _end(interactor, load)
	hands.call("take", 1, int((hands.get("counts") as Array)[1]))
	sim.call("interact", basket, 1)
	hands.call("take", 1, int((hands.get("counts") as Array)[1]))

	# Damper slide: aim at it, take the view, drag left.
	await _look(player, Vector3(7.0, 0.74, 6.97))
	var damper: Object = interactor.get("target_work")
	_check(damper != null and damper.get("verb") == "Damper", "damper aim -> damper work")
	await _begin(interactor, damper, sim, firebox, player, 0)
	for i: int in 15:
		damper.call("motion", Vector2(-10.0, 0.0))
		await process_frame
	_check(int(firebox.get("damper_pct")) == 55, "dragged damper to 55%%, got %d" % int(firebox.get("damper_pct")))
	await create_timer(0.3).timeout
	_shot("06d_damper_work")
	await _end(interactor, damper)
	hands.call("take", 1, int((hands.get("counts") as Array)[1]))

	# Mortar: right hand empty grinds, clicks drop the left hand's herb in, then circle the mouse.
	var mortar: Object = sim.call("at", Vector3i(9, 0, 4))
	sim.call("interact", basket, 0)
	player.global_position = Vector3(9.5, 0.05, 7.0)
	await _look(player, Vector3(9.5, 0.8, 4.6))
	_check(int(interactor.get("target_port")) == 1, "board aim -> output")
	await _look(player, Vector3(9.5, 0.85, 5.45))
	_check(interactor.get("target") == mortar, "bowl aim targets the mortar")
	var grind: Object = interactor.get("target_work")
	_check(grind != null and grind.get("verb") == "Grind", "bowl aim -> grind work")
	_check(not bool(grind.call("can_start", sim, mortar, 0)), "the herb hand can't grind")
	await _begin(interactor, grind, sim, mortar, player, 1)
	grind.call("primary", true)
	await create_timer(0.5).timeout
	grind.call("primary", false)
	var in_bowl: int = int((mortar.get("inputs") as Dictionary).get(&"herb", 0))
	_check(in_bowl >= 3 and in_bowl <= 5, "held click dropped 3-5 herb, got %d" % in_bowl)
	var a: float = 0.0
	for i: int in 400:
		a += 0.15
		grind.call("motion", Vector2(-sin(a), cos(a)) * 30.0)
		await process_frame
		if i == 120:
			_shot("09_grinding")
	print("mortar after grinding: in %s out %s work %.2f" % [str(mortar.get("inputs")), str(mortar.get("outputs")), float(mortar.get("work"))])
	_check(int((mortar.get("outputs") as Dictionary).get(&"crushed_herb", 0)) >= 2, "circling ground at least 2 herb")
	await create_timer(0.3).timeout
	_check((goals.get("done") as Dictionary).has(&"t1_mortar"), "mortar goal done")
	_check((hud.get_node("%Toast") as Label).visible, "goal done toast shown")
	_shot("10_after_grind")
	await _end(interactor, grind)
	_check(not bool(player.get("locked")), "view given back")

	# Remove the calcinator while it still holds herb: the herb drops in a crate on the firebox.
	var coin_before: int = int(sim.get("coin"))
	_check(sim.call("remove", Vector3i(6, 1, 5)), "calcinator removed")
	_check(int(sim.get("coin")) == coin_before + 30, "30 coin refunded")
	var crate: Object = sim.call("at", Vector3i(6, 1, 5))
	_check(crate != null and (crate.get("def") as Object).get("id") == &"crate", "dropped crate on the firebox")
	await _look(player, Vector3(6.5, 1.4, 7.0))
	_shot("07_dropped_crate")

	player.global_position = Vector3(4.0, 0.05, 4.5)
	await _look(player, Vector3(4.0, 0.5, 1.5))
	_shot("08_fixtures")

	await _salt_line(sim, player, build, interactor)
	print("goals done %s, open %s" % [str((goals.get("done") as Dictionary).keys()),
		str((goals.get("open") as Array).map(func(g: Object) -> StringName: return g.get("id")))])
	player.global_position = Vector3(8.0, 0.05, 6.0)
	await _look(player, Vector3(8.0, 1.0, 9.0))
	_shot("18_goals_later")
	print("PROBE %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)


## Milestone 2: a rock salt line. Barrel and sack feed a dissolver, brine goes to a tank and on to
## an alembic on a firebox, cooling water from a junction runs through the alembic to a drain,
## and salt leaves by belt to a crate.
func _salt_line(sim: Object, player: Node3D, build: Object, interactor: Object) -> void:
	var barrel: Object = sim.call("at", Vector3i(5, 0, 1))
	var sack: Object = sim.call("at", Vector3i(7, 0, 1))
	# Finish the ash goal and open the pipe goal, so the guide rings mark the barrel spout and the
	# dissolver's pipe port.
	(sim.get("hands") as Object).call("add", 1, &"plant_ash", 1)
	await create_timer(0.3).timeout
	var dis: Object = sim.call("place", &"dissolver", Vector3i(2, 0, 4), 2)
	await create_timer(0.3).timeout
	var goals: Object = sim.get("goals")
	var guides: Array = goals.call("guide_points", sim) as Array
	_check(guides.size() > 0, "open goals mark something, got %d" % guides.size())
	player.global_position = Vector3(6.5, 0.05, 5.5)
	await _look(player, Vector3(4.0, 0.6, 3.0))
	_shot("11a_guide_rings")
	(sim.get("hands") as Object).call("take", 1, 1)
	var junction: Object = sim.call("place", &"junction", Vector3i(5, 0, 3), 0)
	_check(junction != null, "junction placed")

	# The first pipe goes in through the build tool: click the barrel's spout, add a bend and take
	# it back, then click the junction's north port.
	build.set("active", true)
	_select(build, &"glass_pipe")
	player.global_position = Vector3(7.0, 0.05, 2.6)
	await _look(player, Vector3(5.5, 0.3, 2.02))
	var anchor: Dictionary = build.get("aim_anchor") as Dictionary
	_check(not anchor.is_empty() and anchor["m"] == barrel, "aim at the barrel spout finds its port")
	build.call("_link_click")
	_check(not (build.get("link_start") as Dictionary).is_empty(), "pipe started")
	await _look(player, Vector3(6.5, 0.0, 4.8))
	_check(bool(build.get("has_bend_point")), "floor aim offers a bend point")
	build.call("_link_click")
	_check((build.get("bends") as PackedVector3Array).size() == 1, "bend added")
	await create_timer(0.1).timeout
	_shot("11_build_bend_ghost")
	(build.get("bends") as PackedVector3Array).clear()
	build.set("bends", PackedVector3Array())
	await _look(player, Vector3(5.5, 0.5, 3.05))
	anchor = build.get("aim_anchor") as Dictionary
	_check(not anchor.is_empty() and anchor["m"] == junction, "aim at the junction finds its port")
	await create_timer(0.1).timeout
	var plan: Dictionary = build.get("link_plan") as Dictionary
	_check(not plan.is_empty() and int(plan["fit"]) == 0, "barrel to junction fits")
	_shot("12_build_pipe_ghost")
	var links: Array = (sim.get("logistics") as Object).get("links") as Array
	var n_links: int = links.size()
	build.call("_link_click")
	_check(links.size() == n_links + 1, "pipe placed by the build tool")
	build.set("active", false)

	# The alembic needs the High ceiling, bought from the Rooms tab.
	_check(sim.call("can_place", &"alembic", Vector3i(1, 1, 8), 0) == 17, "alembic locked before the ceiling")
	build.set("active", true)
	_select(build, &"high_ceiling")
	player.global_position = Vector3(8.0, 0.05, 9.0)
	await _look(player, Vector3(8.0, 3.0, 4.0))
	_shot("12a_rooms_tab")
	_check(bool(sim.call("buy_upgrade", &"high_ceiling")), "high ceiling bought")
	await create_timer(0.2).timeout
	var ceiling: Node3D = _main.get_node("%Workshop/Ceiling") as Node3D
	_check(ceiling.position.y > 4.5, "ceiling raised, at %.2f" % ceiling.position.y)
	_shot("12b_high_ceiling")
	build.set("active", false)
	var brine_tank: Object = sim.call("place", &"tank", Vector3i(0, 0, 6), 1)
	var fb: Object = sim.call("place", &"firebox_2x3", Vector3i(1, 0, 8), 0)
	var al: Object = sim.call("place", &"alembic", Vector3i(1, 1, 8), 0)
	var drain: Object = sim.call("place", &"drain", Vector3i(0, 0, 11), 0)
	var salt_crate: Object = sim.call("place", &"crate", Vector3i(6, 0, 10), 0)
	var valve: Object = sim.call("place", &"valve", Vector3i(12, 0, 8), 0)
	for m: Object in [dis, brine_tank, fb, al, drain, salt_crate, valve]:
		_check(m != null, "placed %s" % ("?" if m == null else str((m.get("def") as Object).get("id"))))
	if al == null or dis == null:
		return
	_link(sim, &"glass_pipe", junction, 2, dis, 1, [])
	_link(sim, &"wooden_belt", sack, 0, dis, 0, [])
	_link(sim, &"glass_pipe", dis, 2, brine_tank, 0, [])
	_link(sim, &"glass_pipe", brine_tank, 1, al, 0, [])
	_link(sim, &"glass_pipe", junction, 1, al, 3, [Vector3(4.5, 2.4, 6.5), Vector3(0.4, 2.4, 7.4)])
	_link(sim, &"glass_pipe", al, 4, drain, 0, [])
	_link(sim, &"wooden_belt", al, 2, salt_crate, 0, [])
	fb.set("fuel", &"wood")
	fb.set("fuel_count", 10)
	sim.call("set_damper", fb, 15)
	al.set("temp", 112.0)
	for i: int in 300:
		sim.call("tick")
	print("salt line after 30 s: dissolver %s %s, brine tank %.1f %s, alembic %.0f C state %d in %s out %s, crate %s" % [
		str(dis.get("inputs")), str(dis.get("outputs")),
		float((brine_tank.get("tank") as Object).get("amount")), str((brine_tank.get("tank") as Object).get("fluid")),
		float(al.get("temp")), int(al.get("state")), str(al.get("inputs")), str(al.get("outputs")), str(salt_crate.get("stock"))])
	_check(float((brine_tank.get("tank") as Object).get("amount")) > 0.0 or int((al.get("inputs") as Dictionary).get(&"brine", 0)) > 0, "brine made and piped on")
	for i: int in 300:
		sim.call("tick")
	var salt: int = int((salt_crate.get("stock") as Dictionary).get(&"salt", 0)) + int((al.get("outputs") as Dictionary).get(&"salt", 0))
	_check(salt >= 1, "alembic made salt, got %d" % salt)
	_check(float((drain.get("tank") as Object).get("amount")) >= 0.0, "drain present")

	player.global_position = Vector3(7.5, 0.05, 7.5)
	await _look(player, Vector3(2.5, 1.0, 5.0))
	_shot("13_line_overview")
	player.global_position = Vector3(2.0, 0.05, 7.3)
	await _look(player, Vector3(0.5, 1.0, 5.5))
	_shot("14_brine_tank")
	player.global_position = Vector3(4.5, 0.05, 9.0)
	await _look(player, Vector3(2.0, 1.8, 9.2))
	_check(interactor.get("target") == al, "alembic aimed")
	_shot("15_alembic")
	player.global_position = Vector3(6.5, 0.05, 3.6)
	await _look(player, Vector3(5.5, 0.4, 2.5))
	_check(interactor.get("target_link") != null or interactor.get("target") != null, "pipe or machine aimed")
	_shot("16_glass_pipe")

	# Valve wheel: circle the mouse to shut it.
	player.global_position = Vector3(12.5, 0.05, 7.0)
	await _look(player, Vector3(12.5, 0.82, 8.5))
	var turn: Object = interactor.get("target_work")
	_check(turn != null and turn.get("verb") == "Turn", "valve aim -> turn work")
	if turn != null:
		await _begin(interactor, turn, sim, valve, player, 0)
		# One way round shuts it; the other way only presses against the open stop.
		for dir: float in [1.0, -1.0]:
			var a: float = 0.0
			for i: int in 120:
				a += 0.12 * dir
				turn.call("motion", Vector2(-sin(a), cos(a)) * 30.0 * dir)
				await process_frame
				if i == 40 and dir > 0.0:
					_shot("17_valve_turn")
			if not bool(valve.get("valve_open")):
				print("valve shuts circling %s" % ("one way" if dir > 0.0 else "the other way"))
				break
		_check(not bool(valve.get("valve_open")), "a full turn shut the valve")
		await _end(interactor, turn)


func _link(sim: Object, id: StringName, a: Object, ai: int, b: Object, bi: int, bends: Array) -> Object:
	var pts: PackedVector3Array = PackedVector3Array(bends)
	var fit: int = int(sim.call("can_link", id, a, ai, b, bi, pts))
	var l: Object = sim.call("add_link", id, a, ai, b, bi, pts) if fit == 0 else null
	_check(l != null, "%s %s:%d -> %s:%d (fit %d)" % [id, (a.get("def") as Object).get("id"), ai, (b.get("def") as Object).get("id"), bi, fit])
	return l


func _select(build: Object, id: StringName) -> void:
	var tabs: Array = build.get("tabs") as Array
	for t: int in tabs.size():
		var i: int = (tabs[t] as Array).find(id)
		if i >= 0:
			build.set("tab", t)
			var sel: Array[int] = build.get("selected") as Array[int]
			sel[t] = i
			return


func _begin(interactor: Object, work: Object, sim: Object, m: Object, player: Object, h: int) -> void:
	work.call("begin", sim, m, player, h)
	interactor.set("working", work)
	await create_timer(0.4).timeout


func _end(interactor: Object, work: Object) -> void:
	work.call("end")
	interactor.set("working", null)
	await create_timer(0.45).timeout


func _look(player: Node3D, at: Vector3) -> void:
	var head: Node3D = player.get_node("%Head") as Node3D
	var eye: Vector3 = player.global_position + Vector3(0.0, 1.6, 0.0)
	var d: Vector3 = at - eye
	player.rotation.y = atan2(-d.x, -d.z)
	head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await create_timer(0.25).timeout


func _check(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	if not cond:
		_fails += 1


func _shot(name: String) -> void:
	if _out == "":
		return
	var img: Image = root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
