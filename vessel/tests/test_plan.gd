extends "res://tests/test_case.gd"
## plan(m, h) drives the per-hand prompt. It must match what interact(m, h) then does.

const HERB_BASKET: Vector3i = Vector3i(1, 0, 1)
const OUT: VesselSim.Port = VesselSim.Port.OUTPUT
const BODY: VesselSim.Port = VesselSim.Port.BODY
const WORK: VesselSim.Port = VesselSim.Port.WORK


func test_body_takes_inputs_and_tray_gives_outputs() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.outputs[&"plant_ash"] = 2
	sim.hands.add(0, &"herb", 10)
	check_eq(sim.plan(calc, 0, OUT)["act"], VesselSim.Act.NONE, "tray takes no herb")
	check_eq(sim.plan(calc, 1, BODY)["act"], VesselSim.Act.NONE, "body gives no ash")
	sim.interact(calc, 0, BODY)
	check_eq(int(calc.inputs[&"herb"]), 10, "herb went in")
	check(sim.interact(calc, 0, BODY), "empty hand takes herb back from a vessel")
	check_eq(sim.hands.ids[0], &"herb", "herb back in hand")
	check_eq(int(calc.outputs[&"plant_ash"]), 2, "ash stayed in the tray")


func test_mortar_body_press_moves_nothing_with_an_empty_hand() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(8, 0, 5), 0)
	mortar.inputs[&"herb"] = 3
	mortar.outputs[&"crushed_herb"] = 2
	check(not sim.interact(mortar, 0, WORK), "press at the bowl moves nothing")
	check(sim.hands.is_empty(0) and sim.can_work(mortar, 0, WORK), "hand still empty, can grind")
	check(sim.interact(mortar, 0, OUT), "press at the tray")
	check_eq(sim.hands.ids[0], &"crushed_herb", "took crushed herb")
	check_eq(int(mortar.inputs[&"herb"]), 3, "herb stays in the bowl")


func test_plan_matches_interact_and_moves_nothing() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.outputs[&"plant_ash"] = 2
	sim.hands.add(0, &"herb", 10)
	check_eq(sim.plan(calc, 0), {"act": VesselSim.Act.PUT, "item": &"herb"}, "left puts herb")
	check_eq(sim.plan(calc, 1, OUT), {"act": VesselSim.Act.TAKE, "item": &"plant_ash"}, "right takes ash")
	check_eq(sim.hands.counts, [10, 0] as Array[int], "plan moved nothing")
	check(calc.inputs.is_empty() and int(calc.outputs[&"plant_ash"]) == 2, "machine unchanged")
	sim.interact(calc, 1, OUT)
	check_eq(sim.hands.ids[1], &"plant_ash", "right hand took the ash")
	check_eq(sim.hands.counts[0], 10, "left hand untouched")


func test_plan_none_when_hand_cannot_act() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	sim.hands.add(0, &"wood", 10)
	check_eq(sim.plan(calc, 0)["act"], VesselSim.Act.NONE, "calcinator takes no wood")
	check(not sim.interact(calc, 0), "interact agrees")


func test_only_an_empty_hand_at_a_work_part_starts_work() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(8, 0, 5), 0)
	sim.hands.add(0, &"herb", 3)
	check(not sim.can_work(mortar, 0, WORK), "left holds herb, can't work")
	check(sim.can_work(mortar, 1, WORK), "right is empty, can work")
	check(not sim.can_work(mortar, 1, BODY), "not at a work part")
	check(not sim.can_work(null, 1, WORK), "nothing aimed")


func test_a_press_at_a_work_part_moves_nothing() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(8, 0, 5), 0)
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(4, 0, 5), 0)
	fb.fuel = &"wood"
	fb.fuel_count = 3
	sim.hands.add(0, &"herb", 3)
	check(not sim.interact(mortar, 0, WORK), "herb stays in hand at the bowl")
	check(mortar.inputs.is_empty(), "bowl empty")
	check(not sim.interact(fb, 1, WORK), "empty hand at the door leaves the wood")
	check_eq(fb.fuel_count, 3, "wood still in")
	check(sim.interact(fb, 1, BODY), "empty hand at the body takes wood")


func test_put_one_moves_a_single_log_or_herb() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(8, 0, 5), 0)
	var fb: MachineState = sim.place(&"firebox_1x1", Vector3i(4, 0, 5), 0)
	sim.hands.add(0, &"herb", 3)
	sim.hands.add(1, &"wood", 2)
	check_eq(sim.hand_to_put(mortar), 0, "left hand has herb for the bowl")
	check_eq(sim.hand_to_put(fb), 1, "right hand has wood for the fire")
	check(sim.put_one(mortar, 0), "one herb in")
	check_eq(int(mortar.inputs[&"herb"]), 1, "1 herb in the bowl")
	check_eq(sim.hands.counts[0], 2, "2 left in hand")
	check(not sim.put_one(mortar, 1), "wood refused by the bowl")
	sim.put_one(fb, 1)
	sim.put_one(fb, 1)
	check_eq(fb.fuel_count, 2, "2 logs in")
	check(sim.hands.is_empty(1), "right hand emptied")
	check_eq(sim.hand_to_put(fb), -1, "no hand has wood now")


func test_put_one_respects_the_slot_cap() -> void:
	var sim: VesselSim = new_sim()
	var mortar: MachineState = sim.place(&"mortar_bench", Vector3i(8, 0, 5), 0)
	mortar.inputs[&"herb"] = 10
	sim.hands.add(0, &"herb", 3)
	check(not sim.put_one(mortar, 0), "full bowl refuses")
	check_eq(sim.hands.counts[0], 3, "hand keeps its herb")


func test_take_output_and_hand_to_take() -> void:
	var sim: VesselSim = new_sim()
	var calc: MachineState = sim.place(&"calcinator", Vector3i(6, 0, 5), 0)
	calc.outputs[&"plant_ash"] = 4
	sim.hands.add(0, &"herb", 3)
	check_eq(sim.hand_to_take(calc), 1, "the empty right hand takes")
	check(sim.take_output(calc, 1), "scooped")
	check_eq(sim.hands.counts[1], 4, "4 ash in hand")
	check_eq(sim.hand_to_take(calc), -1, "nothing left to take")


func test_supply_tops_up_then_puts_back_when_full() -> void:
	var sim: VesselSim = new_sim()
	var basket: MachineState = sim.at(HERB_BASKET)
	sim.hands.add(0, &"herb", 4)
	check_eq(sim.plan(basket, 0)["act"], VesselSim.Act.TAKE, "part stack tops up")
	sim.interact(basket, 0)
	check_eq(sim.hands.counts[0], 10, "topped up to 10")
	check_eq(sim.plan(basket, 0)["act"], VesselSim.Act.PUT, "full stack puts back")
	sim.interact(basket, 0)
	check(sim.hands.is_empty(0), "put back")
