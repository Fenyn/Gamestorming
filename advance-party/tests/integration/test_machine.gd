extends "res://tests/support/test_case.gd"
## Golden scenarios for core/machine.gd (wave 1, engineer A). Fixture numbers: drill 2 s (40 ticks)
## with a 1-slot output; smelter 3 s (60 ticks), 10 batches; assembler gear 1 s (20 ticks), 2
## batches; regolith oven 4 s a carbonate for +0.005 kPa; PFC emitter 5 units a second for +0.005 K
## a unit; air sampler 10 s at 2 kPa, never under 2.5 s; water pump 20 units a second after First
## rain. Cycle rule: inputs are taken on the tick a cycle starts, that tick counts, and the next
## cycle starts on the tick after one ends.

const Fx = preload("res://tests/support/fixtures.gd")
const CALM: Dictionary = {"planet": {"start": {"dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}}


func _calm(start: Dictionary) -> Dictionary:
	return Fx.merge(CALM, {"planet": {"start": start}})


func test_the_lander_starts_with_the_kit_and_the_stock() -> void:
	if needs([Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var lander: int = sim.lander_id()
	eq(sim.machines.output_inventory(lander).counts(),
		{&"solar_panel": 2, &"power_pole": 6, &"drill": 2, &"smelter": 1, &"regolith_oven": 1, &"lab": 1, &"iron_plate": 20, &"copper_plate": 10, &"ration": 2},
		"the start kit from rules.json")
	eq([sim.machines.fluid_amount(lander, &"oxygen"), sim.machines.fluid_amount(lander, &"water")], [2400.0, 400.0], "2,400 oxygen and 400 water")
	eq(sim.apply(Cmd.take(lander, &"drill", 2))["moved"], 2, "both packed drills come out by hand")


func test_the_lander_filter_holds_for_belts_and_inserters_but_not_hands() -> void:
	if needs([Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var lander: int = sim.lander_id()
	eq([sim.machines.accepts(sim, lander, &"iron_plate", false) > 0, sim.machines.accepts(sim, lander, &"ration", false) > 0], [false, true], "an inserter may bring rations only")
	sim.backpack.add(&"gear", 5)
	eq(sim.apply(Cmd.put(lander, &"gear", 5))["moved"], 5, "the pioneer may store anything")


func test_a_drill_fills_its_output_then_waits_for_room() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var drill: int = Fx.place(sim, &"drill", Vector2i(10, 0))
	Fx.steps(sim, 39)
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 0, "no ore at tick 39")
	sim.step()
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 1, "one at tick 40")
	Fx.steps(sim, 2060)
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 50, "the 50th ore lands at tick 2000 and the drill stops there")
	sim.apply(Cmd.take(drill, &"iron_ore", 10))
	sim.step()
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 41, "the waiting cycle finishes on the first tick there is room")


func test_a_smelter_takes_ore_by_hand_and_makes_a_plate_every_3_seconds() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	sim.backpack.add(&"iron_ore", 2)
	sim.backpack.add(&"copper_ore", 1)
	sim.apply(Cmd.put(sm, &"iron_ore", 2))
	eq([sim.machines.recipe_of(sm), sim.apply(Cmd.put(sm, &"copper_ore", 1))["error"]], [&"iron_plate", Cmd.NOT_ACCEPTED],
		"the first ore sets the recipe, and copper waits until the iron is done")
	Fx.steps(sim, 59)
	eq(sim.machines.output_inventory(sm).count(&"iron_plate"), 0, "no plate at tick 59")
	sim.step()
	eq(sim.machines.output_inventory(sm).count(&"iron_plate"), 1, "first plate at tick 60")
	Fx.steps(sim, 60)
	eq(sim.machines.output_inventory(sm).count(&"iron_plate"), 2, "second at tick 120")
	eq([sim.machines.recipe_of(sm), sim.apply(Cmd.put(sm, &"copper_ore", 1))["moved"]], [&"", 1], "with no ore and no cycle left the recipe clears and copper goes in")


func test_input_buffers_stop_at_their_batches() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	var asm: int = Fx.place(sim, &"assembler", Vector2i(20, 40))
	sim.apply(Cmd.set_recipe(asm, &"gear"))
	sim.backpack.add(&"iron_ore", 15)
	sim.backpack.add(&"iron_plate", 9)
	eq([sim.apply(Cmd.put(sm, &"iron_ore", 15))["moved"], sim.apply(Cmd.put(asm, &"iron_plate", 9))["moved"]], [10, 4],
		"smelter: 10 batches of 1 ore; assembler: 2 batches of 2 plates")
	sim.step()
	eq(sim.machines.accepts(sim, asm, &"iron_plate", false), 2, "the cycle took 2 plates, so 2 more fit")


func test_changing_recipe_returns_buffered_and_running_inputs() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var asm: int = Fx.place(sim, &"assembler", Vector2i(20, 40))
	sim.apply(Cmd.set_recipe(asm, &"gear"))
	sim.backpack.add(&"iron_plate", 4)
	sim.apply(Cmd.put(asm, &"iron_plate", 4))
	Fx.steps(sim, 5)
	eq(sim.machines.contents(asm), {&"iron_plate": 4}, "2 plates in the buffer and 2 in the running cycle")
	var r: Dictionary = sim.apply(Cmd.set_recipe(asm, &"wire"))
	eq([r["returned"], sim.backpack.count(&"iron_plate"), sim.machines.contents(asm)], [{&"iron_plate": 4}, 4, {}], "all 4 come back and the machine is empty")


func test_removal_returns_cost_and_contents_or_is_refused() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var crate: int = Fx.place(sim, &"crate", Vector2i(5, 5))
	sim.backpack.add(&"iron_plate", 60)
	sim.apply(Cmd.put(crate, &"iron_plate", 60))
	sim.backpack.add(&"copper_plate", 1150)
	eq(sim.apply(Cmd.remove(crate))["error"], Cmd.BACKPACK_FULL, "64 plates need two slots and one is free")
	eq(sim.machines.contents(crate), {&"iron_plate": 60}, "the crate keeps its plates")
	sim.backpack.remove(&"copper_plate", 50)
	eq(sim.apply(Cmd.remove(crate))["returned"], {&"iron_plate": 64}, "with two free slots the 4-plate cost and the 60 stored come back")


func test_the_oven_adds_pressure_for_each_carbonate() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	var oven: int = Fx.place(sim, &"regolith_oven", Vector2i(30, 10))
	sim.backpack.add(&"carbonate", 10)
	sim.apply(Cmd.put(oven, &"carbonate", 10))
	Fx.steps(sim, 799)
	near(sim.planet.pressure(), 0.645, 1e-12, "9 carbonate done by tick 799")
	sim.step()
	near(sim.planet.pressure(), 0.65, 1e-12, "the tenth lands on tick 800")
	Fx.steps(sim, 100)
	near(sim.planet.pressure(), 0.65, 1e-12, "and nothing more without input")


# --- Added in the review fix pass (orchestrator brief F). ---

## Bug caught: an item terraformer that adds its amount to pressure whatever its effect.
func test_the_dust_spreader_adds_forcing_not_pressure() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	var sp: int = Fx.place(sim, &"dust_spreader", Vector2i(30, 10))
	sim.backpack.add(&"dark_dust", 3)
	sim.apply(Cmd.put(sp, &"dark_dust", 3))
	Fx.steps(sim, 119)
	near(sim.planet.forcing(), 0.04, 1e-12, "2 dust done by tick 119 at 0.02 K each")
	sim.step()
	near(sim.planet.forcing(), 0.06, 1e-12, "the third lands on tick 120")
	near(sim.planet.pressure(), 0.6, 1e-12, "and pressure stays at its start")


func test_the_ice_vaporiser_adds_humidity_and_twice_as_much_after_thaw() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	var vap: int = Fx.place(sim, &"ice_vaporiser", Vector2i(30, 10))
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(vap, &"ice", 2))
	Fx.steps(sim, 80)
	eq([sim.planet.humidity(), sim.planet.pressure(), sim.planet.has_stage(&"thaw")], [0.5, 0.6, false], "2 ice by tick 80 at 0.25 each, no pressure")
	var thawed: Sim = Fx.sim(Fx.FREE, _calm({"forcing_k": 63, "pressure_kpa": 0.62}))
	vap = Fx.place(thawed, &"ice_vaporiser", Vector2i(30, 10))
	thawed.backpack.add(&"ice", 2)
	thawed.apply(Cmd.put(vap, &"ice", 2))
	thawed.step()
	eq(thawed.planet.has_stage(&"thaw"), true, "heat 273.09 and 0.62 kPa: Thaw fires on tick 1")
	Fx.steps(thawed, 79)
	near(thawed.planet.humidity(), 2.0 * 0.25 * 2.0 + 79.0 * 2.0 / 1200.0, 1e-12,
		"2 ice at 0.25 doubled by Thaw, plus Thaw's 2 a minute of ground melt on ticks 2 to 80")


## Bug caught: a machine with no power takes its inputs and starts a cycle, or delivers a cycle
## that was waiting for room (ruling 35).
func test_at_zero_power_a_machine_takes_nothing_and_delivers_nothing() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true}, CALM)
	var pole: int = Fx.place(sim, &"power_pole", Vector2i(6, 0))
	var drill: int = Fx.place(sim, &"drill", Vector2i(10, 0))
	Fx.place(sim, &"power_pole", Vector2i(30, 0))
	var sm: int = Fx.place(sim, &"smelter", Vector2i(31, 1))
	sim.backpack.add(&"iron_ore", 2)
	sim.apply(Cmd.put(sm, &"iron_ore", 2))
	Fx.steps(sim, 2041)
	eq([sim.satisfaction(sm), sim.machines.input_inventory(sm).count(&"iron_ore"), sim.machine_view(sm)["progress"]], [0.0, 2, 0.0],
		"a pole with no generator: the smelter's 2 ore stay in its input and no cycle starts")
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 50, "the drill on the lander filled its slot on tick 2000 and waits")
	sim.apply(Cmd.remove(pole))
	sim.apply(Cmd.take(drill, &"iron_ore", 10))
	Fx.steps(sim, 10)
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 40, "with its pole gone the waiting ore does not land")
	Fx.place(sim, &"power_pole", Vector2i(6, 0))
	sim.step()
	eq(sim.machines.output_inventory(drill).count(&"iron_ore"), 41, "power back: it lands on the next tick")


func test_the_pfc_emitter_uses_5_units_a_second() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	var em: int = Fx.place(sim, &"pfc_emitter", Vector2i(30, 10))
	sim.machines.fluid_insert(em, &"pfc_gas", 100.0)
	Fx.steps(sim, 200)
	near(sim.planet.forcing(), 0.25, 1e-9, "50 units in 200 ticks at 0.005 K a unit")
	near(sim.machines.fluid_amount(em, &"pfc_gas"), 50.0, 1e-9, "50 units left")
	Fx.steps(sim, 210)
	near(sim.planet.forcing(), 0.5, 1e-9, "all 100 units give 0.5 K and then it stops")


func test_the_air_sampler_runs_faster_as_pressure_rises() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var rows: Array = [[2.0, 200], [4.0, 100], [10.0, 50]]
	var got: Array = []
	for row: Array in rows:
		var sim: Sim = Fx.sim(Fx.FREE, _calm({"pressure_kpa": row[0]}))
		var smp: int = Fx.place(sim, &"air_sampler", Vector2i(30, 10))
		Fx.steps(sim, int(row[1]) - 1)
		var before: int = sim.machines.output_inventory(smp).count(&"air_sample")
		sim.step()
		got.append([before, sim.machines.output_inventory(smp).count(&"air_sample")])
	eq(got, [[0, 1], [0, 1], [0, 1]], "first sample on tick 200 at 2 kPa, 100 at 4, 50 at 10 (the 2.5 s floor)")
	var thin: Sim = Fx.sim(Fx.FREE, _calm({"pressure_kpa": 1.99}))
	var smp2: int = Fx.place(thin, &"air_sampler", Vector2i(30, 10))
	Fx.steps(thin, 1000)
	eq(thin.machines.output_inventory(smp2).count(&"air_sample"), 0, "below 2 kPa it makes nothing (design 5.2)")


func test_a_water_pump_needs_first_rain_and_fills_at_20_a_second() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var dry: Sim = Fx.sim(Fx.FREE, CALM)
	eq(dry.apply(Cmd.place(&"water_pump", Vector2i(-5, 62), 0)), {"ok": false, "error": Cmd.NEEDS_STAGE, "stage": &"first_rain"},
		"no pump before First rain, and the refusal names the stage")
	var sim: Sim = Fx.sim(Fx.FREE, _calm({"pressure_kpa": 1.2, "forcing_k": 61.5, "humidity": 100}))
	sim.step()
	eq(sim.planet.has_stage(&"first_rain"), true, "heat 273.5 K, 1.2 kPa and humidity 100 fire First rain on tick 1")
	var pump: int = Fx.place(sim, &"water_pump", Vector2i(-5, 62))
	Fx.steps(sim, 50)
	near(sim.machines.fluid_amount(pump, &"water"), 50.0, 1e-9, "1 unit a tick")
	Fx.steps(sim, 100)
	near(sim.machines.fluid_amount(pump, &"water"), 100.0, 1e-9, "full at its 100-unit buffer")


## Bug caught: every pump treated as the water pump (pond only, or waiting for First rain), so the
## extractor that starts life support cannot be built or does not run until late in the game.
func test_a_water_extractor_on_build_cells_works_from_tick_1_with_no_stage() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	eq(sim.planet.has_stage(&"first_rain"), false, "no stage has fired")
	eq(sim.apply(Cmd.place(&"water_extractor", Vector2i(-5, 62), 0))["error"], Cmd.OUTSIDE_AREA, "the extractor stands on build cells, not the pond")
	var ext: int = Fx.place(sim, &"water_extractor", Vector2i(30, 10))
	check(ext != 0, "on build cells it is accepted")
	sim.step()
	near(sim.machines.fluid_amount(ext, &"water"), 0.1, 1e-12, "tick 1: 2 a second is 0.1 a tick")
	Fx.steps(sim, 9)
	near(sim.machines.fluid_amount(ext, &"water"), 1.0, 1e-12, "1 water after 10 ticks")
	var wet: Sim = Fx.sim(Fx.FREE, _calm({"pressure_kpa": 1.2, "forcing_k": 61.5, "humidity": 100}))
	wet.step()
	eq([wet.planet.has_stage(&"first_rain"), wet.apply(Cmd.place(&"water_pump", Vector2i(30, 10), 0))["error"]], [true, Cmd.OUTSIDE_AREA],
		"after First rain the water pump is still refused off the pond")


## Pole (3, 0) by the lander's 15 kW; extractor 2 kW at (4, 1), smelter 6 at (6, 1), lab 10 at
## (4, -4), oven 12 at (7, -3): 30 kW wanted, and the fixture's idle share of 1 has them all draw it.
## Bug caught: a pump that fills at full rate whatever its power.
func test_a_water_extractor_at_half_power_makes_half_the_water() -> void:
	if needs([WorldGrid, Machine, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true, "all_unlocked": true}, CALM)
	Fx.place(sim, &"power_pole", Vector2i(3, 0))
	var ext: int = Fx.place(sim, &"water_extractor", Vector2i(4, 1))
	Fx.place(sim, &"smelter", Vector2i(6, 1))
	Fx.place(sim, &"lab", Vector2i(4, -4))
	Fx.place(sim, &"regolith_oven", Vector2i(7, -3))
	Fx.steps(sim, 100)
	eq(sim.satisfaction(ext), 0.5, "15 kW over 30 kW")
	near(sim.machines.fluid_amount(ext, &"water"), 5.0, 1e-9, "100 ticks at 0.5 x 0.1 a tick: 5 water, half the 10 at full power")


func test_a_cycle_saved_halfway_finishes_on_time_after_loading() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	sim.backpack.add(&"iron_ore", 3)
	sim.apply(Cmd.put(sm, &"iron_ore", 3))
	Fx.steps(sim, 70)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	Fx.steps(sim, 110)
	Fx.steps(back, 110)
	eq([back.machines.output_inventory(sm).count(&"iron_plate"), back.machines.contents(sm)], [3, {&"iron_plate": 3}], "plates at 60, 120 and 180")
	eq(JSON.stringify(back.to_dict(), "", true, true), JSON.stringify(sim.to_dict(), "", true, true), "and the loaded game matches the original")


# --- added by the module owner ----------------------------------------------------------------

const SEEDS: Array[int] = [3, 7, 11, 19, 23, 42, 57, 64, 81, 99, 128, 256, 300, 512, 777, 1024, 2048, 4096, 9001, 31337]
const SMELT_ITEMS: Array[StringName] = [&"iron_ore", &"copper_ore", &"iron_plate", &"copper_plate"]


func test_an_item_terraformer_and_a_lab_stop_at_their_input_limit() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var oven: int = Fx.place(sim, &"regolith_oven", Vector2i(30, 10))
	var lab: int = Fx.place(sim, &"lab", Vector2i(30, 20))
	sim.backpack.add(&"carbonate", 60)
	sim.backpack.add(&"survey_pack", 60)
	sim.backpack.add(&"gear", 1)
	eq([sim.apply(Cmd.put(oven, &"carbonate", 60))["moved"], sim.apply(Cmd.put(lab, &"survey_pack", 60))["moved"], sim.apply(Cmd.put(lab, &"gear", 1))["error"]],
		[50, 50, Cmd.NOT_ACCEPTED], "input_limit 50 for the oven's carbonate and each lab pack; a lab takes only the packs it lists")


func test_taking_the_ore_back_out_clears_an_auto_recipe() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	sim.backpack.add(&"iron_ore", 2)
	sim.backpack.add(&"copper_ore", 1)
	sim.apply(Cmd.put(sm, &"iron_ore", 2))
	sim.apply(Cmd.take(sm, &"iron_ore", 2))
	eq([sim.machines.recipe_of(sm), sim.apply(Cmd.put(sm, &"copper_ore", 1)).get("moved", 0)], [&"", 1],
		"both ores taken back before any tick leave no input and no cycle, so copper may go in")


func test_inserters_take_outputs_only_and_hands_take_inputs_too() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	var lab: int = Fx.place(sim, &"lab", Vector2i(30, 20))
	sim.backpack.add(&"iron_ore", 3)
	sim.backpack.add(&"survey_pack", 5)
	sim.apply(Cmd.put(sm, &"iron_ore", 3))
	sim.apply(Cmd.put(lab, &"survey_pack", 5))
	Fx.steps(sim, 70)
	eq([sim.machines.takeable(sm, false), sim.machines.takeable(sm, true), sim.machines.takeable(lab, false), sim.machines.takeable(lab, true)],
		[{&"iron_plate": 1}, {&"iron_plate": 1, &"iron_ore": 1}, {}, {&"survey_pack": 5}],
		"tick 70: one plate out, one ore in the cycle started on 61, one ore waiting; an inserter sees only the plate and none of the lab's packs")


func test_a_fluid_output_waits_for_room_in_its_buffer() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var plant: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 30))
	sim.apply(Cmd.set_recipe(plant, &"melt_ice"))
	sim.machines.fluid_insert(plant, &"water", 95.0)
	sim.backpack.add(&"ice", 1)
	sim.apply(Cmd.put(plant, &"ice", 1))
	Fx.steps(sim, 45)
	near(sim.machines.fluid_amount(plant, &"water"), 95.0, 1e-12, "the cycle 1..40 makes 10 water but the 100-unit buffer has room for 5")
	eq(sim.machines.contents(plant), {&"ice": 1}, "so it holds at full progress with its ice")
	sim.machines.fluid_take(plant, &"water", 5.0)
	sim.step()
	near(sim.machines.fluid_amount(plant, &"water"), 100.0, 1e-12, "with 10 units free the waiting cycle finishes on the next tick")
	eq(sim.machines.contents(plant), {}, "and the ice is used")


func test_a_crafter_takes_its_fluid_input_when_a_cycle_starts() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(37, 30))
	sim.machines.fluid_insert(el, &"water", 15.0)
	Fx.steps(sim, 39)
	near(sim.machines.fluid_amount(el, &"water"), 5.0, 1e-12, "10 of 15 water left the buffer on tick 1")
	near(sim.machines.fluid_amount(el, &"oxygen"), 0.0, 1e-12, "no oxygen before tick 40")
	Fx.steps(sim, 101)
	near(sim.machines.fluid_amount(el, &"oxygen"), 8.0, 1e-12, "8 oxygen on tick 40, and 5 water is too little for a second cycle")


func test_fluid_ports_take_their_fluid_from_the_recipe_or_the_machine() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var melt: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 30))
	sim.apply(Cmd.set_recipe(melt, &"melt_ice"))
	var bare: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 40))
	var el: int = Fx.place(sim, &"electrolyser", Vector2i(37, 30))
	var em: int = Fx.place(sim, &"pfc_emitter", Vector2i(40, 10))
	var lander: int = sim.lander_id()
	var got: Array = []
	for id: int in [melt, bare, el, em, lander]:
		got.append(sim.machines.fluid_ports(sim, id).map(func(p: Dictionary) -> StringName: return p["fluid"]))
	eq(got, [[&"", &"water"], [&"", &""], [&"water", &"oxygen"], [&"pfc_gas"], [&"oxygen", &"water"]],
		"melt_ice has no fluid input so its in port idles; a plant with no recipe idles both; the electrolyser's recipe, the emitter's input and the lander's fixed fluids fill the rest")
	eq(sim.machines.fluid_ports(sim, melt)[1]["outside"], Vector2i(33, 31), "the plant's east port at (32, 31) serves (33, 31)")


func test_a_pump_port_carries_its_output() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, _calm({"pressure_kpa": 1.2, "forcing_k": 61.5, "humidity": 100}))
	sim.step()
	var pump: int = Fx.place(sim, &"water_pump", Vector2i(-5, 62))
	eq(sim.machines.fluid_ports(sim, pump).map(func(p: Dictionary) -> StringName: return p["fluid"]), [&"water"], "the pump's port names no fluid, so it carries what the pump makes")


func test_removing_a_running_oven_returns_the_carbonate_in_its_cycle() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var oven: int = Fx.place(sim, &"regolith_oven", Vector2i(30, 10))
	sim.backpack.add(&"carbonate", 3)
	sim.apply(Cmd.put(oven, &"carbonate", 3))
	Fx.steps(sim, 10)
	eq(sim.apply(Cmd.remove(oven))["returned"], {&"frame": 2, &"iron_plate": 6, &"wire": 4, &"carbonate": 3},
		"the cost, the 2 waiting carbonate and the 1 the cycle took on tick 1")


func test_ports_follow_the_machines_rotation() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	var before: Array = [sim.machines.port_accepts(sim, sm, Vector2i(5, 7), &"iron_ore"), sim.machines.port_accepts(sim, sm, Vector2i(4, 5), &"iron_ore"),
		sim.machines.port_accepts(sim, sm, Vector2i(5, 7), &"gear")]
	sim.apply(Cmd.rotate(sm))
	var after: Array = [sim.machines.port_accepts(sim, sm, Vector2i(5, 7), &"iron_ore"), sim.machines.port_accepts(sim, sm, Vector2i(4, 5), &"iron_ore")]
	eq([before, after], [[true, false, false], [false, true]],
		"at rotation 0 the in port on (5, 6) faces south to (5, 7) and refuses gears; turned east it sits on (5, 5) facing west to (4, 5)")


func test_recipes_fluids_and_cycles_survive_save_and_load() -> void:
	if needs([WorldGrid, Machine, Planet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE, CALM)
	var asm: int = Fx.place(sim, &"assembler", Vector2i(20, 40))
	sim.apply(Cmd.set_recipe(asm, &"gear"))
	var plant: int = Fx.place(sim, &"chemical_plant", Vector2i(30, 30))
	sim.apply(Cmd.set_recipe(plant, &"melt_ice"))
	var em: int = Fx.place(sim, &"pfc_emitter", Vector2i(40, 10))
	sim.machines.fluid_insert(em, &"pfc_gas", 30.0)
	sim.backpack.add(&"iron_plate", 4)
	sim.backpack.add(&"ice", 2)
	sim.apply(Cmd.put(asm, &"iron_plate", 4))
	sim.apply(Cmd.put(plant, &"ice", 2))
	Fx.steps(sim, 25)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.machines.recipe_of(asm), back.machines.contents(asm), back.machines.contents(plant)], [&"gear", {&"gear": 1, &"iron_plate": 2}, {&"ice": 2}],
		"the picked recipe comes back; a gear made on 20 and 2 plates in the cycle from 21; 1 ice waiting and 1 in the cycle")
	near(back.machines.fluid_amount(em, &"pfc_gas"), 23.75, 1e-12, "25 ticks at 0.25 a tick used 6.25 of 30")
	Fx.steps(sim, 60)
	Fx.steps(back, 60)
	eq(JSON.stringify(back.to_dict(), "", true, true), JSON.stringify(sim.to_dict(), "", true, true), "and 60 ticks later the two games match")


func test_the_panel_view_shows_progress_and_buffers() -> void:
	if needs([WorldGrid, Machine]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var drill: int = Fx.place(sim, &"drill", Vector2i(10, 0))
	var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
	sim.backpack.add(&"iron_ore", 2)
	sim.apply(Cmd.put(sm, &"iron_ore", 2))
	Fx.steps(sim, 15)
	eq(sim.machine_view(drill), {"recipe": &"", "progress": 0.375, "working": true, "inputs": [], "outputs": [{"item": &"", "count": 0}], "fluids": {}, "satisfaction": 1.0},
		"a drill 15 ticks into a 40-tick cycle, with no input buffer and one empty output slot")
	eq([sim.machine_view(sm)["recipe"], sim.machine_view(sm)["progress"], sim.machine_view(sm)["inputs"]], [&"iron_plate", 0.25, [{"item": &"iron_ore", "count": 1}]],
		"a smelter 15 ticks into 60 with one ore left waiting")


func test_a_smelter_conserves_items_and_keeps_its_limits_under_any_puts_and_takes() -> void:
	if needs([WorldGrid, Machine]):
		return
	eq(_smelter_problems(), [], "for every seed: ore plus plates stay 80, the input holds one ore type and at most 10, the output at most one stack, and plates get made")


func test_an_output_port_skips_a_belt_facing_into_the_machine() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var drill: int = Fx.place(sim, &"drill", Vector2i(10, 0), 1)
	Fx.place(sim, &"belt", Vector2i(12, 0), 3)
	Fx.steps(sim, 100)
	eq([sim.machines.output_inventory(drill).count(&"iron_ore"), sim.belts.count_items()], [2, 0],
		"the drill facing east feeds (12, 0), but that belt runs west into it, so the ore from ticks 40 and 80 stays in the drill")


## Random puts, takes and waits on one smelter, 400 ticks a seed, with 40 of each ore to start.
func _smelter_problems() -> Array[String]:
	var out: Array[String] = []
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		var sim: Sim = Fx.sim(Fx.FREE)
		var sm: int = Fx.place(sim, &"smelter", Vector2i(5, 5))
		sim.backpack.add(&"iron_ore", 40)
		sim.backpack.add(&"copper_ore", 40)
		for _t: int in range(400):
			var roll: int = rng.randi_range(0, 3)
			if roll == 0:
				sim.apply(Cmd.put(sm, SMELT_ITEMS[rng.randi_range(0, 1)], rng.randi_range(1, 12)))
			elif roll == 1:
				sim.apply(Cmd.take(sm, SMELT_ITEMS[rng.randi_range(0, 3)], rng.randi_range(1, 5)))
			sim.step()
			var bad: String = _smelter_problem(sim, sm)
			if bad != "":
				out.append("seed %d tick %d: %s" % [s, sim.tick, bad])
				break
		var plates: int = sim.backpack.count(&"iron_plate") + sim.backpack.count(&"copper_plate") + sim.machines.output_inventory(sm).total()
		if plates == 0:
			out.append("seed %d: no plate in 400 ticks" % s)
	return out


func _smelter_problem(sim: Sim, sm: int) -> String:
	var held: Dictionary = sim.machines.contents(sm)
	var total: int = 0
	for item: StringName in SMELT_ITEMS:
		total += sim.backpack.count(item) + int(held.get(item, 0))
	if total != 80:
		return "%d ore and plates, want 80" % total
	var inv: Inventory = sim.machines.input_inventory(sm)
	if inv.count(&"iron_ore") > 10 or inv.count(&"copper_ore") > 10:
		return "input holds %s, more than 10 batches" % inv.counts()
	if inv.count(&"iron_ore") > 0 and inv.count(&"copper_ore") > 0:
		return "input holds both ores: %s" % inv.counts()
	if sim.machines.output_inventory(sm).total() > 50:
		return "output holds %d, more than one stack" % sim.machines.output_inventory(sm).total()
	return ""
