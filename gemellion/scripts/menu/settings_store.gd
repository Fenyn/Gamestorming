extends RefCounted
## Loads, saves and applies the display and volume settings. Static only; it is not an autoload.
## A settings dictionary is {"fullscreen": bool, "scale": int, "animation": String, "music": int,
## "sound": int} with scale one of SCALES, animation one of ANIMATIONS and the two volumes 0 to 10.
## The duel screen reads "animation" when a duel starts. Volume 0 mutes the bus.

const PATH: String = "user://settings.cfg"
const SECTION: String = "display"
const AUDIO_SECTION: String = "audio"
const BASE: Vector2i = Vector2i(640, 360)
const SCALES: Array[int] = [2, 3, 4]
const ANIMATIONS: Array[String] = ["normal", "fast", "off"]
const VOLUME_MAX: int = 10
const MUSIC_BUS: StringName = &"Music"
const SOUND_BUS: StringName = &"SFX"


static func defaults() -> Dictionary:
	return {"fullscreen": false, "scale": 2, "animation": "normal", "music": 7, "sound": 8}


## The settings in the file at `path`. A missing file, a missing key or a value of the wrong kind
## (or a scale that is not in SCALES, or a volume outside 0 to 10) gives the default for that key.
static func load_from(path: String) -> Dictionary:
	var out: Dictionary = defaults()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return out
	var fs: Variant = cfg.get_value(SECTION, "fullscreen", false)
	if typeof(fs) == TYPE_BOOL:
		out["fullscreen"] = fs
	var sc: Variant = cfg.get_value(SECTION, "scale", 2)
	if typeof(sc) == TYPE_INT and SCALES.has(int(sc)):
		out["scale"] = sc
	var anim: Variant = cfg.get_value(SECTION, "animation", "normal")
	if typeof(anim) == TYPE_STRING and ANIMATIONS.has(str(anim)):
		out["animation"] = str(anim)
	for key: String in ["music", "sound"]:
		var v: Variant = cfg.get_value(AUDIO_SECTION, key, out[key])
		if typeof(v) == TYPE_INT and int(v) >= 0 and int(v) <= VOLUME_MAX:
			out[key] = int(v)
	return out


static func save_to(path: String, data: Dictionary) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value(SECTION, "fullscreen", bool(data.get("fullscreen", false)))
	cfg.set_value(SECTION, "scale", int(data.get("scale", 2)))
	cfg.set_value(SECTION, "animation", str(data.get("animation", "normal")))
	cfg.set_value(AUDIO_SECTION, "music", int(data.get("music", 7)))
	cfg.set_value(AUDIO_SECTION, "sound", int(data.get("sound", 8)))
	return cfg.save(path) == OK


static func apply(data: Dictionary) -> void:
	apply_audio(data)
	if bool(data.get("fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var size: Vector2i = BASE * int(data.get("scale", 2))
	DisplayServer.window_set_size(size)
	var screen: Vector2i = DisplayServer.screen_get_size()
	DisplayServer.window_set_position((screen - size) / 2)


## Sets the Music and SFX bus volumes from "music" and "sound": a step of 10 is full volume, 0 mutes.
static func apply_audio(data: Dictionary) -> void:
	_set_bus(MUSIC_BUS, int(data.get("music", 7)))
	_set_bus(SOUND_BUS, int(data.get("sound", 8)))


## The bus volume in dB for a 0 to 10 step. 0 has no level: the bus is muted instead.
static func step_to_db(step: int) -> float:
	return linear_to_db(clampf(float(step) / float(VOLUME_MAX), 0.0, 1.0))


static func _set_bus(bus: StringName, step: int) -> void:
	var i: int = AudioServer.get_bus_index(bus)
	if i < 0:
		return
	var s: int = clampi(step, 0, VOLUME_MAX)
	AudioServer.set_bus_mute(i, s == 0)
	if s > 0:
		AudioServer.set_bus_volume_db(i, step_to_db(s))
