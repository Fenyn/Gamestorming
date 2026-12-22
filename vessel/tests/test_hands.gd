extends "res://tests/test_case.gd"

const HERB_BASKET: Vector3i = Vector3i(1, 0, 1)
const WOOD_PILE: Vector3i = Vector3i(3, 0, 1)


func test_supply_fills_one_stack_and_takes_it_back() -> void:
	var sim: VesselSim = new_sim()
	var basket: MachineState = sim.at(HERB_BASKET)
	check(sim.interact(basket, 0), "took")
	check_eq(sim.hands.ids[0], &"herb", "herb in hand")
	check_eq(sim.hands.counts[0], 10, "one stack of 10")
	check(sim.interact(basket, 0), "put back")
	check(sim.hands.is_empty(0), "hand empty")


func test_supply_refuses_a_hand_holding_something_else() -> void:
	var sim: VesselSim = new_sim()
	sim.interact(sim.at(WOOD_PILE), 0)
	check(not sim.interact(sim.at(HERB_BASKET), 0), "wood hand at herb basket")
	check_eq(sim.hands.ids[0], &"wood", "still wood")


func test_two_hands_hold_two_stacks() -> void:
	var sim: VesselSim = new_sim()
	sim.interact(sim.at(HERB_BASKET), 0)
	sim.interact(sim.at(WOOD_PILE), 1)
	check_eq(sim.hands.ids, [&"herb", &"wood"] as Array[StringName], "herb left, wood right")


func test_feed_calcinator_then_take_ash() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	sim.interact(sim.at(HERB_BASKET), 0)
	check(sim.interact(calc, 0), "insert")
	check_eq(int(calc.inputs.get(&"herb", 0)), 10, "10 herb in")
	check(sim.hands.is_empty(0), "hand emptied")
	calc.outputs[&"plant_ash"] = 3
	check(sim.interact(calc, 0, VesselSim.Port.OUTPUT), "take")
	check_eq(sim.hands.ids[0], &"plant_ash", "ash in hand")
	check_eq(sim.hands.counts[0], 3, "3 ash")
	check(not calc.outputs.has(&"plant_ash"), "output emptied")


func test_input_slot_caps_at_10() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.inputs[&"herb"] = 7
	sim.interact(sim.at(HERB_BASKET), 0)
	sim.interact(calc, 0)
	check_eq(int(calc.inputs[&"herb"]), 10, "slot full")
	check_eq(sim.hands.counts[0], 7, "rest stays in hand")


func test_hand_stack_caps_at_10_when_taking() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.outputs[&"plant_ash"] = 10
	sim.hands.add(0, &"plant_ash", 6)
	sim.interact(calc, 0, VesselSim.Port.OUTPUT)
	check_eq(sim.hands.counts[0], 10, "hand full")
	check_eq(int(calc.outputs[&"plant_ash"]), 6, "rest stays in output")


func test_calcinator_refuses_wood() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	sim.interact(sim.at(WOOD_PILE), 0)
	check(not sim.interact(calc, 0), "refused")
	check(calc.inputs.is_empty(), "nothing in")


func test_firebox_takes_wood_by_hand_not_herb() -> void:
	var sim: VesselSim = new_sim()
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(6, 0, 5), 0)
	sim.interact(sim.at(HERB_BASKET), 0)
	check(not sim.interact(fb, 0), "herb refused")
	sim.interact(sim.at(WOOD_PILE), 1)
	check(sim.interact(fb, 1), "wood in")
	check_eq(fb.fuel_count, 10, "10 wood")
	check(sim.hands.is_empty(1), "hand emptied")


func test_crate_holds_a_mix_and_hands_back_the_selection() -> void:
	var sim: VesselSim = new_sim()
	var crate: MachineState = sim.place(&"crate", Vector3i(6, 0, 5), 0)
	sim.interact(sim.at(HERB_BASKET), 0)
	sim.interact(sim.at(WOOD_PILE), 1)
	check(sim.interact(crate, 0), "herb in")
	check(sim.interact(crate, 1), "wood in")
	check_eq(crate.stock, {&"herb": 10, &"wood": 10}, "mixed")
	check_eq(crate.selected, &"wood", "last deposit is selected")
	sim.cycle_crate(crate, 1)
	check_eq(crate.selected, &"herb", "cycled")
	sim.interact(crate, 0)
	check_eq(sim.hands.ids[0], &"herb", "herb taken")
	check(not crate.stock.has(&"herb"), "herb gone from crate")


func test_crate_holds_50_in_all() -> void:
	var sim: VesselSim = new_sim()
	var crate: MachineState = sim.place(&"crate", Vector3i(6, 0, 5), 0)
	crate.stock[&"wood"] = 45
	sim.interact(sim.at(HERB_BASKET), 0)
	sim.interact(crate, 0)
	check_eq(int(crate.stock[&"herb"]), 5, "only 5 fit")
	check_eq(sim.hands.counts[0], 5, "rest stays in hand")
	check(not sim.interact(crate, 0), "full crate refuses")


