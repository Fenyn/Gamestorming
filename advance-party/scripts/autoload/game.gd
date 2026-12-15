extends Node
## Owns the simulation for the scene tree. Loads data/, starts a new game (the real game's world
## then loads the save over it when there is one), steps it 20 times a second, sends every sim
## event out on EventBus.sim_event, turns the survival toggles in Settings into commands, and saves
## and loads the one save slot. Presentation reads `sim` (queries only) and changes it only with
## send(). Views rebuild from scratch on sim_replaced, which fires for a new game and for a load.

signal sim_replaced()
## A save reached the disk.
signal saved()
## Put the player at `state` ({position, yaw, pitch}); an empty state means the map's spawn. Sent
## after sim_replaced by new_game() and load_game(). The world scene listens; Game never reaches
## into the tree.
signal player_reset(state: Dictionary)
## Put the HUD back to `state` (what hud_state_provider gave for the save); {} for a new game or a
## save without one. Sent after player_reset by new_game() and load_game().
signal hud_reset(state: Dictionary)

## Version of the wrapper around Sim.to_bytes() in the save file.
const SAVE_FORMAT: int = 1

## Most steps one frame may run. A longer hitch drops the rest of its backlog, so a slow frame
## cannot make the next one slower. A technical limit, not a design number.
@export var max_steps_per_frame: int = 4
@export var save_path: String = "user://save.bin"
## Seconds of unpaused play between autosaves; 0 turns autosave off. Autosave also needs
## autosave_enabled, a world that registered player_state_provider, and a game no dev key changed.
@export var autosave_seconds: float = 300.0

var data: GameData
var sim: Sim
## Stops stepping. Commands still apply.
var paused: bool = false
## Only the real game's world (main.tscn) turns this on, so a dev scene never writes the save.
var autosave_enabled: bool = false
## Returns the player's {position, yaw, pitch} for a save. The world scene sets it.
var player_state_provider: Callable = Callable()
## Returns the HUD's state (pins) for a save. The HUD sets it.
var hud_state_provider: Callable = Callable()

var _step_seconds: float = 0.05
## Seconds of game time since the last step.
var _acc: float = 0.0
var _toggles: Array[bool] = []
var _since_save: float = 0.0
## The instance id of the Sim a dev key changed, or 0.
var _dev_game: int = 0


func _ready() -> void:
	data = GameData.load_dir()
	if not data.is_valid():
		for e: String in data.errors:
			push_error("data/: " + e)
		return
	_step_seconds = 1.0 / float(GameData.TICKS_PER_SECOND)
	Settings.changed.connect(_push_toggles)
	new_game()


## Starts a fresh game with `options` (docs/contracts.md section 1; dev tools only) and swaps it
## in. False, keeping the old game, when the sim refuses the options.
func new_game(options: Dictionary = {}) -> bool:
	if data == null or not data.is_valid():
		return false
	var fresh: Sim = Sim.new_game(data, options)
	if fresh == null:
		return false
	replace_sim(fresh)
	player_reset.emit({})
	hud_reset.emit({})
	return true


## Makes `next` the running game. Events it holds are dropped, since views rebuild from its state.
func replace_sim(next: Sim) -> void:
	sim = next
	sim.drain_events()
	_acc = 0.0
	_since_save = 0.0
	_toggles = []
	sim_replaced.emit()
	_push_toggles()


## Stops autosave for the running game: dev keys call it when they change the game. A new game or a
## load is another Sim and autosaves again.
func mark_dev_game() -> void:
	_dev_game = sim.get_instance_id() if sim != null else 0


## True when a dev key changed the running game.
func is_dev_game() -> bool:
	return sim != null and sim.get_instance_id() == _dev_game


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Writes the running game and the player's place to save_path: a temp file first, then renamed
## over the old save, so a failed write never spoils it. False when nothing was written.
func save_game() -> bool:
	if sim == null:
		return false
	var player: Dictionary = {}
	if player_state_provider.is_valid():
		var got: Variant = player_state_provider.call()
		if got is Dictionary:
			player = got
	var hud: Dictionary = {}
	if hud_state_provider.is_valid():
		var got_hud: Variant = hud_state_provider.call()
		if got_hud is Dictionary:
			hud = got_hud
	var bytes: PackedByteArray = var_to_bytes({"version": SAVE_FORMAT, "sim": sim.to_bytes(), "player": player, "hud": hud})
	var tmp: String = save_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	var err: Error = f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path)) != OK:
		return false
	_since_save = 0.0
	saved.emit()
	return true


## Replaces the running game with the save and puts the player back where they stood. A missing
## save changes nothing and gives false. A save that does not load also gives false: it is moved
## to bad_save_path(), over any older one, so the next save cannot write over it, and
## EventBus.command_refused sends &"bad_save" once.
func load_game() -> bool:
	if data == null or not data.is_valid() or not has_save():
		return false
	var wrapper: Dictionary = _decode(FileAccess.get_file_as_bytes(save_path))
	if wrapper.is_empty():
		_set_aside()
		return false
	var player: Variant = wrapper.get("player", {})
	var hud: Variant = wrapper.get("hud", {})
	replace_sim(wrapper["sim"] as Sim)
	player_reset.emit(player if player is Dictionary else {})
	hud_reset.emit(hud if hud is Dictionary else {})
	return true


## Where load_game moves a save that will not load: save_path with the extension .bad.
func bad_save_path() -> String:
	return save_path.get_basename() + ".bad"


## The save wrapper with "sim" swapped for the loaded Sim, or {} when the bytes do not load.
func _decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var v: Variant = bytes_to_var(bytes)
	if not v is Dictionary:
		return {}
	var wrapper: Dictionary = v
	if int(wrapper.get("version", 0)) != SAVE_FORMAT:
		return {}
	var sim_bytes: Variant = wrapper.get("sim")
	if not sim_bytes is PackedByteArray:
		return {}
	var next: Sim = Sim.from_bytes(sim_bytes, data)
	if next == null:
		return {}
	wrapper["sim"] = next
	return wrapper


func _set_aside() -> void:
	var bad: String = ProjectSettings.globalize_path(bad_save_path())
	if FileAccess.file_exists(bad_save_path()):
		DirAccess.remove_absolute(bad)
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path), bad) != OK:
		push_warning("could not move the bad save to %s" % bad_save_path())
	EventBus.command_refused.emit(&"bad_save", {})


## Applies `cmd` (build it with Cmd) and returns the Sim's answer, `{ok, error, ...}`. Events the
## command raised go out on EventBus.sim_event before this returns.
func send(cmd: Dictionary) -> Dictionary:
	if sim == null:
		return {"ok": false, "error": Cmd.BAD_COMMAND}
	var r: Dictionary = sim.apply(cmd)
	_flush()
	return r


## Runs `count` steps now, sending events after each. For dev tools that need the sim ahead.
func step(count: int = 1) -> void:
	if sim == null:
		return
	for i: int in range(count):
		sim.step()
		_flush()


## Adds `seconds` of game time and runs the steps it completes, up to max_steps_per_frame.
## Returns the number of steps run.
func advance(seconds: float) -> int:
	if sim == null:
		return 0
	_acc += seconds
	var steps: int = 0
	# The slack keeps 3 frames of 1/60 s exactly one step despite float rounding.
	while _acc >= _step_seconds - 1e-6 and steps < max_steps_per_frame:
		_acc = maxf(_acc - _step_seconds, 0.0)
		sim.step()
		_flush()
		steps += 1
	if _acc >= _step_seconds:
		_acc = fposmod(_acc, _step_seconds)
	return steps


## How far the present is between the last step and the next, 0 to 1.
func tick_fraction() -> float:
	return clampf(_acc / _step_seconds, 0.0, 1.0)


func _process(delta: float) -> void:
	if paused or sim == null:
		return
	advance(delta)
	if autosave_enabled and autosave_seconds > 0.0 and player_state_provider.is_valid() and not is_dev_game():
		_since_save += delta
		if _since_save >= autosave_seconds:
			_since_save = 0.0
			save_game()


func _flush() -> void:
	for e: Dictionary in sim.drain_events():
		EventBus.sim_event.emit(e)


func _push_toggles() -> void:
	if sim == null:
		return
	var now: Array[bool] = [Settings.air_enabled, Settings.water_enabled, Settings.food_enabled]
	if now == _toggles:
		return
	_toggles = now
	send(Cmd.set_survival(now[0], now[1], now[2]))
