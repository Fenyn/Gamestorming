extends "res://tests/support/test_case.gd"
## Blueprints: a blueprint takes only the parts its cost lists, never more than listed, and keeps
## what it was given through a save.

const Fx = preload("res://tests/support/fixtures.gd")


func _bp() -> Blueprints:
	var b: Blueprints = Blueprints.new()
	b.create(4, {"iron_plate": 1, "gear": 1, "wire": 1})
	return b


func test_deliver_takes_no_more_than_the_cost_lists() -> void:
	var b: Blueprints = _bp()
	eq(b.deliver(4, &"iron_plate", 5), 1, "the cost lists 1 plate, so 1 of 5 goes in")
	eq(b.deliver(4, &"iron_plate", 1), 0, "a second plate is refused")
	eq(b.deliver(4, &"copper_plate", 1), 0, "copper is not in the cost")
	eq(b.accepts(4, &"gear"), 1, "1 gear is still wanted")


func test_missing_keeps_cost_order_and_drops_finished_parts() -> void:
	var b: Blueprints = _bp()
	b.deliver(4, &"gear", 1)
	eq(b.missing(4).keys(), [&"iron_plate", &"wire"], "plate then wire, in cost order")
	eq(b.delivered(4), {&"gear": 1}, "delivered lists only the gear")
	eq(b.is_complete(4), false, "two parts are missing")
	b.deliver(4, &"iron_plate", 1)
	b.deliver(4, &"wire", 1)
	eq(b.is_complete(4), true, "every part is in")


func test_remove_returns_what_was_delivered_and_forgets_the_blueprint() -> void:
	var b: Blueprints = _bp()
	b.deliver(4, &"wire", 1)
	eq(b.remove(4), {&"wire": 1}, "the wire comes back")
	eq([b.has(4), b.ids()], [false, []], "and the blueprint is gone")


func test_ids_are_ascending_whatever_order_they_were_made_in() -> void:
	var b: Blueprints = Blueprints.new()
	b.create(9, {"iron_plate": 1})
	b.create(3, {"iron_plate": 1})
	b.create(6, {"iron_plate": 1})
	eq(b.ids(), [3, 6, 9], "blueprints finish in id order, so ids() must sort")


func test_save_and_load_keep_cost_and_parts() -> void:
	var b: Blueprints = _bp()
	b.deliver(4, &"gear", 1)
	var back: Blueprints = Blueprints.new()
	back.load_state(Fx.save_round_trip(b.save_state()))
	eq([back.cost(4), back.delivered(4), back.missing(4)], [b.cost(4), b.delivered(4), b.missing(4)], "cost, parts in and parts missing survive")
