## Dev scene: the first-person player in the crater under the day and night sky.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party res://scenes/dev/walk/walk.tscn
## Keys: [ and ] step the clock by an hour, P toggles a 30x clock, B plays Blue sky, Esc frees the mouse.
extends Node3D

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const PLANET_JSON: String = "res://data/planet.json"
const HOURS_PER_DAY: float = 24.0
const FAST_FACTOR: float = 30.0
const LEGEND: String = "[ ] time   P fast   B blue sky   Esc mouse"

@export var auto_clock: bool = true
@export var capture_mouse: bool = true
@export var start_time: float = 0.02

var day_time: float = 0.0
var fast: bool = false

var _day_seconds: float = 1.0
var _ramp_seconds: float = 0.0
var _light_fraction: float = 0.0

@onready var _player: CharacterBody3D = $Player
@onready var _atmosphere: Node3D = $Atmosphere
@onready var _blue_sky: Node = $BlueSky
@onready var _label: Label = $Hud/Label
@onready var _spawn: Marker3D = $Basin/player_spawn


func _enter_tree() -> void:
	# Runs before the player's own _ready, which is where it applies the mouse mode.
	(get_node("Player") as CharacterBody3D).capture_mouse_when_enabled = capture_mouse


func _ready() -> void:
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	var day: Dictionary = planet["day"]
	_day_seconds = float(day["seconds"])
	_ramp_seconds = float(day["ramp_seconds"])
	_light_fraction = float(day["light_seconds"]) / _day_seconds
	_atmosphere.set(&"light_fraction", _light_fraction)
	_player.global_transform = _spawn.global_transform
	set_clock(start_time)


func _process(delta: float) -> void:
	if auto_clock:
		set_clock(day_time + delta * (FAST_FACTOR if fast else 1.0) / _day_seconds)
	_label.text = "%s\nDay %.2f" % [LEGEND, day_time]


func set_clock(t: float) -> void:
	day_time = fposmod(t, 1.0)
	AtmoGlobals.set_value(&"day_time", day_time)
	AtmoGlobals.set_value(&"sun_factor", _sun_factor(day_time))


func play_blue_sky() -> void:
	_blue_sky.call(&"play")


func toggle_mouse() -> void:
	_player.controls_enabled = not _player.controls_enabled


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_BRACKETLEFT:
			set_clock(day_time - 1.0 / HOURS_PER_DAY)
		KEY_BRACKETRIGHT:
			set_clock(day_time + 1.0 / HOURS_PER_DAY)
		KEY_P:
			fast = not fast
		KEY_B:
			play_blue_sky()
		KEY_ESCAPE:
			toggle_mouse()


func _sun_factor(t: float) -> float:
	var u: float = fposmod(t, 1.0)
	if u >= _light_fraction:
		return 0.0
	var ramp: float = _ramp_seconds / _day_seconds
	return clampf(minf(u, _light_fraction - u) / ramp, 0.0, 1.0)
