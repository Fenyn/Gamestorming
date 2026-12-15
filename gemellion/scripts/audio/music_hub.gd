extends Node
## The one music player and the sounds that must outlive a screen (button presses, the end jingle).
## It is not an autoload: `MusicHub.of(tree)` makes it on first use and keeps it under the root, so
## it survives scene changes. A screen asks for a track by name; asking for the track that is already
## wanted does nothing, so the music does not restart between two screens that share it. A change
## fades the old track out and the new one in.

const SoundPlan = preload("res://scripts/audio/sound_plan.gd")
const Voices = preload("res://scripts/audio/voices.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")

const SCENE_PATH: String = "res://scenes/audio/music_hub.tscn"
const NODE_NAME: String = "MusicHub"
const SILENT_DB: float = -60.0
const REQUEST_LOG: int = 64

static var _made: Node = null

var plan: SoundPlan = SoundPlan.new()
## The sounds asked for through `play_sound`, newest last, each with a `played` flag.
var last_requests: Array[Dictionary] = []
## File name -> stream; a file not in it is loaded from assets/audio/sfx/. A music file is looked up
## as "music:" plus its name, then loaded from assets/audio/music/.
var streams: Dictionary = {}
## When 0 or more, the clock `play_sound` uses instead of the real one (tests).
var fake_now_ms: int = -1
## The track name last asked for, and the file it plays.
var wanted: StringName = &""
var current_file: String = ""
## How many times a music file was started.
var starts: int = 0
## Where the volume settings are read from when the hub starts.
var settings_path: String = SettingsStore.PATH

var _voices: Voices = null
var _tween: Tween = null

@onready var _music: AudioStreamPlayer = $Music


## The hub, made and added under the root on first use.
static func of(tree: SceneTree) -> Node:
	if _made != null and is_instance_valid(_made):
		return _made
	var found: Node = tree.root.get_node_or_null(NODE_NAME)
	if found != null:
		_made = found
		return found
	var scene: PackedScene = load(SCENE_PATH)
	_made = scene.instantiate()
	_made.name = NODE_NAME
	tree.root.add_child.call_deferred(_made)
	return _made


func _ready() -> void:
	var pool: Array[AudioStreamPlayer] = []
	for c: Node in $Ui.get_children():
		pool.append(c as AudioStreamPlayer)
	var limits: Dictionary = plan.data["limits"]
	_voices = Voices.new(pool, mini(int(limits["voices"]), pool.size()), int(limits["same_sound_gap_ms"]))
	SettingsStore.apply_audio(SettingsStore.load_from(settings_path))
	if wanted != &"":
		_switch()


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	streams.clear()
	if _made == self:
		_made = null


## Starts the music track `track` (a key of `music.tracks` in data/audio.json) with a fade.
func play_track(track: StringName) -> void:
	if track == wanted:
		return
	wanted = track
	if is_inside_tree():
		_switch()


## Plays a sound that must not be cut by a scene change. True when it started.
func play_sound(moment: StringName, wave: int = 0) -> bool:
	var r: Dictionary = plan.request(moment, wave)
	if r.is_empty():
		return false
	var played: bool = false
	if _voices != null and is_inside_tree():
		played = _voices.play(str(r["file"]), _stream(str(r["file"])), float(r["volume_db"]), float(r["pitch"]), int(r["priority"]), _now())
	r["played"] = played
	last_requests.append(r)
	if last_requests.size() > REQUEST_LOG:
		last_requests.remove_at(0)
	return played


func _now() -> int:
	return fake_now_ms if fake_now_ms >= 0 else Time.get_ticks_msec()


func _stream(file: String) -> AudioStream:
	if streams.has(file):
		return streams[file]
	var path: String = SoundPlan.SFX_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	streams[file] = s
	return s


func _switch() -> void:
	var file: String = plan.track_file(wanted)
	var level: float = plan.track_volume_db(wanted)
	var fade: float = float(plan.data["music"]["fade_seconds"])
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if _music.playing:
		_tween.tween_property(_music, "volume_db", SILENT_DB, fade * 0.5)
	_tween.tween_callback(_begin.bind(file))
	_tween.tween_property(_music, "volume_db", level, fade * 0.5)


func _begin(file: String) -> void:
	_music.stop()
	current_file = ""
	var path: String = SoundPlan.MUSIC_DIR + file
	var s: AudioStream = null
	if streams.has("music:" + file):
		s = streams["music:" + file]
	elif file != "" and ResourceLoader.exists(path):
		s = load(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_music.stream = s
	_music.volume_db = SILENT_DB
	_music.play()
	current_file = file
	starts += 1
