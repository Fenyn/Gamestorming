extends "res://tests/support/test_case.gd"
## Whole-game runs on fixture data with no options: a scripted first two minutes (unpack the kit,
## power, a drill, hand mining, crafting, a smelter fed by hand, research). Guards against hidden
## state: dictionary order, uninitialised fields, state left out of a save, anything that makes two
## runs or a saved and loaded run drift apart. It checks no numbers; the integration goldens do that.

const Fx = preload("res://tests/support/fixtures.gd")
const END_TICK: int = 2400
const SAVE_TICK: int = 1200


func _all() -> Array:
	return [WorldGrid, Machine, BeltNet, Inserter, Planet, PowerNet, PipeNet, Research, Survival]


## [tick, command]: the command is applied after `tick` steps.
func _script() -> Array:
	var kit: Array = [
		[&"solar_panel", 2], [&"power_pole", 6], [&"drill", 2], [&"smelter", 1], [&"lab", 1],
		[&"regolith_oven", 1], [&"iron_plate", 20], [&"copper_plate", 10], [&"ration", 2],
	]
	var out: Array = []
	for k: Array in kit:
		out.append([0, Cmd.take(1, k[0], k[1])])
	out.append_array([
		[0, Cmd.place(&"power_pole", Vector2i(3, 0), 0)],
		[0, Cmd.place(&"power_pole", Vector2i(8, 0), 0)],
		[0, Cmd.place(&"solar_panel", Vector2i(4, -3), 0)],
		[0, Cmd.place(&"drill", Vector2i(10, 0), 1)],
		[0, Cmd.place(&"smelter", Vector2i(5, 2), 0)],
		[20, Cmd.mine(Vector2i(10, 3))],
		[40, Cmd.craft(&"gear", 3)],
		[100, Cmd.take(5, &"iron_ore", 2)],
		[100, Cmd.put(6, &"iron_ore", 2)],
		[200, Cmd.craft(&"wire", 2)],
		[300, Cmd.place(&"lab", Vector2i(4, 5), 0)],
		[300, Cmd.research(&"automation")],
		[500, Cmd.mine(Vector2i(10, 20))],
		[700, Cmd.set_survival(true, false, true)],
		[900, Cmd.refill()],
		[1000, Cmd.craft(&"survey_pack", 1)],
		[1100, Cmd.place(&"regolith_oven", Vector2i(-6, 4), 0)],
		[1200, Cmd.put(7, &"survey_pack", 1)],
		[1250, Cmd.mine_stop()],
		[1300, Cmd.put(8, &"carbonate", 20)],
		[1500, Cmd.take(6, &"iron_plate", 2)],
		[1800, Cmd.eat()],
		[2000, Cmd.place(&"power_pole", Vector2i(-3, 8), 0)],
	])
	return out


## Runs the script from `sim`'s tick to `to_tick`; returns every command result and every tick's
## events, in order.
func _run(sim: Sim, to_tick: int) -> Array:
	var script: Array = _script()
	var trace: Array = []
	while sim.tick < to_tick:
		for row: Array in script:
			if int(row[0]) == sim.tick:
				trace.append(sim.apply(row[1]))
		sim.step()
		trace.append(sim.drain_events())
	return trace


func test_two_runs_of_the_same_script_match() -> void:
	if needs(_all()):
		return
	var a: Sim = Fx.sim()
	var b: Sim = Fx.sim()
	var log_a: Array = _run(a, END_TICK)
	var log_b: Array = _run(b, END_TICK)
	eq(log_b == log_a, true, "the same results and events on every tick")
	eq(JSON.stringify(b.to_dict(), "", true, true), JSON.stringify(a.to_dict(), "", true, true), "and the same state at tick %d" % END_TICK)


func test_a_game_saved_halfway_ends_like_one_that_never_stopped() -> void:
	if needs(_all()):
		return
	var whole: Sim = Fx.sim()
	var whole_log: Array = _run(whole, END_TICK)
	var first: Sim = Fx.sim()
	var first_log: Array = _run(first, SAVE_TICK)
	# The fixture chain: Unpack on tick 1, Power on tick 2, Iron once the smelter gets ore after tick
	# 100; the lab placed after tick 300 is Research's first step, and the pack that sets it working
	# comes after the save.
	eq(first.to_dict()["goals"], {"goal": "research", "steps": ["lab"]}, "the save falls inside a goal with one of its three steps done")
	var second: Sim = Sim.from_bytes(first.to_bytes(), Fx.data())
	var second_log: Array = _run(second, END_TICK)
	eq(first_log + second_log == whole_log, true, "the events after loading match the uninterrupted run")
	eq(JSON.stringify(second.to_dict(), "", true, true), JSON.stringify(whole.to_dict(), "", true, true), "and so does the final state")
	eq(second.to_dict()["goals"], {"goal": "research", "steps": ["lab", "lab_working"]}, "the lab worked after the load, so the loaded goal moved on")
