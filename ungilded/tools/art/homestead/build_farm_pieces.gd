extends "res://tools/art/homestead/build_houses.gd"
## Builds the fence and the gate the player puts down on the farm into assets/models/scenery/homestead/.
##   Godot --headless --path . -s tools/art/homestead/build_farm_pieces.gd


func _initialize() -> void:
	table = JSON.parse_string(FileAccess.get_file_as_string(HERE + "house_regions.json"))
	lit = load(OUT + "houses_solid.tres")
	shining = load(OUT + "houses_glow.tres")
	var h := Houses.new()
	# Half a square of fence, from the post in the middle to the square's east side.
	model("yard_rail", h, h.pales.bind(0.0, 0.5, 3, 0.0))
	model("yard_gate", h, gate.bind(h))
	quit()


## A leaf 0.88 m long from its hinge.
func gate(h: RefCounted) -> void:
	h.pales(0.0, 0.88, 5, 0.06)
	h.k.beam(Vector3(0.04, 0.3, -0.02), Vector3(0.84, 0.72, -0.02), 0.05, 0.07, "beam", Vector3.UP)
