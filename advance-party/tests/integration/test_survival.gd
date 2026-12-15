extends "res://tests/support/test_case.gd"
## Golden scenarios for core/survival.gd (wave 2, builder D). Fixture (design 10): air 180 s, water
## 600 s, food 900 s; blackout 10 s after air runs out; refills cost 1 oxygen a second of air and
## 100 water a full water meter; the lander holds 2,400 oxygen and 400 water; a ration is 900 s of
## food; empty water or food slows to 0.6. 20 ticks a second.

const Fx = preload("res://tests/support/fixtures.gd")
const OPTS: Dictionary = {"all_unlocked": true}
## Air lasts 1 s, so a blackout comes on tick 220.
const SHORT_AIR: Dictionary = {"rules": {"survival": {"air_seconds": 1}}}


func _seconds(sim: Sim, meter: String) -> float:
	return float(sim.meters()[meter]["seconds"])


func test_meters_start_full_and_on() -> void:
	if needs([Survival]):
		return
	eq(Fx.sim(OPTS).meters(), {
		"air": {"on": true, "seconds": 180.0, "full_seconds": 180.0, "empty": false},
		"water": {"on": true, "seconds": 600.0, "full_seconds": 600.0, "empty": false},
		"food": {"on": true, "seconds": 900.0, "full_seconds": 900.0, "empty": false},
	}, "three full meters")


func test_air_runs_out_at_180_seconds_and_the_blackout_follows_10_seconds_later() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	sim.backpack.add(&"iron_plate", 10)
	sim.backpack.add(&"gear", 5)
	Fx.steps(sim, 3599)
	near(_seconds(sim, "air"), 0.05, 1e-9, "one tick of air left at tick 3599")
	sim.drain_events()
	sim.step()
	eq(Fx.of_type(sim.drain_events(), Events.METER_EMPTY).map(func(e: Dictionary) -> String: return str(e["meter"])), ["air"], "air empties on tick 3600")
	Fx.steps(sim, 190)
	sim.apply(Cmd.craft(&"gear", 2))
	Fx.steps(sim, 9)
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT), [], "no blackout at tick 3799")
	sim.step()
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT), [{"type": Events.BLACKOUT, "tick": 3800, "pack": 1, "items": {&"iron_plate": 10, &"gear": 5}}],
		"tick 3800: the pack holds the backpack and the 4 plates the gear job held")
	eq([sim.backpack.is_empty(), sim.craft_queue()], [true, []], "the backpack and the craft queue are empty")
	eq([_seconds(sim, "air"), _seconds(sim, "water"), _seconds(sim, "food")], [180.0, 600.0, 710.0], "air and water fill in full on waking; food does not")
	eq([sim.machines.fluid_amount(sim.lander_id(), &"oxygen"), sim.machines.fluid_amount(sim.lander_id(), &"water")], [2400.0, 400.0], "waking takes nothing from the lander's stock")


func test_a_pack_comes_back_whole_when_it_fits() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"iron_plate", 10)
	sim.backpack.add(&"gear", 5)
	Fx.steps(sim, 220)
	eq(sim.dropped_packs().map(func(p: Dictionary) -> int: return p["id"]), [1], "one pack after the blackout")
	sim.drain_events()
	var r: Dictionary = sim.apply(Cmd.recover_pack(1))
	eq([r["moved"], r["emptied"], sim.dropped_packs()], [{&"iron_plate": 10, &"gear": 5}, true, []], "everything comes back and the pack is gone")
	eq(Fx.of_type(sim.drain_events(), Events.PACK_RECOVERED).size(), 1, "one pack_recovered event")


func test_a_pack_keeps_what_does_not_fit() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"iron_plate", 40)
	Fx.steps(sim, 220)
	sim.backpack.add(&"copper_plate", 1150)
	sim.backpack.add(&"iron_plate", 30)
	var r: Dictionary = sim.apply(Cmd.recover_pack(1))
	eq([r["moved"], r["emptied"], sim.dropped_packs()[0]["items"]], [{&"iron_plate": 20}, false, {&"iron_plate": 20}], "the last slot takes 20 of 40 plates; 20 stay in the pack")
	sim.backpack.remove(&"copper_plate", 50)
	eq(sim.apply(Cmd.recover_pack(1))["emptied"], true, "a second try takes the rest")


## Bug caught: a blackout drops the pack but mining runs on into the emptied backpack, or stops
## with no event or another reason (review finding F).
func test_a_blackout_stops_mining_with_reason_blackout() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	eq(sim.apply(Cmd.mine(Vector2i(10, 0)))["ok"], true, "mining the iron deposit at (10, 0)")
	Fx.steps(sim, 219)
	eq(Fx.of_type(sim.drain_events(), Events.MINING_STOPPED), [], "still mining on tick 219")
	sim.step()
	eq(Fx.of_type(sim.drain_events(), Events.MINING_STOPPED).map(func(e: Dictionary) -> StringName: return e["reason"]), [&"blackout"],
		"the blackout on tick 220 stops it")
	Fx.steps(sim, 40)
	eq(sim.backpack.count(&"iron_ore"), 0, "the ore went into the pack and no more is mined")


func test_each_blackout_drops_its_own_pack_and_an_empty_one_drops_none() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	Fx.steps(sim, 220)
	eq([Fx.of_type(sim.drain_events(), Events.BLACKOUT)[0]["pack"], sim.dropped_packs()], [0, []], "nothing carried, no pack")
	sim.backpack.add(&"gear", 1)
	Fx.steps(sim, 220)
	sim.backpack.add(&"wire", 1)
	Fx.steps(sim, 220)
	eq(sim.dropped_packs().map(func(p: Dictionary) -> Dictionary: return p["items"]), [{&"gear": 1}, {&"wire": 1}], "two blackouts, two packs")


func test_a_pack_position_is_kept_as_given() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"gear", 1)
	Fx.steps(sim, 220)
	eq(sim.dropped_packs()[0]["position"], [], "no position until the player scene sets one")
	eq([sim.apply(Cmd.set_pack_position(1, [3.5, 0.0, -2.0]))["ok"], sim.apply(Cmd.set_pack_position(9, [0.0]))["error"]], [true, Cmd.UNKNOWN_PACK], "pack 1 exists, pack 9 does not")
	eq(sim.dropped_packs()[0]["position"], [3.5, 0.0, -2.0], "the position comes back unchanged")


func test_a_meter_switched_off_never_drains() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	sim.apply(Cmd.set_survival(false, true, true))
	Fx.steps(sim, 4000)
	eq([_seconds(sim, "air"), Fx.of_type(sim.drain_events(), Events.BLACKOUT)], [180.0, []], "air off for 4,000 ticks: still 180 s, no blackout")


func test_a_meter_switched_off_keeps_its_value() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	Fx.steps(sim, 100)
	sim.apply(Cmd.set_survival(false, true, true))
	Fx.steps(sim, 1000)
	eq(_seconds(sim, "air"), 175.0, "5 s used before it went off, none after")
	sim.apply(Cmd.set_survival(true, true, true))
	Fx.steps(sim, 100)
	eq(_seconds(sim, "air"), 170.0, "on again, it drains again")


func test_refill_tops_up_from_the_lander() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	eq(sim.apply(Cmd.refill())["error"], Cmd.NOTHING_TO_REFILL, "full meters need nothing")
	Fx.steps(sim, 200)
	var r: Dictionary = sim.apply(Cmd.refill())
	eq([r["air_s"], r["water_s"], _seconds(sim, "air"), _seconds(sim, "water")], [10.0, 10.0, 180.0, 600.0], "10 s of each go back in")
	eq(sim.machines.fluid_amount(sim.lander_id(), &"oxygen"), 2390.0, "10 oxygen")
	near(sim.machines.fluid_amount(sim.lander_id(), &"water"), 400.0 - 100.0 / 60.0, 1e-9, "10 s of 600 s is 1/60 of 100 water")


func test_refill_from_an_empty_lander_is_refused() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"lander_stock": {"oxygen": 0, "water": 0}}})
	Fx.steps(sim, 200)
	eq(sim.apply(Cmd.refill())["error"], Cmd.LANDER_EMPTY, "no oxygen and no water")


## Bug caught: sound and the visor miss a refill, get the seconds wrong, or hear one for a refill
## the Sim refused.
func test_a_refill_sends_refilled_with_the_seconds_added_and_a_refused_one_sends_nothing() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	sim.drain_events()
	sim.apply(Cmd.refill())
	eq(sim.drain_events(), [], "nothing_to_refill at the start: no event")
	Fx.steps(sim, 200)
	sim.drain_events()
	sim.apply(Cmd.refill())
	eq(sim.drain_events(), [{"type": Events.REFILLED, "tick": 200, "air_s": 10.0, "water_s": 10.0}], "10 s of air and 10 s of water after 200 ticks")
	var empty: Sim = Fx.sim(OPTS, {"rules": {"lander_stock": {"oxygen": 0, "water": 0}}})
	Fx.steps(empty, 200)
	empty.drain_events()
	empty.apply(Cmd.refill())
	eq(empty.drain_events(), [], "lander_empty: no event")


func test_eating_sends_ate_with_the_seconds_added_and_a_refused_meal_sends_nothing() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	sim.backpack.add(&"ration", 1)
	sim.drain_events()
	sim.apply(Cmd.eat())
	eq(sim.drain_events(), [], "food_full: no event")
	Fx.steps(sim, 100)
	sim.drain_events()
	sim.apply(Cmd.eat())
	eq(sim.drain_events(), [{"type": Events.ATE, "tick": 100, "food_s": 5.0}], "at 895 s the ration fills only the 5 s missing")
	sim.backpack.add(&"ration", 1)
	sim.apply(Cmd.eat())
	eq(sim.drain_events(), [], "food_full again: no event")
	sim.apply(Cmd.set_survival(true, true, false))
	sim.drain_events()
	sim.apply(Cmd.eat())
	eq(sim.drain_events(), [], "meter_off: no event")
	sim.apply(Cmd.set_survival(true, true, true))
	Fx.steps(sim, 20)
	sim.backpack.clear()
	sim.drain_events()
	sim.apply(Cmd.eat())
	eq(sim.drain_events(), [], "no_ration: no event")


func test_eating_a_ration() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	sim.backpack.add(&"ration", 1)
	eq(sim.apply(Cmd.eat())["error"], Cmd.FOOD_FULL, "a full meter refuses food")
	Fx.steps(sim, 100)
	eq([sim.apply(Cmd.eat())["ok"], _seconds(sim, "food"), sim.backpack.count(&"ration")], [true, 900.0, 0], "eating at 895 s fills to 900 and uses the ration")
	Fx.steps(sim, 100)
	eq(sim.apply(Cmd.eat())["error"], Cmd.NO_RATION, "no ration left")
	sim.apply(Cmd.set_survival(true, true, false))
	eq(sim.apply(Cmd.eat())["error"], Cmd.METER_OFF, "food off")


func test_empty_water_slows_the_pioneer() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"survival": {"water_seconds": 1}}})
	Fx.steps(sim, 19)
	eq([sim.move_factor(), sim.can_sprint()], [1.0, true], "one tick of water left")
	sim.step()
	eq([sim.move_factor(), sim.can_sprint()], [0.6, false], "water at 0: 0.6 speed, no sprint")
	sim.apply(Cmd.set_survival(true, false, true))
	eq([sim.move_factor(), sim.can_sprint()], [1.0, true], "with water off its empty meter does not count")


func test_soft_suit_raises_air_capacity_but_adds_no_air() -> void:
	if needs([Planet, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"planet": {"start": {"pressure_kpa": 6.3, "dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}})
	Fx.steps(sim, 2)
	var air: Dictionary = sim.meters()["air"]
	eq([air["full_seconds"], air["seconds"]], [360.0, 179.9], "Soft suit fired on tick 1: the tank is 360 s, the air in it is still 180 s less 2 ticks")


func test_a_blackout_with_an_empty_lander_does_not_repeat() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"survival": {"air_seconds": 1}, "lander_stock": {"oxygen": 0, "water": 0}}})
	Fx.steps(sim, 220)
	eq([Fx.of_type(sim.drain_events(), Events.BLACKOUT).size(), _seconds(sim, "air")], [1, 1.0], "tick 220: the blackout fills air to 1 s although the lander is empty")
	Fx.steps(sim, 219)
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT), [], "air runs out on tick 240; 200 more ticks make the next blackout, so none on tick 439")
	sim.step()
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT).size(), 1, "the second blackout is on tick 440")


func test_a_blackout_does_not_fill_a_meter_that_is_off() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	Fx.steps(sim, 50)
	sim.apply(Cmd.set_survival(true, false, true))
	Fx.steps(sim, 170)
	eq([_seconds(sim, "air"), _seconds(sim, "water")], [1.0, 597.5], "blackout on tick 220 fills air; water went off at 597.5 s and stays there")


func test_refilling_air_resets_the_blackout_countdown() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	Fx.steps(sim, 120)
	sim.apply(Cmd.refill())
	Fx.steps(sim, 219)
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT), [], "refill at tick 120; air is gone on tick 140; 200 more ticks make tick 340, so none on 339")
	sim.step()
	eq(Fx.of_type(sim.drain_events(), Events.BLACKOUT).size(), 1, "blackout on tick 340, not 240")


func test_refill_gives_what_the_stock_allows() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"lander_stock": {"oxygen": 5, "water": 400}}})
	Fx.steps(sim, 200)
	var r: Dictionary = sim.apply(Cmd.refill())
	eq([r["air_s"], r["water_s"], _seconds(sim, "air"), _seconds(sim, "water")], [5.0, 10.0, 175.0, 600.0], "5 oxygen buy 5 s of the 10 s missing; water is filled")
	eq(sim.machines.fluid_amount(sim.lander_id(), &"oxygen"), 0.0, "all the oxygen went")


func test_refill_skips_a_meter_that_is_off() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS)
	Fx.steps(sim, 200)
	sim.apply(Cmd.set_survival(false, true, true))
	var r: Dictionary = sim.apply(Cmd.refill())
	eq([r["air_s"], r["water_s"], _seconds(sim, "air")], [0.0, 10.0, 170.0], "air is off: only water is filled and air stays at 170 s")
	eq(sim.apply(Cmd.refill())["error"], Cmd.NOTHING_TO_REFILL, "water is full and air is off: nothing to refill")


func test_a_ration_adds_its_own_seconds_without_filling_the_meter() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"survival": {"food_per_ration_seconds": 5}}})
	sim.backpack.add(&"ration", 1)
	Fx.steps(sim, 400)
	sim.apply(Cmd.eat())
	eq(_seconds(sim, "food"), 885.0, "880 s left plus a 5 s ration")


func test_an_empty_meter_raises_one_event_and_empty_food_slows_too() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"rules": {"survival": {"food_seconds": 1, "water_seconds": 1}}})
	Fx.steps(sim, 100)
	eq(Fx.of_type(sim.drain_events(), Events.METER_EMPTY).map(func(e: Dictionary) -> String: return str(e["meter"])), ["water", "food"], "each meter empties once, on tick 20, water first")
	eq([sim.move_factor(), sim.can_sprint(), sim.meters()["food"]["empty"]], [0.6, false, true], "both empty still slow to 0.6, not 0.36")
	sim.apply(Cmd.set_survival(true, false, true))
	eq(sim.move_factor(), 0.6, "food alone still slows")
	sim.apply(Cmd.set_survival(true, false, false))
	eq(sim.move_factor(), 1.0, "water and food off: full speed")


func test_a_pack_that_does_not_fit_stays_and_ids_are_not_reused() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"gear", 1)
	Fx.steps(sim, 220)
	sim.backpack.add(&"copper_plate", 1200)
	sim.drain_events()
	var r: Dictionary = sim.apply(Cmd.recover_pack(1))
	eq([r["error"], sim.dropped_packs()[0]["items"], sim.drain_events()], [Cmd.BACKPACK_FULL, {&"gear": 1}, []], "a full backpack takes nothing: the pack and the event list are unchanged")
	eq(sim.apply(Cmd.recover_pack(7))["error"], Cmd.UNKNOWN_PACK, "pack 7 does not exist")
	sim.backpack.remove(&"copper_plate", 1200)
	sim.apply(Cmd.recover_pack(1))
	sim.backpack.add(&"wire", 1)
	Fx.steps(sim, 220)
	eq(sim.dropped_packs().map(func(p: Dictionary) -> int: return p["id"]), [2], "the next pack is 2 although pack 1 was deleted")


func test_the_blackout_countdown_survives_save_and_load() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"gear", 1)
	Fx.steps(sim, 100)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	Fx.steps(back, 119)
	eq(Fx.of_type(back.drain_events(), Events.BLACKOUT), [], "100 ticks into the countdown: no blackout on tick 219")
	back.step()
	eq(Fx.of_type(back.drain_events(), Events.BLACKOUT).size(), 1, "the loaded game blacks out on tick 220 like the original")


func test_a_bigger_tank_is_filled_by_a_refill() -> void:
	if needs([Planet, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, {"planet": {"start": {"pressure_kpa": 6.3, "dry_ice_kpa": 0}, "leak": {"fraction_per_minute": 0}}})
	Fx.steps(sim, 2)
	var r: Dictionary = sim.apply(Cmd.refill())
	eq([r["air_s"], _seconds(sim, "air")], [180.1, 360.0], "refill fills the 360 s tank: 180.1 s added to 179.9 s")


func test_meters_and_packs_survive_save_and_load() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim(OPTS, SHORT_AIR)
	sim.backpack.add(&"gear", 3)
	Fx.steps(sim, 230)
	sim.apply(Cmd.set_pack_position(1, [1.0, 2.0, 3.0]))
	sim.apply(Cmd.set_survival(true, false, true))
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq([back.meters(), back.dropped_packs()], [sim.meters(), sim.dropped_packs()], "meters, toggles and the pack come back")
	Fx.steps(sim, 300)
	Fx.steps(back, 300)
	eq(back.meters(), sim.meters(), "and drain the same")
