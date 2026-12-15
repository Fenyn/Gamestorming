extends "res://tests/support/test_case.gd"
## The helmet visor (scripts/ui/visor.gd). Each layer follows its driver, the Soft suit moment
## plays once and leaves clean glass, a loaded game skips it, and nothing breaks without a sim.
## Run with scenes/dev/visor/visor_tests.gd.

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
const Fx = preload("res://tests/support/fixtures.gd")
const VISOR: PackedScene = preload("res://scenes/ui/visor.tscn")
const StubAtmosphere = preload("res://scenes/dev/visor/stub_atmosphere.gd")

## Fixture data where the Soft suit stage (pressure at least 6.3) fires on the first step.
const SOFT_SUIT_OVER: Dictionary = {"planet": {"start": {"pressure_kpa": 7.0}}}

var tree: SceneTree

var _game: Node = null
var _saved_sim: Sim = null
var _made: Array[Node] = []
var _links: Array[Array] = []


## Called by the runner after every test: frees what the test made and puts Game.sim back.
func tear_down() -> void:
	_drop_links()
	for n: Node in _made:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()
	_made.clear()
	if _game != null:
		_game.set(&"sim", _saved_sim)
	_game = null
	_saved_sim = null
	AtmoGlobals.reset()


# --- helpers ---

func _drop_links() -> void:
	for pair: Array in _links:
		var sig: Signal = pair[0]
		var c: Callable = pair[1]
		if sig.is_connected(c):
			sig.disconnect(c)
	_links.clear()


## Game.sim becomes `sim` (null allowed) until tear_down. False, with a failed check, when the
## Game autoload is missing.
func _use_sim(sim: Sim) -> bool:
	if _game == null:
		_game = tree.root.get_node_or_null(^"Game")
		check(_game != null, "the Game autoload is in the tree")
		if _game == null:
			return false
		_saved_sim = _game.get(&"sim")
	_game.set(&"sim", sim)
	return true


func _bus() -> Node:
	var bus: Node = tree.root.get_node_or_null(^"EventBus")
	check(bus != null, "the EventBus autoload is in the tree")
	return bus


## A visor in the tree. `setup` runs on it before it joins, so exports and signal counters are in
## place for _ready.
func _visor(use_sim: bool, setup: Callable = Callable()) -> Control:
	var v: Control = VISOR.instantiate() as Control
	v.set(&"use_sim", use_sim)
	if setup.is_valid():
		setup.call(v)
	tree.root.add_child(v)
	_made.append(v)
	return v


func _run(v: Control, seconds: float, dt: float) -> void:
	var left: float = seconds
	while left > 1e-9:
		var step: float = minf(dt, left)
		v.call(&"_process", step)
		left -= step


func _uniform(v: Control, name: StringName) -> float:
	var mat: ShaderMaterial = (v.get_node(^"Glass") as ColorRect).material as ShaderMaterial
	return float(mat.get_shader_parameter(name))


## Counts emissions of `sig` into counts[key]; with `stage` set, only for that stage id.
func _count(sig: Signal, counts: Dictionary, key: String, stage: StringName = &"") -> void:
	counts[key] = 0
	var c: Callable
	if stage == &"":
		c = func() -> void: counts[key] = int(counts[key]) + 1
	else:
		c = func(id: StringName) -> void:
			if id == stage:
				counts[key] = int(counts[key]) + 1
	sig.connect(c)
	_links.append([sig, c])


## Counts the visor's three moment signals and the two the bus gets for soft_suit into `counts`.
func _counters(v: Control, counts: Dictionary) -> void:
	_count(Signal(v, &"soft_suit_started"), counts, "started")
	_count(Signal(v, &"sting_cue"), counts, "sting")
	_count(Signal(v, &"soft_suit_finished"), counts, "finished")
	var bus: Node = _bus()
	if bus != null:
		_count(Signal(bus, &"stage_sting"), counts, "bus_sting", &"soft_suit")
		_count(Signal(bus, &"stage_moment_finished"), counts, "bus_finished", &"soft_suit")


func _start_moment(stage: StringName = &"soft_suit") -> void:
	var bus: Node = _bus()
	if bus != null:
		bus.emit_signal(&"stage_moment_started", stage)


func _fired(sim: Sim, stage: StringName) -> bool:
	for row: Dictionary in sim.stages():
		if StringName(row["id"]) == stage:
			return bool(row["fired"])
	return false


## A sim loaded from bytes with Soft suit already fired.
func _loaded_soft_suit_game() -> Sim:
	var sim: Sim = Fx.sim({}, SOFT_SUIT_OVER)
	sim.step()
	check(_fired(sim, &"soft_suit"), "precondition: Soft suit fired at 7 kPa")
	return Sim.from_bytes(sim.to_bytes(), Fx.data(SOFT_SUIT_OVER))


# --- layers follow their drivers ---

## Bug: frost ignores the night, ignores planet_frost, or has the day/night blend backwards.
func test_frost_follows_planet_frost_and_grows_at_night() -> void:
	if not _use_sim(Fx.sim()):
		return
	var v: Control = _visor(true, func(n: Control) -> void: n.set(&"frost_day_share", 0.5))
	# planet_frost, sun_factor, frost = planet_frost * lerp(0.5, 1, 1 - sun_factor)
	var rows: Array[Array] = [[1.0, 1.0, 0.5], [1.0, 0.0, 1.0], [0.5, 0.5, 0.375], [0.0, 0.0, 0.0], [0.8, 0.25, 0.7]]
	for row: Array in rows:
		var pf: float = row[0]
		var sf: float = row[1]
		var want: float = row[2]
		AtmoGlobals.set_value(&"planet_frost", pf)
		AtmoGlobals.set_value(&"sun_factor", sf)
		v.call(&"_process", 0.016)
		var label: String = "planet_frost %.2f sun_factor %.2f" % [pf, sf]
		near(float(v.call(&"frost_amount")), want, 1e-6, label + ": frost")
		near(_uniform(v, &"frost"), want, 1e-6, label + ": frost uniform")


## Bug: rain reads the wrong global or holds a stale value.
func test_rain_follows_stage_rain() -> void:
	if not _use_sim(Fx.sim()):
		return
	var v: Control = _visor(true)
	for r: float in [0.0, 0.4, 1.0, 0.0]:
		AtmoGlobals.set_value(&"stage_rain", r)
		v.call(&"_process", 0.016)
		near(_uniform(v, &"rain"), r, 1e-6, "rain uniform at stage_rain %.1f" % r)


## Bug: dust never collects, collects at the wrong rate, or grows past 1.
func test_dust_collects_over_time_and_caps_at_one() -> void:
	if not _use_sim(Fx.sim()):
		return
	AtmoGlobals.set_value(&"stage_rain", 0.0)
	var v: Control = _visor(true, func(n: Control) -> void: n.set(&"dust_collect_seconds", 100.0))
	_run(v, 50.0, 0.5)
	near(float(v.call(&"dust_amount")), 0.5, 1e-6, "50 s of a 100 s collect")
	_run(v, 60.0, 0.5)
	near(float(v.call(&"dust_amount")), 1.0, 1e-9, "110 s caps at 1")
	near(_uniform(v, &"dust"), 1.0, 1e-9, "dust uniform")


## Bug: rain does not wash dust, washes at full speed in light rain, or drives it below 0.
func test_rain_washes_dust_off() -> void:
	if not _use_sim(Fx.sim()):
		return
	AtmoGlobals.set_value(&"stage_rain", 0.0)
	var v: Control = _visor(true, func(n: Control) -> void:
		n.set(&"dust_collect_seconds", 10.0)
		n.set(&"dust_wash_seconds", 20.0))
	_run(v, 12.0, 0.5)
	near(float(v.call(&"dust_amount")), 1.0, 1e-9, "full dust before the rain")
	AtmoGlobals.set_value(&"stage_rain", 0.5)
	_run(v, 10.0, 0.5)
	# 1 - 10 s * 0.5 / 20 s
	near(float(v.call(&"dust_amount")), 0.75, 1e-6, "10 s of half rain")
	AtmoGlobals.set_value(&"stage_rain", 1.0)
	_run(v, 30.0, 0.5)
	near(float(v.call(&"dust_amount")), 0.0, 1e-9, "a long full rain leaves none")


## Bug: a refilled event is ignored, the wipe never ends, or the dust vanishes with no wipe.
func test_refilled_event_wipes_dust_from_the_centre() -> void:
	if not _use_sim(Fx.sim()):
		return
	var v: Control = _visor(true, func(n: Control) -> void:
		n.set(&"dust_collect_seconds", 10.0)
		n.set(&"wipe_seconds", 0.5))
	_run(v, 12.0, 0.5)
	var bus: Node = _bus()
	if bus == null:
		return
	bus.emit_signal(&"sim_event", {"type": &"refilled", "air_s": 30.0, "water_s": 0.0})
	# 1/16 s steps are exact, so the wipe ends on the 8th
	_run(v, 4.0 / 16.0, 1.0 / 16.0)
	near(_uniform(v, &"dust_wipe"), 0.5, 1e-9, "halfway through the wipe")
	near(_uniform(v, &"dust"), 1.0, 1e-9, "dust stays outside the wipe until it ends")
	_run(v, 4.0 / 16.0, 1.0 / 16.0)
	near(float(v.call(&"dust_amount")), 0.0, 1e-9, "dust when the wipe ends")
	near(_uniform(v, &"dust_wipe"), 0.0, 1e-9, "no wipe running")


## Bug: a refill at the lander does not wipe, the meters draining starts a wipe, or the wake after a
## blackout leaves the dust on.
func test_refill_and_wake_wipe_dust() -> void:
	var sim: Sim = Fx.sim()
	if not _use_sim(sim):
		return
	var v: Control = _visor(true, func(n: Control) -> void:
		n.set(&"dust_collect_seconds", 10.0)
		n.set(&"wipe_seconds", 0.5))
	_run(v, 12.0, 0.5)
	Fx.steps(sim, 100)
	v.call(&"_process", 0.1)
	near(_uniform(v, &"dust_wipe"), 0.0, 1e-9, "air draining starts no wipe")
	var r: Dictionary = _game.call(&"send", Cmd.refill())
	check(bool(r["ok"]), "precondition: the refill goes through (%s)" % str(r.get("error", "")))
	# The frame after the refill moves the wipe on by its own 1/16 s.
	v.call(&"_process", 1.0 / 16.0)
	near(_uniform(v, &"dust_wipe"), 0.125, 1e-9, "the refill starts a wipe")
	_run(v, 7.0 / 16.0, 1.0 / 16.0)
	near(float(v.call(&"dust_amount")), 0.0, 1e-9, "dust when the wipe ends")
	_run(v, 12.0, 0.5)
	var bus: Node = _bus()
	if bus == null:
		return
	bus.emit_signal(&"sim_event", {"type": &"blackout", "pack": 0, "items": {}})
	v.call(&"_process", 1.0 / 16.0)
	near(_uniform(v, &"dust_wipe"), 0.125, 1e-9, "the blackout starts a wipe for the wake")


# --- the Soft suit moment ---

## Bug: a loaded game replays the moment, keeps the frost, or emits signals on load.
func test_loaded_game_after_soft_suit_has_clean_glass_and_no_moment() -> void:
	var loaded: Sim = _loaded_soft_suit_game()
	if not _use_sim(loaded):
		return
	AtmoGlobals.set_value(&"planet_frost", 1.0)
	AtmoGlobals.set_value(&"sun_factor", 0.0)
	var counts: Dictionary = {}
	var v: Control = _visor(true, func(n: Control) -> void: _counters(n, counts))
	_run(v, 3.0, 0.25)
	check(bool(v.call(&"is_soft_suit_done")), "done on load")
	near(_uniform(v, &"frost"), 0.0, 1e-9, "no frost at night")
	near(_uniform(v, &"suit_front"), 0.0, 1e-9, "no front")
	near(_uniform(v, &"suit_flash"), 0.0, 1e-9, "no shine")
	eq(int(counts["started"]), 0, "no started signal")
	eq(int(counts["sting"]), 0, "no sting")
	eq(int(counts["finished"]), 0, "no finished signal")
	eq(int(counts.get("bus_sting", 0)), 0, "no stage_sting on the bus")
	eq(int(counts.get("bus_finished", 0)), 0, "no stage_moment_finished on the bus")


## Bug: resync is not hooked to Game.sim_replaced, or cannot put the frost back for a new game.
func test_sim_replaced_resyncs_both_ways() -> void:
	var fresh: Sim = Fx.sim()
	if not _use_sim(fresh):
		return
	AtmoGlobals.set_value(&"planet_frost", 1.0)
	AtmoGlobals.set_value(&"sun_factor", 0.0)
	var counts: Dictionary = {}
	var v: Control = _visor(true, func(n: Control) -> void: _counters(n, counts))
	v.call(&"_process", 0.1)
	near(_uniform(v, &"frost"), 1.0, 1e-9, "frost before Soft suit")
	_game.set(&"sim", _loaded_soft_suit_game())
	_game.emit_signal(&"sim_replaced")
	v.call(&"_process", 0.1)
	near(_uniform(v, &"frost"), 0.0, 1e-9, "a loaded Soft suit game clears the frost")
	_game.set(&"sim", fresh)
	_game.emit_signal(&"sim_replaced")
	v.call(&"_process", 0.1)
	near(_uniform(v, &"frost"), 1.0, 1e-9, "a new game brings it back")
	eq(int(counts["started"]) + int(counts["finished"]), 0, "no moment signals either way")


## Bug: a frame that crosses the sting or the end skips it, a long frame emits twice, the front
## steps back, or the glass is not clean at the end. 30 seeded runs of uneven frames.
func test_moment_finishes_once_under_uneven_frames() -> void:
	if not _use_sim(null):
		return
	var bad: Array[String] = []
	for run: int in range(30):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7100 + run
		var counts: Dictionary = {}
		var v: Control = _visor(false, func(n: Control) -> void:
			n.set(&"test_frost", 1.0)
			_counters(n, counts))
		_start_moment()
		var front: float = 0.0
		var stepped_back: bool = false
		var total: float = 0.0
		var limit: float = float(v.get(&"soft_suit_seconds")) + 1.0
		while total < limit:
			var dt: float = rng.randf_range(1.0 / 240.0, 0.25)
			v.call(&"_process", dt)
			total += dt
			if bool(v.call(&"is_soft_suit_playing")):
				var f: float = _uniform(v, &"suit_front")
				stepped_back = stepped_back or f < front - 1e-9
				front = f
		var got: Array[int] = [int(counts["started"]), int(counts["sting"]), int(counts["finished"]),
			int(counts.get("bus_sting", -1)), int(counts.get("bus_finished", -1))]
		var once: Array[int] = [1, 1, 1, 1, 1]
		if got != once or stepped_back or _uniform(v, &"frost") != 0.0 or _uniform(v, &"suit_front") != 0.0:
			bad.append("seed %d: signals %s, front stepped back %s, frost %.3f" % [rng.seed, str(got), str(stepped_back), _uniform(v, &"frost")])
		_start_moment()
		_run(v, limit, 0.1)
		if int(counts["started"]) != 1 or int(counts["finished"]) != 1:
			bad.append("seed %d: a second event played again" % rng.seed)
		_drop_links()
		_made.erase(v)
		tree.root.remove_child(v)
		v.free()
	check(bad.is_empty(), "every run plays once and ends clean: " + "; ".join(bad))


## Bug: the sting or the end fires a frame early or late (> instead of >=), or the sting is tied
## to the start. dt 1/16 s is exact in binary, so the beats land on whole steps.
func test_sting_and_end_land_on_their_beats() -> void:
	if not _use_sim(null):
		return
	var counts: Dictionary = {}
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"sting_time", 0.5)
		n.set(&"soft_suit_seconds", 10.0)
		_counters(n, counts))
	_start_moment()
	eq(int(counts["started"]), 1, "started at once")
	eq(int(counts["sting"]), 0, "no sting at the start")
	_run(v, 7.0 / 16.0, 1.0 / 16.0)
	eq(int(counts["sting"]), 0, "no sting after 7 steps")
	v.call(&"_process", 1.0 / 16.0)
	eq(int(counts["sting"]), 1, "sting on step 8 (0.5 s)")
	_run(v, 151.0 / 16.0, 1.0 / 16.0)
	eq(int(counts["finished"]), 0, "not finished after 159 steps")
	v.call(&"_process", 1.0 / 16.0)
	eq(int(counts["finished"]), 1, "finished on step 160 (10 s)")
	eq(int(counts["sting"]), 1, "one sting")


## Bug: a hitch longer than the whole moment sends the sting but leaves the end for a later frame.
func test_one_long_frame_plays_the_whole_moment() -> void:
	if not _use_sim(null):
		return
	var counts: Dictionary = {}
	var v: Control = _visor(false, func(n: Control) -> void: _counters(n, counts))
	_start_moment()
	v.call(&"_process", float(v.get(&"soft_suit_seconds")) * 2.0)
	eq(int(counts["sting"]), 1, "sting in the long frame")
	eq(int(counts["finished"]), 1, "finished in the same frame")
	check(bool(v.call(&"is_soft_suit_done")), "done")


## Bug: a repeat event restarts the clock, or another stage's moment starts the Soft suit one.
func test_other_and_repeat_events_do_nothing() -> void:
	if not _use_sim(null):
		return
	var counts: Dictionary = {}
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"soft_suit_seconds", 10.0)
		_counters(n, counts))
	_start_moment(&"blue_sky")
	v.call(&"_process", 0.1)
	eq(int(counts["started"]), 0, "Blue sky does not start it")
	check(not bool(v.call(&"is_soft_suit_playing")), "not playing after Blue sky")
	_start_moment()
	_run(v, 6.0, 0.25)
	_start_moment()
	_run(v, 4.0, 0.25)
	eq(int(counts["started"]), 1, "one start")
	eq(int(counts["finished"]), 1, "finished 10 s after the first event, not the second")


## Bug: frost comes back at night, or in daylight, once the moment has played.
func test_frost_stays_gone_after_the_moment_day_and_night() -> void:
	if not _use_sim(Fx.sim()):
		return
	AtmoGlobals.set_value(&"planet_frost", 1.0)
	AtmoGlobals.set_value(&"sun_factor", 1.0)
	var v: Control = _visor(true)
	v.call(&"_process", 0.1)
	check(_uniform(v, &"frost") > 0.0, "precondition: frost by day before the moment")
	_start_moment()
	_run(v, float(v.get(&"soft_suit_seconds")) + 0.5, 0.25)
	for sf: float in [1.0, 0.0, 0.5]:
		AtmoGlobals.set_value(&"sun_factor", sf)
		_run(v, 60.0, 1.0)
		near(_uniform(v, &"frost"), 0.0, 1e-9, "no frost at sun_factor %.1f" % sf)


# --- switches, strengths, survival, no sim ---

## Bug: enabled false leaves the glass drawn, or a later frame shows it again; the moment stops
## sending its signals while hidden.
func test_disabled_hides_everything_and_the_moment_still_runs() -> void:
	if not _use_sim(null):
		return
	var counts: Dictionary = {}
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"test_frost", 1.0)
		_counters(n, counts))
	var glass: ColorRect = v.get_node(^"Glass") as ColorRect
	check(glass.visible, "drawn while enabled")
	v.set(&"enabled", false)
	check(not glass.visible, "hidden at once")
	_start_moment()
	_run(v, float(v.get(&"soft_suit_seconds")) + 0.5, 0.25)
	check(not glass.visible, "still hidden after frames")
	eq(int(counts["sting"]), 1, "sting while hidden")
	eq(int(counts["finished"]), 1, "finished while hidden")
	v.set(&"enabled", true)
	v.call(&"_process", 0.1)
	check(glass.visible, "drawn again")


## Bug: a strength export is ignored, or blackout is scaled down by strain_strength so it can
## never reach black.
func test_strengths_scale_their_layers() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"test_frost", 1.0)
		n.set(&"test_rain", 0.4)
		n.set(&"test_dust", 0.6)
		n.set(&"glass_strength", 0.3)
		n.set(&"frost_strength", 0.5)
		n.set(&"rain_strength", 0.5)
		n.set(&"dust_strength", 0.25)
		n.set(&"strain_strength", 0.5)
		n.set(&"grey_strained", 0.5)
		n.set(&"strain", 0.8)
		n.set(&"blackout", 1.0))
	v.call(&"_process", 0.1)
	near(_uniform(v, &"glass"), 0.3, 1e-6, "glass")
	near(_uniform(v, &"frost"), 0.5, 1e-6, "frost")
	near(_uniform(v, &"rain"), 0.2, 1e-6, "rain")
	near(_uniform(v, &"dust"), 0.15, 1e-6, "dust")
	near(_uniform(v, &"vision_grey"), 0.2, 1e-6, "strain 0.8 at half strength drains 0.4 of grey_strained")
	near(_uniform(v, &"vision_dark"), 1.0, 1e-6, "blackout reaches full dark")
	near(_uniform(v, &"vision_edge") + _uniform(v, &"vision_soft"), 0.0, 1e-6, "and full dark reaches the centre")


## Bug: strain or blackout is read from the sim's meters instead of the two properties.
func test_strain_and_blackout_come_only_from_their_properties() -> void:
	var sim: Sim = Fx.sim()
	if not _use_sim(sim):
		return
	var v: Control = _visor(true, func(n: Control) -> void:
		n.set(&"dark_strained", 0.8)
		n.set(&"dark_ease", 1.0))
	Fx.steps(sim, 200)
	v.call(&"_process", 0.1)
	near(_uniform(v, &"vision_dark"), 0.0, 1e-9, "no dark by default")
	near(_uniform(v, &"haze_grey"), 0.0, 1e-9, "no haze by default")
	v.set(&"strain", 0.35)
	v.set(&"blackout", 0.65)
	Fx.steps(sim, 200)
	v.call(&"_process", 0.1)
	# 0.8 * 0.35 = 0.28 from strain, then 0.65 of the way on to 1: 0.28 + 0.72 * 0.65.
	near(_uniform(v, &"vision_dark"), 0.748, 1e-6, "dark from the two properties")


# --- the failing view: strain and blackout ---

## Distances from the centre in the clear oval's units (1 at the top and bottom edge middles).
## Inside CROSSHAIR the player must still see to aim: 0.075 screen heights, 67 px at 900 p.
const CROSSHAIR: float = 0.15
const SAMPLE_H: Array[float] = [0.0, 0.1, 0.15, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.5, 1.8]


## Darkness at `h` from the uniforms the visor pushed last, by the shader's formula.
func _dark_now(v: Control, h: float) -> float:
	var edge: float = _uniform(v, &"vision_edge")
	return _uniform(v, &"vision_dark") * smoothstep(edge, edge + _uniform(v, &"vision_soft"), h)


## Mean darkness and the share of the screen darker than `clear_below`, over a 64 x 36 grid of a
## 16:9 screen.
func _screen_dark(v: Control, s: float, b: float, clear_below: float) -> Vector2:
	var total: float = 0.0
	var clear: int = 0
	for y: int in range(36):
		for x: int in range(64):
			var uv: Vector2 = Vector2((float(x) + 0.5) / 64.0, (float(y) + 0.5) / 36.0)
			var h: float = float(v.call(&"vision_dist", uv, 16.0 / 9.0))
			var d: float = float(v.call(&"darkness_at", h, s, b, 0.0))
			total += d
			if d < clear_below:
				clear += 1
	return Vector2(total / (64.0 * 36.0), float(clear) / (64.0 * 36.0))


## Bug: a slip in the curve (a lerp backwards, the ease on the wrong side, blackout not reaching
## the centre). Values worked by hand from the exports set here.
func test_strain_curve_by_hand() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"tunnel_squash", 0.6)
		n.set(&"edge_calm", 0.7)
		n.set(&"edge_strained", 0.2)
		n.set(&"soft_calm", 0.75)
		n.set(&"soft_strained", 0.45)
		n.set(&"dark_strained", 0.9)
		n.set(&"dark_ease", 3.0)
		n.set(&"pulse_depth", 0.06))
	# Strain 0.5: edge 0.45, soft 0.6, dark 0.9 * (1 - 0.5^3) = 0.7875.
	near(float(v.call(&"vision_edge", 0.5, 0.0, 0.0)), 0.45, 1e-6, "edge at strain 0.5")
	near(float(v.call(&"vision_soft", 0.5)), 0.6, 1e-6, "soft width at strain 0.5")
	near(float(v.call(&"vision_dark", 0.5, 0.0)), 0.7875, 1e-6, "dark at strain 0.5")
	# h 0.75 is half way across the soft width: smoothstep 0.5.
	near(float(v.call(&"darkness_at", 0.75, 0.5, 0.0, 0.0)), 0.39375, 1e-6, "darkness half way across")
	# A full beat at strain 0.5 pulls the edge in by 0.06 * sqrt(0.5) = 0.042426.
	near(float(v.call(&"vision_edge", 0.5, 0.0, 1.0)), 0.407574, 1e-6, "a beat pulls the edge in")
	# Focus goes across 0.6 of the soft width, 0.36: half way at 0.45 + 0.18.
	v.set(&"focus_share", 0.6)
	near(float(v.call(&"focus_loss_at", 0.63, 0.5, 0.0, 0.0)), 0.5, 1e-6, "focus half gone part way across")
	# Blackout 0.5 at strain 1: edge half way from 0.2 to -0.45, dark half way from 0.9 to 1.
	near(float(v.call(&"vision_edge", 1.0, 0.5, 1.0)), -0.125 - 0.015, 1e-6, "blackout carries the edge on, the beat halved")
	near(float(v.call(&"vision_dark", 1.0, 0.5)), 0.95, 1e-6, "dark half way to black")
	for s: float in [0.0, 0.5, 1.0]:
		near(float(v.call(&"darkness_at", 0.0, s, 1.0, 1.0)), 1.0, 1e-9, "blackout 1 is black at the centre, strain %.1f" % s)
	# Top-left corner of a 16:9 screen: 2 * length(0.5 * 16/9 * 0.6, 0.5) = 2 * length(0.5333, 0.5).
	near(float(v.call(&"vision_dist", Vector2(0.0, 0.0), 16.0 / 9.0)), 1.462114, 1e-5, "corner distance")
	near(float(v.call(&"vision_dist", Vector2(0.5, 1.0), 16.0 / 9.0)), 1.0, 1e-6, "bottom edge middle at 1")


## Bug: strain too faint at 0.2 to warn anyone, still mild at 0.5, or at 0.9 more than the middle
## left clear. Uses the shipped tuning from visor.tscn.
func test_strain_reads_at_each_threshold() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false)
	var d20: float = float(v.call(&"darkness_at", 1.0, 0.2, 0.0, 0.0))
	check(d20 >= 0.25, "strain 0.2 takes at least a quarter of the light at the top edge, %.3f" % d20)
	var at50: Vector2 = _screen_dark(v, 0.5, 0.0, 0.25)
	check(float(v.call(&"darkness_at", 1.0, 0.5, 0.0, 0.0)) >= 0.6, "strain 0.5 takes most of the light at the top edge")
	check(at50.x >= 0.45, "strain 0.5 darkens the screen by at least 0.45 on average, %.3f" % at50.x)
	var at90: Vector2 = _screen_dark(v, 0.9, 0.0, 0.25)
	check(at90.y <= 0.15, "strain 0.9 leaves at most 15%% of the screen clear, %.3f" % at90.y)
	check(at90.y >= 0.02, "strain 0.9 still leaves the middle clear, %.3f" % at90.y)
	var at100: Vector2 = _screen_dark(v, 1.0, 0.0, 0.25)
	check(at100.x >= 0.7, "strain 1 is most of the way to black, mean %.3f" % at100.x)


## Bug: the pulse or a tight edge darkens the crosshair, so the player cannot aim at the lander
## while running for it.
func test_crosshair_stays_clear_at_every_strain() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false)
	var worst: float = 0.0
	var blur: float = 0.0
	var grey: float = 0.0
	var blur_strained: float = v.get(&"blur_strained")
	var grey_strained: float = v.get(&"grey_strained")
	for i: int in range(51):
		var s: float = float(i) / 50.0
		for beat: float in [0.0, 0.5, 1.0]:
			worst = maxf(worst, float(v.call(&"darkness_at", CROSSHAIR, s, 0.0, beat)))
			var lost: float = float(v.call(&"focus_loss_at", CROSSHAIR, s, 0.0, beat))
			blur = maxf(blur, blur_strained * s * lost)
			grey = maxf(grey, grey_strained * s * lerpf(0.35, 1.0, lost))
	check(worst <= 0.02, "darkness inside the crosshair area at most 0.02 at any strain and beat, %.4f" % worst)
	check(blur <= 0.1, "blur inside the crosshair area at most 0.1 mip levels, %.4f" % blur)
	check(grey <= 0.35, "colour inside the crosshair area at least two thirds kept, %.4f drained" % grey)


## Bug: the curve dips somewhere, so the view brightens while air runs out or while it closes.
func test_the_view_only_ever_closes_in() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false)
	var bad: int = 0
	for beat: float in [0.0, 1.0]:
		for h: float in SAMPLE_H:
			var last: float = -1.0
			for i: int in range(101):
				var d: float = float(v.call(&"darkness_at", h, float(i) / 100.0, 0.0, beat))
				if d < last - 1e-9:
					bad += 1
				last = d
	for s: float in [0.0, 0.4, 1.0]:
		for h: float in SAMPLE_H:
			var last: float = -1.0
			for i: int in range(101):
				var d: float = float(v.call(&"darkness_at", h, s, float(i) / 100.0, 0.5))
				if d < last - 1e-9:
					bad += 1
				last = d
	eq(bad, 0, "steps where more strain or more blackout lets light back in")


## Bug: the pulse runs faster than 2 a second, brightens past the unpulsed view, jumps between
## frames, or does not grow with strain.
func test_pulse_stays_slow_and_smooth() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false, func(n: Control) -> void:
		n.set(&"pulse_hz_calm", 0.6)
		n.set(&"pulse_hz_strained", 1.3))
	for i: int in range(21):
		var s: float = float(i) / 20.0
		check(float(v.call(&"pulse_hz", s)) < 2.0, "under 2 beats a second at strain %.2f" % s)
	v.set(&"pulse_hz_strained", 1.9)
	v.set(&"pulse_hz_calm", 1.9)
	check(float(v.call(&"pulse_hz", 1.0)) < 2.0, "the top of the export range stays under 2")
	v.set(&"pulse_hz_calm", 0.6)
	v.set(&"pulse_hz_strained", 1.3)
	var lifted: int = 0
	for h: float in SAMPLE_H:
		for beat: float in [0.25, 0.5, 1.0]:
			if float(v.call(&"darkness_at", h, 0.7, 0.0, beat)) < float(v.call(&"darkness_at", h, 0.7, 0.0, 0.0)) - 1e-9:
				lifted += 1
	eq(lifted, 0, "points a beat makes brighter than no beat")

	var swing: Array[float] = []
	for s: float in [0.3, 1.0]:
		v.set(&"strain", s)
		var lo: float = 1e9
		var hi: float = -1e9
		var peaks: int = 0
		var prev: float = 0.0
		var prev2: float = 0.0
		var jump: float = 0.0
		var dark_prev: Array[float] = []
		for f: int in range(600):
			v.call(&"_process", 1.0 / 60.0)
			var e: float = _uniform(v, &"vision_edge")
			lo = minf(lo, e)
			hi = maxf(hi, e)
			if f >= 2 and prev < prev2 and prev <= e:
				peaks += 1
			prev2 = prev
			prev = e
			var row: Array[float] = []
			for h: float in SAMPLE_H:
				row.append(_dark_now(v, h))
			if not dark_prev.is_empty():
				for k: int in range(row.size()):
					jump = maxf(jump, absf(row[k] - dark_prev[k]))
			dark_prev = row
		swing.append(hi - lo)
		check(jump <= 0.03, "strain %.1f: no point changes by more than 0.03 in a frame, %.4f" % [s, jump])
		if s == 1.0:
			# 1.3 beats a second for 10 s.
			eq(peaks, 13, "beats in 10 s at strain 1")
	# Depth goes with sqrt(strain): 0.548 of the strain-1 swing at 0.3.
	check(swing[0] > 0.0 and swing[1] > swing[0] * 1.5, "the pulse grows with strain, %s" % str(swing))


## Bug: the close starts its own effect instead of carrying strain 1 on, the hold lets light in as
## strain drops to 0 under it, or the wake pops open instead of coming round.
func test_strain_runs_on_into_blackout_and_back() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false)
	var dt: float = 1.0 / 60.0
	# survival_view: strain rises over the 10 s of no air, the close runs 1.6 s at strain 1, the
	# hold 1.2 s and the wake 2.0 s with strain back at 0.
	var plan: Array[Array] = []
	for f: int in range(600):
		plan.append([float(f) / 600.0, 0.0, "strain"])
	for f: int in range(97):
		plan.append([1.0, minf(float(f) / 96.0, 1.0), "close"])
	for f: int in range(72):
		plan.append([0.0, 1.0, "hold"])
	for f: int in range(121):
		plan.append([0.0, maxf(1.0 - float(f) / 120.0, 0.0), "open"])
	var prev: Array[float] = []
	var jump: float = 0.0
	var jump_at: String = ""
	var hold_light: float = 0.0
	var haze_close: float = 0.0
	var haze_rose: bool = false
	var haze_last: float = -1.0
	var centre_last: float = -1.0
	var edge_last: float = -1.0
	for step: Array in plan:
		v.set(&"strain", float(step[0]))
		v.set(&"blackout", float(step[1]))
		v.call(&"_process", dt)
		var row: Array[float] = []
		for h: float in SAMPLE_H:
			row.append(_dark_now(v, h))
		if not prev.is_empty():
			for k: int in range(row.size()):
				var d: float = absf(row[k] - prev[k])
				if d > jump:
					jump = d
					jump_at = "%s strain %.3f blackout %.3f h %.2f" % [str(step[2]), float(step[0]), float(step[1]), SAMPLE_H[k]]
		prev = row
		var phase: String = step[2]
		var haze: float = _uniform(v, &"haze_blur")
		if phase == "strain":
			centre_last = row[0]
			edge_last = row[SAMPLE_H.find(1.0)]
		if phase == "close":
			haze_close = maxf(haze_close, haze)
		if phase == "hold":
			for d: float in row:
				hold_light = maxf(hold_light, 1.0 - d)
		if phase == "open":
			if haze_last >= 0.0 and haze > haze_last + 1e-9:
				haze_rose = true
			haze_last = haze
	check(jump <= 0.05, "no point changes by more than 0.05 in a frame from first strain to clear, %.4f at %s" % [jump, jump_at])
	near(centre_last, 0.0, 1e-9, "just before the close the middle is still clear")
	check(edge_last >= 0.9, "and the top edge is near black, %.3f" % edge_last)
	near(hold_light, 0.0, 1e-9, "the hold is black everywhere though strain fell to 0")
	near(haze_close, 0.0, 1e-9, "no wake haze while closing")
	check(not haze_rose, "the wake haze only clears as the view opens")
	near(haze_last, 0.0, 1e-9, "and is gone when it is open")
	for h: float in SAMPLE_H:
		near(_dark_now(v, h), 0.0, 1e-9, "the end of the wake is clear at h %.2f" % h)


## Bug: the wake haze is missing at the start of the wake or shows during strain.
func test_wake_haze_by_hand() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false)
	near(float(v.call(&"wake_haze", 0.0, 1.0)), 1.0, 1e-9, "full at the start of the wake")
	near(float(v.call(&"wake_haze", 0.0, 0.5)), 0.75, 1e-9, "three quarters half way open")
	near(float(v.call(&"wake_haze", 0.0, 0.0)), 0.0, 1e-9, "none once open")
	near(float(v.call(&"wake_haze", 1.0, 0.5)), 0.0, 1e-9, "none while closing")
	near(float(v.call(&"wake_haze", 0.6, 0.0)), 0.0, 1e-9, "none during strain")


## Two seconds of air, so the fixture runs out in 40 ticks.
const SHORT_AIR: Dictionary = {"rules": {"survival": {"air_seconds": 2}}}


## Bug: a refill at the lander drops strain 0.7 to clear in one frame, the fade ends on the frame
## or two before the presenter sees the refill, or it never finishes.
func test_a_refill_fades_the_view_clear() -> void:
	# Either the visor sees the refill a frame before the presenter updates strain, or after.
	for stale_frames: int in [0, 1]:
		var sim: Sim = Fx.sim({}, SHORT_AIR)
		if not _use_sim(sim):
			return
		var v: Control = _visor(true, func(n: Control) -> void: n.set(&"refill_clear_seconds", 0.5))
		var bt: int = sim.data.rules.blackout_ticks
		Fx.steps(sim, 40 + bt * 7 / 10)
		near(sim.blackout_share(), 0.7, 1e-9, "precondition: strain 0.7")
		var dt: float = 1.0 / 60.0
		v.set(&"strain", sim.blackout_share())
		_run(v, 3.0 * dt, dt)
		var prev: Array[float] = []
		for h: float in SAMPLE_H:
			prev.append(_dark_now(v, h))
		var r: Dictionary = _game.call(&"send", Cmd.refill())
		check(bool(r["ok"]), "precondition: the refill goes through (%s)" % str(r.get("error", "")))
		var jump: float = 0.0
		var clear_at: int = -1
		for f: int in range(60):
			# survival_view sets strain from blackout_share every frame.
			if f >= stale_frames:
				v.set(&"strain", sim.blackout_share())
			v.call(&"_process", dt)
			var row: Array[float] = []
			var most: float = 0.0
			for k: int in range(SAMPLE_H.size()):
				var d: float = _dark_now(v, SAMPLE_H[k])
				row.append(d)
				most = maxf(most, d)
				jump = maxf(jump, absf(d - prev[k]))
			prev = row
			if clear_at < 0 and most <= 1e-9 and _uniform(v, &"vision_grey") <= 1e-9 and _uniform(v, &"vision_blur") <= 1e-9:
				clear_at = f + 1
		var label: String = "%d stale frame%s" % [stale_frames, "" if stale_frames == 1 else "s"]
		check(jump <= 0.05, "%s: no point changes by more than 0.05 in a frame, %.4f" % [label, jump])
		check(clear_at > 1, "%s: the view does not clear in one frame (frame %d)" % [label, clear_at])
		check(clear_at > 0 and clear_at <= 36, "%s: fully clear within 0.6 s (frame %d)" % [label, clear_at])
		tear_down()


## Bug: the fade touches the close, hold or wake, a water-only refill holds strain down, or a fade
## starts from an older strain than the one on screen.
func test_the_fade_leaves_blackout_and_rising_strain_alone() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(false, func(n: Control) -> void: n.set(&"refill_clear_seconds", 0.5))
	var bus: Node = _bus()
	if bus == null:
		return
	var dt: float = 1.0 / 60.0
	# Strain rises 0.4 to 0.79 with a water-only refill at 0.5, then air comes back at 0.79.
	var off: int = 0
	for f: int in range(40):
		var s: float = 0.4 + float(f) / 100.0
		if f == 10:
			bus.emit_signal(&"sim_event", {"type": &"refilled", "air_s": 0.0, "water_s": 30.0})
		v.set(&"strain", s)
		v.call(&"_process", dt)
		if absf(_uniform(v, &"vision_dark") - float(v.call(&"vision_dark", s, 0.0))) > 1e-9:
			off += 1
	eq(off, 0, "frames where a water-only refill held the dark back")
	bus.emit_signal(&"sim_event", {"type": &"refilled", "air_s": 30.0, "water_s": 0.0})
	v.set(&"strain", 0.0)
	v.call(&"_process", dt)
	# The fade starts from strain 0.79 with 29/30 of it left.
	near(_uniform(v, &"vision_dark"), float(v.call(&"vision_dark", 0.79, 0.0)) * 29.0 / 30.0, 1e-6, "the fade starts from the strain on screen")
	_run(v, 1.0, dt)

	var plan: Array[Array] = []
	for f: int in range(97):
		plan.append([1.0, minf(float(f) / 96.0, 1.0)])
	for f: int in range(72):
		plan.append([0.0, 1.0])
	for f: int in range(121):
		plan.append([0.0, maxf(1.0 - float(f) / 120.0, 0.0)])
	off = 0
	for i: int in range(plan.size()):
		var s: float = plan[i][0]
		var b: float = plan[i][1]
		# One each in the close, the hold and the wake.
		if i == 40 or i == 97 + 5 or i == 97 + 72 + 40:
			bus.emit_signal(&"sim_event", {"type": &"refilled", "air_s": 30.0, "water_s": 0.0})
		v.set(&"strain", s)
		v.set(&"blackout", b)
		v.call(&"_process", dt)
		if absf(_uniform(v, &"vision_dark") - float(v.call(&"vision_dark", s, b))) > 1e-9:
			off += 1
	eq(off, 0, "close, hold and wake frames whose dark is not the live strain and blackout")


## Bug: Game.sim null crashes a frame or a resync, or the layers ignore their test values.
func test_with_no_sim_layers_follow_test_values() -> void:
	if not _use_sim(null):
		return
	var v: Control = _visor(true, func(n: Control) -> void:
		n.set(&"test_frost", 0.3)
		n.set(&"test_dust", 0.6)
		n.set(&"test_rain", 0.9))
	_run(v, 2.0, 0.25)
	v.call(&"resync")
	var bus: Node = _bus()
	if bus != null:
		bus.emit_signal(&"sim_event", {"type": &"refilled", "air_s": 1.0, "water_s": 0.0})
	_run(v, 2.0, 0.25)
	near(_uniform(v, &"frost"), 0.3, 1e-6, "frost")
	near(_uniform(v, &"dust"), 0.6, 1e-6, "dust")
	near(_uniform(v, &"rain"), 0.9, 1e-6, "rain")


## Bug: the glint ignores where the camera faces, shines at night, or puts the sun in the wrong
## place on screen.
func test_sun_glint_needs_the_camera_on_the_sun_by_day() -> void:
	if not _use_sim(null):
		return
	var atmo: Node3D = StubAtmosphere.new()
	atmo.add_to_group(&"atmosphere")
	tree.root.add_child(atmo)
	_made.append(atmo)
	var cam: Camera3D = Camera3D.new()
	tree.root.add_child(cam)
	_made.append(cam)
	cam.make_current()
	var v: Control = _visor(false, func(n: Control) -> void: n.set(&"glint_cone_degrees", 70.0))
	AtmoGlobals.set_value(&"sun_factor", 1.0)
	v.call(&"_process", 0.1)
	near(_uniform(v, &"sun_glint"), 1.0, 1e-4, "facing the sun by day")
	var mat: ShaderMaterial = (v.get_node(^"Glass") as ColorRect).material as ShaderMaterial
	var screen: Vector2 = mat.get_shader_parameter(&"sun_screen")
	near(screen.x, 0.5, 1e-3, "sun at the middle of the screen, x")
	near(screen.y, 0.5, 1e-3, "sun at the middle of the screen, y")
	AtmoGlobals.set_value(&"sun_factor", 0.0)
	v.call(&"_process", 0.1)
	near(_uniform(v, &"sun_glint"), 0.0, 1e-9, "no glint at night")
	AtmoGlobals.set_value(&"sun_factor", 1.0)
	atmo.set(&"sun", Vector3(1.0, 0.0, 0.0))
	v.call(&"_process", 0.1)
	near(_uniform(v, &"sun_glint"), 0.0, 1e-9, "sun 90 degrees off, outside the 70 degree cone")
	atmo.set(&"sun", Vector3(0.0, 0.0, 1.0))
	v.call(&"_process", 0.1)
	near(_uniform(v, &"sun_glint"), 0.0, 1e-9, "sun behind the camera")


