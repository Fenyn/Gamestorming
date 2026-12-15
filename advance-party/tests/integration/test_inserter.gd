extends "res://tests/support/test_case.gd"
## Golden scenarios for core/inserter.gd (wave 1, engineer A) and the Sim cell router. Fixture
## inserter: one item a second, so an item taken on tick t lands on tick t + 19 and the next is
## taken on tick t + 20. Rotation 1 faces east: it takes from the west cell and puts into the east.
## Assembler gear: 2 plates -> 1 gear in 20 ticks.

const Fx = preload("res://tests/support/fixtures.gd")
const EAST: int = 1


## Crate A (20, 40) -> inserter A (21, 40) -> assembler (22..24, 40..42) -> inserter B (25, 40) ->
## crate B (26, 40). Crate A holds 50 plates.
func _assembly() -> Dictionary:
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = Fx.place(sim, &"crate", Vector2i(20, 40), EAST)
	var ia: int = Fx.place(sim, &"inserter", Vector2i(21, 40), EAST)
	var asm: int = Fx.place(sim, &"assembler", Vector2i(22, 40), 0)
	var ib: int = Fx.place(sim, &"inserter", Vector2i(25, 40), EAST)
	var b: int = Fx.place(sim, &"crate", Vector2i(26, 40), EAST)
	sim.apply(Cmd.set_recipe(asm, &"gear"))
	sim.backpack.add(&"iron_plate", 50)
	sim.apply(Cmd.put(a, &"iron_plate", 50))
	return {"sim": sim, "a": a, "ia": ia, "asm": asm, "ib": ib, "b": b}


func test_an_inserter_drops_its_first_plate_on_tick_20() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var f: Dictionary = _assembly()
	var sim: Sim = f["sim"]
	sim.step()
	eq(sim.inserter_view(f["ia"])["held"], &"iron_plate", "inserter A picks up a plate on tick 1")
	Fx.steps(sim, 18)
	eq(sim.machines.contents(f["asm"]), {}, "the plate is still in the hand at tick 19")
	sim.step()
	eq(sim.machines.contents(f["asm"]), {&"iron_plate": 1}, "and in the assembler on tick 20")


func test_assembler_fed_and_emptied_by_two_inserters() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var f: Dictionary = _assembly()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 78)
	eq(sim.machines.output_inventory(f["b"]).count(&"gear"), 0, "no gear in crate B at tick 78")
	sim.step()
	eq(sim.machines.output_inventory(f["b"]).count(&"gear"), 1,
		"plates land at 20 and 40, the gear is made 41..60, inserter B takes it on 60 and drops it on 79")
	Fx.steps(sim, 321)
	eq([sim.machines.output_inventory(f["b"]).count(&"gear"), sim.machines.output_inventory(f["a"]).count(&"iron_plate"), sim.machines.contents(f["asm"])],
		[9, 30, {&"iron_plate": 2}],
		"by tick 400: gears at 79 + 40k give 9; 20 plates taken leave 30; plates from 380 and 400 wait for the next cycle")


func test_an_inserter_picks_up_only_what_the_front_accepts() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var crate: int = Fx.place(sim, &"crate", Vector2i(20, 40), EAST)
	var ins: int = Fx.place(sim, &"inserter", Vector2i(21, 40), EAST)
	Fx.place(sim, &"smelter", Vector2i(22, 40), 0)
	sim.backpack.add(&"gear", 5)
	sim.apply(Cmd.put(crate, &"gear", 5))
	Fx.steps(sim, 40)
	eq([sim.inserter_view(ins)["held"], sim.machines.output_inventory(crate).count(&"gear")], [&"", 5], "a smelter takes no gears, so none is lifted")


func test_an_inserter_holds_its_item_while_the_front_is_full() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = Fx.place(sim, &"crate", Vector2i(20, 40), EAST)
	var ins: int = Fx.place(sim, &"inserter", Vector2i(21, 40), EAST)
	var b: int = Fx.place(sim, &"crate", Vector2i(22, 40), EAST)
	sim.backpack.add(&"copper_plate", 1000)
	sim.apply(Cmd.put(b, &"copper_plate", 1000))
	sim.backpack.add(&"iron_plate", 3)
	sim.apply(Cmd.put(a, &"iron_plate", 3))
	Fx.steps(sim, 60)
	eq([sim.inserter_view(ins)["held"], sim.machines.output_inventory(a).count(&"iron_plate")], [&"", 3], "crate B has 20 full slots, so nothing is lifted")
	sim.apply(Cmd.take(b, &"copper_plate", 50))
	Fx.steps(sim, 40)
	eq(sim.machines.output_inventory(b).count(&"iron_plate"), 2, "with a slot free, plates taken on 61 and 81 land on 80 and 100")


func test_a_blueprint_is_finished_by_an_inserter() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim({"all_unlocked": true, "free_power": true})
	sim.backpack.add(&"iron_plate", 7)
	sim.backpack.add(&"gear", 1)
	sim.backpack.add(&"wire", 1)
	var crate: int = Fx.place(sim, &"crate", Vector2i(3, 0), EAST)
	Fx.place(sim, &"inserter", Vector2i(4, 0), EAST)
	var r: Dictionary = sim.apply(Cmd.place(&"smelter", Vector2i(5, 0), EAST))
	eq([r["built"], r["moved"], sim.backpack.is_empty()], [false, {&"iron_plate": 2}, true], "the crate takes 4 plates, the inserter 1, the smelter gets the last 2 of its 6")
	sim.backpack.add(&"iron_plate", 10)
	sim.apply(Cmd.put(crate, &"iron_plate", 10))
	sim.drain_events()
	Fx.steps(sim, 79)
	eq(sim.blueprint_view(r["id"])["delivered"], {&"iron_plate": 5}, "plates land on the blueprint at 20, 40 and 60")
	sim.step()
	eq([sim.entity(r["id"])["built"], sim.machines.output_inventory(crate).count(&"iron_plate")], [true, 6], "the fourth lands on tick 80 and the smelter is built; 6 plates stay in the crate")
	var ev: Array[Dictionary] = sim.drain_events()
	eq(Fx.of_type(ev, Events.BLUEPRINT_PROGRESS).map(func(e: Dictionary) -> int: return e["tick"]), [20, 40, 60, 80], "a progress event each drop")
	eq(Fx.of_type(ev, Events.BUILT).map(func(e: Dictionary) -> int: return e["tick"]), [80], "built on tick 80")
	Fx.steps(sim, 40)
	eq(sim.machines.output_inventory(crate).count(&"iron_plate"), 6, "the built smelter takes no plates, so the inserter stops")


func test_a_held_item_survives_save_and_load() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var f: Dictionary = _assembly()
	var sim: Sim = f["sim"]
	Fx.steps(sim, 30)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq(back.inserter_view(f["ia"]), sim.inserter_view(f["ia"]), "the plate and the half swing are kept")
	Fx.steps(sim, 100)
	Fx.steps(back, 100)
	eq(JSON.stringify(back.to_dict(), "", true, true), JSON.stringify(sim.to_dict(), "", true, true), "and the line runs on the same")


# --- Added by the inserter owner. ---

## Panels as constant 5 kW sources, so power tests do not wait on the day clock.
const FLAT: Dictionary = {"machines": {"solar_panel": {"source": "constant"}}}


## A belt at (40, 50) facing east into the inserter at (41, 50), holding a gear in its front slot
## and `back` in its back slot from tick 5. The inserter is placed on tick 5 and faces `front_def`
## at (42, 50).
func _belt_feed(back: StringName, front_def: StringName) -> Dictionary:
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(40, 50), EAST)
	var target: int = Fx.place(sim, front_def, Vector2i(42, 50), 0)
	sim.belts.insert_at(sim, Vector2i(40, 50), &"gear")
	Fx.steps(sim, 5)
	sim.belts.insert_at(sim, Vector2i(40, 50), back)
	var ins: int = Fx.place(sim, &"inserter", Vector2i(41, 50), EAST)
	return {"sim": sim, "ins": ins, "target": target}


## Crate A (60, z) -> inserter (61, z) -> crate B (62, z), A holding `plates` iron plates.
func _pair(sim: Sim, z: int, plates: int) -> Dictionary:
	var a: int = Fx.place(sim, &"crate", Vector2i(60, z), EAST)
	var ins: int = Fx.place(sim, &"inserter", Vector2i(61, z), EAST)
	var b: int = Fx.place(sim, &"crate", Vector2i(62, z), EAST)
	sim.backpack.add(&"iron_plate", plates)
	sim.apply(Cmd.put(a, &"iron_plate", plates))
	return {"a": a, "ins": ins, "b": b}


func _plates(sim: Sim, crate: int) -> int:
	return sim.machines.output_inventory(crate).count(&"iron_plate")


## Bug: the belt's items read back slot first, so the inserter lifts the back item.
func test_an_inserter_takes_the_front_item_of_a_belt_first() -> void:
	if needs([WorldGrid, Machine, BeltNet, Inserter]):
		return
	var f: Dictionary = _belt_feed(&"iron_plate", &"crate")
	var sim: Sim = f["sim"]
	sim.step()
	eq([sim.inserter_view(f["ins"])["held"], sim.belts.items_at(Vector2i(40, 50))], [&"gear", [&"iron_plate"]],
		"the gear reached the front slot on tick 5, so it is lifted first, on tick 6")


## Bug: the inserter tries only the first item behind it and stalls when the front refuses it.
func test_an_inserter_lifts_past_an_item_the_front_refuses() -> void:
	if needs([WorldGrid, Machine, BeltNet, Inserter]):
		return
	var f: Dictionary = _belt_feed(&"iron_ore", &"smelter")
	var sim: Sim = f["sim"]
	Fx.steps(sim, 20)
	eq([sim.machines.contents(f["target"]), sim.belts.items_at(Vector2i(40, 50))], [{&"iron_ore": 1}, [&"gear"]],
		"the smelter takes no gear, so the ore behind it is lifted on tick 6 and lands on tick 25")


## Bug: an inserter drops onto a belt whose back slot is taken, losing or doubling an item, or
## lifts while it cannot drop.
func test_an_inserter_drops_onto_a_belt_only_into_a_free_back_slot() -> void:
	if needs([WorldGrid, Machine, BeltNet, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var a: int = Fx.place(sim, &"crate", Vector2i(40, 60), EAST)
	var ins: int = Fx.place(sim, &"inserter", Vector2i(41, 60), EAST)
	Fx.place(sim, &"belt", Vector2i(42, 60), EAST)
	sim.backpack.add(&"iron_plate", 5)
	sim.apply(Cmd.put(a, &"iron_plate", 5))
	Fx.steps(sim, 44)
	eq([sim.belts.count_items(), sim.inserter_view(ins)["held"]], [1, &"iron_plate"],
		"plate 1 lands on 20 and moves up on 25; plate 2 waits for the back slot and is lifted on 26")
	sim.step()
	eq(sim.belts.count_items(), 2, "plate 2 lands on tick 45")
	Fx.steps(sim, 40)
	eq([sim.belts.items_at(Vector2i(42, 60)), sim.inserter_view(ins)["held"], _plates(sim, a)], [[&"iron_plate", &"iron_plate"], &"", 3],
		"the belt ends in nothing and is full, so the other 3 plates stay in the crate")


## Bug: a refused drop empties the hand, or is never tried again.
func test_a_refused_drop_keeps_the_item_and_retries_each_tick() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var p: Dictionary = _pair(sim, 0, 3)
	sim.backpack.add(&"copper_plate", 950)
	sim.apply(Cmd.put(p["b"], &"copper_plate", 950))
	sim.step()
	sim.backpack.add(&"copper_plate", 50)
	sim.apply(Cmd.put(p["b"], &"copper_plate", 50))
	Fx.steps(sim, 28)
	eq([sim.inserter_view(p["ins"]), _plates(sim, p["b"])], [{"held": &"iron_plate", "progress": 1.0}, 0],
		"lifted on tick 1 while crate B had a slot free; B filled after, so the drop due on 20 is refused and the hand still holds the plate on 29")
	sim.apply(Cmd.take(p["b"], &"copper_plate", 50))
	sim.step()
	eq([sim.inserter_view(p["ins"])["held"], _plates(sim, p["b"])], [&"", 1], "a slot frees after tick 29 and the plate lands on tick 30")


## Bug: a rotated inserter keeps its old front and back.
func test_a_rotated_inserter_drops_into_its_new_front() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var p: Dictionary = _pair(sim, 10, 1)
	sim.step()
	sim.apply(Cmd.rotate(p["ins"]))
	sim.apply(Cmd.rotate(p["ins"]))
	Fx.steps(sim, 19)
	eq([_plates(sim, p["a"]), _plates(sim, p["b"]), sim.inserter_view(p["ins"])["held"]], [1, 0, &""],
		"lifted from A on tick 1, then turned to face west: the plate goes back into A on tick 20")


## Bug: contents() misses the held item, so removing a busy inserter loses it.
func test_removing_an_inserter_returns_the_item_in_its_hand() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var p: Dictionary = _pair(sim, 20, 1)
	Fx.steps(sim, 10)
	var r: Dictionary = sim.apply(Cmd.remove(p["ins"]))
	eq(r["returned"], {&"iron_plate": 2, &"gear": 1, &"wire": 1}, "its cost (1 plate, 1 gear, 1 wire) and the plate in its hand")


## Bug: progress grows by 1 a tick whatever the power.
func test_half_power_doubles_a_swing() -> void:
	if needs([WorldGrid, Machine, Inserter, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true, "all_unlocked": true}, Fx.merge(FLAT, {"machines": {"inserter": {"power_kw": 10}}}))
	Fx.place(sim, &"power_pole", Vector2i(64, 30))
	Fx.place(sim, &"solar_panel", Vector2i(65, 30))
	var p: Dictionary = _pair(sim, 30, 3)
	Fx.steps(sim, 39)
	eq(_plates(sim, p["b"]), 0, "no plate in crate B at tick 39")
	sim.step()
	eq(_plates(sim, p["b"]), 1, "one 5 kW panel for a 10 kW inserter is 0.5: lifted on tick 1, it lands on tick 40")


## Bug: an inserter with no power still lifts, and holds the item for good.
func test_an_inserter_with_no_power_lifts_nothing() -> void:
	if needs([WorldGrid, Machine, Inserter, PowerNet]):
		return
	var sim: Sim = Fx.sim({"free_build": true, "all_unlocked": true})
	var p: Dictionary = _pair(sim, 30, 3)
	Fx.steps(sim, 40)
	eq([sim.inserter_view(p["ins"])["held"], _plates(sim, p["a"])], [&"", 3], "no pole reaches it, so it runs at 0 and lifts nothing")


## Bug caught: the lander refusing rations from an inserter, or the grow box's ration never
## offered to one (review finding F). Grow box at (4..5, 0..1) holds 100 water, two rations' worth;
## the inserter at (3, 1) faces west from the grow box into the lander's cell (2, 1).
func test_a_grow_box_ration_reaches_the_lander_by_inserter() -> void:
	if needs([WorldGrid, Machine, Inserter]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var lander: int = sim.lander_id()
	var grow: int = Fx.place(sim, &"grow_box", Vector2i(4, 0))
	Fx.place(sim, &"inserter", Vector2i(3, 1), 3)
	sim.machines.fluid_insert(grow, &"water", 100.0)
	Fx.steps(sim, 1218)
	eq([sim.machines.output_inventory(lander).count(&"ration"), sim.machines.fluid_amount(grow, &"water")], [2, 0.0],
		"the first ration lands on tick 1200 and is lifted that tick; the second cycle took the other 50 water on tick 1201")
	sim.step()
	eq(sim.machines.output_inventory(lander).count(&"ration"), 3, "tick 1219: the kit's 2 rations and the grown one")
