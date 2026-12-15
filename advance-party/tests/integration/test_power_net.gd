extends "res://tests/support/test_case.gd"
## Golden scenarios for core/power_net.gd (wave 1, engineer C). Fixture: lander 15 kW always,
## solar 5 kW in full sun, wind 3 kW per kPa up to 18 kW, battery 3,000 kJ at 10 kW, pole supply
## radius 6 and link radius 12. Smelter draws 6 kW, air sampler 4 kW; the fixture's
## idle_power_share is 1, so idle or working draws the same unless a test sets it. A kW for one
## tick is 0.05 kJ. Noon is 240 s into the day (clock tick 4800); light ends at tick 9600.

const Fx = preload("res://tests/support/fixtures.gd")
const BUILD: Dictionary = {"free_build": true, "all_unlocked": true}
const CALM: Dictionary = {"planet": {"start": {"dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}}
const POLE: Vector2i = Vector2i(40, 40)


func _sim(start: Dictionary = {}) -> Sim:
	return Fx.sim(BUILD, Fx.merge(CALM, {"planet": {"start": start}}))


## Five smelters round a pole at (3, 0) next to the lander: 30 kW wanted, 15 kW made.
func _short() -> Dictionary:
	var sim: Sim = _sim()
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var ids: Array[int] = []
	for at: Vector2i in [Vector2i(4, 1), Vector2i(6, 1), Vector2i(4, -2), Vector2i(6, -2), Vector2i(8, -1)]:
		ids.append(Fx.place(sim, &"smelter", at))
	return {"sim": sim, "smelters": ids}


func test_a_shortfall_runs_every_consumer_at_the_same_fraction() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var f: Dictionary = _short()
	var sim: Sim = f["sim"]
	sim.step()
	var ids: Array[int] = f["smelters"]
	eq(ids.map(func(id: int) -> float: return sim.satisfaction(id)), [0.5, 0.5, 0.5, 0.5, 0.5], "15 kW over 30 kW: every smelter at 0.5, idle or not")
	var row: Dictionary = sim.power_networks()[0]
	eq([row["supply_kw"], row["demand_kw"], row["satisfaction"]], [15.0, 30.0, 0.5], "the network row agrees")
	Fx.place(sim, &"smelter", Vector2i(4, 3))
	sim.step()
	near(sim.satisfaction(ids[0]), 15.0 / 36.0, 1e-12, "a sixth smelter makes it 15 over 36")


func test_half_power_doubles_a_cycle() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var f: Dictionary = _short()
	var sim: Sim = f["sim"]
	var sm: int = f["smelters"][0]
	sim.backpack.add(&"iron_ore", 1)
	sim.apply(Cmd.put(sm, &"iron_ore", 1))
	Fx.steps(sim, 119)
	eq(sim.machines.output_inventory(sm).count(&"iron_plate"), 0, "no plate at tick 119")
	sim.step()
	eq(sim.machines.output_inventory(sm).count(&"iron_plate"), 1, "a 60-tick smelt at 0.5 ends on tick 120")


func test_a_machine_out_of_pole_reach_gets_nothing() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _sim()
	Fx.place(sim, &"power_pole", Vector2i(30, -20))
	Fx.place(sim, &"solar_panel", Vector2i(28, -22))
	var near_one: int = Fx.place(sim, &"smelter", Vector2i(36, -20))
	var far_one: int = Fx.place(sim, &"smelter", Vector2i(37, -23))
	sim.step()
	eq([sim.power.network_of(near_one) != 0, sim.power.network_of(far_one), sim.satisfaction(far_one)], [true, 0, 0.0],
		"cell (36, -20) is 6 from the pole and joins; (37, -23) is past 6 and gets 0")


func test_poles_link_within_12() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _sim()
	var a: int = Fx.place(sim, &"power_pole", Vector2i(30, -20))
	var b: int = Fx.place(sim, &"power_pole", Vector2i(42, -20))
	var c: int = Fx.place(sim, &"power_pole", Vector2i(54, -20))
	var d: int = Fx.place(sim, &"power_pole", Vector2i(22, -29))
	var e: int = Fx.place(sim, &"power_pole", Vector2i(67, -20))
	sim.step()
	eq([sim.power.network_of(b), sim.power.network_of(c), sim.power.network_of(d), sim.power.network_of(e)], [a, a, d, e],
		"12 apart links into pole a's network; d is (8, 9) from a, 12.04, and e is 13 from c")
	sim.apply(Cmd.remove(b))
	sim.step()
	eq([sim.power.network_of(a), sim.power.network_of(c)], [a, c], "removing the middle pole splits the line")


func test_a_battery_carries_a_sampler_through_the_night() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 240})
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	Fx.place(sim, &"solar_panel", Vector2i(41, 42))
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	var smp: int = Fx.place(sim, &"air_sampler", Vector2i(38, 42))
	Fx.steps(sim, 4800)
	var at_dusk: float = sim.power.stored_kj(bat)
	var lowest: float = 1.0
	for _i: int in range(4799):
		sim.step()
		lowest = minf(lowest, sim.satisfaction(smp))
	eq(lowest, 1.0, "the sampler never drops below full power at night")
	near(sim.power.stored_kj(bat) - at_dusk, -959.8, 1e-6, "4 kW for 4,799 ticks of night is 959.8 kJ")


func test_without_a_battery_the_night_stops_everything() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 480})
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	var smp: int = Fx.place(sim, &"air_sampler", Vector2i(38, 42))
	sim.step()
	eq(sim.satisfaction(smp), 0.0, "no sun and no store: 0")


func test_a_battery_charges_and_discharges_at_most_10_kw() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 240})
	Fx.place(sim, &"power_pole", POLE)
	for at: Vector2i in [Vector2i(41, 40), Vector2i(41, 42), Vector2i(43, 40), Vector2i(43, 42)]:
		Fx.place(sim, &"solar_panel", at)
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	var smp: Array[int] = []
	for at: Vector2i in [Vector2i(38, 42), Vector2i(36, 40), Vector2i(36, 42)]:
		smp.append(Fx.place(sim, &"air_sampler", at))
	Fx.steps(sim, 100)
	near(sim.power.stored_kj(bat), 40.0, 1e-9, "20 kW made, 12 kW used: 8 kW stored, 0.4 kJ a tick for 100 ticks")
	Fx.steps(sim, 4900)
	near(sim.satisfaction(smp[0]), 10.0 / 12.0, 1e-12, "at night 12 kW wanted and the battery gives 10")


func test_a_battery_never_takes_more_than_its_rate() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 240})
	Fx.place(sim, &"power_pole", POLE)
	for at: Vector2i in [Vector2i(41, 40), Vector2i(41, 42), Vector2i(43, 40), Vector2i(43, 42)]:
		Fx.place(sim, &"solar_panel", at)
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	Fx.place(sim, &"air_sampler", Vector2i(38, 42))
	Fx.steps(sim, 100)
	near(sim.power.stored_kj(bat), 50.0, 1e-9, "16 kW spare but the battery takes 10 kW: 0.5 kJ a tick")


func test_wind_follows_pressure_day_and_night() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var rows: Array = [[0.6, 240, 1.8], [2.0, 240, 6.0], [6.3, 240, 18.0], [0.6, 600, 1.8]]
	var wrong: Array[String] = []
	for r: Array in rows:
		var sim: Sim = _sim({"pressure_kpa": r[0], "day_seconds": r[1]})
		Fx.place(sim, &"power_pole", POLE)
		var wt: int = Fx.place(sim, &"wind_turbine", Vector2i(41, 40))
		sim.step()
		if absf(sim.power.supply_kw(wt) - float(r[2])) > 1e-9:
			wrong.append("%s kPa at %s s gave %s kW, want %s" % [r[0], r[1], sim.power.supply_kw(wt), r[2]])
	eq(wrong, [], "3 kW a kPa, 18 kW at most, the same at midnight")


func test_clouds_cut_solar_from_the_next_tick() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"forcing_k": 30, "day_seconds": 240})
	Fx.place(sim, &"power_pole", POLE)
	var sp: int = Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	sim.step()
	eq([sim.planet.has_stage(&"clouds"), sim.power.supply_kw(sp)], [true, 5.0], "Clouds fire on tick 1, after power was solved")
	sim.step()
	near(sim.power.supply_kw(sp), 4.0, 1e-12, "from tick 2 a panel gives 5 kW x 0.8")


func test_battery_charge_survives_save_and_load() -> void:
	if needs([WorldGrid, PowerNet, Planet]):
		return
	var sim: Sim = _sim({"day_seconds": 240})
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	Fx.steps(sim, 50)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq(back.power.stored_kj(bat), sim.power.stored_kj(bat), "the charge comes back exactly")
	Fx.steps(sim, 50)
	Fx.steps(back, 50)
	eq(back.power.stored_kj(bat), sim.power.stored_kj(bat), "and grows the same")


# --- Added by the power owner. Panels run as constant 5 kW sources so these do not wait on Planet. ---

const FLAT: Dictionary = {"machines": {"solar_panel": {"source": "constant"}}}


func _flat(extra: Dictionary = {}) -> Sim:
	return Fx.sim(BUILD, Fx.merge(Fx.merge(CALM, FLAT), extra))


func test_an_entity_in_reach_of_two_poles_joins_the_lower_id_not_the_nearer() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat({"machines": {"power_pole": {"link_radius": 1}}})
	var a: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var b: int = Fx.place(sim, &"power_pole", Vector2i(46, 40))
	var s: int = Fx.place(sim, &"smelter", Vector2i(44, 40))
	eq([sim.power.network_of(a), sim.power.network_of(b), sim.power.network_of(s)], [a, b, a],
		"poles 6 apart do not link at link radius 1; cells (44,40),(45,40) are 4 from a and 1 from b, both within 6, and a has the lower id")


func test_placing_a_pole_between_two_networks_merges_them_under_the_lowest_pole_id() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	var far: int = Fx.place(sim, &"power_pole", Vector2i(53, 40))
	var near_pole: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var s: int = Fx.place(sim, &"smelter", Vector2i(38, 40))
	eq([sim.power.network_of(far), sim.power.network_of(near_pole), sim.power.network_of(s)], [far, near_pole, near_pole],
		"poles 13 apart: two networks, the smelter on the second")
	var bridge: int = Fx.place(sim, &"power_pole", Vector2i(46, 40))
	eq([sim.power.network_of(near_pole), sim.power.network_of(s), sim.power.network_of(bridge)], [far, far, far],
		"a pole 7 from one and 6 from the other joins both; the network takes the lowest pole id, the first placed")
	var rows: Array[Dictionary] = sim.power_networks()
	eq([rows.size(), rows[0]["id"], rows[0]["poles"]], [1, far, [far, near_pole, bridge]], "one row listing all three poles ascending")
	sim.apply(Cmd.remove(bridge))
	eq([sim.power.network_of(far), sim.power.network_of(s)], [far, near_pole], "removing the bridge splits them again")


func test_removing_a_pole_moves_its_entities_to_another_pole_that_reaches_them() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	var a: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var b: int = Fx.place(sim, &"power_pole", Vector2i(46, 40))
	Fx.place(sim, &"solar_panel", Vector2i(47, 42))
	var s: int = Fx.place(sim, &"smelter", Vector2i(43, 40))
	eq(sim.power.network_of(s), a, "reached by a and b, which link: network a")
	sim.apply(Cmd.remove(a))
	sim.step()
	near(sim.satisfaction(s), 5.0 / 6.0, 1e-12, "b still reaches the smelter and the panel: 5 kW over 6 kW")
	eq(sim.power.network_of(s), b, "the smelter is on b now")


func test_two_networks_keep_their_own_supply_demand_and_battery_figures() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", Vector2i(40, 40))
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	var s1: int = Fx.place(sim, &"smelter", Vector2i(38, 40))
	Fx.place(sim, &"power_pole", Vector2i(60, 40))
	var p2: int = Fx.place(sim, &"solar_panel", Vector2i(61, 40))
	var p3: int = Fx.place(sim, &"solar_panel", Vector2i(61, 42))
	var bat: int = Fx.place(sim, &"battery", Vector2i(58, 42))
	var s2: int = Fx.place(sim, &"smelter", Vector2i(58, 40))
	sim.step()
	near(sim.satisfaction(s1), 5.0 / 6.0, 1e-12, "5 kW for a 6 kW smelter")
	eq(sim.satisfaction(s2), 1.0, "10 kW for a 6 kW smelter, capped at 1")
	var rows: Array[Dictionary] = sim.power_networks()
	var second: Dictionary = rows[1]
	eq([rows.size(), rows[0]["supply_kw"], rows[0]["demand_kw"], rows[0]["stored_kj"]], [2, 5.0, 6.0, 0.0], "first row")
	eq([second["supply_kw"], second["demand_kw"], second["satisfaction"], second["capacity_kj"], second["members"]],
		[10.0, 6.0, 1.0, 3000.0, [p2, p3, bat, s2]], "second row: generation before the battery, members ascending")
	near(second["stored_kj"], 0.2, 1e-12, "4 kW spare for one tick is 0.2 kJ")
	near(sim.power.supply_kw(bat), -4.0, 1e-12, "a charging battery reports negative supply")


func test_a_battery_stops_at_capacity_and_at_empty() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat({"machines": {"battery": {"capacity_kj": 1}}})
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	Fx.steps(sim, 3)
	near(sim.power.stored_kj(bat), 0.75, 1e-12, "5 kW is 0.25 kJ a tick: 0.75 after 3 ticks")
	sim.step()
	near(sim.power.stored_kj(bat), 1.0, 1e-12, "full on tick 4")
	sim.step()
	near(sim.power.stored_kj(bat), 1.0, 1e-12, "tick 5: a full battery takes nothing more")
	eq(sim.power.supply_kw(bat), 0.0, "and reports no flow")
	Fx.place(sim, &"smelter", Vector2i(38, 42))
	Fx.place(sim, &"smelter", Vector2i(36, 40))
	var s: int = sim.entities()[-1]["id"]
	sim.step()
	near(sim.power.stored_kj(bat), 0.65, 1e-12, "12 kW wanted, 5 made: 7 kW out, 0.35 kJ")
	eq(sim.satisfaction(s), 1.0, "5 + 7 covers 12")
	sim.step()
	sim.step()
	near(sim.power.stored_kj(bat), 0.0, 1e-9, "tick 8 asks 7 kW but only 0.30 kJ is left: 6 kW, empty")
	near(sim.satisfaction(s), 11.0 / 12.0, 1e-9, "5 + 6 over 12")
	sim.step()
	eq([sim.power.stored_kj(bat), sim.power.supply_kw(bat)], [0.0, 0.0], "an empty battery stays at 0 and gives 0")
	near(sim.satisfaction(s), 5.0 / 12.0, 1e-12, "generation alone: 5 over 12")


func test_batteries_charge_and_discharge_in_ascending_id() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", POLE)
	var b1: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	var b2: int = Fx.place(sim, &"battery", Vector2i(36, 40))
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	sim.step()
	eq([sim.power.stored_kj(b1), sim.power.stored_kj(b2)], [0.25, 0.0], "5 kW spare: the lower id takes it all (0.25 kJ)")
	Fx.place(sim, &"solar_panel", Vector2i(41, 42))
	Fx.place(sim, &"solar_panel", Vector2i(43, 40))
	sim.step()
	eq([sim.power.stored_kj(b1), sim.power.stored_kj(b2)], [0.75, 0.25], "15 kW spare: b1 takes its 10, b2 the other 5")
	for at: Vector2i in [Vector2i(38, 42), Vector2i(36, 42), Vector2i(34, 40), Vector2i(34, 42)]:
		Fx.place(sim, &"smelter", at)
	sim.step()
	near(sim.power.stored_kj(b1), 0.3, 1e-12, "24 kW wanted, 15 made: b1 gives the 9 kW (0.45 kJ)")
	near(sim.power.stored_kj(b2), 0.25, 1e-12, "and b2 is not touched")


func test_satisfaction_and_charge_come_back_straight_after_a_load() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"solar_panel", Vector2i(41, 40))
	Fx.place(sim, &"solar_panel", Vector2i(41, 42))
	var bat: int = Fx.place(sim, &"battery", Vector2i(38, 40))
	var s: int = Fx.place(sim, &"smelter", Vector2i(38, 42))
	Fx.steps(sim, 7)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.satisfaction(s), back.power.stored_kj(bat), back.power.network_of(s)],
		[1.0, sim.power.stored_kj(bat), sim.power.network_of(s)], "same satisfaction, same charge and same network before any step")
	near(back.power.stored_kj(bat), 7.0 * 4.0 / 20.0, 1e-9, "4 kW spare for 7 ticks is 1.4 kJ")


# --- Added in the review fix pass (orchestrator brief A). ---

const SEEDS: Array[int] = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181, 6765, 10946]


## Bug caught: a pole only claims machines that have no pole yet, so a pole blueprint finished
## after a higher-id pole leaves the lab on the higher one, and a loaded save, which builds in id
## order, puts it on the lower one (review finding A).
func test_a_pole_blueprint_finished_late_takes_the_machines_it_reaches() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = Fx.sim()
	var lander: int = sim.lander_id()
	sim.apply(Cmd.take(lander, &"iron_plate", 1))
	var late: int = Fx.place(sim, &"power_pole", Vector2i(13, 3))
	sim.apply(Cmd.take(lander, &"power_pole", 1))
	var kit: int = Fx.place(sim, &"power_pole", Vector2i(0, 3))
	sim.apply(Cmd.take(lander, &"lab", 1))
	var lab: int = Fx.place(sim, &"lab", Vector2i(5, 1))
	sim.step()
	eq([sim.entity(late)["built"], sim.power.network_of(lab), sim.satisfaction(lab)], [false, kit, 1.0],
		"the (13, 3) pole is a blueprint holding its plate; the kit pole at (0, 3) reaches the lab (5 from (5, 3)) and the lander: 15 kW for 10 kW")
	sim.apply(Cmd.take(lander, &"copper_plate", 1))
	sim.apply(Cmd.craft(&"wire", 1))
	Fx.steps(sim, 20)
	eq(sim.apply(Cmd.contribute(late))["built"], true, "2 wires finish the first pole")
	sim.step()
	eq([sim.power.network_of(lab), sim.power.network_of(lander), sim.satisfaction(lab)], [late, kit, 0.0],
		"(13, 3) is 6 from the lab's cell (7, 3) and has the lower id, so the lab moves to it; 13 from the kit pole it links to nothing, so the lab gets 0")
	var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	eq([back.power.network_of(lab), back.power.network_of(lander), back.satisfaction(lab)], [late, kit, 0.0], "a loaded game agrees")
	Fx.steps(sim, 5)
	Fx.steps(back, 5)
	check(back.to_dict() == sim.to_dict(), "and runs on the same")


## Bug caught: network membership that depends on the order poles and machines were built,
## removed or turned, so the live game and a loaded save put machines on different networks.
func test_membership_follows_the_layout_whatever_the_order_of_events() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var wrong: Array[String] = []
	for seed_value: int in SEEDS:
		wrong.append_array(_membership_run(seed_value))
	eq(wrong, [], "after every action, and in a game loaded at the end, each entity is on the network of the lowest-id pole that reaches it")


## Bug caught: a power panel that shows the last solve's figure, or nothing, for a generator no pole
## reaches, or a member on the wrong network (brief H).
func test_network_of_and_power_view_for_each_kind() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _sim()
	var lander: int = sim.lander_id()
	var pole: int = Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var solar: int = Fx.place(sim, &"solar_panel", Vector2i(4, 1))
	var wind: int = Fx.place(sim, &"wind_turbine", Vector2i(6, 1))
	var bat: int = Fx.place(sim, &"battery", Vector2i(4, -2))
	var sm: int = Fx.place(sim, &"smelter", Vector2i(6, -2))
	var far: int = Fx.place(sim, &"solar_panel", Vector2i(40, 40))
	eq([sim.network_of(lander), sim.network_of(sm), sim.network_of(pole), sim.network_of(far)], [pole, pole, pole, 0],
		"the pole's network takes its id; the panel at (40, 40) is on none")
	eq([sim.power_view(lander), sim.power_view(pole), sim.power_view(bat), sim.power_view(sm), sim.power_view(solar)],
		[{"network": pole, "kind": &"lander", "output": 15.0}, {"network": pole, "kind": &"pole"},
		{"network": pole, "kind": &"battery", "stored": 0.0, "capacity": 3000.0, "flow": 0.0}, {}, {"network": pole, "kind": &"generator", "output": 0.0}],
		"before the first tick: the lander's 15 kW, an empty 3,000 kJ battery with no flow yet, no view for a smelter, and no sun at day tick 0")
	near(float(sim.power_view(wind)["output"]), 1.8, 1e-12, "3 kW a kPa at 0.6 kPa")
	Fx.steps(sim, 300)
	eq([sim.power_view(solar)["output"], sim.power_view(far)], [2.5, {"network": 0, "kind": &"generator", "output": 2.5}],
		"tick 300 is halfway up the 600-tick dawn ramp: 2.5 of 5 kW, on a network or not")
	eq(sim.power_view(bat)["flow"], -10.0, "15 + 1.8 kW and some sun against the smelter's 6 kW leaves more than the 10 kW charge rate, so it charges at -10")


func _share_sim(share: float) -> Sim:
	return Fx.sim(BUILD, Fx.merge(CALM, {"rules": {"idle_power_share": share}}))


func _demand(sim: Sim) -> float:
	return float(sim.power_networks()[0]["demand_kw"])


## Pole (3, 0) by the lander; smelters 6 kW at (4, 1) and (6, 1); lab 10 kW at (4, -4); inserter
## 0.5 kW at (8, 0) facing east from a crate at (7, 0) to a crate at (9, 0). 22.5 kW in all.
func _idle_base(share: float) -> Dictionary:
	var sim: Sim = _share_sim(share)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var smelter: int = Fx.place(sim, &"smelter", Vector2i(4, 1))
	Fx.place(sim, &"smelter", Vector2i(6, 1))
	var lab: int = Fx.place(sim, &"lab", Vector2i(4, -4))
	Fx.place(sim, &"inserter", Vector2i(8, 0), 1)
	var crate: int = Fx.place(sim, &"crate", Vector2i(7, 0))
	Fx.place(sim, &"crate", Vector2i(9, 0))
	return {"sim": sim, "smelter": smelter, "lab": lab, "crate": crate}


## Bug caught: idle machines drawing full power after the idle share came in, or the share applied
## to working machines too, or an inserter or lab never counted as working.
func test_idle_consumers_draw_the_idle_share_and_working_ones_their_full_power() -> void:
	if needs([WorldGrid, Machine, PowerNet, Research]):
		return
	var f: Dictionary = _idle_base(0.25)
	var sim: Sim = f["sim"]
	sim.step()
	near(_demand(sim), 5.625, 1e-12, "everything idle: a quarter of 22.5 kW")
	sim.backpack.add_all({&"iron_ore": 1, &"survey_pack": 1, &"iron_plate": 1})
	sim.apply(Cmd.put(f["smelter"], &"iron_ore", 1))
	sim.apply(Cmd.research(&"automation"))
	sim.apply(Cmd.put(f["lab"], &"survey_pack", 1))
	sim.apply(Cmd.put(f["crate"], &"iron_plate", 1))
	sim.step()
	near(_demand(sim), 17.625, 1e-12, "tick 2: the smelter can start (6) and the lab holds its pack (10); the other smelter (1.5) and the empty-handed inserter (0.125) idle")
	near(sim.satisfaction(f["smelter"]), 15.0 / 17.625, 1e-12, "the lander's 15 kW over 17.625")
	sim.step()
	near(_demand(sim), 18.0, 1e-12, "tick 3: the inserter picked the plate up on tick 2 and holds it, 0.5")


## Bug caught: a pump with a full buffer still counted as working, so it draws its full 2 kW while
## it makes nothing; or one that never wants power again after water leaves it.
func test_a_full_water_extractor_draws_the_idle_share() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = _share_sim(0.25)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var ext: int = Fx.place(sim, &"water_extractor", Vector2i(4, 1))
	sim.step()
	eq(_demand(sim), 2.0, "empty and filling: its full 2 kW")
	sim.machines.fluid_insert(ext, &"water", 100.0)
	sim.step()
	eq(_demand(sim), 0.5, "full: a quarter of 2 kW")
	sim.machines.fluid_take(ext, &"water", 10.0)
	sim.step()
	eq(_demand(sim), 2.0, "10 water taken out: room again, so its full 2 kW")


func test_with_an_idle_share_of_0_an_idle_network_wants_nothing() -> void:
	if needs([WorldGrid, Machine, PowerNet, Research]):
		return
	var f: Dictionary = _idle_base(0.0)
	var sim: Sim = f["sim"]
	sim.step()
	eq([_demand(sim), sim.satisfaction(f["smelter"])], [0.0, 1.0], "nothing works: demand 0 and satisfaction 1")
	sim.backpack.add(&"iron_ore", 1)
	sim.apply(Cmd.put(f["smelter"], &"iron_ore", 1))
	sim.step()
	eq(_demand(sim), 6.0, "one smelter can start: its 6 kW and nothing else")


## Bug caught: a drill with a full output counted as working forever, or one that got room back
## kept drawing standby and never finished its cycle.
func test_a_drill_with_a_full_output_drops_to_standby_and_comes_back_after_room_appears() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = _share_sim(0.25)
	Fx.place(sim, &"power_pole", Vector2i(6, 0))
	var drill: int = Fx.place(sim, &"drill", Vector2i(10, 0))
	Fx.steps(sim, 2000)
	eq([_demand(sim), sim.machines.output_inventory(drill).count(&"iron_ore")], [4.0, 50],
		"a 40-tick cycle at full power: the 50th ore, a full stack in its one slot, lands on tick 2000")
	Fx.steps(sim, 39)
	eq(_demand(sim), 4.0, "tick 2039: a new cycle runs, and will wait at its end")
	sim.step()
	eq(_demand(sim), 4.0, "tick 2040: the cycle was 1 short of full when the tick began")
	sim.step()
	eq(_demand(sim), 1.0, "tick 2041: it waits for room, a quarter of 4 kW")
	Fx.steps(sim, 59)
	eq(_demand(sim), 1.0, "still waiting on tick 2100")
	sim.apply(Cmd.take(drill, &"iron_ore", 10))
	sim.step()
	eq([_demand(sim), sim.machines.output_inventory(drill).count(&"iron_ore")], [4.0, 41], "tick 2101: room for the held ore, full draw, and it lands")
	sim.step()
	eq(_demand(sim), 4.0, "tick 2102: the next cycle starts with room")


## Bug caught: demand that counts every machine as working, so a network that can carry the
## machines that work reads short.
func test_a_network_too_small_for_everything_working_runs_at_full_while_half_idle() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = _share_sim(0.25)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var ids: Array[int] = []
	for at: Vector2i in [Vector2i(4, 1), Vector2i(6, 1), Vector2i(4, -2), Vector2i(6, -2)]:
		ids.append(Fx.place(sim, &"smelter", at))
	sim.backpack.add(&"iron_ore", 3)
	sim.apply(Cmd.put(ids[0], &"iron_ore", 1))
	sim.apply(Cmd.put(ids[1], &"iron_ore", 1))
	Fx.steps(sim, 59)
	eq([_demand(sim), sim.satisfaction(ids[0]), sim.machines.output_inventory(ids[0]).count(&"iron_plate")], [15.0, 1.0, 0],
		"2 x 6 kW working and 2 x 1.5 kW idle is exactly the lander's 15 kW (all four working would be 24)")
	sim.step()
	eq(sim.machines.output_inventory(ids[0]).count(&"iron_plate"), 1, "so the 60-tick smelt ends on tick 60")
	sim.backpack.add(&"iron_ore", 2)
	for i: int in range(3):
		sim.apply(Cmd.put(ids[i], &"iron_ore", 1))
	sim.step()
	eq(_demand(sim), 19.5, "tick 61: three can start (18) and one idles (1.5)")
	near(sim.satisfaction(ids[0]), 15.0 / 19.5, 1e-12, "so the network is short")


## Bug caught: demand that depends on state a save does not keep, so a loaded game draws differently
## on the tick a machine stops.
func test_idle_demand_is_the_same_after_a_save_at_any_tick_round_a_state_change() -> void:
	if needs([WorldGrid, Machine, PowerNet, Research]):
		return
	for save_at: int in [59, 60, 61, 119, 120, 121]:
		var sim: Sim = _share_sim(0.25)
		Fx.place(sim, &"power_pole", Vector2i(3, 0))
		var smelter: int = Fx.place(sim, &"smelter", Vector2i(4, 1))
		Fx.place(sim, &"lab", Vector2i(4, -4))
		sim.backpack.add(&"iron_ore", 2)
		sim.apply(Cmd.put(smelter, &"iron_ore", 2))
		Fx.steps(sim, save_at)
		var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
		var live: Array[float] = []
		var loaded: Array[float] = []
		for i: int in range(3):
			sim.step()
			back.step()
			live.append(_demand(sim))
			loaded.append(_demand(back))
		var want: Array[float] = []
		for t: int in range(save_at + 1, save_at + 4):
			want.append(8.5 if t <= 120 else 4.0)
		eq([live, loaded], [want, want], "saved at tick %d: 6 + 2.5 kW while the smelter's two 60-tick cycles run to tick 120, then 1.5 + 2.5" % save_at)
		check(back.to_dict() == sim.to_dict(), "saved at tick %d: the same state after 3 more ticks" % save_at)


const SHUFFLE_DEFS: Array[StringName] =[&"power_pole", &"power_pole", &"power_pole", &"smelter", &"solar_panel", &"lab", &"battery"]


## 60 random actions round x 30..48, z -8..8: placing blueprints, finishing them in any order,
## removing, rotating and stepping. The backpack is emptied after each action, so every place is a
## blueprint and no packed machine builds at once. Poles link only within 3, so most machines are
## reached by poles on different networks and the network shows which pole claimed them.
func _membership_run(seed_value: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var sim: Sim = Fx.sim({"all_unlocked": true}, Fx.merge(CALM, {"machines": {"power_pole": {"link_radius": 3}}}))
	var finished: int = 0
	for action: int in range(60):
		var roll: int = rng.randi_range(0, 9)
		var ids: Array[int] = []
		for e: Dictionary in sim.entities():
			if int(e["id"]) != sim.lander_id():
				ids.append(int(e["id"]))
		if roll <= 3 or ids.is_empty():
			var def: StringName = SHUFFLE_DEFS[rng.randi_range(0, SHUFFLE_DEFS.size() - 1)]
			sim.apply(Cmd.place(def, Vector2i(rng.randi_range(30, 48), rng.randi_range(-8, 8)), rng.randi_range(0, 3)))
		elif roll <= 6:
			var bps: Array[int] = sim.blueprints.ids()
			if not bps.is_empty():
				var bp: int = bps[rng.randi_range(0, bps.size() - 1)]
				sim.backpack.add_all(sim.blueprints.missing(bp))
				if sim.apply(Cmd.contribute(bp)).get("built", false):
					finished += 1
		elif roll == 7:
			sim.apply(Cmd.remove(ids[rng.randi_range(0, ids.size() - 1)]))
		elif roll == 8:
			sim.apply(Cmd.rotate(ids[rng.randi_range(0, ids.size() - 1)]))
		else:
			sim.step()
		sim.backpack.clear()
		var bad: String = _membership_problem(sim, sim)
		if bad == "" and roll == 9:
			bad = _demand_problem(sim)
		if bad != "":
			return ["seed %d action %d: %s" % [seed_value, action, bad]]
	var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	var after_load: String = _membership_problem(back, sim)
	if after_load != "":
		return ["seed %d after loading: %s" % [seed_value, after_load]]
	if finished < 5:
		return ["seed %d: only %d blueprints finished" % [seed_value, finished]]
	return []


## "" when every built entity of `sim` is on the network the rule gives for the layout of `layout`:
## poles link when two of their cells are within the smaller link radius, a network's id is its
## lowest pole id, and an entity that draws or gives power joins the lowest-id pole with a cell
## within that pole's supply radius of one of its cells.
func _membership_problem(sim: Sim, layout: Sim) -> String:
	var poles: Array[int] = []
	var members: Array[int] = []
	var cells: Dictionary = {}
	var defs: Dictionary = {}
	for e: Dictionary in layout.entities():
		if not e["built"]:
			continue
		var id: int = e["id"]
		var def: GameData.MachineDef = layout.data.machine(e["def"])
		defs[id] = def
		cells[id] = Grid.footprint(def.size, e["origin"], e["rotation"])
		if def.kind == &"pole":
			poles.append(id)
		elif def.kind in [&"generator", &"battery", &"lander"] or def.power_kw > 0.0:
			members.append(id)
	var net: Dictionary = {}
	for p: int in poles:
		net[p] = p
	var changed: bool = true
	while changed:
		changed = false
		for a: int in poles:
			for b: int in poles:
				var r: float = minf((defs[a] as GameData.MachineDef).link_radius, (defs[b] as GameData.MachineDef).link_radius)
				if int(net[b]) < int(net[a]) and _closest(cells[a], cells[b]) <= r * r:
					net[a] = net[b]
					changed = true
	for p: int in poles:
		if sim.power.network_of(p) != int(net[p]):
			return "pole %d is on %d, want %d" % [p, sim.power.network_of(p), net[p]]
	for m: int in members:
		var want: int = 0
		for p: int in poles:
			var r: float = (defs[p] as GameData.MachineDef).supply_radius
			if _closest(cells[p], cells[m]) <= r * r:
				want = int(net[p])
				break
		if sim.power.network_of(m) != want:
			return "%s %d is on %d, want %d" % [(defs[m] as GameData.MachineDef).id, m, sim.power.network_of(m), want]
	return ""


## "" when each network's demand from the last solve is the power_kw of the consumers on it (the
## fixture's idle share is 1), so the solve's cached member list followed every change.
func _demand_problem(sim: Sim) -> String:
	var want: Dictionary = {}
	for e: Dictionary in sim.entities():
		var def: GameData.MachineDef = sim.data.machine(e["def"])
		var net: int = sim.power.network_of(e["id"])
		if e["built"] and def.kind != &"pole" and def.power_kw > 0.0 and net != 0:
			want[net] = float(want.get(net, 0.0)) + def.power_kw
	for row: Dictionary in sim.power_networks():
		if absf(float(row["demand_kw"]) - float(want.get(row["id"], 0.0))) > 1e-9:
			return "network %d demands %s kW, want %s" % [row["id"], row["demand_kw"], want.get(row["id"], 0.0)]
	return ""


# --- Sim.power_at (core engineer, 2026-12-13) ---------------------------------------------------

## [Sim.power_at before placing, network_of after placing] for `def` at `at` on a sim with one pole
## at POLE.
func _ask_then_place(def: StringName, at: Vector2i) -> Array:
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", POLE)
	var asked: int = sim.power_at(def, at, 0)
	var id: int = Fx.place(sim, def, at)
	return [asked, sim.power.network_of(id) if id != 0 else -1]


## Pole at (40, 40), supply radius 6, so a cell is in reach at a squared centre distance up to 36.
## (46, 40) is 36 and (47, 40) is 49; (44, 44) is 16 + 16 = 32 and (45, 44) is 25 + 16 = 41.
## Bug caught: reach measured along each axis (45, 44 would be 5 and in) or added up (44, 44 would
## be 8 and out), or the ghost told one thing and the placed machine another.
func test_power_at_gives_the_network_one_cell_inside_reach_and_0_one_cell_outside() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var pole: int = 2
	var rows: Array = []
	for at: Vector2i in [Vector2i(46, 40), Vector2i(47, 40), Vector2i(44, 44), Vector2i(45, 44)]:
		rows.append(_ask_then_place(&"inserter", at))
	eq(rows, [[pole, pole], [0, 0], [pole, pole], [0, 0]], "an inserter at 36 and 32 is on the pole's network, at 49 and 41 on none, before and after placing")


## A 3x3 lab against the pole at (40, 40). At (33, 39) its origin cell is 49 + 1 = 50 away and out,
## its centre (34, 40) 36 and in. At (46, 40) its origin is 36 and in, its centre (47, 41) 49 + 1 =
## 50 and out. At (34, 34) origin (72) and centre (25 + 25 = 50) are both out, and its corner
## (36, 36) is 16 + 16 = 32 and in. At (47, 39) its nearest cell (47, 40) is 49 and out.
## Bug caught: reach measured from the origin cell or the centre instead of the nearest cell.
func test_power_at_measures_from_the_nearest_cell_of_the_footprint() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var pole: int = 2
	var rows: Array = []
	for at: Vector2i in [Vector2i(33, 39), Vector2i(46, 40), Vector2i(34, 34), Vector2i(47, 39)]:
		rows.append(_ask_then_place(&"lab", at))
	eq(rows, [[pole, pole], [pole, pole], [pole, pole], [0, 0]], "centre in, origin in, only a corner in: on the network; no cell in: none")


## Link radius 1 keeps poles a (40, 40) and b (46, 40) apart. A smelter at (44, 40) has cells 4 from
## a and 1 from b; it goes to a, the lower id, though b is nearer. Then three poles: A (60, 40),
## B (40, 40) and A2 (53, 40), which links to A (7 apart) but not to B (13). A pole at (46, 40)
## would link B (6) and A2 (7), so it joins networks B and A and the joined network keeps id A.
## A pole at (20, 40) reaches no pole and starts its own network.
## Bug caught: the ghost picking the nearer pole, or for a pole the network of the first pole it
## links to rather than the id the joined network keeps.
func test_power_at_gives_the_network_the_placed_machine_then_joins() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var two: Sim = _flat({"machines": {"power_pole": {"link_radius": 1}}})
	var a: int = Fx.place(two, &"power_pole", Vector2i(40, 40))
	Fx.place(two, &"power_pole", Vector2i(46, 40))
	var asked: int = two.power_at(&"smelter", Vector2i(44, 40), 0)
	var s: int = Fx.place(two, &"smelter", Vector2i(44, 40))
	eq([asked, two.power.network_of(s)], [a, a], "the lower pole id, before and after placing")

	var sim: Sim = _flat()
	var big_a: int = Fx.place(sim, &"power_pole", Vector2i(60, 40))
	var big_b: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var a2: int = Fx.place(sim, &"power_pole", Vector2i(53, 40))
	eq([sim.power.network_of(big_b), sim.power.network_of(a2)], [big_b, big_a], "two networks: B alone, A2 on A's")
	asked = sim.power_at(&"power_pole", Vector2i(46, 40), 0)
	var lone: int = sim.power_at(&"power_pole", Vector2i(20, 40), 0)
	var bridge: int = Fx.place(sim, &"power_pole", Vector2i(46, 40))
	eq([asked, sim.power.network_of(bridge), sim.power.network_of(big_b), lone], [big_a, big_a, big_a, 0],
		"the bridge pole joins both under A's id; a pole that reaches none gives 0")


## Bug caught: a crate or belt next to a pole shown as powered, a generator shown as unpowered, or
## an unknown def that crashes the ghost.
func test_power_at_is_0_for_a_def_with_no_power_role() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	var pole: int = Fx.place(sim, &"power_pole", POLE)
	var got: Array = []
	for def: StringName in [&"crate", &"belt", &"pipe", &"solar_panel", &"battery", &"teleporter"]:
		got.append(sim.power_at(def, Vector2i(42, 40), 0))
	eq(got, [0, 0, 0, pole, pole, 0], "crate, belt, pipe: 0; solar panel and battery: the pole's network; unknown def: 0")


## Bug caught: the query registering the ghost, relinking poles or marking the solve dirty in a way
## that shows in the save.
func test_power_at_changes_nothing() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"smelter", Vector2i(42, 40))
	sim.step()
	var before: Dictionary = sim.to_dict()
	for def: StringName in [&"power_pole", &"smelter", &"lab", &"battery", &"crate"]:
		for at: Vector2i in [Vector2i(44, 44), Vector2i(50, 40), Vector2i(90, 90)]:
			sim.power_at(def, at, 1)
	eq(sim.to_dict(), before, "the save is the same after 15 queries")
	sim.step()
	eq(sim.power_networks().size(), 1, "and the next step still sees one network")


# --- Sim.pole_links and Sim.pole_links_at (core engineer, 2026-12-13) ---------------------------

## Link radius 12, so two 1x1 poles link at a squared distance up to 144. A (40, 40), B (52, 40)
## and C (64, 40): A to B and B to C are 144, A to C is 576. Placed A, C, B, so A is 2, C is 3 and
## B is 4.
## Bug caught: a pair listed twice or higher id first, pairs out of order, A and C shown as joined,
## or pairs left behind after the middle pole goes.
func test_pole_links_lists_each_linked_pair_once_and_follows_a_removal() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	var a: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var c: int = Fx.place(sim, &"power_pole", Vector2i(64, 40))
	var b: int = Fx.place(sim, &"power_pole", Vector2i(52, 40))
	eq([a, c, b], [2, 3, 4], "ids in placing order")
	eq(sim.pole_links(), [Vector2i(2, 4), Vector2i(3, 4)], "A with B and C with B, lower id first, ascending")
	sim.apply(Cmd.remove(b))
	eq(sim.pole_links(), [], "removing B removes both pairs")


## From a pole at (40, 40): (52, 40) is 144 and links, (53, 40) is 169 and does not; (48, 48) is
## 64 + 64 = 128 and links, (49, 48) is 81 + 64 = 145 and does not.
## Bug caught: the edge of the link radius left out, or reach measured per axis ((49, 48) would be 9
## and link).
func test_pole_links_at_one_cell_inside_and_one_outside_the_link_radius() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var rows: Array = []
	for at: Vector2i in [Vector2i(52, 40), Vector2i(53, 40), Vector2i(48, 48), Vector2i(49, 48)]:
		var sim: Sim = _flat()
		Fx.place(sim, &"power_pole", POLE)
		var asked: Array[int] = sim.pole_links_at(&"power_pole", at, 0)
		Fx.place(sim, &"power_pole", at)
		rows.append([asked, sim.pole_links()])
	eq(rows, [[[2], [Vector2i(2, 3)]], [[], []], [[2], [Vector2i(2, 3)]], [[], []]],
		"at 144 and 128 the new pole links pole 2, at 169 and 145 it links nothing, before and after placing")


## P1 (40, 40), P2 (60, 40) and P3 (50, 60) are 20 or more apart, so none link. A pole at (50, 40)
## is 10 from P1 and P2 (100) and 20 from P3 (400).
## Bug caught: the ghost showing a link the placed pole does not make, or missing one it does.
func test_pole_links_at_names_the_poles_the_placed_pole_then_links() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	var p1: int = Fx.place(sim, &"power_pole", Vector2i(40, 40))
	var p2: int = Fx.place(sim, &"power_pole", Vector2i(60, 40))
	Fx.place(sim, &"power_pole", Vector2i(50, 60))
	eq(sim.pole_links(), [], "three poles, no links")
	var asked: Array[int] = sim.pole_links_at(&"power_pole", Vector2i(50, 40), 0)
	var mid: int = Fx.place(sim, &"power_pole", Vector2i(50, 40))
	eq([asked, sim.pole_links()], [[p1, p2], [Vector2i(p1, mid), Vector2i(p2, mid)]], "P1 and P2, and the same two pairs once placed")


## With no parts in the backpack a pole placed at (46, 40) is a blueprint, 6 from the built pole.
## Bug caught: a blueprint pole drawn as joined, or offered as a link to the pole in hand.
func test_a_pole_blueprint_is_in_neither_link_answer() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = Fx.sim({"all_unlocked": true}, Fx.merge(CALM, FLAT))
	sim.backpack.add(&"power_pole", 1)
	var built: int = Fx.place(sim, &"power_pole", POLE)
	var bp: int = Fx.place(sim, &"power_pole", Vector2i(46, 40))
	eq([sim.is_built(built), sim.is_built(bp)], [true, false], "one built pole and one blueprint")
	eq([sim.pole_links(), sim.pole_links_at(&"power_pole", Vector2i(43, 40), 0)], [[], [built]],
		"no pair, and a pole at (43, 40), 3 from both, would link only the built one")


## Bug caught: a smelter or an unknown def offered links, or a query that changes the save.
func test_pole_links_at_is_empty_for_other_defs_and_neither_query_changes_anything() -> void:
	if needs([WorldGrid, PowerNet]):
		return
	var sim: Sim = _flat()
	Fx.place(sim, &"power_pole", POLE)
	Fx.place(sim, &"power_pole", Vector2i(50, 40))
	sim.step()
	var before: Dictionary = sim.to_dict()
	var got: Array = [sim.pole_links_at(&"smelter", Vector2i(45, 40), 0), sim.pole_links_at(&"teleporter", Vector2i(45, 40), 0),
		sim.pole_links_at(&"power_pole", Vector2i(45, 40), 1), sim.pole_links()]
	eq(got, [[], [], [2, 3], [Vector2i(2, 3)]], "smelter and unknown def: none; a pole between the two links both")
	eq(sim.to_dict(), before, "the save is the same after the queries")


func _closest(a: Array[Vector2i], b: Array[Vector2i]) -> float:
	var best: int = -1
	for x: Vector2i in a:
		for y: Vector2i in b:
			var d: int = (x - y).length_squared()
			if best < 0 or d < best:
				best = d
	return float(best)
