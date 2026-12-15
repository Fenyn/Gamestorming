extends RefCounted
## A few pooled players with two limits. At most `max_voices` sounds sound at once; a new one over
## the limit takes the place of the weakest sound only if its priority is higher, else it is dropped.
## The same sound key is not started twice within `gap_ms`. Time is passed in, so a test can run a
## burst on its own clock.

const NEVER: int = -1000000

var players: Array[AudioStreamPlayer] = []
var max_voices: int = 4
var gap_ms: int = 50

var _busy_until: Array[int] = []
var _priority: Array[int] = []
var _last_start: Dictionary = {}


func _init(pool: Array[AudioStreamPlayer], voices: int, gap: int) -> void:
	players = pool
	max_voices = voices
	gap_ms = gap
	for _p: AudioStreamPlayer in players:
		_busy_until.append(NEVER)
		_priority.append(0)


## True when the sound was started. `key` names the sound for the gap rule (its file).
func play(key: String, stream: AudioStream, volume_db: float, pitch: float, priority: int, now_ms: int) -> bool:
	if stream == null or players.is_empty():
		return false
	if now_ms - int(_last_start.get(key, NEVER)) < gap_ms:
		return false
	var busy: int = 0
	var free: int = -1
	var weakest: int = -1
	for i: int in range(players.size()):
		if _busy_until[i] > now_ms:
			busy += 1
			if weakest < 0 or _priority[i] < _priority[weakest]:
				weakest = i
		elif free < 0:
			free = i
	var slot: int = free
	if busy >= max_voices or free < 0:
		if weakest < 0 or _priority[weakest] >= priority:
			return false
		slot = weakest
	var p: AudioStreamPlayer = players[slot]
	p.stop()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch, 0.01)
	p.play()
	_busy_until[slot] = now_ms + int(ceil(stream.get_length() * 1000.0 / maxf(pitch, 0.01)))
	_priority[slot] = priority
	_last_start[key] = now_ms
	return true


## How many sounds are still sounding at `now_ms`.
func active(now_ms: int) -> int:
	var n: int = 0
	for t: int in _busy_until:
		if t > now_ms:
			n += 1
	return n
