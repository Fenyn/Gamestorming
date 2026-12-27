extends "works.gd"
## The heap the drain raker has pulled out of the water: wet muck, a stick, a rag and a left boot.
## Godot --headless --path <project> -s <this file>


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	mine = JSON.parse_string(FileAccess.get_file_as_string(here + "regions_trades.json"))
	regions.merge(mine)
	lit = load(out + "street.tres")
	shining = load(out + "street_glow.tres")
	skins["trades"] = load(out + "trades.tres")
	skin = "trades"
	save("muck_heap", muck_heap)
	quit()


func muck_heap() -> void:
	picture(Vector3(-0.36, 0.014, -0.4), Vector3(0.72, 0, 0), Vector3(0, 0, 0.8), "wet_small")
	lump([[0.0, 0.31, 0.36], [0.1, 0.27, 0.3], [0.22, 0.16, 0.18], [0.29, 0.06, 0.07]], "heap_muck", 9, 0.03)
	at(Vector3(-0.1, 0, 0.27), lump.bind([[0.0, 0.17, 0.14], [0.07, 0.12, 0.09], [0.11, 0.04, 0.04]], "gutmud_b", 7, 0.02))
	plank(Vector3(0.24, 0.04, 0.2), Vector3(-0.1, 0.36, -0.12), 0.05, 0.035, "timber_b")
	cloth([[Vector3(-0.2, 0.22, -0.08), Vector3(-0.06, 0.29, 0.02)], [Vector3(-0.26, 0.12, 0.03), Vector3(-0.1, 0.2, 0.13)], [Vector3(-0.31, 0.02, 0.1), Vector3(-0.17, 0.06, 0.26)]], "wash_rag", Vector3(-0.6, 1, 0.6))
	# The boot, sole up the slope.
	at(Vector3(0.12, 0.2, 0.14), func() -> void:
		turned([[0.0, 0.05], [0.09, 0.052], [0.17, 0.062]], "timber_b", "dark", 6, true)
		block(Vector3(-0.05, -0.035, -0.055), Vector3(0.05, 0.035, 0.13), "timber_b", 0.02, 0.006), Vector3(-0.7, 0.5, 0.35))
