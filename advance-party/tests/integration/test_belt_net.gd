extends "res://tests/support/test_case.gd"
## Golden scenarios for core/belt_net.gd (wave 1, engineer A). Fixture belt: 2 slots a cell, 2
## cells a second, so an item waits 5 ticks in a slot and crosses a cell in 10. Rotation 1 faces
## east (+x). Drill at (10, 0) facing east drops ore on (12, 0); a smelter facing east at origin
## (15, 0) takes belts on (14, 0) and feeds (17, 0); a crate facing east takes the belt on its west.

const Fx = preload("res://tests/support/fixtures.gd")
const EAST: int = 1
const SEEDS: Array[int] = [3, 7, 11, 19, 23, 42, 57, 64, 81, 99, 128, 256, 300, 512, 777, 1024, 2048, 4096, 9001, 31337]


func _line(sim: Sim, from_x: int, to_x: int, z: int) -> void:
	for x: int in range(from_x, to_x + 1):
		Fx.place(sim, &"belt", Vector2i(x, z), EAST)


func test_drill_to_crate_over_five_belts() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"drill", Vector2i(10, 0), EAST)
	_line(sim, 12, 16, 0)
	var crate: int = Fx.place(sim, &"crate", Vector2i(17, 0), EAST)
	Fx.steps(sim, 89)
	eq(sim.machines.output_inventory(crate).count(&"iron_ore"), 0, "ore made at tick 40 is still on the belt at tick 89")
	sim.step()
	eq(sim.machines.output_inventory(crate).count(&"iron_ore"), 1, "and reaches the crate on tick 90, 5 cells of 10 ticks later")
	Fx.steps(sim, 510)
	eq([sim.machines.output_inventory(crate).count(&"iron_ore"), sim.belts.count_items()], [13, 2],
		"by tick 600 the drill has made 15: 13 arrived (90, 130 .. 570) and 2 are on the belt")


func test_smelter_fed_and_emptied_by_belts() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"drill", Vector2i(10, 0), EAST)
	_line(sim, 12, 14, 0)
	var sm: int = Fx.place(sim, &"smelter", Vector2i(15, 0), EAST)
	_line(sim, 17, 19, 0)
	var crate: int = Fx.place(sim, &"crate", Vector2i(20, 0), EAST)
	Fx.steps(sim, 159)
	eq(sim.machines.output_inventory(crate).count(&"iron_plate"), 0, "no plate at tick 159")
	sim.step()
	eq(sim.machines.output_inventory(crate).count(&"iron_plate"), 1,
		"ore lands at 70, smelts 71..130, the plate crosses 3 belts and arrives on tick 160")
	Fx.steps(sim, 440)
	eq(sim.machines.output_inventory(crate).count(&"iron_plate"), 8, "then one every 60 ticks: 8 by tick 600")
	eq([sim.machines.contents(sm), sim.belts.contents(sim.entity_at(Vector2i(12, 0)))], [{&"iron_ore": 6}, {&"iron_ore": 1}],
		"14 ore arrived and 9 cycles started, so 5 wait and 1 is in the cycle; the 15th ore is on the first belt")


func test_a_splitter_sends_items_left_front_right_in_turn() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var r: Dictionary = _split(true)
	eq([r["first"], r["counts"]], [&"north", [4, 4, 4]], "the first item goes left, then 12 items split 4, 4, 4")


func test_a_splitter_skips_an_output_with_no_belt() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var r: Dictionary = _split(false)
	eq(r["counts"], [6, 6, 0], "with no south belt the 12 items split 6 north and 6 east")


func test_a_belt_does_not_feed_a_belt_facing_straight_back() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(30, 30), EAST)
	Fx.place(sim, &"belt", Vector2i(31, 30), 3)
	sim.belts.insert_at(sim, Vector2i(30, 30), &"gear")
	Fx.steps(sim, 50)
	eq([sim.belts.items_at(Vector2i(30, 30)), sim.belts.items_at(Vector2i(31, 30))], [[&"gear"], []], "the gear stops at the front of the east belt")


func test_items_on_closed_loops_are_never_lost_or_copied() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	eq(_loop_problems(), [], "for every seed: the item count and the mix of items stay what was inserted, no slot holds two, and a loop at most half full keeps moving")


func test_belt_items_survive_save_and_load() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"drill", Vector2i(10, 0), EAST)
	_line(sim, 12, 16, 0)
	Fx.place(sim, &"crate", Vector2i(17, 0), EAST)
	Fx.steps(sim, 133)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq(back.belt_items(), sim.belt_items(), "every item keeps its cell, slot and ready tick")
	Fx.steps(sim, 77)
	Fx.steps(back, 77)
	eq(back.belt_items(), sim.belt_items(), "and moves the same afterwards")


## A crate at (30, 50) feeds 12 plates east through one belt into a splitter at (32, 50) facing
## east. Outputs: north belt into a crate at (32, 48), east belt into (34, 50), south belt (when
## `south`) into (32, 52). Returns {first: which crate got the first plate, counts: [n, e, s]}.
func _split(south: bool) -> Dictionary:
	var sim: Sim = Fx.sim(Fx.FREE)
	var src: int = Fx.place(sim, &"crate", Vector2i(30, 50), EAST)
	Fx.place(sim, &"belt", Vector2i(31, 50), EAST)
	Fx.place(sim, &"splitter", Vector2i(32, 50), EAST)
	Fx.place(sim, &"belt", Vector2i(32, 49), 0)
	var cn: int = Fx.place(sim, &"crate", Vector2i(32, 48), 0)
	Fx.place(sim, &"belt", Vector2i(33, 50), EAST)
	var ce: int = Fx.place(sim, &"crate", Vector2i(34, 50), EAST)
	var cs: int = 0
	if south:
		Fx.place(sim, &"belt", Vector2i(32, 51), 2)
		cs = Fx.place(sim, &"crate", Vector2i(32, 52), 2)
	sim.backpack.add(&"iron_plate", 12)
	sim.apply(Cmd.put(src, &"iron_plate", 12))
	var first: StringName = &""
	for _i: int in range(200):
		sim.step()
		if first == &"":
			if _held(sim, cn) > 0:
				first = &"north"
			elif _held(sim, ce) > 0:
				first = &"east"
			elif cs != 0 and _held(sim, cs) > 0:
				first = &"south"
	return {"first": first, "counts": [_held(sim, cn), _held(sim, ce), _held(sim, cs) if cs != 0 else 0]}


func _held(sim: Sim, crate: int) -> int:
	return sim.machines.output_inventory(crate).count(&"iron_plate")


func _loop_problems() -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[StringName] = [&"iron_ore", &"copper_ore", &"gear", &"wire", &"iron_plate"]
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		var sim: Sim = Fx.sim(Fx.FREE)
		var ring: Array[Vector2i] = _ring(Vector2i(30, -30), rng.randi_range(2, 7), rng.randi_range(2, 5))
		for i: int in range(ring.size()):
			Fx.place(sim, &"belt", ring[i], Grid.dir_between(ring[i], ring[(i + 1) % ring.size()]))
		var cap: int = ring.size() * 2
		var target: int = rng.randi_range(1, cap)
		var want: Dictionary = {}
		var put: int = 0
		for _t: int in range(300):
			if put < target and rng.randf() < 0.5:
				var item: StringName = kinds[rng.randi_range(0, kinds.size() - 1)]
				if sim.belts.insert_at(sim, ring[rng.randi_range(0, ring.size() - 1)], item):
					put += 1
					want[item] = int(want.get(item, 0)) + 1
			sim.step()
			var bad: String = _belt_problem(sim, put)
			if bad != "":
				out.append("seed %d tick %d: %s" % [s, sim.tick, bad])
				break
		var before: Array[Dictionary] = sim.belt_items()
		Fx.steps(sim, 40)
		if _mix(sim.belt_items()) != want:
			out.append("seed %d: items %s, inserted %s" % [s, _mix(sim.belt_items()), want])
		if put * 2 <= cap and put > 0 and sim.belt_items() == before:
			out.append("seed %d: a loop with %d of %d slots used did not move in 40 ticks" % [s, put, cap])
	return out


func _belt_problem(sim: Sim, put: int) -> String:
	var seen: Dictionary = {}
	for it: Dictionary in sim.belt_items():
		var key: String = "%s/%d" % [it["cell"], it["slot"]]
		if seen.has(key):
			return "two items in " + key
		seen[key] = true
	if sim.belts.count_items() != put or sim.belt_items().size() != put:
		return "%d items on belts, %d inserted" % [sim.belts.count_items(), put]
	return ""


func _mix(list: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	for it: Dictionary in list:
		out[it["item"]] = int(out.get(it["item"], 0)) + 1
	return out


## The cells of a w x h rectangle's edge, clockwise from its north-west corner.
func _ring(nw: Vector2i, w: int, h: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(w):
		out.append(nw + Vector2i(x, 0))
	for z: int in range(1, h):
		out.append(nw + Vector2i(w - 1, z))
	for x: int in range(w - 2, -1, -1):
		out.append(nw + Vector2i(x, h - 1))
	for z: int in range(h - 2, 0, -1):
		out.append(nw + Vector2i(0, z))
	return out


# --- Added by the belt owner. ---

## Bug: lines handled from the upstream end, so a gap opens at every joint and a full line runs slow.
func test_a_full_line_delivers_an_item_every_five_ticks() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var src: int = Fx.place(sim, &"crate", Vector2i(40, 0), EAST)
	_line(sim, 41, 43, 0)
	var dst: int = Fx.place(sim, &"crate", Vector2i(44, 0), EAST)
	sim.backpack.add(&"iron_plate", 30)
	sim.apply(Cmd.put(src, &"iron_plate", 30))
	Fx.steps(sim, 125)
	eq(_held(sim, dst), 19, "the crate pushes on ticks 1, 6, 11 ..., each plate crosses 3 belts in 30 ticks, so plate n arrives on 26 + 5n: 19 by tick 125")
	sim.step()
	eq(_held(sim, dst), 20, "and the 20th on tick 126, 4 a second")


## Bug: items() in processing order or front slot first, or a ready tick not moved on with the item.
func test_belt_items_list_cell_slot_and_ready_tick_by_id_then_slot() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	_line(sim, 60, 61, 0)
	sim.belts.insert_at(sim, Vector2i(60, 0), &"gear")
	Fx.steps(sim, 5)
	sim.belts.insert_at(sim, Vector2i(60, 0), &"wire")
	Fx.steps(sim, 5)
	sim.belts.insert_at(sim, Vector2i(60, 0), &"iron_plate")
	eq(sim.belt_items(), [
			{"cell": Vector2i(60, 0), "slot": 0, "item": &"iron_plate", "ready": 15},
			{"cell": Vector2i(60, 0), "slot": 1, "item": &"wire", "ready": 15},
			{"cell": Vector2i(61, 0), "slot": 0, "item": &"gear", "ready": 15}],
		"gear in at 0, front slot at 5, next belt at 10; wire in at 5, front slot at 10; plate in at 10; each may move again on 15")


## Bug: a side feed put into the front slot, or into the wrong cell.
func test_side_entry_lands_in_the_back_slot() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(50, 9), 2)
	Fx.place(sim, &"belt", Vector2i(50, 10), EAST)
	sim.belts.insert_at(sim, Vector2i(50, 9), &"gear")
	Fx.steps(sim, 10)
	eq(sim.belt_items(), [{"cell": Vector2i(50, 10), "slot": 0, "item": &"gear", "ready": 15}],
		"the gear comes in from the north side of the east belt on tick 10 and takes its back slot")


## Bug: which feeder wins a back slot depends on build order. The straight feed goes first, though
## the side feed was built first.
func test_a_straight_feed_wins_the_back_slot_over_a_side_feed() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(50, 19), 2)
	Fx.place(sim, &"belt", Vector2i(50, 20), EAST)
	Fx.place(sim, &"belt", Vector2i(49, 20), EAST)
	sim.belts.insert_at(sim, Vector2i(49, 20), &"iron_plate")
	sim.belts.insert_at(sim, Vector2i(50, 19), &"gear")
	Fx.steps(sim, 10)
	eq([sim.belts.items_at(Vector2i(50, 20)), sim.belts.items_at(Vector2i(50, 19))], [[&"iron_plate"], [&"gear"]],
		"both reach the joint on tick 10; the plate from behind takes the back slot and the gear waits")
	Fx.steps(sim, 5)
	eq(sim.belts.items_at(Vector2i(50, 20)), [&"iron_plate", &"gear"], "the gear follows on tick 15, when the plate moves up")


## Bug: a splitter waits for an output that exists but is full instead of skipping it.
func test_a_splitter_skips_an_output_that_is_full() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var r: Dictionary = _splitter_rig(false)
	var sim: Sim = r["sim"]
	Fx.steps(sim, 200)
	eq([_held(sim, r["n"]), _held(sim, r["e"]), sim.belts.items_at(Vector2i(32, 51))], [5, 5, [&"iron_plate", &"iron_plate"]],
		"the south belt ends in nothing and is full after plates 3 and 6; N E S N E S N E, then N E N E past it: 5, 5 and 2 on the south belt")


## Bug: the splitter's turn is not saved, so a loaded game starts again at the left output.
func test_a_splitter_keeps_its_turn_across_save_and_load() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var r: Dictionary = _splitter_rig(true)
	var sim: Sim = r["sim"]
	Fx.steps(sim, 23)
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	Fx.steps(back, 200)
	eq([_held(back, r["n"]), _held(back, r["e"]), _held(back, r["s"])], [4, 4, 4],
		"plate 1 left north on tick 21, so after the save at 23 the next goes east: 4, 4, 4 as with no save")


## Bug: a belt pushes into any machine it faces, not only through an input port.
func test_a_belt_feeds_a_machine_only_through_an_input_port() -> void:
	if needs([WorldGrid, Machine, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(40, 20), EAST)
	var crate: int = Fx.place(sim, &"crate", Vector2i(41, 20), 0)
	sim.belts.insert_at(sim, Vector2i(40, 20), &"iron_plate")
	Fx.steps(sim, 30)
	eq([sim.belts.items_at(Vector2i(40, 20)), _held(sim, crate)], [[&"iron_plate"], 0],
		"a crate at rotation 0 takes belts from the south only; the plate waits at its west side")


## Bug: a removed belt stays linked, so the belt behind keeps pushing into it and items vanish.
func test_removing_a_belt_returns_its_items_and_stops_the_belt_behind() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	_line(sim, 40, 42, 30)
	var mid: int = sim.entity_at(Vector2i(41, 30))
	sim.belts.insert_at(sim, Vector2i(41, 30), &"gear")
	Fx.steps(sim, 5)
	sim.belts.insert_at(sim, Vector2i(41, 30), &"wire")
	var r: Dictionary = sim.apply(Cmd.remove(mid))
	eq(r["returned"], {&"iron_plate": 1, &"gear": 1, &"wire": 1}, "the belt's cost and both items on it")
	sim.belts.insert_at(sim, Vector2i(40, 30), &"iron_plate")
	Fx.steps(sim, 40)
	eq([sim.belts.items_at(Vector2i(40, 30)), sim.belts.count_items()], [[&"iron_plate"], 1],
		"the plate waits at the end of the first belt and nothing reaches the third")


## Bug: a rotated belt keeps its old link and sends items the old way, or nowhere.
func test_a_rotated_belt_sends_its_items_the_new_way() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	var b: int = Fx.place(sim, &"belt", Vector2i(41, 40), EAST)
	Fx.place(sim, &"belt", Vector2i(41, 41), 2)
	sim.belts.insert_at(sim, Vector2i(41, 40), &"gear")
	sim.step()
	sim.apply(Cmd.rotate(b))
	Fx.steps(sim, 19)
	eq([sim.belts.items_at(Vector2i(41, 40)), sim.belts.items_at(Vector2i(41, 41))], [[], [&"gear"]],
		"turned to face south after tick 1, the belt hands the gear to the belt south of it on tick 10")


## Bug: take_at removes the back-most match, so the front item stays and blocks the cell.
func test_take_at_removes_the_front_most_match() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var sim: Sim = Fx.sim(Fx.FREE)
	Fx.place(sim, &"belt", Vector2i(40, 50), EAST)
	sim.belts.insert_at(sim, Vector2i(40, 50), &"gear")
	Fx.steps(sim, 5)
	sim.belts.insert_at(sim, Vector2i(40, 50), &"gear")
	sim.belts.take_at(Vector2i(40, 50), &"gear")
	eq(sim.belt_items(), [{"cell": Vector2i(40, 50), "slot": 0, "item": &"gear", "ready": 10}],
		"the gear in the front slot goes; the one put in on tick 5 stays in the back slot")


## Bugs: a splitter copying an item into two outputs, two feeders writing one back slot in the
## same tick, an item lost at a belt facing straight back, a turn or ready tick lost in a save.
func test_items_on_random_layouts_are_never_lost_or_copied() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	eq(_layout_problems(), [], "for every seed: a 5x5 patch of belts and splitters facing every way keeps each item inserted, never puts two in one slot, and a copy loaded on tick 60 ends the same")


## Bug caught: the packed view out of step with belt_items(): another order, a slot or ready tick
## from the wrong item, an item index that names another item, or a stale count.
func test_the_packed_belt_view_lists_the_same_items_as_belt_items_every_tick() -> void:
	if needs([WorldGrid, BeltNet]):
		return
	var wrong: Array[String] = []
	var kinds: Array[StringName] = [&"iron_ore", &"gear", &"wire", &"copper_plate"]
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		var sim: Sim = Fx.sim(Fx.FREE)
		var cells: Array[Vector2i] = []
		for z: int in range(6):
			for x: int in range(6):
				var roll: float = rng.randf()
				if roll < 0.15:
					continue
				var at: Vector2i = Vector2i(50 + x, -50 + z)
				Fx.place(sim, &"splitter" if roll < 0.3 else &"belt", at, rng.randi_range(0, 3))
				cells.append(at)
		var most: int = 0
		for t: int in range(200):
			for k: int in range(2):
				if rng.randf() < 0.5:
					sim.belts.insert_at(sim, cells[rng.randi_range(0, cells.size() - 1)], kinds[rng.randi_range(0, kinds.size() - 1)])
			if t == 120 and not cells.is_empty():
				sim.apply(Cmd.remove(sim.entity_at(cells[0])))
			sim.step()
			var bad: String = _packed_problem(sim)
			most = maxi(most, sim.belts.count_items())
			if bad != "":
				wrong.append("seed %d tick %d: %s" % [s, sim.tick, bad])
				break
		if most < 20:
			wrong.append("seed %d: at most %d items on the belts" % [s, most])
	eq(wrong, [], "for every seed and tick, the packed arrays give the cell, slot, item and ready tick of each belt_items() row, in order")


func _packed_problem(sim: Sim) -> String:
	var rows: Array[Dictionary] = sim.belt_items()
	var p: Dictionary = sim.belt_items_packed()
	var xs: PackedInt32Array = p["x"]
	var zs: PackedInt32Array = p["z"]
	var slots: PackedInt32Array = p["slot"]
	var kinds: PackedInt32Array = p["item"]
	var ready: PackedInt64Array = p["ready"]
	for a: int in [xs.size(), zs.size(), slots.size(), kinds.size(), ready.size()]:
		if a != rows.size():
			return "%d rows, packed arrays of %d" % [rows.size(), a]
	for i: int in range(rows.size()):
		var r: Dictionary = rows[i]
		var got: Array = [Vector2i(xs[i], zs[i]), slots[i], sim.data.item_ids[kinds[i]], ready[i]]
		var want: Array = [r["cell"], r["slot"], r["item"], r["ready"]]
		if got != want:
			return "row %d: packed %s, belt_items %s" % [i, got, want]
	return ""


## The golden splitter layout with the south output on, ending in a crate when `south_crate`,
## else in nothing. Crate (30, 50) holds 12 plates.
func _splitter_rig(south_crate: bool) -> Dictionary:
	var sim: Sim = Fx.sim(Fx.FREE)
	var src: int = Fx.place(sim, &"crate", Vector2i(30, 50), EAST)
	Fx.place(sim, &"belt", Vector2i(31, 50), EAST)
	Fx.place(sim, &"splitter", Vector2i(32, 50), EAST)
	Fx.place(sim, &"belt", Vector2i(32, 49), 0)
	var cn: int = Fx.place(sim, &"crate", Vector2i(32, 48), 0)
	Fx.place(sim, &"belt", Vector2i(33, 50), EAST)
	var ce: int = Fx.place(sim, &"crate", Vector2i(34, 50), EAST)
	Fx.place(sim, &"belt", Vector2i(32, 51), 2)
	var cs: int = 0
	if south_crate:
		cs = Fx.place(sim, &"crate", Vector2i(32, 52), 2)
	sim.backpack.add(&"iron_plate", 12)
	sim.apply(Cmd.put(src, &"iron_plate", 12))
	return {"sim": sim, "n": cn, "e": ce, "s": cs}


func _layout_problems() -> Array[String]:
	var out: Array[String] = []
	var kinds: Array[StringName] = [&"iron_ore", &"gear", &"wire"]
	for s: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		var sim: Sim = Fx.sim(Fx.FREE)
		var cells: Array[Vector2i] = []
		for z: int in range(5):
			for x: int in range(5):
				var roll: float = rng.randf()
				if roll < 0.15:
					continue
				var at: Vector2i = Vector2i(50 + x, -50 + z)
				Fx.place(sim, &"splitter" if roll < 0.35 else &"belt", at, rng.randi_range(0, 3))
				cells.append(at)
		var want: Dictionary = {}
		var put: int = 0
		var back: Sim = null
		for t: int in range(200):
			if t == 60:
				back = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
			if rng.randf() < 0.3:
				var item: StringName = kinds[rng.randi_range(0, kinds.size() - 1)]
				var at: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
				if back != null:
					back.belts.insert_at(back, at, item)
				if sim.belts.insert_at(sim, at, item):
					put += 1
					want[item] = int(want.get(item, 0)) + 1
			sim.step()
			if back != null:
				back.step()
			var bad: String = _belt_problem(sim, put)
			if bad != "":
				out.append("seed %d tick %d: %s" % [s, sim.tick, bad])
				break
		if _mix(sim.belt_items()) != want:
			out.append("seed %d: items %s, inserted %s" % [s, _mix(sim.belt_items()), want])
		if back != null and back.belt_items() != sim.belt_items():
			out.append("seed %d: the copy loaded on tick 60 ended differently" % s)
	return out
