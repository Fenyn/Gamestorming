extends RefCounted
## Decides which sounds a beat asks for. It reads `data/audio.json` (or the dictionary it is given)
## and holds no nodes: a request is a dictionary {moment, file, volume_db, pitch, priority, wave}.
## Several files for one moment play in rotation, one per request.
##
## `requests_for(kind, info)` takes the beat kind and an info dictionary from `info_for` (the data of
## `Presenter.beat_started` plus what only the whole beat knows). A moment is asked for only when
## `data.beats[kind]` lists it, so emptying that list silences a beat on purpose.

const Beat = preload("res://scripts/duel/anim/beat.gd")

const DATA_PATH: String = "res://data/audio.json"
const SFX_DIR: String = "res://assets/audio/sfx/"
const MUSIC_DIR: String = "res://assets/audio/music/"

static var _cached: Dictionary = {}

var data: Dictionary = {}
var _turn: Dictionary = {}


func _init(use: Dictionary = {}) -> void:
	data = use if not use.is_empty() else load_data()


static func load_data() -> Dictionary:
	if _cached.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_cached = parsed
		else:
			push_error("sound_plan: %s is not a JSON object" % DATA_PATH)
	return _cached


## The beat's data with `size` (the longest line of the wave), `cracked` (Stones cracked), `thawed`
## (marks that ran out) and `skull` (skull damage dealt) added. `beat` may be null: they are then
## 0, except `size` when the data already has it.
static func info_for(beat_data: Dictionary, beat: Beat) -> Dictionary:
	var info: Dictionary = beat_data.duplicate()
	info["size"] = int(beat_data.get("size", 0))
	info["cracked"] = 0
	info["thawed"] = 0
	info["skull"] = 0
	if beat == null:
		return info
	info["size"] = maxi(beat.size, int(info["size"]))
	info["cracked"] = beat.of_type(GameEvent.CRACKED).size()
	info["thawed"] = beat.of_type(GameEvent.MARK_EXPIRED).size()
	var skull: int = 0
	for e: GameEvent in beat.of_type(GameEvent.DAMAGE):
		if StringName(str(e.data.get("source", ""))) == GameEvent.DAMAGE_SKULL:
			skull += int(e.data.get("amount", 0))
	info["skull"] = skull
	return info


## The requests for one beat, in the order they should start.
func requests_for(kind: StringName, info: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var allowed: Array = data["beats"].get(String(kind), [])
	for m: StringName in _moments(kind, info):
		if not allowed.has(String(m)):
			continue
		var r: Dictionary = request(m, int(info.get("wave", 0)))
		if not r.is_empty():
			out.append(r)
	return out


## One request for `moment`, or an empty dictionary when it has no files. The pitch rises by the
## moment's `pitch_step` for each wave after the first, up to its `pitch_max`.
func request(moment: StringName, wave: int = 0) -> Dictionary:
	var entry: Dictionary = data["sounds"].get(String(moment), {})
	var files: Array = entry.get("files", [])
	if files.is_empty():
		return {}
	var n: int = int(_turn.get(moment, 0))
	_turn[moment] = n + 1
	var pitch: float = float(entry.get("pitch", 1.0)) + float(entry.get("pitch_step", 0.0)) * float(maxi(wave - 1, 0))
	pitch = minf(pitch, float(entry.get("pitch_max", 4.0)))
	return {
		"moment": moment,
		"file": str(files[n % files.size()]),
		"volume_db": float(entry.get("volume_db", 0.0)),
		"pitch": pitch,
		"priority": int(entry.get("priority", 1)),
		"wave": wave,
	}


## The file a track starts with: its files in rotation, one per call.
func track_file(track: StringName) -> String:
	var entry: Dictionary = data["music"]["tracks"].get(String(track), {})
	var files: Array = entry.get("files", [])
	if files.is_empty():
		return ""
	var key: StringName = StringName("track:" + String(track))
	var n: int = int(_turn.get(key, 0))
	_turn[key] = n + 1
	return str(files[n % files.size()])


func track_volume_db(track: StringName) -> float:
	var entry: Dictionary = data["music"]["tracks"].get(String(track), {})
	return float(entry.get("volume_db", 0.0))


func _moments(kind: StringName, info: Dictionary) -> Array[StringName]:
	var rules: Dictionary = data["rules"]
	match kind:
		Beat.SWAP:
			return [&"swap"]
		Beat.MATCH:
			var cracks: Array[StringName] = []
			if int(info.get("cracked", 0)) > 0:
				cracks.append(&"stone_crack")
			return cracks
		Beat.CLEAR:
			var out: Array[StringName] = [&"match_big" if int(info.get("size", 0)) >= int(rules["big_line"]) else &"match"]
			if int(info.get("skull", 0)) > 0:
				out.append(&"skull_hit")
			return out
		Beat.FALL:
			return [&"land"]
		Beat.CAST:
			var paid: PackedInt32Array = info.get("paid", PackedInt32Array())
			var cost: int = 0
			for p: int in paid:
				cost += p
			var out: Array[StringName] = [&"cast_heavy" if cost >= int(rules["heavy_cast_cost"]) else &"cast"]
			if bool(info.get("blocked", false)):
				out.append(&"blocked")
			if bool(info.get("reflected", false)):
				out.append(&"reflected")
			return out
		Beat.PLACE:
			match int(info.get("mark", Mark.NONE)):
				Mark.STONE:
					return [&"stone_place"]
				Mark.LOCK:
					return [&"lock_place"]
				Mark.FUSE:
					return [&"fuse_place"]
			return []
		Beat.CONVERT:
			var made: Array[StringName] = [&"convert"]
			if int(info.get("gem", Gem.NONE)) == Gem.SKULL:
				made = [&"convert_skull"]
			return made
		Beat.REMOVE:
			var out: Array[StringName] = []
			match StringName(str(info.get("reason", ""))):
				GameEvent.REMOVED_HARVEST:
					out.append(&"harvest")
				GameEvent.REMOVED_SHATTER:
					out.append(&"shatter")
			if int(info.get("skull", 0)) > 0:
				out.append(&"skull_hit")
			return out
		Beat.RESET:
			return [&"count_set"]
		Beat.DAMAGE:
			var amount: int = int(info.get("amount", 0))
			var absorbed: int = int(info.get("absorbed", 0))
			var out: Array[StringName] = []
			if absorbed < amount:
				out.append(&"strike")
			if absorbed > 0:
				out.append(&"guard_absorb")
			return out
		Beat.GUARD:
			return [&"guard_gain"]
		Beat.MEND:
			return [&"mend"]
		Beat.MANA:
			var gained: Array[StringName] = [&"mana_gain"]
			if StringName(str(info.get("from", ""))) == GameEvent.MANA_STEAL:
				gained = [&"steal"]
			return gained
		Beat.STATUS:
			if not bool(info.get("on", true)):
				return []
			match StringName(str(info.get("name", ""))):
				GameEvent.STATUS_WARD, GameEvent.STATUS_RIPOSTE:
					return [&"ward_up"]
				GameEvent.STATUS_DAZE, GameEvent.STATUS_HEX:
					return [&"daze"]
			return []
		Beat.SURGE:
			return [&"surge"]
		Beat.EXTRA_TURN:
			return [&"extra_turn"]
		Beat.TICK:
			var out: Array[StringName] = [&"count_tick"]
			if int(info.get("thawed", 0)) > 0:
				out.append(&"stone_thaw")
			return out
		Beat.BLAST:
			return [&"fuse_blast"]
		Beat.RESHUFFLE:
			return [&"reshuffle"]
		Beat.TURN:
			return [&"turn_change"]
		Beat.PASS:
			return [&"pass"]
	return []
