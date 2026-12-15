extends RefCounted
## Which numbered portrait frame a class shows for each pose. The table is `data/portraits.json`:
## class id -> {idle, hurt, cast, win, lose} -> frame number of `assets/portraits/<id>_<n>.png`.
## A class with no row, or a pose with no frame file, shows the class's one portrait `<id>.png`.

const TABLE_PATH: String = "res://data/portraits.json"
const DIR: String = "res://assets/portraits/"

const IDLE: StringName = &"idle"
const HURT: StringName = &"hurt"
const CAST: StringName = &"cast"
const WIN: StringName = &"win"
const LOSE: StringName = &"lose"

static var _table: Dictionary = {}
static var _loaded: bool = false


static func texture_for(id: StringName, pose: StringName) -> Texture2D:
	var frame: int = frame_of(id, pose)
	if frame > 0:
		var path: String = "%s%s_%d.png" % [DIR, String(id), frame]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	var base: String = DIR + String(id) + ".png"
	return load(base) as Texture2D if ResourceLoader.exists(base) else null


## The frame number for `pose`, or 0 when the class has none.
static func frame_of(id: StringName, pose: StringName) -> int:
	_load()
	if not _table.has(String(id)):
		return 0
	var row: Variant = _table[String(id)]
	if typeof(row) != TYPE_DICTIONARY:
		return 0
	var poses: Dictionary = row
	return int(poses.get(String(pose), 0))


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file: FileAccess = FileAccess.open(TABLE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		_table = parsed
