@tool
extends EditorExportPlugin
## Release exports leave out the developer scenes and Freeplay, which a command line could open.
## A preset with the "tester" feature also gets res://tester_build.json with the feedback address.
## The address is read from a file outside the repo and goes only into the pack.
## Never print it.

const ADDRESS_FILE: String = "G:/ungilded_tester_webhook.txt"
const BUILD_FILE: String = "res://tester_build.json"

## The F9 menu is an autoload. It frees itself in a release build, but its files must load.
const KEPT: Array[String] = [
	"res://scenes/dev/dev_jump_menu.tscn",
	"res://scenes/dev/freeplay_debug_panel.tscn",
]

## The tester build is story mode only. These are the enemy and hero sprites the story uses.
## A new story creature needs its folder here, or the tester sees a placeholder.
const STORY_SPRITES: Dictionary = {
	"res://assets/sprites/enemies/": [
		"boar_base", "dire_wolf_base", "flash_beetle", "giant_bat", "grindylow",
		"placeholder_large", "placeholder_medium", "placeholder_small",
		"rat_swarm", "rat_v1", "rat_v2", "rat_v3", "sprigjack", "swarm_rat", "tyrant_rat_v2",
		"viper_base", "wolf_base", "zombie_brute", "zombie_carter", "zombie_farmer",
		"zombie_farmwife", "zombie_shambler", "zombie_shepherd", "zombie_smith",
	],
	"res://assets/sprites/heroes/": [
		"fenwick", "friend_v2", "friend_v3", "garran", "hilde", "josen", "oskar",
		"player_prologue", "player_v2", "player_v3", "raven", "veteran",
	],
}
const FREEPLAY_FOLDERS: Array[String] = [
	"res://scenes/freeplay/",
	"res://assets/sprites/npcs/dungeon_merchant/",
	"res://assets/sprites/npcs/dungeon_trainer/",
]

var _release: bool = false
var _story_only: bool = false


func _get_name() -> String:
	return "TesterExport"


func _export_begin(features: PackedStringArray, is_debug: bool, _path: String, _flags: int) -> void:
	_release = not is_debug
	_story_only = features.has("tester")
	if not features.has("tester"):
		return
	var address: String = ""
	if FileAccess.file_exists(ADDRESS_FILE):
		address = FileAccess.get_file_as_string(ADDRESS_FILE).replace("\ufeff", "").strip_edges()
	print("[TesterExport] feedback address: %s" % ("found" if not address.is_empty() else "none"))
	add_file(BUILD_FILE, JSON.stringify({"address": address}).to_utf8_buffer(), false)


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if (_release and _is_dev(path)) or (_story_only and _is_freeplay(path)):
		skip()


func _is_freeplay(path: String) -> bool:
	for folder: String in FREEPLAY_FOLDERS:
		if path.begins_with(folder):
			return true
	for root: String in STORY_SPRITES:
		if not path.begins_with(root):
			continue
		var parts: PackedStringArray = path.trim_prefix(root).split("/")
		if parts.size() < 2:
			return false
		return parts[0] not in STORY_SPRITES[root]
	return false


func _is_dev(path: String) -> bool:
	if path in KEPT:
		return false
	return (path.begins_with("res://scenes/dev/")
		or path == "res://scenes/freeplay/freeplay.tscn"
		or (path.begins_with("res://scripts/dev/") and path.get_extension() == "gd"))
