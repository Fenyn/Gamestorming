extends "res://tests/test_case.gd"
## Workshop upgrades bought from the Rooms tab, and machines locked behind them.


func test_alembic_is_locked_until_the_high_ceiling() -> void:
	var sim: VesselSim = new_sim()
	check_eq(sim.can_place(&"alembic", Vector3i(6, 0, 5), 0), VesselSim.Fit.LOCKED, "locked at first")
	check(sim.buy_upgrade(&"high_ceiling"), "bought")
	check_eq(sim.can_place(&"alembic", Vector3i(6, 0, 5), 0), VesselSim.Fit.OK, "fits after")


func test_high_ceiling_raises_the_room_and_costs_coin_once() -> void:
	var sim: VesselSim = new_sim()
	var u: UpgradeDef = sim.data.upgrades[&"high_ceiling"] as UpgradeDef
	var coin: int = sim.coin
	var h: int = sim.size.y
	check(sim.buy_upgrade(&"high_ceiling"), "bought")
	check_eq(sim.size.y, u.room_height, "room raised")
	check(sim.size.y > h, "room is taller than before")
	check_eq(sim.coin, coin - u.price, "paid")
	check_eq(sim.can_buy_upgrade(&"high_ceiling"), VesselSim.Fit.OWNED, "can't buy twice")
	check(not sim.buy_upgrade(&"high_ceiling"), "second buy refused")
	check_eq(sim.coin, coin - u.price, "paid once")


func test_upgrade_needs_the_coin() -> void:
	var sim: VesselSim = new_sim()
	sim.coin = 10
	check_eq(sim.can_buy_upgrade(&"high_ceiling"), VesselSim.Fit.CANT_AFFORD, "too poor")
	check(not sim.upgrades.has(&"high_ceiling"), "not bought")


## The alembic is 3 cells tall, so on a firebox it reaches the 4th layer: only under the high ceiling.
func test_alembic_on_a_firebox_needs_the_extra_height() -> void:
	var sim: VesselSim = new_sim()
	sim.place(&"firebox_2x3", Vector3i(1, 0, 8), 0)
	sim.upgrades[&"high_ceiling"] = true
	check_eq(sim.can_place(&"alembic", Vector3i(1, 1, 8), 0), VesselSim.Fit.OUT_OF_BOUNDS, "unlocked but the room is 3 high")
	sim.upgrades.erase(&"high_ceiling")
	check(sim.buy_upgrade(&"high_ceiling"), "bought")
	check_eq(sim.can_place(&"alembic", Vector3i(1, 1, 8), 0), VesselSim.Fit.OK, "fits on the firebox under the high ceiling")


func test_links_may_run_higher_under_the_high_ceiling() -> void:
	var sim: VesselSim = new_sim()
	var barrel: MachineState = find(sim, &"water_barrel")
	var drain: MachineState = sim.place(&"drain", Vector3i(5, 0, 6), 0)
	var high: PackedVector3Array = PackedVector3Array([Vector3(5.5, 3.8, 4.0)])
	check_eq(sim.can_link(&"copper_pipe", barrel, 0, drain, 0, high), VesselSim.Fit.OUT_OF_BOUNDS, "3.8 m is above the low ceiling")
	sim.buy_upgrade(&"high_ceiling")
	check_eq(sim.can_link(&"copper_pipe", barrel, 0, drain, 0, high), VesselSim.Fit.OK, "fits under the high ceiling")
