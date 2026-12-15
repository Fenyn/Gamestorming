extends "res://tests/support/test_case.gd"
## Sim.blackout_share(), which the visor's strain follows. Fixture: blackout 10 s after air runs
## out, 20 ticks a second, so the count runs to 200. Air is cut to 1 s (20 ticks): it empties on
## tick 20 and the blackout comes on tick 220.

const Fx = preload("res://tests/support/fixtures.gd")
const SHORT_AIR: Dictionary = {"rules": {"survival": {"air_seconds": 1}}}


## Bug caught: the share reads the air meter instead of the count, so it is not 0 while air is
## still up or on the tick air runs out, or it does not climb 1/200 a tick after that.
func test_the_share_climbs_one_two_hundredth_a_tick_after_air_runs_out() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim({}, SHORT_AIR)
	var got: Array[float] = [sim.blackout_share()]
	for at: int in [19, 20, 21, 120, 219]:
		Fx.steps(sim, at - sim.tick)
		got.append(sim.blackout_share())
	eq(got, [0.0, 0.0, 0.0, 0.005, 0.5, 0.995], "ticks 0, 19, 20, 21, 120 and 219: 0, 0, 0, 1/200, 100/200, 199/200")


## Bug caught: the share stays near 1 after the blackout fills the tank, so the strain never
## lifts after waking.
func test_the_share_is_0_once_the_blackout_has_filled_the_tank() -> void:
	if needs([Survival]):
		return
	var sim: Sim = Fx.sim({}, SHORT_AIR)
	Fx.steps(sim, 220)
	eq([Fx.of_type(sim.drain_events(), Events.BLACKOUT).size(), sim.blackout_share()], [1, 0.0], "the blackout on tick 220 leaves the share at 0")
	Fx.steps(sim, 21)
	eq(sim.blackout_share(), 0.005, "it starts again from 0 when the refilled air runs out on tick 240")


## Bug caught: the count is not part of the share's save, so a game loaded mid-count shows no
## strain and then blacks out with no warning.
func test_the_share_survives_a_save_and_load_mid_count() -> void:
	if needs([Survival]):
		return
	var data: GameData = Fx.data(SHORT_AIR)
	var sim: Sim = Sim.new_game(data, {})
	Fx.steps(sim, 120)
	var back: Sim = Sim.from_bytes(sim.to_bytes(), data)
	eq(back.blackout_share(), 0.5, "a load at tick 120 gives 100/200")
	Fx.steps(sim, 50)
	Fx.steps(back, 50)
	eq([sim.blackout_share(), back.blackout_share()], [0.75, 0.75], "both reach 150/200 50 ticks on")


## Bug caught: the share counts on while air is switched off, or a refill leaves it up until the
## next tick.
func test_the_share_is_0_while_air_is_off_or_refilled() -> void:
	if needs([Machine, Survival]):
		return
	var sim: Sim = Fx.sim({}, SHORT_AIR)
	Fx.steps(sim, 120)
	sim.apply(Cmd.set_survival(false, true, true))
	var off: float = sim.blackout_share()
	Fx.steps(sim, 30)
	var still_off: float = sim.blackout_share()
	sim.apply(Cmd.set_survival(true, true, true))
	var back_on: float = sim.blackout_share()
	sim.step()
	eq([off, still_off, back_on, sim.blackout_share()], [0.0, 0.0, 0.5, 0.505],
		"0 while off, the count held at 100 while off, then 101/200 a tick after air is back on")
	eq([sim.apply(Cmd.refill())["ok"], sim.blackout_share()], [true, 0.0], "a refill at the lander puts it back to 0 at once")
