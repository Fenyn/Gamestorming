extends Node
## A dev tool: it writes into the sim directly (unlock_all, meet_next_stage), not through commands.
##
## Playtest keys, on a node in main.tscn only. F9 unlocks every machine and recipe and puts a stack
## of each solid item in the backpack. F10 raises the planet readings so every unmet condition of
## the next stage holds, and it fires on the next tick. F11 held runs the sim fast_speed times as
## fast. F12 runs the sim on to the next dawn. The keys answer only in a debug build with `enabled`
## on, and a game a key has changed no longer autosaves.

@export var enabled: bool = false
@export var fast_speed: float = 20.0
## Most extra steps F11 runs in one frame; a slow frame drops the rest of its share.
@export var fast_max_steps: int = 30
## Steps per frame while F12 runs on to dawn, so the window keeps drawing.
@export var dawn_steps_per_frame: int = 600

## Whether this is a debug build, so the keys work from the editor and not in an exported game.
## Checks set it false to stand for an exported build.
var debug_build: bool = OS.is_debug_build()

var _fast: bool = false
var _fast_acc: float = 0.0
## The day number F12 is running on to; 0 when it is not.
var _dawn_day: int = 0


func _ready() -> void:
	Game.sim_replaced.connect(_on_sim_replaced)


func _input(event: InputEvent) -> void:
	if not is_on():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or key.echo:
		return
	var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	match code:
		KEY_F9:
			if key.pressed:
				unlock_all()
		KEY_F10:
			if key.pressed:
				meet_next_stage()
		KEY_F11:
			_fast = key.pressed
			_fast_acc = 0.0
		KEY_F12:
			if key.pressed and Game.sim != null:
				_dawn_day = int(Game.sim.time_of_day()["day"]) + 1
		_:
			return
	if key.pressed:
		Game.mark_dev_game()
	get_viewport().set_input_as_handled()


## True when the keys answer: `enabled`, in a debug build.
func is_on() -> bool:
	return enabled and debug_build


func _process(delta: float) -> void:
	if not is_on() or Game.sim == null:
		return
	if _dawn_day > 0:
		var clock: Dictionary = Game.sim.time_of_day()
		if int(clock["day"]) >= _dawn_day:
			_dawn_day = 0
		else:
			var left: int = int(clock["day_ticks"]) - int(clock["day_tick"])
			Game.step(mini(left, dawn_steps_per_frame))
	if _fast and not Game.paused:
		_fast_acc += delta * (fast_speed - 1.0) * float(GameData.TICKS_PER_SECOND)
		var n: int = mini(int(_fast_acc), fast_max_steps)
		_fast_acc -= float(n)
		if _fast_acc >= float(fast_max_steps):
			_fast_acc = 0.0
		if n > 0:
			Game.step(n)


## Every machine and recipe unlocked, and a stack of each solid item added as far as the backpack
## has room. The views and HUD then rebuild from the same game.
func unlock_all() -> void:
	var sim: Sim = Game.sim
	if sim == null:
		return
	sim.options["all_unlocked"] = true
	for item: Variant in sim.data.stacks:
		var id: StringName = StringName(item)
		sim.backpack.add(id, int(sim.data.stacks[item]))
	Game.replace_sim(sim)


## Sets Pressure, Humidity and Forcing so that after the next tick's leak every condition of the
## first stage not yet fired holds. Heat is met through Forcing, once Pressure is settled.
func meet_next_stage() -> void:
	var sim: Sim = Game.sim
	if sim == null:
		return
	var planet: Planet = sim.planet
	var stage: GameData.StageDef = null
	for s: GameData.StageDef in sim.data.planet.stages:
		if not planet.has_stage(s.id):
			stage = s
			break
	if stage == null:
		return
	var def: GameData.PlanetDef = sim.data.planet
	var leak: float = def.leak_per_tick * planet.modifier(&"leak_factor", 1.0)
	var p: float = planet.pressure()
	var f: float = planet.forcing()
	var h: float = planet.humidity()
	for c: Dictionary in stage.when:
		var t: float = _past(c)
		match StringName(c["reading"]):
			&"pressure":
				p = maxf(p, (t - def.leak_floor_kpa * leak) / (1.0 - leak))
			&"humidity":
				h = maxf(h, minf(t, def.humidity_max))
			&"forcing":
				f = maxf(f, t)
	for c: Dictionary in stage.when:
		if StringName(c["reading"]) != &"heat":
			continue
		var p_next: float = p - (p - def.leak_floor_kpa) * leak if p > def.leak_floor_kpa else p
		var heat_next: float = planet._heat_of(p_next, f)
		var t: float = _past(c)
		if heat_next < t:
			f += t - heat_next
	var state: Dictionary = planet.save_state()
	state["pressure"] = p
	state["forcing"] = f
	state["humidity"] = h
	planet.load_state(sim, state)


## A value just past condition `c`'s threshold, so float rounding cannot leave it unmet.
static func _past(c: Dictionary) -> float:
	var t: float = float(c["value"])
	return t + maxf(absf(t), 1.0) * 1e-4


func _on_sim_replaced() -> void:
	_dawn_day = 0
	_fast_acc = 0.0
