extends "res://tests/test_case.gd"
## The goal list: tutorial chain, latched steps, rewards, and the open goals after the tutorial.


func _goal_sim() -> VesselSim:
	var sim: VesselSim = new_sim()
	sim.goals = Goals.new(sim.data)
	return sim


## The game's own start: no stand-in supplies.
func _bare_goal_sim() -> VesselSim:
	var sim: VesselSim = bare_sim()
	sim.goals = Goals.new(sim.data)
	return sim


func _open_ids(sim: VesselSim) -> Array:
	return sim.goals.open.map(func(g: GoalDef) -> StringName: return g.id)


func _def(sim: VesselSim, id: StringName) -> GoalDef:
	for g: GoalDef in sim.data.goals:
		if g.id == id:
			return g
	return null


func _grind(sim: VesselSim, mortar: MachineState, herbs: int) -> void:
	mortar.inputs[&"herb"] = herbs
	sim.turn(mortar, 4.0 * herbs)


## Picks n herbs from the beds into hand 0, then empties the hand.
func _pick(sim: VesselSim, n: int) -> void:
	for bed: MachineState in sim.machines:
		while n > 0 and bed.def.id == &"garden_bed" and sim.harvest(bed, 0):
			n -= 1
	sim.hands.take(0, sim.hands.counts[0])


func _finish(sim: VesselSim, ids: Array[StringName]) -> void:
	for id: StringName in ids:
		sim.goals.done[id] = true
	sim.goals.open.clear()
	sim.goals._refresh()


func test_only_the_first_tutorial_goal_is_open_at_start() -> void:
	var sim: VesselSim = _goal_sim()
	check_eq(_open_ids(sim), [&"t1_mortar"], "open at start")


func test_goal_done_pays_once_and_opens_the_next() -> void:
	var sim: VesselSim = _goal_sim()
	var coin: int = sim.coin
	_pick(sim, 4)
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(10, 0, 5), 0)
	_grind(sim, mortar, 2)
	sim.tick()
	check(sim.goals.done.has(&"t1_mortar"), "mortar goal done")
	check_eq(sim.coin, coin - mortar.paid + _def(sim, &"t1_mortar").reward_coin, "reward paid")
	sim.run_seconds(2.0)
	check_eq(sim.coin, coin - mortar.paid + _def(sim, &"t1_mortar").reward_coin, "paid once")
	check_eq(_open_ids(sim), [&"t2_fire"], "fire opens next")


func test_steps_stay_done_after_the_thing_is_gone() -> void:
	var sim: VesselSim = _goal_sim()
	var g: GoalDef = _def(sim, &"t1_mortar")
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(10, 0, 5), 0)
	sim.tick()
	check(sim.goals.step_done(g, 1), "place step done")
	sim.remove(mortar.cell)
	sim.tick()
	check(sim.goals.step_done(g, 1), "place step stays done after removal")
	check(not sim.goals.done.has(&"t1_mortar"), "goal still waits for picking and grinding")


func test_a_goal_needs_every_step() -> void:
	var sim: VesselSim = _goal_sim()
	_pick(sim, 4)
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(10, 0, 5), 0)
	_grind(sim, mortar, 1)
	sim.tick()
	check(not sim.goals.done.has(&"t1_mortar"), "1 of 2 herbs is not enough")
	check(not sim.goals.step_done(_def(sim, &"t1_mortar"), 2), "grind step open")


func test_fired_counts_only_a_vessel_on_its_firebox() -> void:
	var sim: VesselSim = _goal_sim()
	var step: GoalStepDef = _def(sim, &"t2_fire").steps[1]
	sim.place(&"calcinator", Vector3i(10, 0, 5), 0)
	check_eq(sim.goals.value(sim, step), 0.0, "calcinator on the floor")
	calcinator_on_firebox(sim, 4, 6)
	check_eq(sim.goals.value(sim, step), 1.0, "calcinator on a firebox")


func test_reach_tracks_the_hottest_calcinator() -> void:
	var sim: VesselSim = _goal_sim()
	var step: GoalStepDef = _def(sim, &"t2_fire").steps[2]
	var parts: Array[MachineState] = calcinator_on_firebox(sim, 4, 6)
	parts[1].temp = 250.0
	check_near(sim.goals.value(sim, step), 250.0, 0.001, "temperature read")
	check(sim.goals.value(sim, step) < step.count, "not there yet")


func test_link_step_needs_the_named_port() -> void:
	var sim: VesselSim = _bare_goal_sim()
	var pipe_step: GoalStepDef = _def(sim, &"t4_pipe").steps[2]
	var belt_step: GoalStepDef = _def(sim, &"t5_belt").steps[1]
	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 0)
	link(sim, &"wooden_belt", sim.delivery_hatch(), 0, dis, 0)
	check_eq(sim.goals.value(sim, belt_step), 1.0, "belt into the dissolver")
	check_eq(sim.goals.value(sim, pipe_step), 0.0, "a belt is not a pipe")
	var tank: MachineState = sim.place(&"tank", Vector3i(9, 0, 5), 3)
	link(sim, &"glass_pipe", dis, 2, tank, 0)
	check_eq(sim.goals.value(sim, pipe_step), 0.0, "pipe from the dissolver's output does not count")


func test_store_counts_crates_and_tanks() -> void:
	var sim: VesselSim = _goal_sim()
	var step: GoalStepDef = GoalStepDef.new()
	step.kind = GoalStepDef.Kind.STORE
	step.ids = [&"brine", &"salt"] as Array[StringName]
	var crate: MachineState = sim.place(&"crate", Vector3i(10, 0, 5), 0)
	crate.stock = {&"salt": 4, &"herb": 9}
	var tank: MachineState = sim.place(&"tank", Vector3i(12, 0, 5), 0)
	tank.tank.add(&"brine", 6.0)
	check_near(sim.goals.value(sim, step), 10.0, 0.001, "4 salt + 6 brine, herbs ignored")


func test_deliver_counts_belts_not_hands() -> void:
	var sim: VesselSim = _goal_sim()
	var step: GoalStepDef = _def(sim, &"g4_no_hands").steps[0]
	var crate: MachineState = sim.place(&"crate", Vector3i(10, 0, 5), 0)
	sim.hands.add(0, &"salt", 5)
	sim.interact(crate, 0)
	check_eq(int(crate.stock.get(&"salt", 0)), 5, "hand put 5 salt in")
	check_eq(sim.goals.value(sim, step), 0.0, "hand puts don't count")
	sim.accept_item(crate, &"salt")
	check_eq(sim.goals.value(sim, step), 1.0, "a belt delivery counts")


func test_band_counts_seconds_in_band_only() -> void:
	var sim: VesselSim = _goal_sim()
	var step: GoalStepDef = _def(sim, &"g2_steady_fire").steps[0]
	var parts: Array[MachineState] = calcinator_on_firebox(sim, 4, 6)
	var calc: MachineState = parts[1]
	calc.inputs[&"herb"] = 10
	calc.temp = 300.0
	sim.run_seconds(1.0)
	check_eq(sim.goals.value(sim, step), 0.0, "too cold doesn't count")
	var fb: MachineState = parts[0]
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 100)
	calc.temp = 500.0
	sim.run_seconds(3.0)
	check_near(sim.goals.value(sim, step), 3.0, 0.11, "3 s in band")


func test_trade_steps_count_picks_orders_sales_letters_and_town() -> void:
	var sim: VesselSim = _bare_goal_sim()
	var step: GoalStepDef = GoalStepDef.new()
	step.ids = [&"herb"] as Array[StringName]
	step.kind = GoalStepDef.Kind.HARVEST
	_pick(sim, 2)
	check_eq(sim.goals.value(sim, step), 2.0, "2 picked")
	step.kind = GoalStepDef.Kind.ORDER
	step.ids = [&"rock_salt"] as Array[StringName]
	sim.order({&"rock_salt": 5, &"wood": 2})
	check_eq(sim.goals.value(sim, step), 5.0, "5 rock salt ordered, wood ignored")
	step.kind = GoalStepDef.Kind.SELL
	step.ids = [&"salt"] as Array[StringName]
	sim.hands.add(0, &"salt", 3)
	sim.interact(find(sim, &"turning_hatch"), 0)
	check_eq(sim.goals.value(sim, step), 3.0, "3 sold")
	step.kind = GoalStepDef.Kind.COMMISSION
	sim.bump("commissions")
	check_eq(sim.goals.value(sim, step), 1.0, "a letter filled")
	step.kind = GoalStepDef.Kind.TOWN
	step.ids = [] as Array[StringName]
	check_eq(sim.goals.value(sim, step), 0.0, "nothing bought")
	sim.gold = 10
	sim.buy_town(&"night_carter")
	check_eq(sim.goals.value(sim, step), 1.0, "any arrangement counts")
	step.ids = [&"bulk_crates"] as Array[StringName]
	check_eq(sim.goals.value(sim, step), 0.0, "but not when another is named")


func test_after_the_tutorial_three_goals_open_in_order() -> void:
	var sim: VesselSim = _goal_sim()
	var tutorial: Array[StringName] = []
	for g: GoalDef in sim.data.goals:
		if g.tutorial:
			tutorial.append(g.id)
	_finish(sim, tutorial)
	check_eq(_open_ids(sim), [&"g6_must", &"g9_letter", &"g1_salt_store"], "open after the tutorial")
	sim.place(&"fermenter", Vector3i(10, 0, 5), 0)
	sim.bump("made:must", 4)
	sim.tick()
	check(sim.goals.done.has(&"g6_must"), "must done")
	check_eq(_open_ids(sim), [&"g9_letter", &"g1_salt_store", &"g7_spirit"], "spirit opens when must is done")


func test_goal_data_is_consistent() -> void:
	var data: GameData = GameData.load_default()
	var ids: Dictionary = {}
	for g: GoalDef in data.goals:
		ids[g.id] = g
	var last_tutorial: StringName = &""
	for g: GoalDef in data.goals:
		check(not g.title.is_empty() and not g.steps.is_empty(), "%s has a title and steps" % g.id)
		for r: StringName in g.requires:
			check(ids.has(r), "%s requires a goal that exists: %s" % [g.id, r])
		if g.tutorial:
			if last_tutorial != &"":
				check_eq(g.requires, [last_tutorial] as Array[StringName], "%s follows the previous tutorial goal" % g.id)
			last_tutorial = g.id
		for s: GoalStepDef in g.steps:
			check(not s.label.is_empty() and s.count > 0.0, "%s step has a label and count" % g.id)
			var machine_ids: bool = s.kind in [GoalStepDef.Kind.PLACE, GoalStepDef.Kind.FIRED, GoalStepDef.Kind.REACH,
				GoalStepDef.Kind.LINK, GoalStepDef.Kind.BAND]
			for k: StringName in s.ids:
				var known: bool = data.substances.has(k)
				if machine_ids:
					known = data.machines.has(k)
				elif s.kind == GoalStepDef.Kind.UPGRADE:
					known = data.upgrades.has(k)
				elif s.kind == GoalStepDef.Kind.TOWN:
					known = data.town_def(k) != null
				check(known, "%s step names a known id: %s" % [g.id, k])
			check(s.anchor == &"" or s.anchor == &"build" or data.machines.has(s.anchor), "%s anchor known: %s" % [g.id, s.anchor])
			for mark: String in s.marks:
				var parts: PackedStringArray = mark.split(":")
				var def: MachineDef = data.machines.get(StringName(parts[0])) as MachineDef
				check(def != null, "%s marks a known machine: %s" % [g.id, mark])
				if def != null and parts.size() > 1:
					check(int(parts[1]) < def.ports.size(), "%s marks a port that exists: %s" % [g.id, mark])


## On-screen tips are a few words, and only show at an anchor; rules go in the hover, at most two
## sentences (repo rule "A screen is not a narrator").
func test_goal_text_stays_short() -> void:
	var data: GameData = GameData.load_default()
	for g: GoalDef in data.goals:
		for s: GoalStepDef in g.steps:
			check(s.tip.length() <= 80, "%s tip is short: %s" % [g.id, s.tip])
			check(s.tip == "" or s.anchor != &"", "%s tip has an anchor to show at" % g.id)
			check(s.tip.count(". ") == 0, "%s tip is one line: %s" % [g.id, s.tip])
			check(s.hint.count(". ") <= 1, "%s hint is at most two sentences: %s" % [g.id, s.hint])
			check(s.label.length() <= 40, "%s label is short: %s" % [g.id, s.label])


## The tutorial must not point at the milestone 1 stand-ins, which the game no longer places.
func test_goals_never_mark_the_stand_in_supplies() -> void:
	var data: GameData = GameData.load_default()
	for g: GoalDef in data.goals:
		for s: GoalStepDef in g.steps:
			for mark: String in s.marks:
				check(not STAND_INS.has(StringName(mark.split(":")[0])), "%s marks a stand-in: %s" % [g.id, mark])
			check(not STAND_INS.has(s.anchor), "%s anchors on a stand-in" % g.id)


## A goal may only ask for a machine that needs an upgrade once an earlier goal (or the same goal,
## in an earlier step) has the player buy that upgrade.
func test_goals_never_ask_for_a_locked_machine_first() -> void:
	var data: GameData = GameData.load_default()
	var bought: Dictionary = {}
	for g: GoalDef in data.goals:
		for s: GoalStepDef in g.steps:
			if s.kind == GoalStepDef.Kind.UPGRADE:
				for k: StringName in s.ids:
					bought[k] = true
				continue
			var named: Array[StringName] = []
			if s.kind in [GoalStepDef.Kind.PLACE, GoalStepDef.Kind.FIRED, GoalStepDef.Kind.REACH,
					GoalStepDef.Kind.LINK, GoalStepDef.Kind.BAND]:
				named.append_array(s.ids)
			for mark: String in s.marks:
				named.append(StringName(mark.split(":")[0]))
			for k: StringName in named:
				var def: MachineDef = data.machines.get(k) as MachineDef
				if def != null and def.requires_upgrade != &"":
					check(bought.has(def.requires_upgrade), "%s asks for %s before %s is bought" % [g.id, k, def.requires_upgrade])
	check(bought.has(&"high_ceiling"), "the tutorial buys the high ceiling")


func test_markers_follow_the_next_step() -> void:
	var sim: VesselSim = _bare_goal_sim()
	check_eq(sim.goals.guide_points(sim).size(), 6, "the first step marks the 6 beds")
	_pick(sim, 4)
	sim.tick()
	check(sim.goals.guide_points(sim).is_empty(), "the build step marks nothing")
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(10, 0, 5), 0)
	sim.tick()
	var points: Array[Dictionary] = sim.goals.guide_points(sim)
	check_eq(points.size(), 1, "grind step marks the mortar")
	var top: Vector3 = VesselSim.machine_origin(mortar.def, mortar.cell, mortar.rot) + Vector3.UP
	check(points.any(func(p: Dictionary) -> bool: return (p["pos"] as Vector3).is_equal_approx(top)), "a marker on top of the mortar")


func test_port_markers_sit_on_the_port() -> void:
	var sim: VesselSim = _bare_goal_sim()
	_finish(sim, [&"t1_mortar", &"t2_fire", &"t3_ash"] as Array[StringName])
	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 0)
	var well: MachineState = find(sim, &"well")
	sim.turn(well, 9.0)
	sim.tick()
	var points: Array[Dictionary] = sim.goals.guide_points(sim)
	check_eq(points.size(), 2, "pipe step marks two ports")
	if points.size() == 2:
		check((points[0]["pos"] as Vector3).is_equal_approx(sim.port_world(well, 0)), "well spout marked")
		check((points[1]["pos"] as Vector3).is_equal_approx(sim.port_world(dis, 1)), "dissolver pipe in marked")
		check((points[1]["dir"] as Vector3).is_equal_approx(sim.port_dir(dis, 1)), "ring faces the port's way")


## Plays the whole tutorial headless in the starting workshop, on the probe's layout.
func test_the_tutorial_can_be_finished() -> void:
	var sim: VesselSim = _bare_goal_sim()
	var hatch: MachineState = sim.delivery_hatch()
	var well: MachineState = find(sim, &"well")
	_pick(sim, 4)
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(12, 0, 2), 0)
	_grind(sim, mortar, 2)
	var parts: Array[MachineState] = calcinator_on_firebox(sim, 10, 5)
	var fb: MachineState = parts[0]
	var calc: MachineState = parts[1]
	fb.fuel = &"wood"
	fb.fuel_count = 10
	sim.set_damper(fb, 80)
	calc.inputs[&"herb"] = 4
	sim.run_seconds(120.0)
	check(sim.goals.done.has(&"t2_fire"), "fire done")
	check(sim.take_output(calc, 0), "ash taken")
	sim.tick()
	check(sim.goals.done.has(&"t3_ash"), "ash done")
	sim.hands.take(0, sim.hands.counts[0])

	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 0)
	sim.turn(well, 9.0)
	link(sim, &"glass_pipe", well, 0, dis, 1)
	hatch.selected = &"rock_salt"
	check(sim.interact(hatch, 0), "rock salt from the delivery hatch")
	check(sim.interact(dis, 0), "into the dissolver")
	sim.run_seconds(10.0)
	check(sim.goals.done.has(&"t4_pipe"), "pipe done")

	check(sim.order({&"rock_salt": 5}), "ordered")
	link(sim, &"wooden_belt", hatch, 0, dis, 0)
	var brine: MachineState = sim.place(&"tank", Vector3i(9, 0, 5), 3)
	link(sim, &"glass_pipe", dis, 2, brine, 0)
	sim.turn(well, 3.0 * 12)
	sim.run_seconds(60.0)
	check(sim.goals.done.has(&"t5_belt"), "belt done: made %d brine" % int(sim.stats.get("made:brine", 0)))

	check(sim.buy_upgrade(&"high_ceiling"), "ceiling bought")
	sim.tick()
	check(sim.goals.done.has(&"t6_ceiling"), "ceiling done")
	var fb2: MachineState = sim.place(&"firebox_2x3", Vector3i(1, 0, 7), 2)
	var al: MachineState = sim.place(&"alembic", Vector3i(1, 1, 7), 2)
	var cool: MachineState = sim.place(&"tank", Vector3i(5, 0, 10), 3)
	cool.tank.add(&"water", 20.0)
	link(sim, &"glass_pipe", brine, 1, al, 0)
	link(sim, &"glass_pipe", cool, 0, al, 3)
	link(sim, &"glass_pipe", al, 4, cool, 1)
	fb2.fuel = &"wood"
	fb2.fuel_count = 10
	sim.set_damper(fb2, 15)
	sim.run_seconds(120.0)
	check(sim.goals.done.has(&"t7_salt"), "salt done: al %.0f C state %d in %s" % [al.temp, al.state, str(al.inputs)])

	check(sim.take_output(al, 0), "salt taken: %s" % str(al.outputs))
	check(sim.interact(find(sim, &"turning_hatch"), 0), "sold")
	sim.tick()
	check(sim.goals.done.has(&"t8_market"), "market done: sold %d salt" % int(sim.stats.get("sold:salt", 0)))
	check(not sim.goals.tutorial_left(), "tutorial finished")
	check(_open_ids(sim).has(&"g6_must"), "later goals open: %s" % str(_open_ids(sim)))
