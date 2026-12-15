## The playable crater: puts the player on the spawn marker or where a save left them, gives the
## player the walk, sprint and gravity numbers of the running game's data whenever a game starts or
## loads, passes the sim's movement limits to the player every frame, and takes the controls away
## while a screen is open or the survival view holds them through a blackout. It is the one owner of
## the mouse mode: the player's and the HUD's own mouse switches are off in world.tscn.
##
## The real game (main.tscn) turns on continue_from_save and autosave. Dev scenes that instance
## world.tscn leave both off, so they start the game Game made and never write the save.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party res://scenes/world/world.tscn
extends Node3D

const PlayerScript = preload("res://scripts/player/player.gd")

@export var player: CharacterBody3D
@export var spawn: Marker3D
@export var atmosphere: Node3D
## Captures the mouse while no screen is open and shows it while one is. Checks turn it off and
## read `mouse_wanted` instead, so they never take the OS mouse.
@export var manage_mouse: bool = true
## Loads the save on start when there is one; without one the new game Game started stays.
@export var continue_from_save: bool = false
## Lets Game autosave while this world is in the tree.
@export var autosave: bool = false

## The mouse mode the world wants now.
var mouse_wanted: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

var _p: PlayerScript
var _head: Node3D
var _modal_open: bool = false
var _held: bool = false


func _ready() -> void:
	_p = player as PlayerScript
	_head = _p.get_node_or_null(^"Head") as Node3D if _p != null else null
	EventBus.modal_changed.connect(_on_modal_changed)
	Game.player_reset.connect(_on_player_reset)
	Game.sim_replaced.connect(_give_body_rules)
	_give_body_rules()
	Game.player_state_provider = player_state
	if autosave:
		Game.autosave_enabled = true
	if atmosphere != null and Game.data != null and Game.data.planet != null and Game.data.planet.day_ticks > 0:
		atmosphere.set(&"light_fraction", float(Game.data.planet.light_ticks) / float(Game.data.planet.day_ticks))
	respawn()
	_on_modal_changed(false)
	if continue_from_save and Game.has_save():
		Game.load_game()


func _exit_tree() -> void:
	if Game.player_state_provider == Callable(self, &"player_state"):
		Game.player_state_provider = Callable()
	if autosave:
		Game.autosave_enabled = false
	if manage_mouse and mouse_wanted == Input.MOUSE_MODE_CAPTURED:
		InputManager.release_mouse()


## Stands the player on the spawn marker, facing the way it faces.
func respawn() -> void:
	if _p == null or spawn == null:
		return
	_p.global_transform = spawn.global_transform
	_p.velocity = Vector3.ZERO
	if _head != null:
		_p.set_look(_p.rotation.y, 0.0)


## Takes the controls (true) or gives them back (false) whatever screens are open; the mouse stays
## as the screens want it.
func hold_controls(held: bool) -> void:
	_held = held
	_apply_controls()


func is_holding_controls() -> bool:
	return _held


## Where the player stands and looks, for a save: {position, yaw, pitch}.
func player_state() -> Dictionary:
	if _p == null:
		return {}
	return {"position": _p.global_position, "yaw": _p.rotation.y, "pitch": _head.rotation.x if _head != null else 0.0}


func _on_player_reset(state: Dictionary) -> void:
	if _p == null:
		return
	var at: Variant = state.get("position")
	if not at is Vector3:
		respawn()
		return
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p.set_look(float(state.get("yaw", 0.0)), float(state.get("pitch", 0.0)))


func _give_body_rules() -> void:
	if _p != null and Game.sim != null:
		_p.use_rules(Game.sim.data.rules)


func _process(_delta: float) -> void:
	if _p == null or Game.sim == null:
		return
	_p.speed_scale = Game.sim.move_factor()
	_p.can_sprint = Game.sim.can_sprint()


func _on_modal_changed(open: bool) -> void:
	_modal_open = open
	_apply_controls()
	mouse_wanted = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if not manage_mouse:
		return
	if open:
		InputManager.release_mouse()
	else:
		InputManager.capture_mouse()


func _apply_controls() -> void:
	if _p != null:
		_p.controls_enabled = not (_modal_open or _held)
