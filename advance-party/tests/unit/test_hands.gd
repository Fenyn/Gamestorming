extends "res://tests/support/test_case.gd"
## The hand-craft queue (design section 6): inputs leave the backpack when queued, the head job
## alone runs, a craft takes its recipe time, a finished craft waits for backpack room, cancelling
## returns unfinished inputs. Fixture gear: 2 iron plate -> 1 gear in 1 s (20 ticks); wire:
## 1 copper plate -> 2 wire in 1 s.

const Fx = preload("res://tests/support/fixtures.gd")


func _sim() -> Sim:
	return Fx.sim({"all_unlocked": true})


func test_queueing_takes_every_input_at_once() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 7)
	var r: Dictionary = sim.apply(Cmd.craft(&"gear", 3))
	eq([r["ok"], r["index"]], [true, 0], "3 gears from 7 plates are accepted as job 0")
	eq(sim.backpack.count(&"iron_plate"), 1, "6 plates leave the backpack at once, 1 stays")
	eq(sim.craft_queue(), [{"recipe": &"gear", "count": 3, "progress": 0.0}], "the queue shows one job of 3 at 0")


func test_a_craft_finishes_on_its_twentieth_tick_and_not_before() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 6)
	sim.apply(Cmd.craft(&"gear", 3))
	sim.drain_events()
	Fx.steps(sim, 19)
	eq(sim.backpack.count(&"gear"), 0, "no gear after 19 ticks")
	near(float(sim.craft_queue()[0]["progress"]), 0.95, 1e-9, "the head job is 19/20 done")
	sim.step()
	eq(sim.backpack.count(&"gear"), 1, "the first gear lands on tick 20")
	Fx.steps(sim, 40)
	eq(sim.backpack.count(&"gear"), 3, "the third lands on tick 60")
	eq(sim.craft_queue(), [], "and the queue is empty")
	var done: Array[Dictionary] = Fx.of_type(sim.drain_events(), Events.CRAFT_DONE)
	eq(done.map(func(e: Dictionary) -> int: return e["tick"]), [20, 40, 60], "craft_done events at ticks 20, 40 and 60")
	eq(done[0]["items"], {&"gear": 1}, "each names the items made")


func test_only_the_head_job_runs() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 2)
	sim.backpack.add(&"copper_plate", 1)
	sim.apply(Cmd.craft(&"gear", 1))
	sim.apply(Cmd.craft(&"wire", 1))
	Fx.steps(sim, 20)
	eq([sim.backpack.count(&"gear"), sim.backpack.count(&"wire")], [1, 0], "after 20 ticks the gear is done and the wire has not started")
	Fx.steps(sim, 20)
	eq(sim.backpack.count(&"wire"), 2, "the wire job runs next and gives 2 wire at tick 40")


func test_cancel_returns_the_inputs_of_unfinished_crafts_only() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 6)
	sim.apply(Cmd.craft(&"gear", 3))
	Fx.steps(sim, 30)
	var r: Dictionary = sim.apply(Cmd.cancel_craft(0))
	eq([r["ok"], r["returned"]], [true, {&"iron_plate": 4}], "one gear is made and one half done; cancel returns 4 plates")
	eq([sim.backpack.count(&"iron_plate"), sim.backpack.count(&"gear")], [4, 1], "the backpack holds 4 plates and the 1 finished gear")
	Fx.steps(sim, 40)
	eq(sim.backpack.count(&"gear"), 1, "nothing more is made")


func test_cancel_of_a_later_job_leaves_the_head_running() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 2)
	sim.backpack.add(&"copper_plate", 3)
	sim.apply(Cmd.craft(&"gear", 1))
	sim.apply(Cmd.craft(&"wire", 3))
	Fx.steps(sim, 10)
	eq(sim.apply(Cmd.cancel_craft(1))["returned"], {&"copper_plate": 3}, "the wire job returns its 3 copper plates")
	Fx.steps(sim, 10)
	eq(sim.backpack.count(&"gear"), 1, "the gear still finishes at tick 20")


func test_a_finished_craft_waits_for_room_and_then_lands() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 2)
	sim.apply(Cmd.craft(&"gear", 1))
	sim.backpack.add(&"copper_plate", 1200)
	Fx.steps(sim, 25)
	eq([sim.backpack.count(&"gear"), sim.backpack.count(&"copper_plate")], [0, 1200], "a full backpack takes no gear and loses no plate")
	near(float(sim.craft_queue()[0]["progress"]), 1.0, 1e-9, "the job stays at 100%")
	sim.backpack.remove(&"copper_plate", 50)
	sim.step()
	eq(sim.backpack.count(&"gear"), 1, "the gear lands on the first tick there is a free slot")
	eq(sim.craft_queue(), [], "and the job leaves the queue")


func test_refusals_take_nothing_from_the_backpack() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 3)
	var codes: Array = [
		sim.apply(Cmd.craft(&"gear", 2))["error"],
		sim.apply(Cmd.craft(&"iron_plate", 1))["error"],
		sim.apply(Cmd.craft(&"warp_core", 1))["error"],
		sim.apply(Cmd.craft(&"gear", 0))["error"],
		sim.apply(Cmd.cancel_craft(0))["error"],
	]
	eq(codes, [Cmd.MISSING_ITEMS, Cmd.NOT_HAND_RECIPE, Cmd.UNKNOWN_RECIPE, Cmd.BAD_COUNT, Cmd.BAD_INDEX],
		"4 plates short of 2 gears, a smelter recipe, an unknown recipe, a count of 0, an empty queue")
	eq(sim.backpack.count(&"iron_plate"), 3, "all 3 plates stay")


func test_cancel_is_refused_when_the_inputs_would_not_fit() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 2)
	sim.apply(Cmd.craft(&"gear", 1))
	sim.backpack.add(&"copper_plate", 1200)
	eq(sim.apply(Cmd.cancel_craft(0))["error"], Cmd.BACKPACK_FULL, "2 plates have nowhere to go")
	eq(sim.craft_queue().size(), 1, "so the job stays")


func test_held_inputs_are_what_a_blackout_would_drop() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 4)
	sim.backpack.add(&"copper_plate", 1)
	sim.apply(Cmd.craft(&"gear", 2))
	sim.apply(Cmd.craft(&"wire", 1))
	Fx.steps(sim, 20)
	eq(sim.hands.held_items(sim), {&"iron_plate": 2, &"copper_plate": 1}, "one gear is done, so 2 plates and 1 copper are still held")
	eq(sim.hands.drop_all(sim), {&"iron_plate": 2, &"copper_plate": 1}, "drop_all hands them over")
	eq(sim.craft_queue(), [], "and clears the queue")


func test_a_half_done_craft_survives_save_and_load() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 4)
	sim.apply(Cmd.craft(&"gear", 2))
	Fx.steps(sim, 13)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	Fx.steps(back, 7)
	eq(back.backpack.count(&"gear"), 1, "13 ticks before the save and 7 after finish the first gear at tick 20")
	Fx.steps(back, 20)
	eq([back.backpack.count(&"gear"), back.craft_queue()], [2, []], "and the second at tick 40")
