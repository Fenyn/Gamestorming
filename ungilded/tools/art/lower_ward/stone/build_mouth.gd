extends "build_stone.gd"
## Builds sewer_mouth.res alone, with the materials build_stone.gd made.
##   Godot --headless --path . -s tools/art/lower_ward/stone/build_mouth.gd


func _initialize() -> void:
	table = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	lit = load(OUT + "stone_solid.tres")
	shining = load(OUT + "stone_glow.tres")
	var m := preload("sewer_mouth.gd").new()
	model("sewer_mouth", m, m.body)
	quit()
