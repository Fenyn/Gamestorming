extends "res://tests/support/test_case.gd"
## Inventory: stacking order, capacity edges, limits, removal order, save round trip, and the
## counting invariants over random add and remove runs.

const Fx = preload("res://tests/support/fixtures.gd")
const STACKS: Dictionary ={&"iron_plate": 50, &"gear": 50, &"copper_plate": 50, &"ration": 10}
const SEEDS: Array[int] = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181, 6765, 10946]


func test_add_tops_up_held_stacks_before_using_an_empty_slot() -> void:
	var inv: Inventory = Inventory.make(3, STACKS)
	inv.add(&"iron_plate", 30)
	inv.add(&"gear", 10)
	inv.add(&"iron_plate", 30)
	eq(inv.slots(), [{"item": &"iron_plate", "count": 50}, {"item": &"gear", "count": 10}, {"item": &"iron_plate", "count": 10}],
		"30 more plates should fill slot 0 to 50, then put 10 in the first empty slot")


func test_add_stops_at_capacity_and_returns_how_many_went_in() -> void:
	var inv: Inventory = Inventory.make(2, STACKS)
	eq(inv.add(&"iron_plate", 120), 100, "two slots of 50 take 100 of 120 plates")
	eq(inv.count(&"iron_plate"), 100, "and hold exactly 100")
	eq(inv.add(&"gear", 1), 0, "a full inventory takes no gear")


func test_can_fit_at_the_edge_and_one_past() -> void:
	var inv: Inventory = Inventory.make(24, STACKS)
	eq([inv.can_fit(&"iron_plate", 1200), inv.can_fit(&"iron_plate", 1201)], [true, false], "24 slots of 50 hold 1200 plates, not 1201")
	inv.add(&"iron_plate", 1)
	eq([inv.can_fit(&"iron_plate", 1199), inv.can_fit(&"iron_plate", 1200)], [true, false], "with 1 plate held, 1199 more fit and 1200 do not")
	eq(inv.room_for(&"ration"), 230, "23 free slots of 10 rations hold 230")


func test_can_fit_all_shares_the_free_slots_between_items() -> void:
	var inv: Inventory = Inventory.make(2, STACKS)
	inv.add(&"iron_plate", 30)
	eq(inv.can_fit_all({&"iron_plate": 20, &"gear": 50}), true, "20 plates top up slot 0 and 50 gears take the free slot")
	eq(inv.can_fit_all({&"iron_plate": 21, &"gear": 50}), false, "21 plates need a second slot, which the gears also need")
	eq(inv.can_fit_all({&"iron_plate": 20, &"gear": 50, &"copper_plate": 1}), false, "a third item needs a slot that is not there")


func test_remove_takes_from_the_last_slot_holding_the_item() -> void:
	var inv: Inventory = Inventory.make(3, STACKS)
	inv.add(&"iron_plate", 120)
	eq(inv.remove(&"iron_plate", 30), 30, "30 plates come out")
	eq(inv.slots(), [{"item": &"iron_plate", "count": 50}, {"item": &"iron_plate", "count": 40}, {"item": &"", "count": 0}],
		"the last slot (20) empties first, then 10 come from slot 1")


## Bug caught: first_item() reading slot 0 when it is empty, or giving the item held most, so an
## output port pushes something other than the first item a takeable list shows.
func test_first_item_is_the_item_in_the_first_slot_that_holds_one() -> void:
	var inv: Inventory = Inventory.make(3, STACKS)
	eq(inv.first_item(), &"", "empty")
	inv.add(&"gear", 5)
	inv.add(&"iron_plate", 60)
	inv.remove(&"gear", 5)
	eq([inv.slots()[0]["item"], inv.first_item()], [&"", &"iron_plate"], "slot 0 emptied: the plates in slots 1 and 2 come first")
	inv.add(&"ration", 1)
	eq(inv.first_item(), &"ration", "a ration in the freed slot 0 comes before the plates")


func test_remove_more_than_held_removes_what_is_there() -> void:
	var inv: Inventory = Inventory.make(2, STACKS)
	inv.add(&"gear", 7)
	eq(inv.remove(&"gear", 10), 7, "only 7 gears were held")
	eq(inv.is_empty(), true, "and the inventory is empty after")


func test_remove_all_changes_nothing_unless_every_count_is_held() -> void:
	var inv: Inventory = Inventory.make(4, STACKS)
	inv.add(&"iron_plate", 5)
	inv.add(&"gear", 2)
	eq(inv.remove_all({&"iron_plate": 3, &"gear": 3}), false, "3 gears are asked for and 2 are held")
	eq(inv.counts(), {&"iron_plate": 5, &"gear": 2}, "a refused remove_all leaves the counts alone")
	eq(inv.remove_all({&"iron_plate": 3, &"gear": 2}), true, "3 plates and 2 gears are held")
	eq(inv.counts(), {&"iron_plate": 2}, "and come out together")


func test_limits_cap_each_listed_item_and_refuse_the_rest() -> void:
	var inv: Inventory = Inventory.make(5, STACKS)
	inv.set_limits({&"iron_plate": 4})
	eq(inv.room_for(&"iron_plate"), 4, "a limit of 4 leaves room for 4 plates")
	eq(inv.add(&"iron_plate", 6), 4, "6 plates are offered and 4 go in")
	eq(inv.add(&"gear", 1), 0, "gears are not listed, so none go in")
	eq(inv.can_fit_all({&"iron_plate": 1}), false, "the limit is reached, so not one more plate fits")


func test_fluids_and_unknown_items_never_enter() -> void:
	var inv: Inventory = Inventory.make(5, {&"iron_plate": 50, &"water": 0})
	eq(inv.add(&"water", 5), 0, "water has stack size 0 and stays out")
	eq(inv.add(&"moon_rock", 5), 0, "an id with no stack size stays out")
	eq(inv.can_fit_all({&"water": 1}), false, "can_fit_all agrees that water does not fit")


func test_unbounded_inventory_takes_everything_and_reports_its_slots() -> void:
	var inv: Inventory = Inventory.make(0, STACKS)
	eq(inv.add(&"iron_plate", 1000), 1000, "an unbounded pack takes 1000 plates")
	eq(inv.slots().size(), 20, "1000 plates make 20 stacks of 50")
	inv.remove(&"iron_plate", 75)
	eq(inv.slots().size(), 19, "removing 75 empties the last slot and part of the one before, and the empty end slot goes")


func test_move_to_moves_only_what_the_target_has_room_for() -> void:
	var a: Inventory = Inventory.make(4, STACKS)
	var b: Inventory = Inventory.make(1, STACKS)
	a.add(&"iron_plate", 80)
	eq(a.move_to(b, &"iron_plate", 80), 50, "the target has one slot, so 50 move")
	eq([a.count(&"iron_plate"), b.count(&"iron_plate")], [30, 50], "30 stay behind and 50 arrive")


func test_round_trip_through_a_save_keeps_slots_and_limits() -> void:
	var inv: Inventory = Inventory.make(4, STACKS)
	inv.add(&"iron_plate", 70)
	inv.add(&"gear", 3)
	inv.remove(&"iron_plate", 50)
	inv.set_limits({&"iron_plate": 90, &"gear": 9})
	var back: Inventory = Inventory.from_dict(Fx.save_round_trip(inv.to_dict()), STACKS)
	eq(back.slots(), inv.slots(), "every slot, gaps included, survives a save")
	eq(back.limits(), inv.limits(), "the limits survive a save")
	eq(back.room_for(&"iron_plate"), 70, "and still cap plates at 90 with 20 held")


func test_random_adds_and_removes_keep_totals_and_stack_caps() -> void:
	eq(_invariant_problems(), [], "over random runs: totals match, no slot over its stack, empty slots hold nothing")


func _invariant_problems() -> Array[String]:
	var out: Array[String] = []
	var ids: Array[StringName] = [&"iron_plate", &"gear", &"copper_plate", &"ration"]
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		var inv: Inventory = Inventory.make(rng.randi_range(0, 6), STACKS)
		var want: Dictionary = {}
		for step: int in range(200):
			var item: StringName = ids[rng.randi_range(0, ids.size() - 1)]
			var n: int = rng.randi_range(1, 70)
			if rng.randf() < 0.6:
				want[item] = int(want.get(item, 0)) + inv.add(item, n)
			else:
				want[item] = int(want.get(item, 0)) - inv.remove(item, n)
			var bad: String = _slot_problem(inv)
			if bad != "":
				out.append("seed %d step %d: %s" % [s, step, bad])
				break
		for item: StringName in ids:
			if inv.count(item) != int(want.get(item, 0)):
				out.append("seed %d: %s count %d, expected %d" % [s, item, inv.count(item), int(want.get(item, 0))])
	return out


func _slot_problem(inv: Inventory) -> String:
	var total: int = 0
	for slot: Dictionary in inv.slots():
		var item: StringName = slot["item"]
		var c: int = slot["count"]
		total += c
		if item == &"" and c != 0:
			return "an empty slot holds %d" % c
		if item != &"" and (c <= 0 or c > int(STACKS[item])):
			return "slot of %s holds %d" % [item, c]
	if total != inv.total():
		return "slots sum to %d but total() is %d" % [total, inv.total()]
	var listed: Array[StringName] = inv.items()
	var first: StringName = listed[0] if not listed.is_empty() else &""
	if inv.first_item() != first:
		return "first_item() is %s but items() starts with %s" % [inv.first_item(), first]
	return ""
