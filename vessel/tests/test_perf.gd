extends "res://tests/test_case.gd"
## Design doc 21: measure tick cost at 300 belt slots and 100 pipe segments.

## Budget for one tick (the sim runs 10 a second, so this is 2% of the time).
const BUDGET_USEC: int = 2000


func test_tick_cost_at_300_belt_slots_and_100_pipes() -> void:
	var sim: VesselSim = new_sim()
	sim.size = Vector3i(40, 3, 50)
	sim.coin = 100000
	var slots: int = 0
	for r: int in 22:
		var src: MachineState = sim.place(&"crate", Vector3i(20, 0, r), 0)
		var dst: MachineState = sim.place(&"crate", Vector3i(28, 0, r), 0)
		src.stock = {&"rock_salt": 50}
		var belt: LinkState = sim.add_link(&"wooden_belt", src, 1, dst, 0)
		if belt != null:
			slots += floori(belt.length / belt.def.spacing)
	var pipes: int = 0
	for r: int in 10:
		var prev: MachineState = null
		for k: int in 11:
			var j: MachineState = sim.place(&"junction", Vector3i(10 + k * 2, 0, 30 + r), 0)
			if prev != null:
				var p: LinkState = sim.add_link(&"copper_pipe", prev, 3, j, 2)
				if p != null:
					pipes += 1
					p.pool.fluid = &"water"
					p.pool.amount = p.pool.capacity * float((k * 7 + r * 3) % 10) / 10.0
			prev = j
	check(slots >= 300, "at least 300 belt slots, got %d" % slots)
	check_eq(pipes, 100, "100 pipes")
	sim.run_seconds(15.0)
	var items: int = 0
	for l: LinkState in sim.logistics.links:
		items += l.item_ids.size()
	check(items >= 250, "belts carry items, got %d" % items)
	var n: int = 100
	var t0: int = Time.get_ticks_usec()
	for i: int in n:
		sim.tick()
	var per_tick: int = (Time.get_ticks_usec() - t0) / n
	print("PERF tick %d usec, %d belt slots, %d items, %d pipes, %d machines" % [per_tick, slots, items, pipes, sim.machines.size()])
	check(per_tick < BUDGET_USEC, "tick under %d usec, got %d" % [BUDGET_USEC, per_tick])
