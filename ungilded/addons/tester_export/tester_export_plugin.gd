@tool
extends EditorExportPlugin
## Release exports leave out the developer scenes and Freeplay, which a command line could open.
## A preset with the "tester" feature also gets res://tester_build.json: the build's version and
## the feedback address. The address is read from a file outside the repo and goes only into the pack.
## Never print it.

const ADDRESS_FILE: String = "G:/ungilded_tester_webhook.txt"
const BUILD_FILE: String = "res://tester_build.json"

## The F9 menu is an autoload. It frees itself in a release build, but its files must load.
const KEPT: Array[String] = [
	"res://scenes/dev/dev_jump_menu.tscn",
	"res://scenes/dev/freeplay_debug_panel.tscn",
]

var _release: bool = false


func _get_name() -> String:
	return "TesterExport"


func _export_begin(features: PackedStringArray, is_debug: bool, _path: String, _flags: int) -> void:
	_release = not is_debug
	if not features.has("tester"):
		return
	var address: String = ""
	if FileAccess.file_exists(ADDRESS_FILE):
		address = FileAccess.get_file_as_string(ADDRESS_FILE).replace("\ufeff", "").strip_edges()
	print("[TesterExport] feedback address: %s" % ("found" if not address.is_empty() else "none, reports are only saved"))
	var build: Dictionary = {
		"version": Time.get_datetime_string_from_system(false, true).left(16),
		"address": address,
	}
	add_file(BUILD_FILE, JSON.stringify(build).to_utf8_buffer(), false)


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _release and _is_dev(path):
		skip()


func _is_dev(path: String) -> bool:
	if path in KEPT:
		return false
	return (path.begins_with("res://scenes/dev/")
		or path == "res://scenes/freeplay/freeplay.tscn"
		or (path.begins_with("res://scripts/dev/") and path.get_extension() == "gd"))
