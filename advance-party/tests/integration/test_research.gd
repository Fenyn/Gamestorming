extends "res://tests/support/test_case.gd"
## Golden scenarios for core/research.gd (wave 2, builder D). Fixture: lab 3 s (60 ticks) a cycle,
## holds 50 of each pack; Automation costs 10 survey packs and unlocks the assembler; Power storage
## needs Automation; Air sampling unlocks the atmosphere pack recipe. A lab cycle eats one of each
## pack the tech still needs, at the end of the cycle.

const Fx = preload("res://tests/support/fixtures.gd")
const OPTS: Dictionary = {"free_build": true, "free_power": true}


func _lab(sim: Sim, packs: Dictionary) -> int:
	var lab: int = Fx.place(sim, &"lab", Vector2i(30, 0))
	for p: Variant in packs:
		sim.backpack.add(StringName(p), int(packs[p]))
		sim.apply(Cmd.put(lab, StringName(p), int(packs[p])))
	return lab


func test_the_start_unlocks_come_from_techs_json() -> void:
	if needs([Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	eq([sim.is_machine_unlocked(&"lab"), sim.is_machine_unlocked(&"assembler"), sim.is_recipe_unlocked(&"gear"), sim.is_recipe_unlocked(&"atmosphere_pack")],
		[true, false, true, false], "lab and gear at the start; assembler and atmosphere packs later")
	eq([sim.check_place(&"assembler", Vector2i(40, 0), 0), sim.apply(Cmd.craft(&"atmosphere_pack", 1))["error"]], [Cmd.LOCKED, Cmd.LOCKED], "locked machines and recipes are refused")


func test_a_lab_eats_a_pack_every_3_seconds_and_unlocks_the_assembler() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	var lab: int = _lab(sim, {"survey_pack": 12})
	eq(sim.apply(Cmd.research(&"automation"))["ok"], true, "automation can be chosen")
	Fx.steps(sim, 59)
	eq(sim.research.paid(&"automation"), {}, "nothing paid at tick 59")
	sim.step()
	eq([sim.research.paid(&"automation"), sim.machines.input_inventory(lab).count(&"survey_pack")], [{&"survey_pack": 1}, 11], "one pack paid and eaten on tick 60")
	Fx.steps(sim, 539)
	eq([sim.research.is_done(&"automation"), sim.is_machine_unlocked(&"assembler")], [false, false], "9 of 10 by tick 599")
	sim.drain_events()
	sim.step()
	eq([sim.research.is_done(&"automation"), sim.is_machine_unlocked(&"assembler"), sim.research.current()], [true, true, &""], "done on tick 600; the assembler unlocks and no tech is chosen")
	eq(Fx.of_type(sim.drain_events(), Events.RESEARCH_DONE).size(), 1, "one research_done event")
	Fx.steps(sim, 120)
	eq(sim.machines.input_inventory(lab).count(&"survey_pack"), 2, "with nothing chosen the last 2 packs stay")


func test_a_lab_stops_eating_a_pack_the_tech_no_longer_needs() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"air_sampling": {"cost": {"survey_pack": 3, "atmosphere_pack": 2}, "needs": []}}}})
	var lab: int = _lab(sim, {"survey_pack": 20, "atmosphere_pack": 5})
	sim.apply(Cmd.research(&"air_sampling"))
	Fx.steps(sim, 180)
	var inv: Inventory = sim.machines.input_inventory(lab)
	eq([sim.research.is_done(&"air_sampling"), inv.count(&"survey_pack"), inv.count(&"atmosphere_pack")], [true, 17, 3],
		"cycles at 60 and 120 eat one of each; the cycle at 180 eats a survey pack only")


func test_a_lab_waits_while_a_needed_pack_is_missing() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"air_sampling": {"cost": {"survey_pack": 3, "atmosphere_pack": 2}, "needs": []}}}})
	var lab: int = _lab(sim, {"survey_pack": 20})
	sim.apply(Cmd.research(&"air_sampling"))
	Fx.steps(sim, 100)
	eq([sim.research.paid(&"air_sampling"), sim.research.lab_progress(lab)], [{}, 0.0], "no atmosphere pack: no progress")


func test_choosing_is_refused_for_locked_done_and_cut_techs() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"hydrology": {"in_build": false}}}})
	eq([sim.apply(Cmd.research(&"power_storage"))["error"], sim.apply(Cmd.research(&"hydrology"))["error"]], [Cmd.NEEDS_PREREQ, Cmd.NOT_IN_BUILD],
		"power storage needs automation; hydrology is cut from this build")
	_lab(sim, {"survey_pack": 10})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 600)
	eq([sim.apply(Cmd.research(&"automation"))["error"], sim.apply(Cmd.research(&"power_storage"))["ok"]], [Cmd.ALREADY_DONE, true], "automation is done; power storage opens")


func test_switching_tech_keeps_what_was_paid() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	_lab(sim, {"survey_pack": 50})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 120)
	sim.apply(Cmd.research(&"logistics"))
	Fx.steps(sim, 60)
	eq([sim.research.paid(&"automation"), sim.research.paid(&"logistics")], [{&"survey_pack": 2}, {&"survey_pack": 1}], "2 stay paid toward automation")
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 480)
	eq(sim.research.is_done(&"automation"), true, "8 more cycles finish it")


func test_two_labs_research_twice_as_fast() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	_lab(sim, {"survey_pack": 20})
	var second: int = Fx.place(sim, &"lab", Vector2i(35, 0))
	sim.backpack.add(&"survey_pack", 20)
	sim.apply(Cmd.put(second, &"survey_pack", 20))
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 299)
	eq(sim.research.is_done(&"automation"), false, "two labs pay 2 packs every 60 ticks: 8 of 10 at tick 299")
	sim.step()
	eq([sim.research.is_done(&"automation"), sim.research.paid(&"automation")], [true, {&"survey_pack": 10}], "5 cycles of 2 labs: done on tick 300")


func test_a_second_lab_does_not_pay_past_the_cost() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"automation": {"cost": {"survey_pack": 3}}}}})
	_lab(sim, {"survey_pack": 10})
	var second: int = Fx.place(sim, &"lab", Vector2i(35, 0))
	sim.backpack.add(&"survey_pack", 10)
	sim.apply(Cmd.put(second, &"survey_pack", 10))
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 120)
	eq([sim.research.paid(&"automation"), sim.machines.input_inventory(second).count(&"survey_pack")], [{&"survey_pack": 3}, 9],
		"tick 60 pays 2; on tick 120 the first lab pays the 3rd and the second lab keeps its pack")


func test_a_lab_keeps_its_progress_while_packs_are_missing() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	var lab: int = _lab(sim, {"survey_pack": 5})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 30)
	sim.apply(Cmd.take(lab, &"survey_pack", 5))
	Fx.steps(sim, 100)
	eq(sim.research.lab_progress(lab), 0.5, "30 of 60 ticks stay while the lab is empty")
	sim.apply(Cmd.put(lab, &"survey_pack", 5))
	Fx.steps(sim, 29)
	eq(sim.research.paid(&"automation"), {}, "29 more ticks: 59 of 60")
	sim.step()
	eq(sim.research.paid(&"automation"), {&"survey_pack": 1}, "the 60th tick of progress pays the pack")


func test_choosing_none_or_the_same_tech_again() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	var lab: int = _lab(sim, {"survey_pack": 5})
	sim.drain_events()
	sim.apply(Cmd.research(&"automation"))
	sim.apply(Cmd.research(&"automation"))
	eq(Fx.of_type(sim.drain_events(), Events.RESEARCH_STARTED).map(func(e: Dictionary) -> String: return str(e["tech"])), ["automation"], "one research_started event for two identical choices")
	Fx.steps(sim, 30)
	sim.apply(Cmd.research(&"automation"))
	eq(sim.research.lab_progress(lab), 0.5, "choosing the same tech keeps lab progress")
	sim.apply(Cmd.research(&""))
	eq([sim.research.current(), sim.research.lab_progress(lab), Fx.of_type(sim.drain_events(), Events.RESEARCH_STARTED)], [&"", 0.0, []],
		"choosing none resets progress and raises no research_started")
	Fx.steps(sim, 100)
	eq(sim.research.paid(&"automation"), {}, "with no tech chosen the lab pays nothing")


func test_a_refused_choice_changes_nothing() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"hydrology": {"in_build": false}}}})
	var lab: int = _lab(sim, {"survey_pack": 5})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 30)
	sim.drain_events()
	eq([sim.apply(Cmd.research(&"power_storage"))["error"], sim.apply(Cmd.research(&"hydrology"))["error"]], [Cmd.NEEDS_PREREQ, Cmd.NOT_IN_BUILD], "both refused")
	eq([sim.research.current(), sim.research.lab_progress(lab), sim.drain_events()], [&"automation", 0.5, []], "the chosen tech, lab progress and the event list are untouched")


func test_a_finished_tech_unlocks_its_machines_and_recipes_with_the_event() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"air_sampling": {"cost": {"survey_pack": 1}, "needs": []}}}})
	_lab(sim, {"survey_pack": 1})
	sim.apply(Cmd.research(&"air_sampling"))
	Fx.steps(sim, 59)
	eq([sim.is_machine_unlocked(&"air_sampler"), sim.is_recipe_unlocked(&"atmosphere_pack")], [false, false], "still locked on tick 59")
	sim.drain_events()
	sim.step()
	var done: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.RESEARCH_DONE)
	eq([sim.is_machine_unlocked(&"air_sampler"), sim.is_recipe_unlocked(&"atmosphere_pack")], [true, true], "unlocked on tick 60")
	eq([done.size(), str(done[0]["tech"]), done[0]["machines"].map(func(m: StringName) -> String: return str(m)), done[0]["recipes"].map(func(r: StringName) -> String: return str(r)), done[0]["tick"]],
		[1, "air_sampling", ["air_sampler"], ["atmosphere_pack"], 60], "the event names the tech and what it unlocked")


func test_the_research_view_lists_every_tech_in_file_order() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"hydrology": {"in_build": false}}}})
	_lab(sim, {"survey_pack": 10})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 120)
	var v: Dictionary = sim.research_view()
	var rows: Array = v["techs"]
	var states: Dictionary = {}
	for r: Dictionary in rows:
		states[str(r["id"])] = str(r["state"])
	eq([v["current"], rows.size(), str(rows[0]["id"]), states["automation"], states["logistics"], states["sorting"], states["power_storage"], states["hydrology"]],
		[&"automation", 12, "automation", "current", "open", "locked", "locked", "not_in_build"], "12 techs, automation first; automation is current, logistics open, sorting needs logistics, hydrology is cut")
	eq([rows[0]["cost"], rows[0]["paid"], rows[0]["needs"], str(rows[3]["id"]), rows[3]["needs"]], [{&"survey_pack": 10}, {&"survey_pack": 2}, [], "power_storage", [&"automation"]],
		"automation costs 10 and has 2 paid; power storage is the fourth row and needs automation")
	Fx.steps(sim, 480)
	var after: Array = sim.research_view()["techs"]
	states = {}
	for r: Dictionary in after:
		states[str(r["id"])] = str(r["state"])
	eq([sim.research_view()["current"], states["automation"], states["power_storage"], states["air_sampling"]], [&"", "done", "open", "open"], "done: nothing current, the techs that needed it open")


func test_research_state_survives_save_and_load() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	var lab: int = _lab(sim, {"survey_pack": 10})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 330)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.research.current(), back.research.paid(&"automation"), back.research.lab_progress(lab)], [sim.research.current(), sim.research.paid(&"automation"), sim.research.lab_progress(lab)],
		"the chosen tech, packs paid and the half cycle come back")
	Fx.steps(back, 270)
	eq(back.is_machine_unlocked(&"assembler"), true, "and it finishes on tick 600 as before")


# --- Added in the review fix pass (orchestrator brief C, F). ---

const FLAT: Dictionary = {"machines": {"solar_panel": {"source": "constant"}}}


func _lab_at(sim: Sim, at: Vector2i, packs: Dictionary) -> int:
	var lab: int = Fx.place(sim, &"lab", at)
	for p: Variant in packs:
		sim.backpack.add(StringName(p), int(packs[p]))
		sim.apply(Cmd.put(lab, StringName(p), int(packs[p])))
	return lab


## Bug caught: a round ends only when progress reaches the cycle length exactly, so 88 steps of
## 15/22 sum a hair short of 60 and the round ends on tick 89 (review finding C).
func test_a_lab_at_15_of_22_kw_finishes_a_round_in_88_ticks() -> void:
	if needs([Machine, Research, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true})
	Fx.place(sim, &"power_pole", Vector2i(0, 3))
	var lab: int = _lab_at(sim, Vector2i(5, 1), {"survey_pack": 5})
	Fx.place(sim, &"regolith_oven", Vector2i(-6, 3))
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 87)
	near(sim.satisfaction(lab), 15.0 / 22.0, 1e-12, "the lander's 15 kW for the lab's 10 and the idle oven's 12")
	eq(sim.research.paid(&"automation"), {}, "87 x 15/22 is 59.3 of 60")
	sim.step()
	eq(sim.research.paid(&"automation"), {&"survey_pack": 1}, "88 x 15/22 is 60: the pack is paid on tick 88")


## Bug caught: the lab's round ignores satisfaction and runs at full speed on a weak network.
func test_a_lab_at_half_power_takes_twice_as_long() -> void:
	if needs([Machine, Research, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true}, FLAT)
	Fx.place(sim, &"solar_panel", Vector2i(30, 0))
	Fx.place(sim, &"power_pole", Vector2i(33, 0))
	var lab: int = _lab_at(sim, Vector2i(35, 0), {"survey_pack": 5})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 119)
	eq([sim.satisfaction(lab), sim.research.paid(&"automation")], [0.5, {}], "a 5 kW panel for a 10 kW lab: 59.5 of 60 by tick 119")
	sim.step()
	eq(sim.research.paid(&"automation"), {&"survey_pack": 1}, "paid on tick 120")


func test_a_lab_with_no_power_never_moves() -> void:
	if needs([Machine, Research, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true})
	Fx.place(sim, &"power_pole", Vector2i(33, 0))
	var lab: int = _lab_at(sim, Vector2i(35, 0), {"survey_pack": 5})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 200)
	eq([sim.satisfaction(lab), sim.research.paid(&"automation"), sim.research.lab_progress(lab), sim.machine_view(lab)["working"]], [0.0, {}, 0.0, false],
		"a pole with no generator gives 0: no progress in 200 ticks, and the lab is not working")


## Bug caught: machine_view(lab).working comes from Machine.tick, which skips labs, so a lab that
## researches always shows idle, and a loaded game shows it idle until its first step.
func test_a_lab_shows_working_on_the_ticks_its_round_advances() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS)
	var lab: int = _lab(sim, {"survey_pack": 2})
	sim.step()
	eq(sim.machine_view(lab)["working"], false, "tick 1: no tech chosen")
	sim.apply(Cmd.research(&"automation"))
	sim.step()
	eq(sim.machine_view(lab)["working"], true, "tick 2: the round advanced")
	var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	eq(back.machine_view(lab)["working"], true, "a loaded game shows it before its first step")
	Fx.steps(sim, 119)
	eq([sim.research.paid(&"automation"), sim.machine_view(lab)["working"]], [{&"survey_pack": 2}, true], "tick 121 pays the second pack")
	sim.step()
	eq(sim.machine_view(lab)["working"], false, "tick 122: no packs left, the lab stands")


func test_done_techs_and_paid_packs_for_other_techs_survive_save_and_load() -> void:
	if needs([Machine, Research]):
		return
	var sim: Sim = Fx.sim(OPTS, {"techs": {"techs": {"automation": {"cost": {"survey_pack": 1}}}}})
	_lab(sim, {"survey_pack": 10})
	sim.apply(Cmd.research(&"automation"))
	Fx.steps(sim, 60)
	sim.apply(Cmd.research(&"logistics"))
	Fx.steps(sim, 120)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.research.is_done(&"automation"), back.is_machine_unlocked(&"assembler"), back.research.paid(&"logistics"), back.research.current()],
		[true, true, {&"survey_pack": 2}, &"logistics"], "automation stays done and unlocked; 2 logistics packs stay paid; logistics stays chosen")
	eq(back.apply(Cmd.research(&"automation"))["error"], Cmd.ALREADY_DONE, "a loaded done tech cannot be chosen again")
