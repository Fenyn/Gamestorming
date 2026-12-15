extends "res://tests/support/test_case.gd"
## Sim: command checking, blueprints filled from the backpack, packed machines, removal refunds and
## refusals, events stamped with the tick, and save and load. These run on module stubs, so every
## placement is one that is also legal on the fixture map once WorldGrid is real.

const Fx = preload("res://tests/support/fixtures.gd")
const CRATE_AT: Vector2i = Vector2i(5, 5)
const SMELTER_AT: Vector2i = Vector2i(8, 5)
const INSERTER_AT: Vector2i = Vector2i(5, 8)


func _sim() -> Sim:
	return Fx.sim({"all_unlocked": true})


func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func test_a_new_game_has_the_lander_and_an_empty_backpack() -> void:
	var sim: Sim = _sim()
	eq(sim.entities(), [{"id": 1, "def": &"lander", "origin": Vector2i(-2, -2), "rotation": 0, "built": true}], "entity 1 is the lander on cells -2..2")
	eq([sim.lander_id(), sim.tick, sim.backpack.is_empty(), sim.backpack.slot_count()], [1, 0, true, 24], "tick 0 and 24 empty backpack slots")


func test_new_game_refuses_bad_data_and_unknown_options() -> void:
	expect_errors(1, "Sim.new_game")
	check(Sim.new_game(Fx.data({"rules": {"backpack_slots": -1}})) == null, "data with an error gives no sim")
	expect_errors(1, "unknown option")
	check(Fx.sim({"god_mode": true}) == null, "an unknown option gives no sim")


func test_placing_fills_the_blueprint_from_the_backpack() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 3)
	var r: Dictionary = sim.apply(Cmd.place(&"crate", CRATE_AT, 0))
	eq([r["ok"], r["id"], r["built"], r["moved"]], [true, 2, false, {&"iron_plate": 3}], "3 of the crate's 4 plates move in; it stays a blueprint")
	eq(sim.blueprint_view(2), {"needed": {&"iron_plate": 4}, "delivered": {&"iron_plate": 3}, "blocked": &""}, "the panel shows 3 of 4 and nothing blocks it")
	var ev: Array[Dictionary] = sim.drain_events()
	eq(ev.map(func(e: Dictionary) -> StringName: return e["type"]), [Events.BLUEPRINT_PLACED, Events.BLUEPRINT_PROGRESS], "placed, then one progress event")
	eq(ev[1], {"type": Events.BLUEPRINT_PROGRESS, "tick": 0, "id": 2, "item": &"iron_plate", "count": 3,
		"delivered": {&"iron_plate": 3}, "missing": {&"iron_plate": 1}}, "the progress event says what came and what is left")


func test_contribute_finishes_the_blueprint_and_builds_it() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 3)
	sim.apply(Cmd.place(&"crate", CRATE_AT, 0))
	sim.backpack.add(&"iron_plate", 5)
	sim.drain_events()
	var r: Dictionary = sim.apply(Cmd.contribute(2))
	eq([r["ok"], r["moved"], r["built"]], [true, {&"iron_plate": 1}, true], "one more plate finishes the crate")
	eq([sim.entity(2)["built"], sim.blueprint_view(2), sim.backpack.count(&"iron_plate")], [true, {}, 4], "built, no blueprint left, 4 plates kept")
	eq(Fx.of_type(sim.drain_events(), Events.BUILT).size(), 1, "one built event")


func test_a_blueprint_takes_each_part_it_lists_in_cost_order() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 1)
	sim.backpack.add(&"wire", 4)
	var r: Dictionary = sim.apply(Cmd.place(&"inserter", INSERTER_AT, 0))
	eq(r["moved"], {&"iron_plate": 1, &"wire": 1}, "1 plate and 1 of 4 wires go in; the gear is missing")
	sim.backpack.add(&"gear", 5)
	var p: Dictionary = sim.apply(Cmd.put(2, &"gear", 5))
	eq([p["ok"], p["moved"], sim.entity(2)["built"]], [true, 1, true], "putting 5 gears moves 1 and builds the inserter")
	eq([sim.backpack.count(&"gear"), sim.backpack.count(&"wire")], [4, 3], "4 gears and 3 wires stay in the backpack")


func test_a_packed_machine_builds_at_once_and_keeps_the_parts() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"smelter", 1)
	sim.backpack.add(&"iron_plate", 6)
	var r: Dictionary = sim.apply(Cmd.place(&"smelter", SMELTER_AT, 0))
	eq([r["built"], r["moved"]], [true, {}], "the packed smelter is built and takes no parts")
	eq([sim.backpack.count(&"smelter"), sim.backpack.count(&"iron_plate")], [0, 6], "the packed smelter is used up and the 6 plates stay")
	eq(sim.blueprint_view(r["id"]), {}, "no blueprint was made")


func test_free_build_places_a_finished_machine_with_no_parts() -> void:
	var sim: Sim = Fx.sim(Fx.FREE)
	var r: Dictionary = sim.apply(Cmd.place(&"assembler", Vector2i(20, 20), 0))
	eq([r["ok"], r["built"]], [true, true], "built at once with an empty backpack")


func test_removing_a_built_machine_returns_its_cost() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"smelter", 1)
	var id: int = Fx.place(sim, &"smelter", SMELTER_AT)
	sim.drain_events()
	var r: Dictionary = sim.apply(Cmd.remove(id))
	eq([r["ok"], r["returned"]], [true, {&"iron_plate": 6}], "a smelter placed from the kit comes back as its 6 plates")
	eq([sim.entity(id), sim.backpack.count(&"iron_plate"), sim.backpack.count(&"smelter")], [{}, 6, 0], "the entity is gone and the plates are in the backpack")
	eq(sim.drain_events(), [{"type": Events.REMOVED, "tick": 0, "id": id, "def": &"smelter", "returned": {&"iron_plate": 6}}], "one removed event")


func test_removing_a_blueprint_returns_only_what_was_delivered() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 3)
	var id: int = Fx.place(sim, &"crate", CRATE_AT)
	eq(sim.apply(Cmd.remove(id))["returned"], {&"iron_plate": 3}, "3 plates were delivered, 3 come back")


func test_removal_is_refused_when_the_backpack_cannot_hold_the_refund() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 4)
	var id: int = Fx.place(sim, &"crate", CRATE_AT)
	sim.backpack.add(&"copper_plate", 1200)
	var before: String = _text(sim.to_dict())
	eq(sim.apply(Cmd.remove(id))["error"], Cmd.BACKPACK_FULL, "24 full stacks leave no slot for 4 plates")
	eq(_text(sim.to_dict()), before, "and nothing changed")
	sim.backpack.remove(&"copper_plate", 50)
	eq([sim.apply(Cmd.remove(id))["ok"], sim.backpack.count(&"iron_plate")], [true, 4], "with one slot free the crate comes back as 4 plates")


func test_rotate_turns_clockwise_and_wraps() -> void:
	var sim: Sim = Fx.sim(Fx.FREE)
	var id: int = Fx.place(sim, &"crate", CRATE_AT)
	var turns: Array = []
	for i: int in range(4):
		turns.append(sim.apply(Cmd.rotate(id))["rotation"])
	eq(turns, [1, 2, 3, 0], "four turns come back to 0")
	eq(Fx.of_type(sim.drain_events(), Events.ROTATED).size(), 4, "one rotated event a turn")


func test_set_recipe_checks_the_machine_and_the_recipe() -> void:
	var sim: Sim = Fx.sim(Fx.FREE)
	var asm: int = Fx.place(sim, &"assembler", Vector2i(20, 20))
	var codes: Array = [
		sim.apply(Cmd.set_recipe(asm, &"warp_core"))["error"],
		sim.apply(Cmd.set_recipe(asm, &"iron_plate"))["error"],
		sim.apply(Cmd.set_recipe(1, &"gear"))["error"],
	]
	eq(codes, [Cmd.UNKNOWN_RECIPE, Cmd.WRONG_MACHINE, Cmd.NO_RECIPE_CHOICE], "unknown recipe, a smelting recipe, the lander")
	sim.drain_events()
	eq(sim.apply(Cmd.set_recipe(asm, &"gear")), {"ok": true, "error": Cmd.NO_ERROR, "returned": {}}, "gear is an assembling recipe")
	eq(Fx.of_type(sim.drain_events(), Events.RECIPE_SET).size(), 1, "one recipe_set event")


func test_events_from_commands_carry_the_last_steps_tick() -> void:
	var sim: Sim = _sim()
	Fx.steps(sim, 3)
	sim.drain_events()
	sim.backpack.add(&"iron_plate", 1)
	Fx.place(sim, &"crate", CRATE_AT)
	eq(sim.drain_events().map(func(e: Dictionary) -> int: return e["tick"]), [3, 3], "both events from a command after 3 steps say tick 3")


func test_refused_commands_change_nothing() -> void:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 3)
	sim.backpack.add(&"smelter", 1)
	var bp: int = Fx.place(sim, &"crate", CRATE_AT)
	var smelter: int = Fx.place(sim, &"smelter", SMELTER_AT)
	sim.drain_events()
	var rows: Array = [
		[{}, Cmd.BAD_COMMAND, ""],
		[{"type": 7}, Cmd.BAD_COMMAND, ""],
		[{"type": "fly"}, Cmd.UNKNOWN_COMMAND, ""],
		[{"type": Cmd.PLACE, "origin": [20, 20], "rotation": 0}, Cmd.BAD_FIELD, "def"],
		[{"type": Cmd.PLACE, "def": "crate", "origin": [1.5, 2], "rotation": 0}, Cmd.BAD_FIELD, "origin"],
		[{"type": Cmd.PLACE, "def": "crate", "origin": [20, 20], "rotation": "1"}, Cmd.BAD_FIELD, "rotation"],
		[Cmd.place(&"warp_gate", Vector2i(20, 20), 0), Cmd.UNKNOWN_DEF, ""],
		[Cmd.place(&"lander", Vector2i(20, 20), 0), Cmd.FIXED, ""],
		[Cmd.place(&"crate", Vector2i(20, 20), 4), Cmd.BAD_ROTATION, ""],
		[{"type": Cmd.REMOVE, "id": "two"}, Cmd.BAD_FIELD, "id"],
		[Cmd.remove(99), Cmd.UNKNOWN_ENTITY, ""],
		[Cmd.remove(1), Cmd.FIXED, ""],
		[Cmd.rotate(1), Cmd.FIXED, ""],
		[Cmd.set_recipe(bp, &"gear"), Cmd.NOT_BUILT, ""],
		[Cmd.set_recipe(smelter, &"iron_plate"), Cmd.NO_RECIPE_CHOICE, ""],
		[Cmd.put(smelter, &"unobtainium", 1), Cmd.UNKNOWN_ITEM, ""],
		[Cmd.put(smelter, &"iron_plate", 0), Cmd.BAD_COUNT, ""],
		[Cmd.put(bp, &"copper_plate", 1), Cmd.MISSING_ITEMS, ""],
		[Cmd.take(bp, &"iron_plate", 1), Cmd.NOTHING_TO_TAKE, ""],
		[Cmd.contribute(smelter), Cmd.NOT_BLUEPRINT, ""],
		[Cmd.contribute(bp), Cmd.NOTHING_NEEDED, ""],
		[{"type": Cmd.MINE, "cell": "here"}, Cmd.BAD_FIELD, "cell"],
		[{"type": Cmd.CRAFT, "recipe": 5, "count": 1}, Cmd.BAD_FIELD, "recipe"],
		[{"type": Cmd.CRAFT, "recipe": "gear", "count": "2"}, Cmd.BAD_FIELD, "count"],
		[Cmd.cancel_craft(-1), Cmd.BAD_INDEX, ""],
		[{"type": Cmd.RESEARCH, "tech": 5}, Cmd.BAD_FIELD, "tech"],
		[Cmd.research(&"warp_drive"), Cmd.UNKNOWN_TECH, ""],
		[{"type": Cmd.SET_SURVIVAL}, Cmd.BAD_FIELD, "air"],
		[{"type": Cmd.SET_SURVIVAL, "air": "yes"}, Cmd.BAD_FIELD, "air"],
		[{"type": Cmd.SET_PACK_POSITION, "pack": 1, "position": "here"}, Cmd.BAD_FIELD, "position"],
		[{"type": Cmd.RECOVER_PACK, "pack": "a"}, Cmd.BAD_FIELD, "pack"],
	]
	eq(_refusal_problems(sim, rows), [], "each command gives its error and leaves state and events untouched")


func test_save_and_load_through_json_gives_the_same_state() -> void:
	var sim: Sim = _busy_sim()
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	eq(_text(back.to_dict()), _text(sim.to_dict()), "to_dict after loading through JSON equals to_dict before saving")


func test_a_loaded_game_runs_on_exactly_like_the_original() -> void:
	var sim: Sim = _busy_sim()
	var back: Sim = Sim.from_dict(Fx.json_round_trip(sim.to_dict()), sim.data)
	sim.drain_events()
	Fx.steps(sim, 45)
	Fx.steps(back, 45)
	eq(_text(back.to_dict()), _text(sim.to_dict()), "45 ticks later the two states match")
	eq(back.drain_events(), sim.drain_events(), "and they raised the same events")


func test_a_save_from_another_version_is_refused() -> void:
	var d: Dictionary = _sim().to_dict()
	d["version"] = Sim.SAVE_VERSION + 1
	expect_errors(1, "save version")
	check(Sim.from_dict(d, Fx.data()) == null, "a newer save gives no sim")


## Bug caught: a save path that goes back to JSON text, whose parser reads some doubles one
## unit in the last place off.
func test_awkward_floats_survive_the_save_round_trip() -> void:
	var d: Dictionary = {"a": 13.0 / 11.0, "b": 2.0 / 17.0, "c": 0.1 + 0.2, "d": 1e-9,
		"e": 10.500497925, "f": 1.2345678901234567e300}
	var back: Dictionary = Fx.save_round_trip(d)
	for key: String in d:
		check(back[key] == d[key], "%s came back as %s, saved %s" % [key, var_to_str(back[key]), var_to_str(d[key])])


## Bug caught: a codec that turns every number into a float, as JSON does.
func test_types_survive_the_save_round_trip() -> void:
	var d: Dictionary = {"n": 7, "f": 7.0, "s": "x", "t": true, "list": [1, 2.5, "a", [3, 4]],
		"nest": {"k": {"deep": 9}}, "cell": [3, -4]}
	var back: Dictionary = Fx.save_round_trip(d)
	eq(typeof(back["n"]), TYPE_INT, "an int stays an int")
	eq(typeof(back["f"]), TYPE_FLOAT, "a float stays a float")
	eq(typeof(back["list"][0]), TYPE_INT, "an int in an array stays an int")
	eq(typeof(back["nest"]["k"]["deep"]), TYPE_INT, "an int in a nested dictionary stays an int")
	eq(typeof(back["nest"].keys()[0]), TYPE_STRING, "keys stay Strings")
	check(back == d, "the whole structure is equal")


## Bug caught: to_bytes saving something other than to_dict().
func test_from_bytes_continues_exactly_as_the_original() -> void:
	var sim: Sim = _busy_sim()
	Fx.steps(sim, 300)
	var back: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	check(back.to_dict() == sim.to_dict(), "to_dict equals after loading from bytes")
	eq(_text(back.to_dict()), _text(sim.to_dict()), "and the JSON text equals")
	sim.drain_events()
	Fx.steps(sim, 200)
	Fx.steps(back, 200)
	check(back.to_dict() == sim.to_dict(), "200 ticks later the dictionaries match")
	eq(_text(back.to_dict()), _text(sim.to_dict()), "and the JSON text matches")


## Bug caught: from_bytes crashing, or returning a half-made sim, on a damaged save.
func test_from_bytes_refuses_bytes_that_are_not_a_save() -> void:
	expect_errors(1, "Sim.from_bytes")
	check(Sim.from_bytes(PackedByteArray(), Fx.data()) == null, "empty bytes give no sim")
	expect_errors(1, "Sim.from_bytes")
	check(Sim.from_bytes(var_to_bytes([1, 2, 3]), Fx.data()) == null, "an array gives no sim")


## Bug caught: a save naming an id the data no longer holds reaches world.occupy with a null def or
## Research._unlock(null) and raises, instead of coming back null so the game can set it aside.
func test_a_save_that_names_an_id_the_data_does_not_hold_is_refused() -> void:
	var base: Dictionary = Fx.save_round_trip(_busy_sim().to_dict())
	check(Sim.from_dict(base.duplicate(true), Fx.data()) != null, "the untouched save loads")
	var cases: Array = [
		["machine 'teleporter'", func(d: Dictionary) -> void: (d["entities"] as Array)[1]["def"] = "teleporter"],
		["tech 'time_travel'", func(d: Dictionary) -> void: (d["research"]["done"] as Array).append("time_travel")],
		["solid 'unobtainium'", func(d: Dictionary) -> void: (d["backpack"]["slots"] as Array)[0] = ["unobtainium", 3]],
		["fluid 'lava'", func(d: Dictionary) -> void: d["machines"][str(d["lander"])]["fluids"]["lava"] = 5.0],
		["goal 'moon_base'", func(d: Dictionary) -> void: d["goals"]["goal"] = "moon_base"],
		["goal step 'flag' in goal 'unpack'", func(d: Dictionary) -> void: (d["goals"]["steps"] as Array).append("flag")],
	]
	for row: Array in cases:
		var d: Dictionary = base.duplicate(true)
		(row[1] as Callable).call(d)
		expect_errors(1, row[0])
		check(Sim.from_dict(d, Fx.data()) == null, "a save naming %s gives no sim" % row[0])
		expect_errors(1, row[0])
		check(Sim.from_bytes(var_to_bytes(d), Fx.data()) == null, "and from_bytes refuses it too")


## A crate blueprint with 3 of 4 plates, a built smelter, a gear job half done, plates in the
## backpack, tick 9.
func _busy_sim() -> Sim:
	var sim: Sim = _sim()
	sim.backpack.add(&"iron_plate", 9)
	sim.backpack.add(&"smelter", 1)
	Fx.place(sim, &"smelter", SMELTER_AT)
	sim.apply(Cmd.craft(&"gear", 3))
	Fx.place(sim, &"crate", CRATE_AT)
	Fx.steps(sim, 9)
	return sim


func _refusal_problems(sim: Sim, rows: Array) -> Array[String]:
	var out: Array[String] = []
	for row: Variant in rows:
		var cmd: Dictionary = row[0]
		var want: StringName = row[1]
		var field: String = row[2]
		var before: String = _text(sim.to_dict())
		var r: Dictionary = sim.apply(cmd)
		var got_field: String = str(r.get("field", ""))
		if r["ok"] or r["error"] != want or got_field != field:
			out.append("%s gave %s, want %s %s" % [cmd, r, want, field])
		elif _text(sim.to_dict()) != before:
			out.append("%s changed the state" % [cmd])
		elif not sim.drain_events().is_empty():
			out.append("%s raised an event" % [cmd])
	return out
