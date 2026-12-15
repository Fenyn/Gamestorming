extends Node
## The duel's sound. It listens to the presenter's `beat_started` and plays the sounds the beat asks
## for (`SoundPlan`) through a few pooled players on the SFX bus. With Animation off the presenter
## sends no beats, so a duel then plays no game sounds, only the end jingle and the button sounds.
## It also plays the end jingle when the end panel opens and the can't-do sound when the screen
## refuses a click. Music and the button sounds come from the `Ui` child.

const SoundPlan = preload("res://scripts/audio/sound_plan.gd")
const Voices = preload("res://scripts/audio/voices.gd")
const MusicHub = preload("res://scripts/audio/music_hub.gd")
const Beat = preload("res://scripts/duel/anim/beat.gd")

const REQUEST_LOG: int = 256

@export var presenter_path: NodePath = ^"../Presenter"
@export var screen_path: NodePath = ^".."
@export var end_panel_path: NodePath = ^"../EndPanel"

var plan: SoundPlan = SoundPlan.new()
## Every sound asked for, newest last, each with a `played` flag (false when a limit dropped it).
var last_requests: Array[Dictionary] = []
## File name -> stream; a file not in it is loaded from assets/audio/sfx/.
var streams: Dictionary = {}
## When 0 or more, the clock used instead of the real one (tests).
var fake_now_ms: int = -1

var _voices: Voices = null
var _presenter: Node = null
var _next_beat: int = 0


func _ready() -> void:
	var pool: Array[AudioStreamPlayer] = []
	for c: Node in $Pool.get_children():
		pool.append(c as AudioStreamPlayer)
	var limits: Dictionary = plan.data["limits"]
	_voices = Voices.new(pool, mini(int(limits["voices"]), pool.size()), int(limits["same_sound_gap_ms"]))
	bind(get_node_or_null(presenter_path))
	var screen: Node = get_node_or_null(screen_path)
	if screen != null and screen.has_signal("click_refused"):
		screen.connect("click_refused", _on_click_refused)
	var end: Control = get_node_or_null(end_panel_path) as Control
	if end != null:
		end.visibility_changed.connect(_on_end_panel_changed.bind(end))


## Listens to `presenter`'s beats.
func bind(presenter: Node) -> void:
	_presenter = presenter
	if presenter == null:
		return
	presenter.connect("beat_started", _on_beat_started)
	presenter.connect("finished", _on_finished)


## Plays what `kind` asks for with `data` (the presenter's `beat_started` arguments).
func _on_beat_started(kind: StringName, data: Dictionary) -> void:
	var info: Dictionary = SoundPlan.info_for(data, _beat_for(kind))
	play_requests(plan.requests_for(kind, info))


func _on_finished() -> void:
	_next_beat = 0


## Starts each request that the limits allow and logs all of them. Time: `fake_now_ms` or the clock.
func play_requests(requests: Array[Dictionary]) -> void:
	var now: int = fake_now_ms if fake_now_ms >= 0 else Time.get_ticks_msec()
	for r: Dictionary in requests:
		var file: String = str(r["file"])
		r["played"] = _voices != null and _voices.play(file, _stream(file), float(r["volume_db"]), float(r["pitch"]), int(r["priority"]), now)
		last_requests.append(r)
	while last_requests.size() > REQUEST_LOG:
		last_requests.remove_at(0)


## The beat the presenter is playing now: the next of its `last_beats` that has this kind.
func _beat_for(kind: StringName) -> Beat:
	if _presenter == null:
		return null
	var beats: Array = _presenter.get("last_beats")
	for i: int in range(_next_beat, beats.size()):
		var b: Beat = beats[i]
		if b.kind == kind:
			_next_beat = i + 1
			return b
	return null


func _stream(file: String) -> AudioStream:
	if streams.has(file):
		return streams[file]
	var path: String = SoundPlan.SFX_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	streams[file] = s
	return s


func _on_click_refused() -> void:
	var hub: MusicHub = MusicHub.of(get_tree()) as MusicHub
	hub.play_sound(&"cant")


func _on_end_panel_changed(end: Control) -> void:
	if end.visible:
		_play_end_jingle.call_deferred()


func _play_end_jingle() -> void:
	var screen: Node = get_node_or_null(screen_path)
	var humans: Array[int] = []
	if screen != null:
		var players: Array = screen.get("players")
		for s: int in range(players.size()):
			if players[s] == null:
				humans.append(s)
	var hub: MusicHub = MusicHub.of(get_tree()) as MusicHub
	hub.play_sound(jingle_for(Session.last_winner, humans))


## `win` when a person sits behind the winning seat or nobody does; `lose` when only the other
## seat has a person; `draw` when nobody won.
static func jingle_for(winner: int, human_seats: Array[int]) -> StringName:
	if winner < 0:
		return &"draw"
	if human_seats.is_empty() or human_seats.has(winner):
		return &"win"
	return &"lose"
