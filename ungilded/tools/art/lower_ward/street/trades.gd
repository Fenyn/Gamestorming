extends "edges.gd"
## The loose board of the old chapel, and two pieces that go with a person's clip. The ward's other trade pieces are in tannery.gd, wares.gd, yardwork.gd, signs.gd and gutter.gd.
## Godot --headless --path <project> -s <this file> [-- names]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	lit = load("res://assets/models/scenery/ward/street.tres")
	shining = load("res://assets/models/scenery/ward/street_glow.tres")
	var list := {"pump_bare": pump.bind(true), "hang_rope": hang_rope, "loose_board": loose_board, "ash_heap": ash_heap}
	var only := OS.get_cmdline_user_args()
	for name in list: if only.is_empty() or name in only: save(name, list[name])
	quit()


## A low rope between two poles for the sheet in the laundress's pictures. She stands at the origin and faces +X.
func hang_rope() -> void:
	for x in [0.17, 1.05]: beam(Vector3(x, 0, -0.07), Vector3(x + 0.02, 1.06, -0.05), 0.055, 0.055, "timber_b", Vector3.BACK)
	tube([Vector3(0.18, 0.96, -0.02), Vector3(0.62, 0.93, -0.02), Vector3(1.06, 0.96, -0.02)], 0.014, "rope", 3, Vector3.UP, false)


## The way into the old chapel, low in the porch's side wall: a hole behind three boards. The middle one hangs from one nail and shows the dark. The stone under it is worn.
func loose_board() -> void:
	picture(Vector3(-0.36, 1.12, 0.012), Vector3(0.72, 0, 0), Vector3(0, -1.12, 0), "dark")
	for s in [-1, 1]:
		for i in 3: block(Vector3(s * 0.43 - 0.09 + 0.02 * (i % 2), i * 0.38, 0), Vector3(s * 0.43 + 0.09 - 0.015 * (i % 2), i * 0.38 + 0.36, 0.05), "stone_a" if i % 2 else "stone_b", 0.02, 0.01)
	block(Vector3(-0.52, 1.12, 0), Vector3(0.52, 1.27, 0.06), "stone_a", 0.02, 0.01)
	beam(Vector3(-0.25, 0.02, 0.07), Vector3(-0.27, 1.17, 0.07), 0.2, 0.035, "timber_b", Vector3.BACK)
	beam(Vector3(0.31, 0.03, 0.07), Vector3(0.3, 1.2, 0.07), 0.13, 0.035, "timber_a", Vector3.BACK)
	beam(Vector3(-0.03, 1.21, 0.1), Vector3(-0.21, 0.08, 0.13), 0.24, 0.035, "timber_edge", Vector3.BACK)
	bolt(Vector3(-0.03, 1.15, 0.13), Vector3.BACK, 0.03)
	for x in [-0.27, 0.3]: bolt(Vector3(x, 1.12, 0.095), Vector3.BACK)
	block(Vector3(-0.42, -0.03, 0.02), Vector3(0.42, 0.06, 0.36), "kerb_a", 0.035, 0.015)
	picture(Vector3(-0.4, 0.014, 0.3), Vector3(0.8, 0, 0), Vector3(0, 0, 0.6), "wet_small")
