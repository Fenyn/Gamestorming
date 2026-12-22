extends "res://tests/test_case.gd"
## Garden, well, ordering, the turning hatch, commissions, gold and town unlocks (design doc 10).


func _bed(sim: VesselSim) -> MachineState:
	return find(sim, &"garden_bed")


func test_a_picked_bed_regrows_3_herbs_after_40_seconds() -> void:
	var sim: VesselSim = bare_sim()
	var bed: MachineState = _bed(sim)
	check_eq(int(bed.stock[&"herb"]), 3, "starts grown")
	for i: int in 3:
		check(sim.harvest(bed, 0), "pick %d" % i)
	check(not sim.harvest(bed, 1), "nothing left to pick")
	check_eq(sim.hands.counts[0], 3, "3 herbs in hand")
	check_eq(int(sim.stats.get("harvested:herb", 0)), 3, "counted")
	sim.run_seconds(39.9)
	check(not bed.stock.has(&"herb"), "not regrown before 40 s")
	sim.run_seconds(0.1)
	check_eq(int(bed.stock.get(&"herb", 0)), 3, "regrown at 40 s")


func test_a_part_picked_bed_also_waits_40_seconds() -> void:
	var sim: VesselSim = bare_sim()
	var bed: MachineState = _bed(sim)
	sim.harvest(bed, 0)
	sim.run_seconds(39.9)
	check_eq(int(bed.stock[&"herb"]), 2, "still 2")
	sim.run_seconds(0.1)
	check_eq(int(bed.stock[&"herb"]), 3, "back to 3, not 5")


func test_three_crank_turns_draw_a_flask() -> void:
	var sim: VesselSim = bare_sim()
	var well: MachineState = find(sim, &"well")
	check_eq(sim.turn(well, 2.9), 0, "not yet")
	check_eq(sim.turn(well, 0.1), 1, "a flask at 3 turns")
	check_eq(int(well.outputs[&"water"]), 1, "water waits at the well")
	check(sim.take_output(well, 0), "an empty hand takes it")
	check_eq(sim.hands.ids[0], &"water", "a flask of water")
	sim.turn(well, 3.0 * 12)
	check_eq(int(well.outputs[&"water"]), well.def.slot_capacity, "the well holds 10 flasks")


func test_the_well_feeds_a_pipe() -> void:
	var sim: VesselSim = bare_sim()
	var well: MachineState = find(sim, &"well")
	var tank: MachineState = sim.place(&"tank", Vector3i(8, 0, 10), 2)
	var pipe: LinkState = link(sim, &"copper_pipe", well, 0, tank, 0)
	sim.turn(well, 3.0 * 5)
	sim.run_seconds(10.0)
	check_near(tank.tank.amount + pipe.pool.amount, 5.0, 0.01, "5 flasks went down the pipe")
	check(tank.tank.amount > 4.0, "most of it in the tank")
	check(well.outputs.is_empty(), "the well emptied into the pipe")


# --- the turning hatch --------------------------------------------------------------------------

func test_hatch_sells_at_price_and_each_sale_drops_it_half_a_percent() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = find(sim, &"turning_hatch")
	var coin: int = sim.coin
	sim.hands.add(0, &"tonic", 2)
	check(sim.interact(hatch, 0), "goods go in")
	check(sim.hands.is_empty(0), "the whole stack went")
	check_eq(sim.coin, coin + 12 + 11, "12 for the first, 11.94 for the second")
	check_near(sim.price(&"tonic"), 12.0 * 0.995 * 0.995, 0.0001, "two drops")
	check_eq(int(sim.stats.get("sold:tonic", 0)), 2, "counted")


func test_prices_recover_1_percent_of_base_a_second_and_stop_at_base() -> void:
	var sim: VesselSim = bare_sim()
	sim.prices[&"salt"] = 3.0
	sim.run_seconds(10.0)
	check_near(sim.price(&"salt"), 3.0 + 4.0 * 0.01 * 10.0, 0.001, "0.04 a second")
	sim.run_seconds(60.0)
	check_near(sim.price(&"salt"), 4.0, 0.0001, "no higher than base")


func test_fractions_of_a_coin_add_up() -> void:
	var sim: VesselSim = bare_sim()
	var coin: int = sim.coin
	for i: int in 4:
		sim.pay(0.25)
	check_eq(sim.coin, coin + 1, "four quarters make a coin")


func test_hatch_refuses_what_it_does_not_buy() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = find(sim, &"turning_hatch")
	sim.hands.add(0, &"plant_ash", 3)
	check(not sim.interact(hatch, 0), "ash has no price")
	check_eq(sim.hands.counts[0], 3, "kept")


func test_a_belt_into_the_hatch_sells() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = find(sim, &"turning_hatch")
	var crate: MachineState = sim.place(&"crate", Vector3i(10, 0, 6), 0)
	crate.stock = {&"salt": 5}
	link(sim, &"wooden_belt", crate, 1, hatch, 0)
	var coin: int = sim.coin
	sim.run_seconds(20.0)
	check(crate.stock.is_empty(), "all 5 went")
	check_eq(int(sim.stats.get("sold:salt", 0)), 5, "5 sold")
	check(sim.coin >= coin + 19, "about 20 coin, got %d" % (sim.coin - coin))


# --- letters ------------------------------------------------------------------------------------

func test_letters_arrive_on_time_and_stop_at_three() -> void:
	var sim: VesselSim = bare_sim()
	var ws: WorkshopDef = sim.data.workshop
	sim.run_seconds(ws.first_letter_seconds - 0.1)
	check_eq(sim.letters.size(), 0, "none before the first is due")
	sim.run_seconds(0.1)
	check_eq(sim.letters.size(), 1, "first letter")
	check_eq(sim.letters[0].def.id, &"c1_baker", "in order")
	sim.run_seconds(ws.letter_seconds)
	check_eq(sim.letters.size(), 2, "second after letter_seconds")
	sim.run_seconds(ws.letter_seconds * 3.0)
	check_eq(sim.letters.size(), ws.max_letters, "no more than 3 open")


func test_a_new_letter_waits_its_full_time_after_a_slot_opens() -> void:
	var sim: VesselSim = bare_sim()
	var ws: WorkshopDef = sim.data.workshop
	sim.run_seconds(ws.first_letter_seconds + ws.letter_seconds * 5.0)
	sim.letters.remove_at(0)
	sim.run_seconds(ws.letter_seconds - 1.0)
	check_eq(sim.letters.size(), 2, "the gap stays open for a while")
	sim.run_seconds(1.5)
	check_eq(sim.letters.size(), 3, "then fills")


func test_the_pinned_letter_takes_goods_before_they_are_sold() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = find(sim, &"turning_hatch")
	var letter: Letter = Letter.new(sim.data.commissions[0])
	sim.letters.append(letter)
	sim.pin(letter)
	var coin: int = sim.coin
	sim.hands.add(0, &"salt", 9)
	sim.interact(hatch, 0)
	check_eq(int(letter.got[&"salt"]), 9, "9 toward the letter")
	check_eq(sim.coin, coin, "nothing sold")
	sim.hands.add(0, &"salt", 3)
	sim.interact(hatch, 0)
	check(not sim.letters.has(letter), "filled and gone")
	check(sim.pinned == null, "unpinned")
	check_eq(sim.gold, letter.def.gold, "gold paid")
	check_eq(sim.coin, coin + letter.def.coin + 7, "letter pay plus 2 salt sold for 4 and 3.98")
	check_eq(int(sim.stats.get("commissions", 0)), 1, "counted")


func test_a_pinned_letter_takes_goods_the_hatch_would_not_buy() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = find(sim, &"turning_hatch")
	var soap: CommissionDef = null
	for c: CommissionDef in sim.data.commissions:
		if c.wants.has(&"plant_ash"):
			soap = c
	var letter: Letter = Letter.new(soap)
	sim.letters.append(letter)
	sim.pin(letter)
	sim.hands.add(0, &"plant_ash", 10)
	check(sim.interact(hatch, 0), "ash goes in for the letter")
	check(sim.hands.is_empty(0), "all 10")
	check(not sim.letters.has(letter), "filled")


func test_only_an_open_letter_can_be_pinned() -> void:
	var sim: VesselSim = bare_sim()
	sim.pin(Letter.new(sim.data.commissions[0]))
	check(sim.pinned == null, "not one of the open letters")


# --- orders -------------------------------------------------------------------------------------

func test_an_order_is_paid_at_once_and_arrives_after_20_seconds() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = sim.delivery_hatch()
	var coin: int = sim.coin
	var had: int = int(hatch.stock.get(&"rock_salt", 0))
	check(sim.order({&"rock_salt": 5, &"charcoal": 2}), "posted")
	check_eq(sim.coin, coin - 5 * 3 - 2 * 3, "paid now")
	sim.run_seconds(19.9)
	check_eq(int(hatch.stock.get(&"rock_salt", 0)), had, "not before 20 s")
	sim.run_seconds(0.1)
	check_eq(int(hatch.stock[&"rock_salt"]), had + 5, "rock salt arrived")
	check_eq(int(hatch.stock[&"charcoal"]), 2, "charcoal arrived")
	check(sim.deliveries.is_empty(), "nothing left on the way")


func test_a_belt_from_the_delivery_hatch_carries_only_what_its_machine_takes() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = sim.delivery_hatch()
	hatch.selected = &"wood"
	var dis: MachineState = sim.place(&"dissolver", Vector3i(5, 0, 4), 0)
	var belt: LinkState = link(sim, &"wooden_belt", hatch, 0, dis, 0)
	sim.run_seconds(15.0)
	check_eq(int(dis.inputs.get(&"rock_salt", 0)), 3, "all 3 rock salt went in")
	check(not belt.item_ids.has(&"wood"), "no wood on the belt")
	check_eq(int(hatch.stock[&"wood"]), 10, "wood stays")


func test_an_order_waits_at_a_full_delivery_hatch() -> void:
	var sim: VesselSim = bare_sim()
	var hatch: MachineState = sim.delivery_hatch()
	hatch.stock = {&"wood": hatch.def.slot_capacity - 2}
	sim.order({&"wood": 5})
	sim.run_seconds(20.0)
	check_eq(VesselSim.crate_total(hatch), hatch.def.slot_capacity, "filled to the top")
	check_eq(sim.deliveries.size(), 1, "3 still waiting")
	hatch.stock[&"wood"] = 10
	sim.tick()
	check_eq(int(hatch.stock[&"wood"]), 13, "the rest came in")
	check(sim.deliveries.is_empty(), "done")


func test_orders_need_the_coin_and_an_open_page() -> void:
	var sim: VesselSim = bare_sim()
	check_eq(sim.can_order({&"cinnabar": 1}), VesselSim.Fit.LOCKED, "Minerals page is shut")
	check_eq(sim.can_order({}), VesselSim.Fit.NOTHING_THERE, "an empty slip")
	sim.coin = 2
	check_eq(sim.can_order({&"rock_salt": 1}), VesselSim.Fit.CANT_AFFORD, "too poor")
	check(not sim.order({&"rock_salt": 1}), "refused")
	check_eq(sim.coin, 2, "nothing paid")


# --- town unlocks -------------------------------------------------------------------------------

func test_town_unlocks_cost_gold() -> void:
	var sim: VesselSim = bare_sim()
	check_eq(sim.can_buy_town(&"minerals_page"), VesselSim.Fit.CANT_AFFORD, "no gold")
	sim.gold = 5
	check(sim.buy_town(&"minerals_page"), "bought")
	check_eq(sim.gold, 2, "3 gold spent")
	check_eq(sim.can_buy_town(&"minerals_page"), VesselSim.Fit.OWNED, "once")
	check_eq(sim.catalogue_price(&"cinnabar"), 8, "cinnabar on sale")
	check_eq(sim.can_order({&"cinnabar": 1}), VesselSim.Fit.OK, "can order it")


func test_bulk_crates_take_15_percent_off_each_lot_of_20() -> void:
	var sim: VesselSim = bare_sim()
	check_eq(sim.order_cost(&"rock_salt", 25), 75, "full price before")
	sim.town[&"bulk_crates"] = true
	check_eq(sim.order_cost(&"rock_salt", 20), 51, "20 x 3 less 15%")
	check_eq(sim.order_cost(&"rock_salt", 25), 51 + 15, "the 5 over pay full price")
	check_eq(sim.order_cost(&"rock_salt", 19), 57, "under a lot pays full price")


func test_night_carter_delivers_in_8_seconds() -> void:
	var sim: VesselSim = bare_sim()
	sim.town[&"night_carter"] = true
	sim.order({&"wood": 1})
	sim.run_seconds(8.0)
	check_eq(int(sim.delivery_hatch().stock[&"wood"]), 11, "arrived at 8 s")


func test_the_contract_crate_sells_one_item_every_2_seconds_at_80_percent() -> void:
	var sim: VesselSim = bare_sim()
	var crate: MachineState = find(sim, &"contract_crate")
	sim.hands.add(0, &"tonic", 3)
	check(not sim.interact(crate, 0), "shut until the contract is bought")
	sim.town[&"apothecary_contract"] = true
	check(sim.interact(crate, 0), "open now")
	var coin: int = sim.coin
	sim.run_seconds(1.9)
	check_eq(int(crate.stock[&"tonic"]), 3, "none sold before 2 s")
	sim.run_seconds(0.1)
	check_eq(int(crate.stock[&"tonic"]), 2, "one sold at 2 s")
	check_eq(sim.coin, coin + 9, "12 x 0.8 = 9.6")
	sim.run_seconds(4.0)
	check(crate.stock.is_empty(), "all sold by 6 s")
	check_eq(int(sim.stats.get("sold:tonic", 0)), 3, "counted as sales")
